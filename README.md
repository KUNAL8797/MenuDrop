# MenuDrop

A lightweight, native macOS menu bar manager with a glossy **Liquid Glass** dropdown grid, built in Swift and AppKit/SwiftUI.

---

## Features

- **Glossy Liquid Glass UI:** Uses native macOS 26+ `.glassEffect` with a top reflection sheen and specular bevel rim (plus a translucent `NSVisualEffectView` fallback on macOS 15).
- **Live Transparency Control:** Built-in slider (`UserDefaults`-persisted) to tune glass opacity from ultra-clear to deep frost.
- **Menu Bar & All Apps Modes:**
  - **Menu Bar:** Shows active and cached menu bar apps (`AXExtrasMenuBar` + `MenuBarAgent` discovery).
  - **All Apps:** Lists all running regular applications so you can switch to, **Quit**, or **Force Quit** any app from one place.
- **Right-Click App Controls:** Open, Quit, Force Quit, or pin any app out of the dropdown.
- **Auto-Refresh:** Automatically updates when apps launch or terminate.
- **Custom Vector Menu Bar Icon:** Drawn with `NSBezierPath` as a template image (zero external icon dependencies, adapts automatically to Light and Dark mode).

---

## How It Works

1. **Menu Bar Discovery (`AXExtrasMenuBar` + `CGWindowList`):** Queries Accessibility UI trees (`AXExtrasMenuBar`) across running apps and `MenuBarAgent` (macOS 27+), filtering out system controls like Wi-Fi, Battery, Control Center, and Clock.
2. **Hiding Behavior:**
   - **macOS 15 & 26:** Expands a single unified `NSStatusItem` (`10_000pt`) to push icons to its left off-screen while keeping the chevron right-aligned.
   - **macOS 27+:** Respects `MenuBarAgent`'s native **System Settings → Menu Bar** toggles while keeping hidden apps cached in `UserDefaults` so they remain accessible in the dropdown while running.
3. **Floating Non-Activating Panel:** Uses a borderless `NSPanel` (`.popUpMenu` level) anchored beneath the chevron with smooth fade-in and outside-click dismissal.

---

## Installation

### Option 1: Install from `.dmg`
1. Open `dist/MenuDrop.dmg`.
2. Drag **MenuDrop.app** into **Applications**.
3. Launch **MenuDrop** from Applications (and optionally add it to **System Settings → General → Login Items**).

### Option 2: Build from Source
Requires macOS 15+ and Swift 6+ (`CommandLineTools` or Xcode):
```bash
git clone https://github.com/KUNAL8797/MenuDrop.git
cd MenuDrop
./build_app.sh
```
This compiles `MenuDrop` in release mode, packages `dist/MenuDrop.app` with `Assets/AppIcon.icns`, ad-hoc signs it, and generates `dist/MenuDrop.dmg`.

---

## Permissions & Setup

- **Accessibility / Device Control and Data Access:** Required so `MenuDrop` can read menu bar items and trigger clicks on hidden apps.
- **macOS 27 Tip:** Click the **Gear (`⚙︎`)** icon in `MenuDrop` to open **System Settings → Menu Bar** and toggle off any apps you don't want drawn in the top bar. `MenuDrop` will keep them accessible in the dropdown while they are running.

---

## Project Structure

```text
MenuDrop/
├── Package.swift
├── build_app.sh
├── LICENSE
├── Assets/
│   ├── AppIcon_1024.png
│   └── AppIcon.icns
└── Sources/MenuDrop/
    ├── AppDelegate.swift
    ├── Models/MenuBarItemInfo.swift
    ├── Services/MenuBarManager.swift
    └── UI/
        ├── DropdownGridView.swift
        └── DropdownPanelController.swift
```

---

## License

Released under the [MIT License](LICENSE).
