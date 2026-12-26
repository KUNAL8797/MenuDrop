# MenuDrop

A lightweight, native macOS menu bar manager with a glossy Liquid Glass dropdown grid.

## Features
- **Glossy Liquid Glass UI:** Uses native macOS 26+ `.glassEffect` with a live transparency slider (`UserDefaults`-persisted) and translucent `NSVisualEffectView` fallback on macOS 15.
- **Menu Bar & All Apps Modes:** View and trigger menu bar apps (live or cached in `UserDefaults`) or switch to **All Apps** to open, **Quit**, or **Force Quit** any running app from the dropdown.
- **Pinning & Auto-Refresh:** Right-click any app to pin it out of the dropdown, and automatically refreshes when apps launch or quit.

## Build & Package
```bash
./build_app.sh
```
This compiles `MenuDrop` in release mode, bundles `dist/MenuDrop.app` with `Assets/AppIcon.icns`, ad-hoc signs it, and creates `dist/MenuDrop.dmg`.

## Permissions
- **Accessibility / Device Control and Data Access:** Required to discover and trigger menu bar items.
- On macOS 27+, toggle off icons you want hidden from the top bar in **System Settings → Menu Bar** (via the `⚙︎` button); `MenuDrop` keeps them accessible in the dropdown while running.
