#if os(macOS)
    import CryptoKit
    import Foundation
    import Testing

    @testable import Features

    struct UpdateTests {
        private func release(tag: String, digest: String? = "sha256:abc") -> Data {
            let quoted = digest.map { "\"\($0)\"" } ?? "null"
            return Data(
                """
                {"tag_name": "\(tag)", "assets": [
                  {"name": "notes.txt", "digest": null, "browser_download_url": "https://example.com/notes.txt"},
                  {"name": "Reading-List-mac.zip", "digest": \(quoted), "browser_download_url": "https://example.com/app.zip"}
                ]}
                """.utf8)
        }

        @Test func readsTheVersionAndArchiveOfARelease() throws {
            let update = try #require(try AppUpdate(release: release(tag: "mac-v1.0.670")))
            #expect(update.version == "1.0.670")
            #expect(update.build == 670)
            #expect(update.archive.absoluteString == "https://example.com/app.zip")
            #expect(update.sha256 == "abc")
        }

        @Test func ignoresOtherReleasesAndOnesWithoutAChecksum() throws {
            #expect(try AppUpdate(release: release(tag: "v0.3.1")) == nil)
            #expect(try AppUpdate(release: release(tag: "mac-v1.0.670", digest: nil)) == nil)
        }

        @Test func unpacksOnlyTheAppThatWasPublished() throws {
            let folder = FileManager.default.temporaryDirectory.appending(path: "UpdateTests-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: folder) }
            let archive = try makeArchive(in: folder, identifier: "com.example.app", build: 7)
            let digest = SHA256.hash(data: try Data(contentsOf: archive)).map { String(format: "%02x", $0) }.joined()

            func unpack(build: Int = 7, sha256: String? = nil, identifier: String = "com.example.app") throws -> URL {
                let target = folder.appending(path: UUID().uuidString)
                try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
                let update = AppUpdate(
                    version: "1.0.\(build)", build: build, archive: archive, sha256: sha256 ?? digest)
                return try UpdateInstaller.unpack(archive, of: update, into: target, identifier: identifier)
            }

            #expect(try unpack().lastPathComponent == "Example.app")
            #expect(throws: UpdateInstaller.Failure.wrongChecksum) { try unpack(sha256: "00") }
            #expect(throws: UpdateInstaller.Failure.wrongApp) { try unpack(build: 8) }
            #expect(throws: UpdateInstaller.Failure.wrongApp) { try unpack(identifier: "com.example.other") }
        }

        /// A tiny signed app, zipped as `release-mac.sh` does.
        private func makeArchive(in folder: URL, identifier: String, build: Int) throws -> URL {
            let app = folder.appending(path: "Example.app")
            let binaries = app.appending(path: "Contents/MacOS")
            try FileManager.default.createDirectory(at: binaries, withIntermediateDirectories: true)
            try FileManager.default.copyItem(
                at: URL(filePath: "/usr/bin/true"), to: binaries.appending(path: "Example"))
            let info: [String: Any] = [
                "CFBundleIdentifier": identifier, "CFBundleExecutable": "Example", "CFBundlePackageType": "APPL",
                "CFBundleVersion": String(build),
            ]
            try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
                .write(to: app.appending(path: "Contents/Info.plist"))
            let archive = folder.appending(path: "app.zip")
            for (tool, arguments) in [
                ("/usr/bin/codesign", ["--force", "--sign", "-", app.path]),
                ("/usr/bin/ditto", ["-c", "-k", "--keepParent", app.path, archive.path]),
            ] {
                let process = try Process.run(URL(filePath: tool), arguments: arguments)
                process.waitUntilExit()
                #expect(process.terminationStatus == 0)
            }
            return archive
        }
    }
#endif
