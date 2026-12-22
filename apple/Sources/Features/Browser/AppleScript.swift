#if os(macOS)
    import Foundation

    /// Runs an AppleScript in `osascript`, off the main thread. Not
    /// NSAppleScript: it is not safe off the main thread, and on it a slow
    /// browser would stall the window. The child process asks macOS for
    /// permission in the app's name, with the app's usage description.
    enum AppleScript {
        struct Failure: Error, CustomStringConvertible {
            let message: String
            /// The person said no to Automation for this app (errAEEventNotPermitted).
            var isDenied: Bool { message.contains("-1743") }
            /// The browser quit between the check and the script (procNotFound).
            var isNotRunning: Bool { message.contains("-600") }
            var description: String { message }
        }

        static func run(_ source: String) async throws -> String {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    let process = Process()
                    process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                    process.arguments = ["-e", source]
                    let output = Pipe()
                    let errors = Pipe()
                    process.standardOutput = output
                    process.standardError = errors
                    do {
                        try process.run()
                    } catch {
                        continuation.resume(throwing: error)
                        return
                    }
                    // Read before waiting: a window full of tabs can outgrow the pipe's buffer.
                    let data = output.fileHandleForReading.readDataToEndOfFile()
                    let errorData = errors.fileHandleForReading.readDataToEndOfFile()
                    process.waitUntilExit()
                    if process.terminationStatus == 0 {
                        var text = String(decoding: data, as: UTF8.self)
                        if text.hasSuffix("\n") { text.removeLast() }
                        continuation.resume(returning: text)
                    } else {
                        continuation.resume(throwing: Failure(message: String(decoding: errorData, as: UTF8.self)))
                    }
                }
            }
        }
    }
#endif
