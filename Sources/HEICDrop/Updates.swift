import Foundation

struct UpdateInfo {
    let version: String
    let releaseURL: URL
    let downloadURL: URL?
}

enum UpdateCheckResult {
    case skipped
    case available(UpdateInfo)
    case upToDate(currentVersion: String)
    case failure(String)
}

final class UpdateChecker {
    static let latestReleasePageURL = URL(string: "https://github.com/nicklafferty/plink/releases/latest")!

    private let latestReleaseAPIURL = URL(string: "https://api.github.com/repos/nicklafferty/plink/releases/latest")!
    private let lastAutomaticCheckKey = "PlinkLastAutomaticUpdateCheck"
    private let automaticInterval: TimeInterval = 24 * 60 * 60

    var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }

    func check(manual: Bool, completion: @escaping (UpdateCheckResult) -> Void) {
        if !manual, !shouldRunAutomaticCheck() {
            completion(.skipped)
            return
        }

        var request = URLRequest(url: latestReleaseAPIURL)
        request.setValue("Plink", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 12

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }

            if !manual {
                UserDefaults.standard.set(Date(), forKey: self.lastAutomaticCheckKey)
            }

            if let error {
                completion(.failure("Could not reach GitHub: \(error.localizedDescription)"))
                return
            }

            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                completion(.failure("GitHub returned HTTP \(http.statusCode)."))
                return
            }

            guard let data else {
                completion(.failure("GitHub returned an empty response."))
                return
            }

            do {
                let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
                let latestVersion = Self.displayVersion(fromTag: release.tagName)
                guard let releaseURL = URL(string: release.htmlURL) else {
                    completion(.failure("The latest release URL was invalid."))
                    return
                }

                let downloadURL = release.assets
                    .first(where: { $0.name == "Plink.zip" })
                    .flatMap { URL(string: $0.browserDownloadURL) }
                let info = UpdateInfo(
                    version: latestVersion,
                    releaseURL: releaseURL,
                    downloadURL: downloadURL
                )

                if Self.isVersion(latestVersion, newerThan: self.currentVersion) {
                    completion(.available(info))
                } else {
                    completion(.upToDate(currentVersion: self.currentVersion))
                }
            } catch {
                completion(.failure("Could not read the latest release info."))
            }
        }.resume()
    }

    private func shouldRunAutomaticCheck() -> Bool {
        guard let lastCheck = UserDefaults.standard.object(forKey: lastAutomaticCheckKey) as? Date else {
            return true
        }
        return Date().timeIntervalSince(lastCheck) >= automaticInterval
    }

    private static func displayVersion(fromTag tag: String) -> String {
        tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
    }

    private static func isVersion(_ lhs: String, newerThan rhs: String) -> Bool {
        let left = numericVersionParts(lhs)
        let right = numericVersionParts(rhs)
        let count = max(left.count, right.count)

        for index in 0..<count {
            let l = index < left.count ? left[index] : 0
            let r = index < right.count ? right[index] : 0
            if l != r { return l > r }
        }

        return false
    }

    private static func numericVersionParts(_ version: String) -> [Int] {
        displayVersion(fromTag: version)
            .split(separator: ".")
            .map { part in
                let digits = part.prefix { $0.isNumber }
                return Int(digits) ?? 0
            }
    }

    private struct GitHubRelease: Decodable {
        let tagName: String
        let htmlURL: String
        let assets: [Asset]

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlURL = "html_url"
            case assets
        }
    }

    private struct Asset: Decodable {
        let name: String
        let browserDownloadURL: String

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
        }
    }
}
