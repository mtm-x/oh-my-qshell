#!/usr/bin/env bash
# Hyprland Desktop Theme Switcher
# Synchronizes: Hyprland, Quickshell Bar/Launcher/NotifyCenter,
# Wlogout, Hyprlock, Kitty, Fastfetch, btop, yazi, cava, and theme wallpapers.
#
# Usage:
#   theme-switch.sh                         # Open Quickshell visual theme card deck
#   theme-switch.sh --menu                  # Open Quickshell visual theme card deck
#   theme-switch.sh --toggle                # Cycle to the next theme immediately
#   theme-switch.sh --notify-toggle         # Toggle Quickshell notification drawer
#   theme-switch.sh --bar-toggle            # Toggle Quickshell top bar visibility
#   theme-switch.sh --list                  # Print installed themes
#   theme-switch.sh --current               # Print active theme ID
#   theme-switch.sh <theme-id>              # Apply a specific theme with crossfade
#   theme-switch.sh <theme-id> --no-reload  # Update symlinks without restarting daemons

set -euo pipefail

THEMES_DIR="$HOME/.config/hypr-themes"
CURRENT_FILE="$THEMES_DIR/current"
SAVED_WALL_FILE="$THEMES_DIR/saved_wallpaper"
LAST_WALL_FILE="$THEMES_DIR/last_wallpaper"
PINS_FILE="$THEMES_DIR/theme_wallpapers.json"
CURRENT_WALL_LINK="$HOME/.config/hypr/current_wallpaper"

get_current() {
    if [[ -f "$CURRENT_FILE" ]]; then
        tr -d '[:space:]' < "$CURRENT_FILE"
    else
        echo "sumi-ink"
    fi
}

