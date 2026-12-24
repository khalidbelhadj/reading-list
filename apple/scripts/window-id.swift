// Prints the CGWindowID of a normal window owned by a process id: the
// frontmost by default, or the smallest with `smallest` (the Settings window
// next to the main one).
import CoreGraphics
import Foundation

let pid = Int32(CommandLine.arguments.dropFirst().first ?? "") ?? 0
let smallest = CommandLine.arguments.contains("smallest")
let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
    as? [[String: Any]] ?? []
var best: (id: Int, area: Double)?
for window in windows where (window[kCGWindowOwnerPID as String] as? Int32) == pid
    // -1 is a `-background` launch's window.
    && [0, -1].contains(window[kCGWindowLayer as String] as? Int)
{
    guard let id = window[kCGWindowNumber as String] as? Int else { continue }
    if !smallest {
        print(id)
        exit(0)
    }
    let bounds = window[kCGWindowBounds as String] as? [String: Double] ?? [:]
    let area = (bounds["Width"] ?? 0) * (bounds["Height"] ?? 0)
    if best == nil || area < best?.area ?? 0 { best = (id, area) }
}
if let best {
    print(best.id)
    exit(0)
}
exit(1)
