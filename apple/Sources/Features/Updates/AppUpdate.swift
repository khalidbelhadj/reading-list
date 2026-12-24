#if os(macOS)
    import Foundation

    /// A newer build of the Mac app, as its GitHub release describes it.
    struct AppUpdate: Equatable, Sendable {
        /// "1.0.670": the last number is the build, a count of commits (`scripts/prod-env.sh`).
        let version: String
        let build: Int
        let archive: URL
        let sha256: String

        private static let tagPrefix = "mac-v"
        private static let digestPrefix = "sha256:"

        init(version: String, build: Int, archive: URL, sha256: String) {
            self.version = version
            self.build = build
            self.archive = archive
            self.sha256 = sha256
        }

        /// From GitHub's answer for the latest release. Nil when that is not a release of this app
        /// (the old Electron ones are tagged `v0.3.1`) or it has no archive with a checksum.
        init?(release data: Data) throws {
            let release = try JSONDecoder().decode(Release.self, from: data)
            guard release.tag.hasPrefix(Self.tagPrefix) else { return nil }
            let version = String(release.tag.dropFirst(Self.tagPrefix.count))
            guard let build = version.split(separator: ".").last.flatMap({ Int($0) }),
                let asset = release.assets.first(where: { $0.name.hasSuffix(".zip") }),
                let digest = asset.digest, digest.hasPrefix(Self.digestPrefix)
            else { return nil }
            self.init(
                version: version, build: build, archive: asset.url,
                sha256: String(digest.dropFirst(Self.digestPrefix.count)))
        }

        private struct Release: Decodable {
            let tag: String
            let assets: [Asset]

            enum CodingKeys: String, CodingKey {
                case tag = "tag_name"
                case assets
            }
        }

        private struct Asset: Decodable {
            let name: String
            let digest: String?
            let url: URL

            enum CodingKeys: String, CodingKey {
                case name, digest
                case url = "browser_download_url"
            }
        }
    }
#endif
