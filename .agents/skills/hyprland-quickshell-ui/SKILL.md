---
name: hyprland-quickshell-ui
description: >-
  Design rules, anti-slop constraints, theme palette specs, and Qt6/Quickshell/Wayland
  engineering patterns for customizing this Hyprland + Quickshell desktop in ~/.config
  and syncing to ~/Personal_projects/hyprland. Use whenever creating, redesigning, or
  tuning bars, hover popouts, panels, launchers, themes, or wallpaper scripts.
---

# Hyprland & Quickshell UI Craft

## 1. Visual Design & Anti-Slop Rules

### Mandatory Aesthetic Principles
- **Dark-native OLED first**: Bars, popouts, and shared panels must use dark theme-pigmented obsidian/slate surfaces (`~94–96%` alpha) that blend with an OLED-black terminal and dark wallpapers. Never build bright/white/cream bars or popouts.
- **Pigmented tonal elevation (no grey-box slop)**: Build a 3-step theme-tinted surface ladder instead of neutral `#12FFFFFF` grey boxes with harsh borders:
  - `surfaceBase`: Deep theme-tinted outer glass (`~0.94` alpha) + subtle `1px` outer border (`#1AFFFFFF`) + `1px` top edge catchlight (`#18FFFFFF`).
  - `tonalBg`: Slightly lifted opaque-feeling theme pigment for inner pill trays and slider tracks (e.g. Matcha `#131B15`, Terracotta `#1A1411`, Nordic `#17202E`).
  - `tonalHover`: Hover step above `tonalBg`.
  - `accentSoft`: `Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.16)` for icon squircles and active rows.
- **Concentric corner geometry**: Use generous tactile rounding on non-Sumi themes (`cardRadius: 22`, `trayRadius: 14`, `innerRadius: 10`) and keep `sumi-ink` sharp (`6` / `4` / `3`).
- **Tactile controls over decorative telemetry**:
  - Volume: One thick (`36px`) full-width rounded capsule slider (`ClippingRectangle`) scaled strictly `0–100%` (100% fills edge-to-edge) with drag/click/wheel scrub and a subtle inner grip pill.
  - Switches & modes: M3-style pill toggles (thumb widens slightly on press) and segmented trays with a spring-sliding accent pill (`240ms OutExpo`).
  - Functional density: Put genuinely useful live controls in hover popouts (one-click nearby/saved Wi-Fi rows via `Quickshell.Networking`, conditional audio output switcher only when `sinks.length > 1`, 3-mode power profile switcher). When extra data is absent, stay compact—never pad with filler.

### Hard Bans (Never Repeat)
- **Zero Canvas sci-fi/HUD gadgets**: No rotating radar dishes, concentric radar sweeps, fake brushed-metal rotary knobs, 21-tick gauge bezels, 24-segment circular neon "energy core" rings, or ambient neon corner blobs.
- **Zero boxed SaaS cards**: No 3 identical rounded stat boxes, no uppercase eyebrow tags, no `"Open X ↗"` footer CTA buttons.
- **Zero duplicate clocks**: Never render a clock in the date/calendar hover popout (`SUPER + C` already opens the ambient clock).
- **Zero extra volume bars or headroom >100%**: Do not build 20-bar stepped ladders or leave empty space past `100%`.
- **Zero separate workspace number strips**: Bars use the live open app-icon taskbar (`Hyprland.toplevels.values`: left-click focus, middle-click close, right-click fullscreen)—not `1 2 3 4 5` or `I II III IV V` workspace pills.

## 2. Locked Theme & Panel Architecture

