import Foundation
import ImageIO
import UniformTypeIdentifiers

@main
enum DestinationTests {
    static func main() throws {
        let fileManager = FileManager.default
        let root = URL(fileURLWithPath: fileManager.currentDirectoryPath, isDirectory: true)
            .appendingPathComponent("plink-destination-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? fileManager.removeItem(at: root) }

        let desktop = root.appendingPathComponent("desktop", isDirectory: true)
        let temporary = root.appendingPathComponent("temporary", isDirectory: true)
        let library = root.appendingPathComponent("library", isDirectory: true)
        let downloads = root.appendingPathComponent("downloads", isDirectory: true)
        let pictures = root.appendingPathComponent("pictures", isDirectory: true)
        let custom = root.appendingPathComponent("custom", isDirectory: true)

        for folder in [desktop, temporary, library, downloads, pictures, custom] {
            try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        }

        let environment = DestinationEnvironment(
            fileManager: fileManager,
            desktop: desktop,
            temporaryDirectory: temporary,
            libraryDirectory: library
        )
        let downloadInput = downloads.appendingPathComponent("photo.heic")

        let defaultOutput = try Destination.outputURL(
            for: downloadInput,
            selection: .nextToOriginals,
            environment: environment
        )
        try expect(
            defaultOutput == downloads.appendingPathComponent("photo.jpg"),
            "default output should be beside the original"
        )

        let customOutput = try Destination.outputURL(
            for: downloadInput,
            selection: .custom(custom),
            environment: environment
        )
        try expect(
            customOutput == custom.appendingPathComponent("photo.jpg"),
            "custom destinations should override the default"
        )

        try Data().write(to: downloads.appendingPathComponent("photo.jpg"))
        let collisionOutput = try Destination.outputURL(
            for: downloadInput,
            selection: .nextToOriginals,
            environment: environment
        )
        try expect(
            collisionOutput == downloads.appendingPathComponent("photo-2.jpg"),
            "existing JPGs should receive a numeric suffix"
        )

        let temporaryInput = temporary.appendingPathComponent("attachment.heic")
        let temporaryOutput = try Destination.outputURL(
            for: temporaryInput,
            selection: .nextToOriginals,
            environment: environment
        )
        try expect(
            temporaryOutput == desktop.appendingPathComponent("attachment.jpg"),
            "temporary sources should fall back to the Desktop"
        )

        let libraryInput = library.appendingPathComponent("message.heic")
        let libraryOutput = try Destination.outputURL(
            for: libraryInput,
            selection: .nextToOriginals,
            environment: environment
        )
        try expect(
            libraryOutput == desktop.appendingPathComponent("message.jpg"),
            "hidden Library sources should fall back to the Desktop"
        )

        let hidden = root.appendingPathComponent(".hidden", isDirectory: true)
        try fileManager.createDirectory(at: hidden, withIntermediateDirectories: true)
        let hiddenOutput = try Destination.outputURL(
            for: hidden.appendingPathComponent("secret.heic"),
            selection: .nextToOriginals,
            environment: environment
        )
        try expect(
            hiddenOutput == desktop.appendingPathComponent("secret.jpg"),
            "hidden source folders should fall back to the Desktop"
        )

        do {
            _ = try Destination.outputURL(
                for: downloadInput,
                selection: .unavailableCustom(root.appendingPathComponent("gone")),
                environment: environment
            )
            throw TestFailure("unavailable custom destinations should fail clearly")
        } catch ConversionError.destinationUnavailable(_) {
            // Expected.
        }

        let besideResult = ConversionResult(
            inputURL: downloadInput,
            outputURL: downloads.appendingPathComponent("photo.jpg"),
            message: nil
        )
        try expect(
            Destination.savedDetail(for: [besideResult]) == "Next to the original",
            "single-file completion copy should describe the source folder"
        )

        let fallbackResult = ConversionResult(
            inputURL: temporaryInput,
            outputURL: desktop.appendingPathComponent("attachment.jpg"),
            message: nil
        )
        try expect(
            Destination.savedDetail(for: [fallbackResult], environment: environment) == "On your Desktop",
            "fallback completion copy should describe the actual output folder"
        )

        let customResult = ConversionResult(
            inputURL: downloadInput,
            outputURL: custom.appendingPathComponent("photo.jpg"),
            message: nil
        )
        try expect(
            Destination.savedDetail(for: [customResult], environment: environment) == "In custom",
            "custom completion copy should describe the selected folder"
        )

        let pictureInput = pictures.appendingPathComponent("second.heic")
        let mixedResult = ConversionResult(
            inputURL: pictureInput,
            outputURL: pictures.appendingPathComponent("second.jpg"),
            message: nil
        )
        try expect(
            Destination.savedDetail(for: [besideResult, mixedResult]) == "Next to each original",
            "mixed source folders should still report next to each original"
        )

        let readOnly = root.appendingPathComponent("read-only", isDirectory: true)
        try fileManager.createDirectory(at: readOnly, withIntermediateDirectories: true)
        let readOnlyInput = readOnly.appendingPathComponent("locked.heic")
        let appIcon = URL(fileURLWithPath: fileManager.currentDirectoryPath)
            .appendingPathComponent("App/AppIcon.png")
        try Data(contentsOf: appIcon).write(to: readOnlyInput)
        let converter = HEICConverter()
        let fake = converter.convertFile(readOnlyInput, destination: .custom(custom), environment: environment)
        try expect(fake.outputURL == nil, "reject PNG disguised as HEIC")
        try expect(HEICConverter.validDimensions(width: 8000, height: 8000), "accept 64 MP")
        try expect(!HEICConverter.validDimensions(width: 8001, height: 8000), "reject over 64 MP")
        try expect(!HEICConverter.validDimensions(width: Int.max, height: 2), "reject oversized input")
        try expect(!HEICConverter.validDimensions(width: 1, height: 0), "reject empty input")
        try fileManager.removeItem(at: readOnlyInput)
        let source = CGImageSourceCreateWithURL(appIcon as CFURL, nil)!
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
        let heic = CGImageDestinationCreateWithURL(readOnlyInput as CFURL, UTType.heic.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(heic, image, nil)
        try expect(CGImageDestinationFinalize(heic), "encode real HEIC")
        let sentinel = custom.appendingPathComponent("locked.jpg")
        try Data("existing".utf8).write(to: sentinel)
        let batch = converter.batch(Array(repeating: readOnlyInput, count: 6), destination: .custom(custom))
        let outputs = Set(batch.compactMap(\.outputURL))
        try expect(outputs.count == 6, "concurrent inputs must have unique outputs")
        let original = try Data(contentsOf: sentinel)
        try expect(original == Data("existing".utf8), "preserve existing JPG")
        for url in outputs {
            let jpg = CGImageSourceCreateWithURL(url as CFURL, nil)!
            try expect(CGImageSourceGetType(jpg) as String? == UTType.jpeg.identifier, "JPEG output")
            try expect(CGImageSourceCreateImageAtIndex(jpg, 0, nil) != nil, "decodable output")
        }
        try fileManager.setAttributes([.posixPermissions: 0o555], ofItemAtPath: readOnly.path)
        defer { try? fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: readOnly.path) }

        let readOnlyResult = HEICConverter().convertFile(
            readOnlyInput,
            destination: .nextToOriginals,
            environment: environment
        )
        try expect(
            readOnlyResult.outputURL == desktop.appendingPathComponent("locked.jpg"),
            "failed source-folder writes should retry on the Desktop"
        )

        let workflowURL = root.appendingPathComponent("document.wflow")
        let originalScript = """
        converter="/Applications/Plink.app/Contents/MacOS/Plink"
        for file in "$@"; do
          lower="$(printf '%s' "$file" | tr '[:upper:]' '[:lower:]')"
          case "$lower" in
            *.heic|*.heif)
              "$converter" --convert "$file" >/dev/null
              ;;
          esac
        done
        open -a "/Applications/Plink.app" >/dev/null 2>&1 || true
        """
        let workflow: [String: Any] = [
            "actions": [["action": ["ActionParameters": ["COMMAND_STRING": originalScript]]]],
            "workflowMetaData": ["preserved": true]
        ]
        let workflowData = try PropertyListSerialization.data(fromPropertyList: workflow, format: .binary, options: 0)
        try workflowData.write(to: workflowURL)
        try QuickActionMigration.repair(at: workflowURL)
        let repairedData = try Data(contentsOf: workflowURL)
        let repaired = try PropertyListSerialization.propertyList(from: repairedData, format: nil) as! [String: Any]
        let actions = repaired["actions"] as! [[String: Any]]
        let action = actions[0]["action"] as! [String: Any]
        let parameters = action["ActionParameters"] as! [String: Any]
        let script = parameters["COMMAND_STRING"] as! String
        try expect(!script.contains("open -a"), "migration should remove the explicit reopen")
        try expect(script.contains(#""$converter" --convert "${photos[@]}" >/dev/null"#), "migration must pass all files")
        try expect(!script.contains("for file"), "migration must remove the per-file loop")
        try expect((repaired["workflowMetaData"] as? [String: Bool])?["preserved"] == true,
                   "migration must preserve workflow metadata")
        try QuickActionMigration.repair(at: workflowURL)
        let repeatedData = try Data(contentsOf: workflowURL)
        try expect(repeatedData == repairedData, "migration should be idempotent")
        try QuickActionMigration.repair(at: root.appendingPathComponent("missing.wflow"))

        print("Destination and Quick Action migration tests passed")
    }

    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        guard condition() else { throw TestFailure(message) }
    }
}

struct TestFailure: LocalizedError {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var errorDescription: String? { message }
}
