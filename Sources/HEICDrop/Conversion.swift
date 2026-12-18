import Foundation
import Darwin
import ImageIO
import UniformTypeIdentifiers

enum CommandLineRunner {
    static func run(arguments: [String]) -> Int {
        guard arguments.count >= 3 else {
            fputs("Usage: Plink --convert file.heic [more files...]\n", stderr)
            return 64
        }
        let files = arguments.dropFirst(2).map { URL(fileURLWithPath: $0) }
        let results = HEICConverter().batch(files, destination: Destination.selection)
        var failed = false
        for result in results {
            if let output = result.outputURL {
                print(output.path)
            } else {
                failed = true
                fputs((result.message ?? "Conversion failed") + "\n", stderr)
            }
        }
        return failed ? 1 : 0
    }
}

struct ConversionResult {
    let inputURL: URL
    let outputURL: URL?
    let message: String?
}

final class HEICConverter {
    private let quality: CGFloat = 0.92

    static func isSupportedFile(_ url: URL) -> Bool {
        ["heic", "heif"].contains(url.pathExtension.lowercased())
    }

    func convert(
        _ urls: [URL],
        progress: @escaping (_ completed: Int, _ total: Int, _ currentFile: String?) -> Void,
        completion: @escaping ([ConversionResult]) -> Void
    ) {
        let destination = Destination.selection
        DispatchQueue.global(qos: .userInitiated).async {
            completion(self.batch(urls, destination: destination, progress: progress))
        }
    }

    func batch(
        _ urls: [URL], destination: DestinationSelection,
        progress: @escaping (Int, Int, String?) -> Void = { _, _, _ in }
    ) -> [ConversionResult] {
        let workers = OperationQueue()
        workers.maxConcurrentOperationCount = 2
        workers.qualityOfService = .userInitiated
        let collector = BatchResults(count: urls.count)
        for (index, url) in urls.enumerated() {
            workers.addOperation {
                let result = autoreleasepool {
                    self.convertFile(url, destination: destination, environment: .live)
                }
                collector.record(result, at: index, progress: progress)
            }
        }
        workers.waitUntilAllOperationsAreFinished()
        return collector.results.compactMap { $0 }
    }

    func convertFile(_ inputURL: URL) -> ConversionResult {
        convertFile(inputURL, destination: Destination.selection, environment: .live)
    }

    func convertFile(
        _ inputURL: URL,
        destination: DestinationSelection,
        environment: DestinationEnvironment
    ) -> ConversionResult {
        do {
            let outputURL = try writeJPEG(
                from: inputURL,
                destination: destination,
                environment: environment
            )
            return ConversionResult(inputURL: inputURL, outputURL: outputURL, message: nil)
        } catch {
            return ConversionResult(inputURL: inputURL, outputURL: nil, message: error.localizedDescription)
        }
    }

    private func writeJPEG(
        from inputURL: URL,
        destination: DestinationSelection,
        environment: DestinationEnvironment
    ) throws -> URL {
        let jpeg = try encode(inputURL)
        let outputURL = try Destination.outputURL(
            for: inputURL,
            selection: destination,
            environment: environment
        )

        do {
            return try publish(jpeg, to: outputURL)
        } catch let error as ConversionError {
            guard case .nextToOriginals = destination,
                  error.isDestinationWriteFailure,
                  outputURL.deletingLastPathComponent().standardizedFileURL
                    != environment.desktop.standardizedFileURL else {
                throw error
            }

            let fallbackURL = try Destination.outputURL(
                for: inputURL,
                selection: .custom(environment.desktop),
                environment: environment
            )
            return try publish(jpeg, to: fallbackURL)
        }
    }