- **Shared panels follow active theme**: `WifiPanel.qml`, `BluetoothPanel.qml`, `ClipboardPanel.qml`, `AudioPanel.qml`, `NotifyCenter.qml`, `OsdOverlay.qml`, and `PowerMenu.qml` all use light foreground text and receive `panelBg`, `accentColor`, `fgOnAccent`, and `panelRadius` from `shell.qml` (`root.themeBg` must always remain dark).
- **Matcha (`茶`)**: Sumi-Pine Obsidian (`#090c0a` / `#131b15`), ceremonial jade (`#a3c962`), sencha (`#cde0a0`), washi text (`#f1efe6` / `#b9c0b4` / `#6e786b`). 3 floating top bento pods in `MatchaBar.qml`.
- **Terracotta (`陶`)**: Volcanic Obsidian (`#0A0807` / `#1A1411`), molten terracotta (`#E05A33`), warm sand (`#E6C296`), bone text (`#F5EDE4` / `#BFAEA0` / `#75665B`). 46px left vertical studio rail in `TerracottaBar.qml` (`WlrLayershell.namespace: "quickshell-bar"`, popouts anchor with `sideMode: true`).
- **Per-theme pinned wallpapers**: Stored in `~/.config/hypr-themes/theme_wallpapers.json` (gitignored). Managed by `personal_scripts/wall-apply.sh` (`--pin`, `--unpin`, `--theme-apply`), `wall-list.sh`, `theme-switch.sh`, and `WallpaperPicker.qml`.

## 3. Quickshell, Wayland & Qt6 Engineering Rules

### Fluid Liquid-Morphing Popouts (Zero Wayland Stutter)
- Pin right-cluster hover popouts (`audio` / `wifi` / `battery`) to a single fixed `PanelWindow` size (`maxClusterHeight`) and fixed `clampedLeft` / `clampedTop` so Wayland never reallocates surface buffers when gliding across bar icons.
- Animate the visible inner `ClippingRectangle.height` (`NumberAnimation { duration: 240; easing.type: Easing.OutExpo }`) to match each view's `implicitHeight`.
- Bind `PanelWindow.mask: Region { item: hoverZone }` to an item tracking the card + hover bridge so clicks outside/below shorter cards pass straight through to windows underneath.
- Attach `HoverHandler` to the root `Item { anchors.fill: parent }` of `PanelWindow` (never a sibling/background `MouseArea`) so child `MouseArea`s never steal hover and trigger premature collapse.
- Reuse `WlrLayershell.namespace: "quickshell-media"` (`blur = true; ignore_alpha = 0.05; no_anim = true` in `~/.config/hypr/hyprland.lua`) for hover cards; reserve `quickshell-topbar` for top bars only (`animation = "slide top"`).

### Qt6 QML Gotchas
- **`font.pixelSize` must be an integer**: Float values (`10.5`, `11.5`, `13.5`) fail at Quickshell load time with `Invalid property assignment: int expected` and are not caught by `qmllint`. Always verify with grep.
- **Explicit delegate properties**: Always declare `required property var modelData` (and `required property int index`) on inner `Repeater` delegates so they never shadow outer `PanelWindow`'s `modelData`.
- **Reliable `Process` execution**: Set `proc.running = false` before `proc.running = true` so rapid clicks are not dropped.
- **No recursive width animations**: Never animate `width` on sibling bar pods whose widths depend on each other. Use a 1s `Timer` + `property date now` for clock/calendar reactivity.

## 4. Validation, Reload & Repo Sync Workflow

1. **Validate before syncing**:
   ```bash
   /usr/lib/qt6/bin/qmllint --bare -I /usr/lib/qt6/qml ~/.config/quickshell/switcher/<File>.qml
   grep -nE "font\.pixelSize:.*[0-9]+\.[0-9]+" ~/.config/quickshell/switcher/<File>.qml
   ```
   (Use `/usr/lib/qt6/bin/qmllint`, not `/usr/bin/qmllint` which is Qt5. Validate `.lua` with `luac -p` and `.sh` with `bash -n`.)
2. **Sync to git repo** (`~/Personal_projects/hyprland`):
   - Mirror edited `~/.config/<path>` files into `~/Personal_projects/hyprland/config/<path>`.
   - Mirror workspace skills into `~/Personal_projects/hyprland/.agents/skills/`.
   - Commit cleanly on `master`. Never `git push` unless explicitly requested.
3. **Reload command for live testing** (run by user outside sandbox):
   ```bash
   qs kill -c switcher; setsid -f qs -c switcher -d
   ```
