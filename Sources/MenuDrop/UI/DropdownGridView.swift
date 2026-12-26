import SwiftUI
import AppKit

/// Frosted-glass / translucent background wrapper using AppKit's NSVisualEffectView.
struct GlassBackgroundView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

private struct MenuBarItemTile: View {
    let item: MenuBarItemInfo
    let isHovered: Bool
    let onSelect: () -> Void
    let onHoverChange: (Bool) -> Void

    var body: some View {
        Button(action: onSelect) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isHovered ? Color.white.opacity(0.18) : Color.clear)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(
                                isHovered ? Color.white.opacity(0.55) : Color.clear,
                                lineWidth: 1.5
                            )
                    )

                if let icon = item.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .antialiased(true)
                        .scaledToFit()
                        .frame(width: 30, height: 30)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .scaleEffect(isHovered ? 1.08 : 1.0)
                } else {
                    Image(systemName: "app.dashed")
                        .font(.system(size: 20))
                        .foregroundStyle(.primary)
                }
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.12), value: isHovered)
        }
        .buttonStyle(.plain)
        .help(item.displayName)
        .onHover(perform: onHoverChange)
    }
}

private struct LiquidGlassContainerModifier: ViewModifier {
    let opacity: Double

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        if #available(macOS 26.0, *) {
            content
                .background {
                    ZStack {
                        shape
                            .fill(Color.black.opacity(opacity * 0.38))
                            .glassEffect(.clear, in: shape)

                        // Top glossy reflection sheen
                        shape
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.24),
                                        Color.white.opacity(0.05),
                                        Color.clear
                                    ],
                                    startPoint: .top,
                                    endPoint: .center
                                )
                            )
                            .allowsHitTesting(false)
                    }
                    .overlay(
                        // Specular bevel rim
                        shape
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.55),
                                        Color.white.opacity(0.12),
                                        Color.white.opacity(0.25)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
                }
        } else {
            content
                .background(
                    ZStack {
                        GlassBackgroundView(material: .hudWindow, blendingMode: .behindWindow)
                            .opacity(max(0.2, opacity))
                        Color.black.opacity(opacity * 0.35)
                    }
                )
                .clipShape(shape)
        }
    }
}

@MainActor
final class HoverState: ObservableObject {
    @Published var hoveredID: String?
    @Published var showAppearanceControls: Bool = false
}

struct DropdownGridView: View {
    @ObservedObject var manager: MenuBarManager
    let onClose: () -> Void

    @ObservedObject private var hoverState = HoverState()

    private let columns = Array(repeating: GridItem(.fixed(44), spacing: 8), count: 4)

    var body: some View {
        VStack(spacing: 12) {
            if !manager.hasAccessibilityPermission {
                permissionBanner(
                    title: "Accessibility Needed",
                    subtitle: "Grant access, then click Restart if needed.",
                    actionTitle: "Grant",
                    secondaryTitle: "Restart",
                    secondaryAction: {
                        let url = Bundle.main.bundleURL
                        let config = NSWorkspace.OpenConfiguration()
                        config.createsNewApplicationInstance = true
                        NSWorkspace.shared.openApplication(at: url, configuration: config) { _, _ in
                            DispatchQueue.main.async {
                                NSApp.terminate(nil)
                            }
                        }
                    }
                ) {
                    manager.requestAccessibilityPermission()
                }
            }

            if manager.needsChevronReposition {
                Text("Tip: ⌘+Drag ⌄ to the right of icons to hide them")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            if manager.items.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "menubar.rectangle")
                        .font(.system(size: 24))
                        .foregroundStyle(.secondary)
                    Text("No hidden items found")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("Cmd+Drag menu bar icons left of the chevron.")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }
                .frame(width: 222, height: 110)
            } else {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(manager.items) { item in
                        MenuBarItemTile(
                            item: item,
                            isHovered: hoverState.hoveredID == item.id,
                            onSelect: {
                                manager.activateItem(item, closePanel: onClose)
                            },
                            onHoverChange: { hovering in
                                hoverState.hoveredID = hovering ? item.id : (hoverState.hoveredID == item.id ? nil : hoverState.hoveredID)
                            }
                        )
                        .contextMenu {
                            Button("Open \(item.appName)") {
                                manager.activateItem(item, closePanel: onClose)
                            }
                            Divider()
                            Button("Quit \(item.appName)") {
                                manager.quitApp(item, force: false)
                            }
                            Button("Force Quit \(item.appName)") {
                                manager.quitApp(item, force: true)
                            }
                            Divider()
                            Button("Hide from Dropdown (Keep Pinned)") {
                                manager.togglePinned(for: item)
                            }
                        }
                    }
                }
                .padding(.top, 4)
            }

            Divider()
                .opacity(0.25)

            if hoverState.showAppearanceControls {
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "circle.lefthalf.filled")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Slider(value: $manager.glassOpacity, in: 0.05...1.0)
                            .controlSize(.mini)
                    }

                    Button {
                        manager.toggleLaunchAtLogin()
                    } label: {
                        HStack {
                            Image(systemName: manager.launchAtLogin ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 11))
                                .foregroundStyle(manager.launchAtLogin ? Color.accentColor : .secondary)
                            Text("Launch at Login")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.primary)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 4)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            HStack(spacing: 12) {
                if manager.isMacOS27OrLater {
                    Button {
                        manager.showAllRunningApps.toggle()
                    } label: {
                        Label(manager.showAllRunningApps ? "All Apps" : "Menu Bar",
                              systemImage: manager.showAllRunningApps ? "square.grid.2x2" : "menubar.rectangle")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Switch between Menu Bar apps and All Running apps")
                } else {
                    Button {
                        manager.isHidden.toggle()
                        manager.updateChevronIcon()
                    } label: {
                        Label(manager.isHidden ? "Hidden" : "Visible",
                              systemImage: manager.isHidden ? "eye.slash" : "eye")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Toggle hiding items to the left of the chevron")
                }

                Spacer()

                Button {
                    withAnimation(.easeOut(duration: 0.15)) {
                        hoverState.showAppearanceControls.toggle()
                    }
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(hoverState.showAppearanceControls ? .primary : .secondary)
                .help("Adjust Glass Transparency")

                Button {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Open Menu Bar Settings (hide icons from top bar on macOS 27)")

                Button {
                    Task { await manager.refreshItems() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Refresh menu bar items")

                Button {
                    NSApp.terminate(nil)
                } label: {
                    Image(systemName: "power")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Quit MenuDrop")
            }
            .padding(.horizontal, 4)
        }
        .padding(14)
        .frame(width: 232)
        .modifier(LiquidGlassContainerModifier(opacity: manager.glassOpacity))
        // Transparent outer margin prevents NSPanel's window edge from drawing a dark border around the glass.
        .padding(10)
    }

    @ViewBuilder
    private func permissionBanner(
        title: String,
        subtitle: String,
        actionTitle: String,
        secondaryTitle: String? = nil,
        secondaryAction: (() -> Void)? = nil,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let secondaryTitle, let secondaryAction {
                Button(secondaryTitle, action: secondaryAction)
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
            }
            Button(actionTitle, action: action)
                .buttonStyle(.borderedProminent)
                .controlSize(.mini)
        }
        .padding(8)
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