    // Stage in the destination directory. Never replace an existing directory entry,
    // even if another process won the name after the initial lookup.
    private func publish(_ jpeg: Data, to output: URL) throws -> URL {
        let folder = output.deletingLastPathComponent()
        var template = folder.appendingPathComponent(".plink-XXXXXX").path.utf8CString
        let fd = template.withUnsafeMutableBufferPointer { mkstemp($0.baseAddress!) }
        guard fd >= 0 else { throw ConversionError.cannotCreate(output.lastPathComponent) }
        let path = template.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        var published = false
        defer { if !published { unlink(path) } }
        do {
            try handle.write(contentsOf: jpeg)
            try handle.close()
        } catch {
            throw ConversionError.cannotWrite(output.lastPathComponent)
        }
        var candidate = output
        var suffix = 2
        let base = output.deletingPathExtension().lastPathComponent
        while renamex_np(path, candidate.path, UInt32(RENAME_EXCL)) != 0 {
            guard errno == EEXIST else { throw ConversionError.cannotWrite(candidate.lastPathComponent) }
            candidate = folder.appendingPathComponent("\(base)-\(suffix).jpg")
            suffix += 1
        }
        published = true
        return candidate
    }

    static func validDimensions(width: Int, height: Int) -> Bool {
        width > 0 && height > 0 && width <= 64_000_000 / height
    }

    private func encode(_ inputURL: URL) throws -> Data {
        guard Self.isSupportedFile(inputURL) else {
            throw ConversionError.unsupported(inputURL.lastPathComponent)
        }

        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(inputURL as CFURL, sourceOptions) else {
            throw ConversionError.cannotRead(inputURL.lastPathComponent)
        }

        guard let type = CGImageSourceGetType(source) as String?,
              [UTType.heic.identifier, UTType.heif.identifier].contains(type) else {
            throw ConversionError.unsupported(inputURL.lastPathComponent)
        }
        guard let sourceProperties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = sourceProperties[kCGImagePropertyPixelWidth] as? Int,
              let height = sourceProperties[kCGImagePropertyPixelHeight] as? Int else {
            throw ConversionError.cannotRead(inputURL.lastPathComponent)
        }
        guard Self.validDimensions(width: width, height: height) else {
            throw ConversionError.tooLarge
        }
        let bytes = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(bytes, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw ConversionError.cannotRead(inputURL.lastPathComponent)
        }
        let imageOptions = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        guard let image = CGImageSourceCreateImageAtIndex(source, 0, imageOptions) else {
            throw ConversionError.cannotRead(inputURL.lastPathComponent)
        }

        var properties: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: quality
        ]

        if let orientation = sourceProperties[kCGImagePropertyOrientation] {
            properties[kCGImagePropertyOrientation] = orientation
        }

        CGImageDestinationAddImage(destination, image, properties as CFDictionary)

        guard CGImageDestinationFinalize(destination) else {
            throw ConversionError.cannotRead(inputURL.lastPathComponent)
        }
        return bytes as Data
    }
}

enum ConversionError: LocalizedError {
    case tooLarge
    case unsupported(String)
    case cannotRead(String)
    case cannotCreate(String)
    case cannotWrite(String)
    case destinationUnavailable(String)

    var isDestinationWriteFailure: Bool {
        switch self {
        case .cannotCreate, .cannotWrite:
            return true
        case .tooLarge, .unsupported, .cannotRead, .destinationUnavailable:
            return false
        }
    }

    var errorDescription: String? {
        switch self {
        case .tooLarge:
            return "Image exceeds the 64 megapixel limit."
        case .unsupported(let file):
            return "\(file) is not a HEIC or HEIF file."
        case .cannotRead(let file):
            return "Could not read \(file)."
        case .cannotCreate(let file):
            return "Could not create \(file)."
        case .cannotWrite(let file):
            return "Could not write \(file)."
        case .destinationUnavailable(let folder):
            return "\(folder) is unavailable. Choose a different destination."
        }
    }
}

private final class BatchResults {
    private let lock = NSLock()
    private var completed = 0
    private(set) var results: [ConversionResult?]

    init(count: Int) { results = Array(repeating: nil, count: count) }

    func record(_ result: ConversionResult, at index: Int, progress: (Int, Int, String?) -> Void) {
        lock.lock()
        defer { lock.unlock() }
        results[index] = result
        completed += 1
        progress(completed, results.count, result.inputURL.lastPathComponent)
    }
}