list_theme_ids() {
    local dir id
    for preferred in sumi-ink monolith kintsugi nordic matcha terracotta yozakura saffron; do
        if [[ -f "$THEMES_DIR/$preferred/meta.conf" ]]; then
            echo "$preferred"
        fi
    done
    for dir in "$THEMES_DIR"/*/; do
        [[ -f "${dir}meta.conf" ]] || continue
        id="$(basename "$dir")"
        if [[ "$id" != "sumi-ink" && "$id" != "monolith" && "$id" != "kintsugi" && "$id" != "nordic" && "$id" != "matcha" && "$id" != "terracotta" && "$id" != "yozakura" && "$id" != "saffron" ]]; then
            echo "$id"
        fi
    done
}

load_meta() {
    local id="$1"
    THEME_ID="$id"
    THEME_NAME="$id"
    THEME_JP="✦"
    THEME_SUBTITLE=""
    THEME_ACCENT="#dc2626"
    THEME_SIGNAL="#dc2626"
    THEME_NOTIFY_COLOR="rgb(ece7df)"
    THEME_BAR="quickshell"
    THEME_WALLPAPER=""
    # shellcheck disable=SC1090
    source "$THEMES_DIR/$id/meta.conf"
}

link_if_exists() {
    local src="$1" dst="$2"
    if [[ -f "$src" ]]; then
        mkdir -p "$(dirname "$dst")"
        ln -sfn "$src" "$dst"
    fi
}

qs_call() {
    command -v qs >/dev/null 2>&1 || return 0
    if ! qs -c switcher ipc call "$@" >/dev/null 2>&1; then
        qs kill -c switcher >/dev/null 2>&1 || pkill -x quickshell >/dev/null 2>&1 || true
        sleep 0.18
        setsid -f env MALLOC_ARENA_MAX=2 MALLOC_TRIM_THRESHOLD_=131072 qs -c switcher -d >/dev/null 2>&1 || true
        sleep 0.48
        qs -c switcher ipc call "$@" >/dev/null 2>&1 || true
    fi
}

get_theme_pinned_wallpaper() {
    local tid="$1"
    [[ -f "$PINS_FILE" ]] || return 0
    python3 - "$PINS_FILE" "$tid" <<'PY' 2>/dev/null || true
import json, os, sys
p, tid = sys.argv[1:3]
with open(p, "r", encoding="utf-8") as f:
    data = json.load(f)
val = data.get(tid, "") if isinstance(data, dict) else ""
if isinstance(val, str) and val and os.path.isfile(val):
    print(os.path.realpath(val))
PY
}

sync_theme_wallpaper() {
    local tid="$1"
    local wall_apply="$HOME/.config/personal_scripts/wall-apply.sh"
    [[ -x "$wall_apply" ]] || return 0

    local current_wall=""
    if [[ -f "$LAST_WALL_FILE" ]]; then
        current_wall="$(tr -d '\r\n' < "$LAST_WALL_FILE")"
        [[ -f "$current_wall" ]] && current_wall="$(realpath "$current_wall")" || current_wall=""
    fi

    local target=""
    target="$(get_theme_pinned_wallpaper "$tid")"

    if [[ -z "$target" && -f "$SAVED_WALL_FILE" ]]; then
        local saved=""
        saved="$(tr -d '\r\n' < "$SAVED_WALL_FILE")"
        if [[ -n "$saved" && -f "$saved" ]]; then
            target="$(realpath "$saved")"
        fi
    fi

    if [[ -n "$target" && "$target" != "$current_wall" ]]; then
        "$wall_apply" --theme-apply "$target" "$tid" >/dev/null 2>&1 &
    fi
}

apply_theme() {
    local id="$1"
    local no_reload="${2:-false}"
    local tdir="$THEMES_DIR/$id"

    if [[ ! -f "$tdir/meta.conf" ]]; then
        echo "Theme not found: $id" >&2
        exit 1
    fi

    load_meta "$id"

    # Track whether Kitty's color palette actually changes between themes
    local kitty_changed="true"
    if [[ -f "$tdir/kitty-theme.conf" && -f "$HOME/.config/kitty/theme.conf" ]] \
        && cmp -s "$tdir/kitty-theme.conf" "$HOME/.config/kitty/theme.conf"; then
        kitty_changed="false"
    fi

    # 1. Atomically update all themed config symlinks
    link_if_exists "$tdir/hypr-theme.lua"      "$HOME/.config/hypr/theme.lua"
    link_if_exists "$tdir/wlogout-layout"      "$HOME/.config/wlogout/layout_custom"
    link_if_exists "$tdir/wlogout-style.css"   "$HOME/.config/wlogout/style_custom.css"
    if [[ -x "$HOME/.config/personal_scripts/lock-apply.sh" ]]; then
        "$HOME/.config/personal_scripts/lock-apply.sh" --sync "$id"
    else
        link_if_exists "$tdir/hyprlock.conf"   "$HOME/.config/hypr/hyprlock.conf"
    fi
    link_if_exists "$tdir/kitty-theme.conf"    "$HOME/.config/kitty/theme.conf"
    link_if_exists "$tdir/fastfetch.jsonc"     "$HOME/.config/fastfetch/config.jsonc"
    if [[ -x "$HOME/.config/personal_scripts/theme-sync-apps.py" ]]; then
        "$HOME/.config/personal_scripts/theme-sync-apps.py" "$id" || true
    fi

    printf '%s\n' "$id" > "$CURRENT_FILE"

    if [[ "$no_reload" == "true" ]]; then
        echo "Linked theme: $THEME_NAME ($id)"
        return 0
    fi

    # 2. Trigger solid matte veil & wait 360ms so screen is 100% covered before Hyprland/Kitty/bar reload
    qs_call theme morph "$id" "$THEME_JP"
    sleep 0.36

    # 3. Sync per-theme pinned wallpaper (or restore global fallback when leaving a pinned theme)
    sync_theme_wallpaper "$id"

    # 4. Close any open Wlogout overlay so it reopens with the new skin
    pkill -x wlogout >/dev/null 2>&1 || true

    # 4. Reload Hyprland (smoothly animates borders, gaps, rounding & blur)
    if command -v hyprctl >/dev/null 2>&1; then
        hyprctl reload >/dev/null 2>&1 || true
    fi

    # 5. Live-update Kitty colors via IPC socket ONLY if palette changed (never SIGUSR1: avoids GL glyph-atlas corruption on Mesa/Wayland)
    if [[ "$kitty_changed" == "true" && -f "$tdir/kitty-theme.conf" ]] && command -v kitten >/dev/null 2>&1; then
        local sock
        for sock in /tmp/kitty-ipc*; do
            [[ -S "$sock" ]] || continue
            kitten @ --to "unix:$sock" set-colors --all --configured "$tdir/kitty-theme.conf" >/dev/null 2>&1 || true
        done
    fi

    # 6. Safely reload live standalone btop/cava instances (excludes MediaStudio's background cava)
    if [[ -x "$HOME/.config/personal_scripts/theme-sync-apps.py" ]]; then
        "$HOME/.config/personal_scripts/theme-sync-apps.py" --reload-only >/dev/null 2>&1 || true
    fi
}

toggle_theme() {
    local current
    current="$(get_current)"
    mapfile -t themes < <(list_theme_ids)
    local count="${#themes[@]}"
    (( count == 0 )) && exit 1

    local next_idx=0 i
    for (( i = 0; i < count; i++ )); do
        if [[ "${themes[$i]}" == "$current" ]]; then
            next_idx=$(( (i + 1) % count ))
            break
        fi
    done

    apply_theme "${themes[$next_idx]}"
}

bar_toggle() {
    qs_call theme toggleBar
}

cmd="${1:-}"
case "$cmd" in
    ""|--menu)
        qs_call theme picker
        ;;
    --toggle)
        toggle_theme
        ;;
    --notify-toggle)
        qs_call notify toggle
        ;;
    --bar-toggle)
        bar_toggle
        ;;
    --current)
        get_current
        ;;
    --list)
        current="$(get_current)"
        while IFS= read -r id; do
            load_meta "$id"
            if [[ "$id" == "$current" ]]; then
                printf '* %-12s %s (%s) — %s\n' "$id" "$THEME_NAME" "$THEME_JP" "$THEME_SUBTITLE"
            else
                printf '  %-12s %s (%s) — %s\n' "$id" "$THEME_NAME" "$THEME_JP" "$THEME_SUBTITLE"
            fi
        done < <(list_theme_ids)
        ;;
    --help|-h)
        sed -n '2,15p' "$0"
        ;;
    *)
        no_reload="false"
        [[ "${2:-}" == "--no-reload" ]] && no_reload="true"
        apply_theme "$cmd" "$no_reload"
        ;;
esac
