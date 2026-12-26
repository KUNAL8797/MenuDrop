<div align="center">

<img src="Assets/AppIcon_1024.png" alt="MenuDrop App Icon" width="128" height="128" />

# MenuDrop

**A fast, lightweight macOS menu bar manager with a glossy Liquid Glass grid.**  
100% Free & Open Source — No Subscriptions, No Telemetry, Zero Bloat.

[![Build](https://github.com/KUNAL8797/MenuDrop/actions/workflows/build.yml/badge.svg)](https://github.com/KUNAL8797/MenuDrop/actions/workflows/build.yml)
[![macOS](https://img.shields.io/badge/macOS-15%20%7C%2026%20%7C%2027-007AFF?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/KUNAL8797/MenuDrop)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![Price](https://img.shields.io/badge/Free-Open%20Source-22C55E?style=for-the-badge)](LICENSE)
[![License: MIT](https://img.shields.io/badge/License-MIT-64748B?style=for-the-badge)](LICENSE)

</div>

---

## Why MenuDrop?

- **Glossy Liquid Glass UI:** Built with native macOS 26+ `.glassEffect`, top reflection sheen, and specular bevel rim (with `NSVisualEffectView` translucency on macOS 15).
- **Live Transparency Control:** Tune glass opacity from ultra-clear to deep frost with a built-in slider.
- **Menu Bar & All Apps Modes:** Switch between menu bar utilities and **All Running Apps** on macOS 27+ (or **Hidden / Visible** on macOS 15–26).
- **Instant App Control:** Left-click to open, or right-click any tile to **Open**, **Quit**, **Force Quit**, or **Pin** it.
- **Launch at Login:** One-click auto-start powered by Apple's `SMAppService`.
- **Featherweight & Private:** Native Swift + AppKit, no background Electron/web views, no tracking, and no subscriptions.

---

## Screenshots

| All Apps Mode | Menu Bar Mode | Transparency & Launch at Login |
| :---: | :---: | :---: |
| <img src="Assets/Screenshots/all-apps.png" alt="All Apps Mode" width="260" /> | <img src="Assets/Screenshots/menu-bar.png" alt="Menu Bar Mode" width="240" /> | <img src="Assets/Screenshots/appearance-settings.png" alt="Appearance & Launch at Login" width="240" /> |

---

## Easy Install

### Option 1: Install from `.dmg` (Recommended)
1. Download `MenuDrop.dmg` from [Releases](https://github.com/KUNAL8797/MenuDrop/releases) (or use `dist/MenuDrop.dmg` after building).
2. Double-click `MenuDrop.dmg` and drag **MenuDrop.app** into **Applications**.
3. Open **MenuDrop** from Applications.
4. *(Optional)* Click the **Sliders (`slider.horizontal.3`)** icon and enable **Launch at Login**.

### Option 2: Build from Source (2 Commands)
Requires macOS 15+ and Swift 6+ (`xcode-select --install`):

```bash
git clone https://github.com/KUNAL8797/MenuDrop.git
cd MenuDrop && ./build_app.sh
```

This compiles `MenuDrop` in release mode, packages `dist/MenuDrop.app` with `Assets/AppIcon.icns`, and creates `dist/MenuDrop.dmg`. Then open it:

```bash
open dist/MenuDrop.dmg
```

---

## Quick Setup (1 Minute)

1. **Grant Accessibility Access:** When prompted (or via **Grant** in the dropdown), enable **MenuDrop** in **System Settings → Privacy & Security → Accessibility** (shown as *Device Control and Data Access* on macOS 27).
2. **Hide Duplicate Icons (macOS 27):**
   - Click the **Gear (`⚙︎`)** icon in `MenuDrop` to open **System Settings → Menu Bar**.
   - Under **"Allow in the Menu Bar"**, toggle **OFF** any apps you only want inside `MenuDrop`.
   - `MenuDrop` remembers those apps in `UserDefaults`, so they stay cleanly out of the top bar while remaining one click away inside `MenuDrop`.

---

## Controls

| Action | Result |
| :--- | :--- |
| **Left-click chevron** | Open / close the Liquid Glass dropdown |
| **Right-click / `⌥` + Click chevron** | Quick-toggle Hidden / Visible mode (macOS 15–26) |
| **Left-click app tile** | Open / trigger the app |
| **Right-click app tile** | Open, Quit, Force Quit, or Pin app |
| **`⌘` + Drag chevron** | Reposition `MenuDrop` in the menu bar |
| **Sliders (`slider.horizontal.3`)** | Adjust glass transparency & toggle Launch at Login |
| **Gear (`⚙︎`)** | Open macOS Menu Bar Settings |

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

## License

Released under the [MIT License](LICENSE) — free to use, modify, and share.
