import Foundation

/// An optional custom folder for converted JPGs. Without one, each JPG is saved
/// beside its source file. The preference is shared with the `--convert` CLI and
/// Finder Quick Action.
enum DestinationSelection {
    case nextToOriginals
    case custom(URL)
    case unavailableCustom(URL)
}

struct DestinationEnvironment {
    let fileManager: FileManager
    let desktop: URL
    let temporaryDirectory: URL
    let libraryDirectory: URL

    static var live: DestinationEnvironment {
        let fileManager = FileManager.default
        let home = fileManager.homeDirectoryForCurrentUser
        return DestinationEnvironment(
            fileManager: fileManager,
            desktop: fileManager.urls(for: .desktopDirectory, in: .userDomainMask).first ?? home,
            temporaryDirectory: fileManager.temporaryDirectory,
            libraryDirectory: home.appendingPathComponent("Library", isDirectory: true)
        )
    }
}

enum Destination {
    private static let defaultsKey = "PlinkDestinationPath"

    static var desktop: URL {
        DestinationEnvironment.live.desktop
    }

    static var selection: DestinationSelection {
        guard let path = UserDefaults.standard.string(forKey: defaultsKey), !path.isEmpty else {
            return .nextToOriginals
        }

        let url = URL(fileURLWithPath: path, isDirectory: true)
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            return .custom(url)
        }
        return .unavailableCustom(url)
    }

    /// The chosen custom folder, if it still exists.
    static var customFolder: URL? {
        if case .custom(let url) = selection {
            return url
        }
        return nil
    }

    /// Used as the starting location when the user chooses a custom destination.
    static var folder: URL {
        customFolder ?? desktop
    }

    static func set(_ url: URL) {
        UserDefaults.standard.set(url.path, forKey: defaultsKey)
    }

    static func isDesktop(_ url: URL, environment: DestinationEnvironment = .live) -> Bool {
        url.standardizedFileURL == environment.desktop.standardizedFileURL
    }

    /// Footer phrasing for the default behavior or a custom destination.
    static var savesToText: String {
        switch selection {
        case .nextToOriginals:
            return "Saves next to originals"
        case .custom(let url):
            return isDesktop(url) ? "Saves to your Desktop" : "Saves to \(url.lastPathComponent)"
        case .unavailableCustom:
            return "Destination unavailable"
        }
    }

    static func outputURL(
        for inputURL: URL,
        selection: DestinationSelection,
        environment: DestinationEnvironment = .live
    ) throws -> URL {
        let folder: URL

        switch selection {
        case .nextToOriginals:
            let sourceFolder = inputURL.deletingLastPathComponent().standardizedFileURL
            folder = isUserVisibleDefaultFolder(sourceFolder, environment: environment)
                ? sourceFolder
                : environment.desktop
        case .custom(let url):
            folder = url
        case .unavailableCustom(let url):
            throw ConversionError.destinationUnavailable(url.lastPathComponent)
        }

        let baseName = inputURL.deletingPathExtension().lastPathComponent
        var candidate = folder.appendingPathComponent("\(baseName).jpg")
        var suffix = 2

        while environment.fileManager.fileExists(atPath: candidate.path) {
            candidate = folder.appendingPathComponent("\(baseName)-\(suffix).jpg")
            suffix += 1
        }

        return candidate
    }

    static func savedDetail(
        for results: [ConversionResult],
        environment: DestinationEnvironment = .live
    ) -> String {
        let successful = results.compactMap { result -> (input: URL, output: URL)? in
            guard let output = result.outputURL else { return nil }
            return (result.inputURL, output)
        }

        let allBesideOriginals = successful.allSatisfy { pair in
            pair.input.deletingLastPathComponent().standardizedFileURL
                == pair.output.deletingLastPathComponent().standardizedFileURL
        }

        if allBesideOriginals {
            return successful.count == 1 ? "Next to the original" : "Next to each original"
        }

        let outputFolders = Set(successful.map { $0.output.deletingLastPathComponent().standardizedFileURL })
        if outputFolders.count == 1, let folder = outputFolders.first {
            return isDesktop(folder, environment: environment)
                ? "On your Desktop"
                : "In \(folder.lastPathComponent)"
        }

        return "Saved in \(outputFolders.count) folders"
    }

    private static func isUserVisibleDefaultFolder(
        _ folder: URL,
        environment: DestinationEnvironment
    ) -> Bool {
        let standardized = folder.standardizedFileURL
        let hiddenRoots = [
            environment.temporaryDirectory.standardizedFileURL,
            environment.libraryDirectory.standardizedFileURL,
            URL(fileURLWithPath: "/tmp", isDirectory: true).standardizedFileURL,
            URL(fileURLWithPath: "/private/tmp", isDirectory: true).standardizedFileURL,
            URL(fileURLWithPath: "/var/tmp", isDirectory: true).standardizedFileURL,
            URL(fileURLWithPath: "/private/var/folders", isDirectory: true).standardizedFileURL
        ]

        guard !hiddenRoots.contains(where: { standardized == $0 || standardized.path.hasPrefix($0.path + "/") }) else {
            return false
        }

        guard !standardized.pathComponents.contains(where: { component in
            component.hasPrefix(".") && component != "." && component != ".."
        }) else {
            return false
        }

        return true
    }
}
