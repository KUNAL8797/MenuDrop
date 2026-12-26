import AppKit
import ApplicationServices
import ServiceManagement
import Combine

/// Manages the menu bar status items (chevron + hiding spacer), discovers other menu bar apps,
/// captures their icons, and triggers clicks on hidden items.
@MainActor
final class MenuBarManager: ObservableObject {
    @Published var items: [MenuBarItemInfo] = []
    @Published var isHidden: Bool {
        didSet {
            UserDefaults.standard.set(isHidden, forKey: Self.isHiddenKey)
            updateSpacerLength()
        }
    }
    @Published var showAllRunningApps: Bool {
        didSet {
            UserDefaults.standard.set(showAllRunningApps, forKey: Self.showAllRunningAppsKey)
            Task { await refreshItems() }
        }
    }
    @Published var glassOpacity: Double {
        didSet {
            UserDefaults.standard.set(glassOpacity, forKey: Self.glassOpacityKey)
        }
    }
    @Published var launchAtLogin: Bool = false
    @Published var isPanelVisible: Bool = false
    @Published var hasAccessibilityPermission: Bool = false
    @Published var hasScreenRecordingPermission: Bool = false
    @Published var needsChevronReposition: Bool = false
    @Published var pinnedKeys: Set<String> = []

    let isMacOS27OrLater: Bool = ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 27

    private static let isHiddenKey = "MenuDrop.isHidden"
    private static let showAllRunningAppsKey = "MenuDrop.showAllRunningApps"
    private static let glassOpacityKey = "MenuDrop.glassOpacity"
    private static let pinnedKeysKey = "MenuDrop.pinnedKeys"
    private static let knownAppsKey = "MenuDrop.knownApps"

    /// Maps bundleIdentifier -> appName for apps that have had a menu bar item,
    /// so if macOS 27 hides them via System Settings > Menu Bar, they still appear in MenuDrop while running.
    private var knownMenuBarApps: [String: String] = [:]

    /// Single status item that acts as both the `⌄` chevron (right-aligned) and the hiding spacer.
    /// Using a single item ensures the chevron and spacer can never be separated when Cmd+Dragged.
    private var toggleStatusItem: NSStatusItem!

    private var onTogglePanel: (() -> Void)?

    /// System processes whose built-in status items we normally keep visible (Wi-Fi, Battery, Control Center, etc.).
    private let systemBundleIDs: Set<String> = [
        "com.apple.controlcenter",
        "com.apple.systemuiserver",
        "com.apple.Spotlight",
        "com.apple.Siri"
    ]

    /// Built-in system item titles/descriptions inside MenuBarAgent (macOS 27+) to exclude from the third-party grid.
    private let systemItemKeywords: [String] = [
        "wi-fi", "wifi", "battery", "control center", "clock", "date and time",
        "siri", "spotlight", "focus", "do not disturb", "sound", "bluetooth",
        "screen mirroring", "airdrop", "now playing", "input menu", "keyboard"
    ]

    init() {
        if UserDefaults.standard.object(forKey: Self.isHiddenKey) != nil {
            self.isHidden = UserDefaults.standard.bool(forKey: Self.isHiddenKey)
        } else {
            self.isHidden = true
        }
        self.showAllRunningApps = UserDefaults.standard.bool(forKey: Self.showAllRunningAppsKey)
        if UserDefaults.standard.object(forKey: Self.glassOpacityKey) != nil {
            self.glassOpacity = UserDefaults.standard.double(forKey: Self.glassOpacityKey)
        } else {
            self.glassOpacity = 0.45
        }
        if let saved = UserDefaults.standard.stringArray(forKey: Self.pinnedKeysKey) {
            self.pinnedKeys = Set(saved)
        }
        if let savedKnown = UserDefaults.standard.dictionary(forKey: Self.knownAppsKey) as? [String: String] {
            self.knownMenuBarApps = savedKnown
        }
        checkPermissions()
        refreshLaunchAtLoginStatus()
        observeWorkspaceChanges()
    }

    func refreshLaunchAtLoginStatus() {
        launchAtLogin = (SMAppService.mainApp.status == .enabled)
    }

