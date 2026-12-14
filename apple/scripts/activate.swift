// Brings the app with the given pid to the front, so a screenshot shows an
// active window (coloured traffic lights, no dimmed title bar).
import AppKit

guard CommandLine.arguments.count > 1, let pid = Int32(CommandLine.arguments[1]),
    let app = NSRunningApplication(processIdentifier: pid)
else { exit(1) }
app.activate(options: [.activateAllWindows])
