<div align="center">

<img src="Assets/AppIcon_1024.png" alt="MenuDrop App Icon" width="120" height="120" />

# MenuDrop

**A lightweight, native macOS menu bar manager with a glossy Liquid Glass dropdown grid.**

[![macOS](https://img.shields.io/badge/macOS-15%20%7C%2026%20%7C%2027-007AFF?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/KUNAL8797/MenuDrop)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-22C55E?style=for-the-badge)](LICENSE)

</div>

---

## Overview

`MenuDrop` keeps your macOS menu bar clean by gathering menu bar extras—and optionally all running applications—into a floating, glossy **Liquid Glass** grid anchored directly beneath a custom vector chevron.

## Screenshots

| All Apps Mode | Menu Bar Mode | Transparency & Launch at Login |
| :---: | :---: | :---: |
| <img src="Assets/Screenshots/all-apps.png" alt="All Apps Mode" width="260" /> | <img src="Assets/Screenshots/menu-bar.png" alt="Menu Bar Mode" width="240" /> | <img src="Assets/Screenshots/appearance-settings.png" alt="Appearance & Launch at Login" width="240" /> |

---

## Features

| Feature | Description |
| :--- | :--- |
| **Glossy Liquid Glass UI** | Native macOS 26+ `.glassEffect` with top reflection sheen, specular rim, and `NSVisualEffectView` fallback on macOS 15. |
| **Live Transparency Slider** | Tune glass opacity from ultra-clear to deep frost (`UserDefaults`-persisted). |
| **Menu Bar & All Apps Modes** | Switch between menu bar apps and **All Running Apps** on macOS 27+ (or **Hidden / Visible** on macOS 15–26). |
| **Right-Click App Controls** | **Open**, **Quit**, **Force Quit**, or **Pin** any app directly from the dropdown grid. |
| **Launch at Login** | Native `SMAppService.mainApp` toggle built right into the appearance panel. |
| **Custom Vector Chevron** | Copyright-free `NSBezierPath` template icon that adapts automatically to Light and Dark mode. |

---

## Architecture

```mermaid
flowchart LR
    A[NSStatusItem Chevron] -->|Click| B[NSPanel Popover]
    A -->|Right-Click / Option| C[Toggle Hidden Mode]
    B --> D[DropdownGridView<br/>Liquid Glass UI]
    D --> E[MenuBarManager]
    E -->|AXExtrasMenuBar| F[Live Menu Bar Items]
    E -->|CGWindowList| G[Status Bar Windows]
    E -->|UserDefaults| H[Cached Apps & Settings]
    E -->|SMAppService| I[Launch at Login]
```

---

## Controls

| Action | Result |
| :--- | :--- |
| **Left-click chevron** | Open / close the Liquid Glass dropdown |
| **Right-click / `⌥` + Click chevron** | Quick-toggle Hidden / Visible mode (macOS 15–26) |
| **Left-click app tile** | Open / trigger the app's menu bar item |
| **Right-click app tile** | Open, Quit, Force Quit, or Pin app |
| **`⌘` + Drag chevron** | Position the hiding boundary in the menu bar |
| **Sliders (`slider.horizontal.3`)** | Adjust glass transparency & toggle Launch at Login |
| **Gear (`⚙︎`)** | Open macOS Menu Bar Settings |

---

## Installation

### Option 1: Install via `.dmg`
1. Download or open `dist/MenuDrop.dmg`.
2. Drag **MenuDrop.app** into **Applications**.
3. Launch **MenuDrop** and enable **Launch at Login** from the Sliders menu.

### Option 2: Build from Source
Requires macOS 15+ and Swift 6+ (`CommandLineTools` or Xcode):

```bash
git clone https://github.com/KUNAL8797/MenuDrop.git
cd MenuDrop
./build_app.sh
```

This compiles `MenuDrop` in release mode, bundles `dist/MenuDrop.app` with `Assets/AppIcon.icns`, ad-hoc signs it, and creates `dist/MenuDrop.dmg`.

---

## Permissions & macOS 27 Setup

- **Accessibility / Device Control and Data Access:** Required to discover menu bar items and trigger clicks on them.
- **Hide Duplicate Icons From the Top Menu Bar (macOS 27):**
  1. Click the **Gear (`⚙︎`)** button in `MenuDrop` to open **System Settings → Menu Bar**.
  2. Under **"Allow in the Menu Bar"**, toggle **OFF** the apps you only want inside `MenuDrop` (e.g., OneDrive, Antigravity, etc.).
  3. `MenuDrop` keeps those apps cached in `UserDefaults`, so they disappear from the top bar while remaining clickable (Open / Quit / Force Quit) inside `MenuDrop`.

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
