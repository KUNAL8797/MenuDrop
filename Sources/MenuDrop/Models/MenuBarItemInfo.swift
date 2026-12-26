import AppKit
import ApplicationServices

/// Represents a single third-party or system menu bar extra item discovered via Accessibility & Window Server.
struct MenuBarItemInfo: Identifiable, @unchecked Sendable {
    let id: String
    let pid: pid_t
    let appName: String
    let title: String
    let bundleIdentifier: String?
    let frame: CGRect
    let windowID: CGWindowID?
    let icon: NSImage?
    let axElement: AXUIElement?
    let isSystemItem: Bool

    var displayName: String {
        if !title.isEmpty && title != appName {
            return "\(appName) — \(title)"
        }
        return appName
    }
}
