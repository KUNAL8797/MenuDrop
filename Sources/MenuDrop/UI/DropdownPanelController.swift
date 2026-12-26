import AppKit
import SwiftUI

/// Manages the floating borderless NSPanel that appears directly beneath the menu bar chevron.
@MainActor
final class DropdownPanelController {
    private var panel: NSPanel?
    private var hostingController: NSHostingController<DropdownGridView>?
    private var globalMonitor: Any?
    private let manager: MenuBarManager

    init(manager: MenuBarManager) {
        self.manager = manager
    }

    func toggle() {
        if let panel, panel.isVisible {
            close()
        } else {
            open()
        }
    }

    func open() {
        let hostingController = NSHostingController(
            rootView: DropdownGridView(manager: manager, onClose: { [weak self] in
                self?.close()
            })
        )
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
        self.hostingController = hostingController

        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.backgroundColor = .clear
        panel.isOpaque = false
        // Native Liquid Glass (.glassEffect) provides its own soft shadow;
        // NSPanel's window shadow adds a harsh dark outline around custom shapes.
        panel.hasShadow = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentViewController = hostingController
        self.panel = panel

        // Show immediately with a crisp fade-in so clicking the chevron feels instant.
        panel.alphaValue = 0
        positionAndShow(panel: panel, hostingController: hostingController)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.14
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
        manager.isPanelVisible = true
        manager.updateChevronIcon()
        startOutsideClickMonitor()

        // Refresh items in the background and resize if the item count changed.
        Task {
            await manager.refreshItems()
            if let currentPanel = self.panel, currentPanel === panel, currentPanel.isVisible {
                positionAndShow(panel: currentPanel, hostingController: hostingController)
            }
        }
    }

    private func positionAndShow(panel: NSPanel, hostingController: NSHostingController<DropdownGridView>) {
        hostingController.view.layoutSubtreeIfNeeded()
        let fittingSize = hostingController.view.fittingSize
        panel.setContentSize(fittingSize)

        if let buttonFrame = manager.toggleButtonFrameInScreen {
            let x = buttonFrame.midX - (fittingSize.width / 2)
            let y = buttonFrame.minY - fittingSize.height - 6
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        } else {
            panel.center()
        }

        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        stopOutsideClickMonitor()
        panel?.orderOut(nil)
        panel = nil
        hostingController = nil
        manager.isPanelVisible = false
        manager.updateChevronIcon()
    }

    private func startOutsideClickMonitor() {
        stopOutsideClickMonitor()
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self, let panel = self.panel else { return }
            let clickLocation = NSEvent.mouseLocation
            if !panel.frame.contains(clickLocation) {
                if let buttonFrame = self.manager.toggleButtonFrameInScreen, buttonFrame.contains(clickLocation) {
                    return
                }
                Task { @MainActor in
                    self.close()
                }
            }
        }
    }

    private func stopOutsideClickMonitor() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
    }
}
