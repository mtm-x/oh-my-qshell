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
- **Pitch black + surgical theme accents**: Every panel, popout, OSD, and overlay sits on **pitch-black OLED glass** (`#F2040406` / `#F4040406`) with near-black inner surfaces (`#070709`–`#0B0B0F`) and `1px` crisp hairlines (`#14FFFFFF`–`#1AFFFFFF`). Theme color is applied **surgically**—never washing entire cards or containers in muddy grey/pastel tints:
  - Active accent borders (`1px` `accentColor`)
  - `2px` vertical left accent marks on active/selected list rows
  - Active glyphs, tabular values, `2px` underline tab bars, and razor progress/fader rails
- **Compact architectural corners**: Keep radii tight and razor-clean (`cardRadius: isSumi ? 4 : 10`, `trayRadius: isSumi ? 3 : 8`, `innerRadius: isSumi ? 2 : 6`). Circles (analog/orbit clocks, radial hubs, circular calendar ring) stay circular.
- **Precision hardware controls over bubbly mobile widgets**:
  - Sliders & meters: Use `PrecisionFader` (`3–4px` razor rail + `2×10`–`2×14` crisp vertical hardware notch, drag/click/wheel scrub, strict `0–100%` scale).
  - Binary states & toggles (mic mute, Wi-Fi, Bluetooth, Night Light): Crisp editorial `ON` / `OFF` hairline buttons (`#070709`, `1px` `accentColor` border + `accentColor` monospace text when active) or plain editorial rows—never show a `100%` slider for a binary toggle.
  - Tabs & lists: Minimal **underline tabs** (`2px` sliding `accentColor` bar) and **flat borderless rows** (`transparent` idle, `#08FFFFFF` hover, `#10FFFFFF`–`#12FFFFFF` selected with a `2px` left `accentColor` mark). Bare glyphs directly in rows—no squircle icon boxes.
  - Functional density: Put genuinely useful live controls in hover popouts (one-click nearby/saved Wi-Fi rows via `Quickshell.Networking`, conditional audio output switcher when `sinks.length > 1`, 3-mode power profile switcher, `hyprsunset` Night Light). Stay compact when data is absent—never pad with filler.

### Hard Bans (Never Repeat)
- **Zero Android Material 3 / Material You slop**: Never use fat `22–36px` rounded capsule sausage sliders, `44×24` sliding pill thumb switches, puffy `22px` bubbly corners, segmented pill trays, icon squircle boxes, or muddy elevated pastel/tinted `tonalBg`/`accentSoft` background blocks.
- **Zero Canvas sci-fi/HUD gadgets**: No rotating radar dishes, concentric radar sweeps, fake brushed-metal rotary knobs, 21-tick gauge bezels, 24-segment circular neon "energy core" rings, or ambient neon corner blobs.
- **Zero boxed SaaS cards**: No 3 identical rounded stat boxes, no uppercase eyebrow tags, no `"Open X ↗"` footer CTA buttons, no nested `● ON` pill badges.
- **Zero duplicate clocks**: Never render a clock in the date/calendar hover popout (`SUPER + C` already opens the ambient clock).
- **Zero extra volume bars or headroom >100%**: Do not build 20-bar stepped ladders or leave empty space past `100%`.
- **Zero separate workspace number strips**: Bars use the live open app-icon taskbar (`Hyprland.toplevels.values`: left-click focus, middle-click close, right-click fullscreen)—not `1 2 3 4 5` or `I II III IV V` workspace pills.
- **Zero status dots & toast countdown bars**: Never put decorative circular status dots (`4–6px` circles) on media/status bar items—use crisp glyphs (`♪` / `󰏤`) or typography instead. Never render shrinking countdown progress bars on notification toasts.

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
   - Commit cleanly on `master` using **separate atomic commits** per logical feature or panel group (never bundle unrelated changes into one commit). Never `git push` unless explicitly requested.
3. **Reload command for live testing** (run by user outside sandbox):
   ```bash
   qs kill -c switcher; setsid -f qs -c switcher -d
   ```