    func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            // Status will reflect whether registration succeeded.
        }
        refreshLaunchAtLoginStatus()
    }

    private func observeWorkspaceChanges() {
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in
                // Wait briefly for the newly launched app to register its menu bar item.
                try? await Task.sleep(for: .seconds(1.2))
                guard let self else { return }
                if self.isHidden {
                    // Pulse length to force macOS MenuBarAgent to re-layout and push the new item off-screen.
                    self.toggleStatusItem?.length = 28
                    try? await Task.sleep(for: .milliseconds(50))
                    self.updateSpacerLength()
                }
                await self.refreshItems()
            }
        }
        nc.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.refreshItems()
            }
        }
    }

    func quitApp(_ item: MenuBarItemInfo, force: Bool = false) {
        guard let app = NSRunningApplication(processIdentifier: item.pid) else { return }
        if force {
            app.forceTerminate()
        } else {
            app.terminate()
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            await refreshItems()
        }
    }

    func togglePinned(for item: MenuBarItemInfo) {
        let key = item.bundleIdentifier ?? item.appName
        if pinnedKeys.contains(key) {
            pinnedKeys.remove(key)
        } else {
            pinnedKeys.insert(key)
        }
        UserDefaults.standard.set(Array(pinnedKeys), forKey: Self.pinnedKeysKey)
        Task { await refreshItems() }
    }

    func isPinned(_ item: MenuBarItemInfo) -> Bool {
        let key = item.bundleIdentifier ?? item.appName
        return pinnedKeys.contains(key)
    }

    func setupStatusItems(onToggle: @escaping () -> Void) {
        self.onTogglePanel = onToggle

        toggleStatusItem = NSStatusBar.system.statusItem(withLength: 28)
        toggleStatusItem.autosaveName = "MenuDrop.Toggle"
        if let button = toggleStatusItem.button {
            button.image = makeCustomChevronImage(pointingUp: false)
            button.imagePosition = .imageRight
            button.target = self
            button.action = #selector(handleToggleClick)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        // Defer expanding the spacer slightly so AppKit restores autosaveName position first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.updateSpacerLength()
        }
    }

    var toggleButtonFrameInScreen: NSRect? {
        guard let button = toggleStatusItem.button, let window = button.window else { return nil }
        let rectInWindow = button.convert(button.bounds, to: nil)
        let screenRect = window.convertToScreen(rectInWindow)
        // Return the rightmost 28px where the chevron icon is drawn.
        let iconWidth: CGFloat = 28
        return NSRect(
            x: screenRect.maxX - iconWidth,
            y: screenRect.minY,
            width: iconWidth,
            height: screenRect.height
        )
    }

    @objc private func handleToggleClick() {
        guard let event = NSApp.currentEvent else {
            onTogglePanel?()
            return
        }

        // Ignore clicks on the invisible extended spacer area far to the left of the chevron.
        if let button = toggleStatusItem.button, isHidden {
            let clickX = button.convert(event.locationInWindow, from: nil).x
            if clickX < button.bounds.width - 36 {
                return
            }
        }

        // Right-click (or Option-click) quickly toggles hiding without opening the grid.
        if event.type == .rightMouseUp || event.modifierFlags.contains(.option) {
            isHidden.toggle()
            updateChevronIcon()
        } else {
            onTogglePanel?()
        }
    }

    func updateChevronIcon() {
        guard let button = toggleStatusItem?.button else { return }
        button.image = makeCustomChevronImage(pointingUp: isPanelVisible)
    }

    /// Draws a custom, copyright-free vector chevron template image for the menu bar.
    private func makeCustomChevronImage(pointingUp: Bool) -> NSImage {
        let size = NSSize(width: 16, height: 16)
        let image = NSImage(size: size, flipped: false) { _ in
            let path = NSBezierPath()
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.lineWidth = 1.9

            if pointingUp {
                path.move(to: NSPoint(x: 3.5, y: 6.0))
                path.line(to: NSPoint(x: 8.0, y: 10.5))
                path.line(to: NSPoint(x: 12.5, y: 6.0))
            } else {
                path.move(to: NSPoint(x: 3.5, y: 10.0))
                path.line(to: NSPoint(x: 8.0, y: 5.5))
                path.line(to: NSPoint(x: 12.5, y: 10.0))
            }

            NSColor.labelColor.setStroke()
            path.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }

    private func updateSpacerLength() {
        guard let toggleStatusItem else { return }
        let isMacOS27OrLater = ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 27
        if isHidden && !isMacOS27OrLater {
            // On macOS 15 & 26, 10,000pt pushes items to the left off-screen.
            toggleStatusItem.length = 10_000
            toggleStatusItem.button?.imagePosition = .imageRight
        } else {
            // On macOS 27+, MenuBarAgent hides oversized status items instead of pushing neighbors,
            // so keep the chevron at 28pt so it stays visible.
            toggleStatusItem.length = 28
            toggleStatusItem.button?.imagePosition = .imageOnly
        }
    }

    // MARK: - Permissions

    func checkPermissions() {
        hasAccessibilityPermission = AXIsProcessTrusted()
        hasScreenRecordingPermission = CGPreflightScreenCaptureAccess()
    }

    func requestAccessibilityPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)

        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        startPermissionPolling()
    }

    func requestScreenRecordingPermission() {
        _ = CGRequestScreenCaptureAccess()

        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
        startPermissionPolling()
    }

    private func startPermissionPolling() {
        Task { @MainActor in
            for _ in 0..<20 {
                try? await Task.sleep(for: .seconds(1))
                let prevAX = hasAccessibilityPermission
                let prevSC = hasScreenRecordingPermission
                checkPermissions()
                if hasAccessibilityPermission != prevAX || hasScreenRecordingPermission != prevSC {
                    await refreshItems()
                }
                if hasAccessibilityPermission && hasScreenRecordingPermission {
                    break
                }
            }
        }
    }

    // MARK: - Discovery & Icon Capture

    func refreshItems() async {
        checkPermissions()

        let ownPID = ProcessInfo.processInfo.processIdentifier
        let spacerX = toggleButtonFrameInScreen?.minX ?? .greatestFiniteMagnitude

        // Collect all status bar windows (layer 25) from Window Server.
        let statusWindows = fetchStatusBarWindows()

        var allDiscovered: [MenuBarItemInfo] = []
        var seenWindowIDs = Set<CGWindowID>()

        if hasAccessibilityPermission {
            for app in NSWorkspace.shared.runningApplications {
                guard app.processIdentifier != ownPID else { continue }
                let bundleID = app.bundleIdentifier ?? ""
                let appName = app.localizedName ?? ""
                let isMenuBarAgent = appName == "MenuBarAgent" || bundleID.lowercased().contains("menubaragent")
                let isSystem = systemBundleIDs.contains(bundleID)
                if isSystem && !isMenuBarAgent { continue }

                let axItems = fetchAXExtras(for: app.processIdentifier)
                for (index, element) in axItems.enumerated() {
                    let frame = axFrame(of: element)
                    let title = axTitle(of: element)

                    if isMenuBarAgent {
                        // Only include actual menu bar items with a non-empty title and visible menu bar frame.
                        if frame.width <= 0 || frame.minY > 10 || title.isEmpty {
                            continue
                        }
                        let lower = title.lowercased()
                        if systemItemKeywords.contains(where: { lower.contains($0) }) {
                            continue
                        }
                    }

                    let matchedWindow = isMenuBarAgent ? nil : matchWindow(for: app.processIdentifier, frame: frame, in: statusWindows)
                    if let matchedWindow { seenWindowIDs.insert(matchedWindow) }

                    let fallbackByTitle = isMenuBarAgent ? matchRunningApp(byTitle: title) : app
                    let capturedIcon = highResIcon(from: fallbackByTitle?.icon)
                    let displayAppName = isMenuBarAgent ? (title.isEmpty ? "Menu Item" : title) : (app.localizedName ?? "Unknown")
                    let info = MenuBarItemInfo(
                        id: "\(app.processIdentifier)-\(index)",
                        pid: app.processIdentifier,
                        appName: displayAppName,
                        title: title,
                        bundleIdentifier: app.bundleIdentifier,
                        frame: frame,
                        windowID: matchedWindow,
                        icon: capturedIcon,
                        axElement: element,
                        isSystemItem: false
                    )
                    allDiscovered.append(info)
                }
            }
        }

        // Also include any layer-25 status bar windows not already discovered via AXExtrasMenuBar.
        for win in statusWindows where !seenWindowIDs.contains(win.windowID) {
            guard win.pid != ownPID else { continue }
            let app = NSRunningApplication(processIdentifier: win.pid)
            let bundleID = app?.bundleIdentifier ?? ""
            if systemBundleIDs.contains(bundleID) { continue }

            let capturedIcon = highResIcon(from: app?.icon)
            let info = MenuBarItemInfo(
                id: "\(win.pid)-\(win.windowID)",
                pid: win.pid,
                appName: app?.localizedName ?? win.ownerName,
                title: "",
                bundleIdentifier: app?.bundleIdentifier,
                frame: win.bounds,
                windowID: win.windowID,
                icon: capturedIcon,
                axElement: nil,
                isSystemItem: false
            )
            allDiscovered.append(info)
        }

        // Record discovered third-party apps so they remain accessible in MenuDrop
        // even if hidden via macOS 27 System Settings > Menu Bar.
        var knownChanged = false
        for item in allDiscovered {
            if let bid = item.bundleIdentifier, !bid.isEmpty, bid != "com.apple.MenuBarAgent" {
                if knownMenuBarApps[bid] != item.appName {
                    knownMenuBarApps[bid] = item.appName
                    knownChanged = true
                }
            }
        }
        if knownChanged {
            UserDefaults.standard.set(knownMenuBarApps, forKey: Self.knownAppsKey)
        }

        // Include any known menu bar apps (or all regular running apps when showAllRunningApps is enabled)
        // that are currently running but not drawn in the menu bar.
        let discoveredPIDs = Set(allDiscovered.map { $0.pid })
        for app in NSWorkspace.shared.runningApplications {
            guard let bid = app.bundleIdentifier,
                  !discoveredPIDs.contains(app.processIdentifier),
                  app.processIdentifier != ownPID,
                  !systemBundleIDs.contains(bid)
            else { continue }

            let isKnownMenuBarApp = knownMenuBarApps[bid] != nil
            let isRegularApp = showAllRunningApps && app.activationPolicy == .regular
            guard isKnownMenuBarApp || isRegularApp else { continue }

            allDiscovered.append(
                MenuBarItemInfo(
                    id: "\(app.processIdentifier)-cached",
                    pid: app.processIdentifier,
                    appName: app.localizedName ?? knownMenuBarApps[bid] ?? "App",
                    title: "",
                    bundleIdentifier: bid,
                    frame: .zero,
                    windowID: nil,
                    icon: highResIcon(from: app.icon),
                    axElement: nil,
                    isSystemItem: false
                )
            )
        }

        // Deduplicate items at the same screen X position or same app+title.
        var deduped: [MenuBarItemInfo] = []
        var seenPositions = Set<Int>()
        for item in allDiscovered {
            let xBucket = item.frame.width > 0 ? Int(round(item.frame.minX / 4.0)) : -1
            if xBucket >= 0 {
                if seenPositions.contains(xBucket) { continue }
                seenPositions.insert(xBucket)
            }
            deduped.append(item)
        }

        let unpinned = deduped.filter { !isPinned($0) }
        let leftItems = unpinned.filter { $0.frame.width == 0 || $0.frame.minX < spacerX }
        let finalItems: [MenuBarItemInfo]
        if leftItems.isEmpty && !unpinned.isEmpty {
            // Chevron hasn't been Cmd+Dragged to the right of icons yet; show all discovered apps.
            needsChevronReposition = true
            finalItems = unpinned
        } else {
            needsChevronReposition = false
            finalItems = leftItems
        }

        self.items = finalItems.sorted { lhs, rhs in
            if lhs.frame.minX != rhs.frame.minX {
                return lhs.frame.minX < rhs.frame.minX
            }
            return lhs.appName.localizedCaseInsensitiveCompare(rhs.appName) == .orderedAscending
        }
    }

    /// Opens/activates the selected app or triggers its menu bar item when clicked in the drawer.
    func activateItem(_ item: MenuBarItemInfo, closePanel: () -> Void) {
        closePanel()

        let wasHidden = isHidden
        if wasHidden && !isMacOS27OrLater {
            isHidden = false
            updateChevronIcon()
        }

        Task { @MainActor in
            if wasHidden && !isMacOS27OrLater {
                // Wait for WindowServer / AppKit to reposition the un-hidden status item onto the menu bar.
                try? await Task.sleep(for: .milliseconds(160))
            }

            if let axElement = item.axElement {
                let err = AXUIElementPerformAction(axElement, kAXPressAction as CFString)
                if err != .success {
                    // Fallback: many SwiftUI MenuBarExtra / Electron items ignore AXPress and need a real mouse click.
                    let freshFrame = axFrame(of: axElement)
                    if freshFrame.width > 0 && freshFrame.minX >= 0 {
                        simulateLeftClick(at: CGPoint(x: freshFrame.midX, y: freshFrame.midY))
                    } else {
                        openOrActivateApp(item)
                    }
                }
            } else {
                openOrActivateApp(item)
            }
        }
    }

    private func openOrActivateApp(_ item: MenuBarItemInfo) {
        let runningApp = NSRunningApplication(processIdentifier: item.pid)
            ?? item.bundleIdentifier.flatMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0).first }

        if let bundleURL = runningApp?.bundleURL ?? item.bundleIdentifier.flatMap({ NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }) {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: bundleURL, configuration: config)
        } else {
            runningApp?.activate(options: [.activateAllWindows])
        }
    }

    private func simulateLeftClick(at point: CGPoint) {
        let savedPos = NSEvent.mouseLocation
        // Convert AppKit bottom-left screen coordinates to CGEvent top-left coordinates if needed.
        // AXPosition is already in top-left global display coordinates (same as CGEvent).
        if let down = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left),
           let up = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left) {
            down.post(tap: .cghidEventTap)
            up.post(tap: .cghidEventTap)
        }
        // Restore cursor position after click.
        if let screenHeight = NSScreen.main?.frame.height {
            let cgSaved = CGPoint(x: savedPos.x, y: screenHeight - savedPos.y)
            CGWarpMouseCursorPosition(cgSaved)
        }
    }

    // MARK: - Private Helpers

    private struct StatusWindow {
        let windowID: CGWindowID
        let pid: pid_t
        let ownerName: String
        let bounds: CGRect
    }

    private func fetchStatusBarWindows() -> [StatusWindow] {
        guard let list = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        let statusLayer = Int(CGWindowLevelForKey(.statusWindow))
        var result: [StatusWindow] = []

        for entry in list {
            guard let layer = entry[kCGWindowLayer as String] as? Int, layer == statusLayer,
                  let windowID = entry[kCGWindowNumber as String] as? CGWindowID,
                  let pid = entry[kCGWindowOwnerPID as String] as? pid_t,
                  let ownerName = entry[kCGWindowOwnerName as String] as? String,
                  let boundsDict = entry[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary)
            else { continue }

            // Filter out full-width backdrop windows and non-menubar floating windows.
            if bounds.minY <= 10 && bounds.width > 0 && bounds.width < 200 && bounds.height > 0 && bounds.height <= 48 {
                result.append(StatusWindow(windowID: windowID, pid: pid, ownerName: ownerName, bounds: bounds))
            }
        }
        return result
    }

    private func fetchAXExtras(for pid: pid_t) -> [AXUIElement] {
        let appElement = AXUIElementCreateApplication(pid)
        var extrasBarRef: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(appElement, kAXExtrasMenuBarAttribute as CFString, &extrasBarRef)
        guard err == .success, let extrasBar = extrasBarRef else { return [] }

        var childrenRef: CFTypeRef?
        let childErr = AXUIElementCopyAttributeValue(extrasBar as! AXUIElement, kAXChildrenAttribute as CFString, &childrenRef)
        guard childErr == .success, let children = childrenRef as? [AXUIElement] else { return [] }
        return children
    }

    private func axFrame(of element: AXUIElement) -> CGRect {
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        var pos = CGPoint.zero
        var size = CGSize.zero

        if AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posRef) == .success,
           let posVal = posRef {
            AXValueGetValue(posVal as! AXValue, .cgPoint, &pos)
        }
        if AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeRef) == .success,
           let sizeVal = sizeRef {
            AXValueGetValue(sizeVal as! AXValue, .cgSize, &size)
        }
        return CGRect(origin: pos, size: size)
    }

    private func axTitle(of element: AXUIElement) -> String {
        for attr in [kAXTitleAttribute, kAXDescriptionAttribute] {
            var ref: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, attr as CFString, &ref) == .success,
               let str = ref as? String, !str.isEmpty {
                return str
            }
        }
        return ""
    }

    private func matchWindow(for pid: pid_t, frame: CGRect, in windows: [StatusWindow]) -> CGWindowID? {
        let candidates = windows.filter { $0.pid == pid }
        if candidates.count == 1 { return candidates.first?.windowID }
        return candidates.min(by: {
            abs($0.bounds.minX - frame.minX) < abs($1.bounds.minX - frame.minX)
        })?.windowID
    }

    private func highResIcon(from image: NSImage?) -> NSImage? {
        guard let image else { return nil }
        let targetRect = NSRect(x: 0, y: 0, width: 128, height: 128)
        guard let rep = image.bestRepresentation(for: targetRect, context: nil, hints: nil) else {
            return image
        }
        let crisp = NSImage(size: NSSize(width: 64, height: 64))
        crisp.addRepresentation(rep)
        return crisp
    }

    private func matchRunningApp(byTitle title: String) -> NSRunningApplication? {
        let lower = title.lowercased()
        return NSWorkspace.shared.runningApplications.first { app in
            guard let name = app.localizedName?.lowercased(), !name.isEmpty else { return false }
            return lower.contains(name) || name.contains(lower)
        }
    }
}
