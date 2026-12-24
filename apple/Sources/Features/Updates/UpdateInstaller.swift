#if os(macOS)
    import CryptoKit
    import Foundation

    /// Fetches an update, checks it, and swaps it in for the installed app.
    enum UpdateInstaller {
        enum Failure: Error, Equatable {
            /// The app's folder can't be written to, or macOS runs the app from a hidden copy.
            case notReplaceable
            case badResponse(Int)
            case wrongChecksum
            case wrongApp
            case commandFailed(String)
        }

        /// Downloads and unpacks an update beside the installed app (same volume, so the swap is a
        /// rename) and returns the new app, checked and ready.
        @concurrent
        static func prepare(
            _ update: AppUpdate, replacing installed: URL, progress: @escaping @Sendable (Double) -> Void
        ) async throws -> URL {
            let files = FileManager.default
            guard files.isWritableFile(atPath: installed.deletingLastPathComponent().path),
                !installed.path.contains("/AppTranslocation/")
            else { throw Failure.notReplaceable }
            let folder = try files.url(
                for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: installed, create: true)
            do {
                let (archive, response) = try await URLSession.shared.download(
                    from: update.archive, delegate: DownloadProgress(report: progress))
                defer { try? files.removeItem(at: archive) }
                if let status = (response as? HTTPURLResponse)?.statusCode, status != 200 {
                    throw Failure.badResponse(status)
                }
                return try unpack(
                    archive, of: update, into: folder, identifier: Bundle(url: installed)?.bundleIdentifier)
            } catch {
                try? files.removeItem(at: folder)
                throw error
            }
        }

        /// The app inside the archive, once the archive is the one published and the app is the one
        /// expected, with its signature whole.
        static func unpack(_ archive: URL, of update: AppUpdate, into folder: URL, identifier: String?) throws -> URL {
            let digest = SHA256.hash(data: try Data(contentsOf: archive, options: .mappedIfSafe))
            guard digest.map({ String(format: "%02x", $0) }).joined() == update.sha256.lowercased() else {
                throw Failure.wrongChecksum
            }
            try run("/usr/bin/ditto", "-x", "-k", archive.path, folder.path)
            let contents = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            guard let app = contents.first(where: { $0.pathExtension == "app" }),
                let bundle = Bundle(url: app), bundle.bundleIdentifier == identifier,
                bundle.infoDictionary?["CFBundleVersion"] as? String == String(update.build)
            else { throw Failure.wrongApp }
            try run("/usr/bin/codesign", "--verify", "--deep", "--strict", app.path)
            return app
        }

        /// Leaves a small script waiting for this process to end. It puts the new app in the old one's
        /// place, or the old one back if that fails, and opens it. An app that is still running after
        /// 30 seconds (it was kept from quitting) is left alone.
        static func swapAfterQuit(_ new: URL, for installed: URL, waitingFor process: Int32) throws {
            let script = """
                tries=0
                while kill -0 "$1" 2>/dev/null; do
                  tries=$((tries + 1)); [ $tries -gt 150 ] && exit 1
                  sleep 0.2
                done
                old="$(dirname "$2")/replaced.app"
                [ -d "$2" ] && mv "$3" "$old" && { mv "$2" "$3" || mv "$old" "$3"; }
                /usr/bin/open "$3"
                [ -d "$3" ] && rm -rf "$(dirname "$2")"
                """
            let helper = Process()
            helper.executableURL = URL(filePath: "/bin/sh")
            helper.arguments = ["-c", script, "update", String(process), new.path, installed.path]
            try helper.run()
        }

        private static func run(_ tool: String, _ arguments: String...) throws {
            let process = Process()
            process.executableURL = URL(filePath: tool)
            process.arguments = arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { throw Failure.commandFailed(tool) }
        }
    }

    /// Reports how much of a download is done, 0 to 1. The async download has no progress callback of
    /// its own, so this watches the task's.
    private final class DownloadProgress: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
        private let report: @Sendable (Double) -> Void
        /// Set once, before the task starts.
        private var observation: NSKeyValueObservation?

        init(report: @escaping @Sendable (Double) -> Void) { self.report = report }

        func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) {
            observation = task.progress.observe(\.fractionCompleted) { [report] progress, _ in
                report(progress.fractionCompleted)
            }
        }
    }
#endif
