import AppKit

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var manager: MenuBarManager!
    private var panelController: DropdownPanelController!

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        // LSUIElement-style behavior: run as a menu bar agent without a Dock icon.
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Ensure any older running instance of MenuDrop is terminated so the new binary takes over.
        if let bundleID = Bundle.main.bundleIdentifier {
            let ownPID = ProcessInfo.processInfo.processIdentifier
            for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundleID) where app.processIdentifier != ownPID {
                app.forceTerminate()
            }
        }

        manager = MenuBarManager()
        panelController = DropdownPanelController(manager: manager)

        manager.setupStatusItems { [weak self] in
            self?.panelController.toggle()
        }

        Task {
            await manager.refreshItems()
        }
    }
}
