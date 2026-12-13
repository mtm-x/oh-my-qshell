#!/usr/bin/env bash
# Applies a wallpaper chosen in the Quickshell picker with a 120fps center-burst transition.
# Usage:
#   wall-apply.sh /path/to/image                  # Apply globally (persists as global fallback)
#   wall-apply.sh --pin <theme-id> /path/to/image # Pin wallpaper to theme & apply immediately
#   wall-apply.sh --unpin <theme-id>              # Remove theme's pinned wallpaper
#   wall-apply.sh --theme-apply /path/to/image    # Apply during theme switch (preserves global fallback)
set -euo pipefail

THEMES_DIR="$HOME/.config/hypr-themes"
PINS_FILE="$THEMES_DIR/theme_wallpapers.json"
CURRENT_LINK="$HOME/.config/hypr/current_wallpaper"
LAUNCHER_BANNER="$THEMES_DIR/launcher_banner.jpg"

MODE="global"
PIN_THEME=""
WALL=""

case "${1:-}" in
    --pin)
        MODE="pin"
        PIN_THEME="${2:-}"
        WALL="${3:-}"
        [[ -n "$PIN_THEME" && -n "$WALL" && -f "$WALL" ]] || { echo "Usage: $0 --pin <theme-id> /path/to/image" >&2; exit 1; }
        ;;
    --unpin)
        MODE="unpin"
        PIN_THEME="${2:-}"
        [[ -n "$PIN_THEME" ]] || { echo "Usage: $0 --unpin <theme-id>" >&2; exit 1; }
        ;;
    --theme-apply)
        MODE="theme-apply"
        WALL="${2:-}"
        [[ -n "$WALL" && -f "$WALL" ]] || { echo "Usage: $0 --theme-apply /path/to/image" >&2; exit 1; }
        ;;
    *)
        WALL="${1:-}"
        [[ -n "$WALL" && -f "$WALL" ]] || { echo "Usage: $0 /path/to/image" >&2; exit 1; }
        ;;
esac

update_pins_json() {
    local action="$1" tid="$2" wpath="${3:-}"
    python3 - "$PINS_FILE" "$action" "$tid" "$wpath" <<'PY'
import json, os, sys
p, action, tid, wpath = sys.argv[1:5]
data = {}
if os.path.isfile(p):
    try:
        with open(p, "r", encoding="utf-8") as f:
            loaded = json.load(f)
            if isinstance(loaded, dict):
                data = loaded
    except Exception:
        data = {}
if action == "pin":
    data[tid] = wpath
elif action == "unpin":
    data.pop(tid, None)
os.makedirs(os.path.dirname(p), exist_ok=True)
tmp = p + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, sort_keys=True)
    f.write("\n")
os.replace(tmp, p)
PY
}

if [[ "$MODE" == "unpin" ]]; then
    update_pins_json "unpin" "$PIN_THEME"
    exit 0
fi

WALL="$(realpath "$WALL")"

if [[ "$MODE" == "pin" ]]; then
    update_pins_json "pin" "$PIN_THEME" "$WALL"
fi

# Update active wallpaper pointer
ln -sfn "$WALL" "$CURRENT_LINK"
printf '%s\n' "$WALL" > "$THEMES_DIR/last_wallpaper"

# Global pick updates the fallback used by unpinned themes
if [[ "$MODE" == "global" ]]; then
    printf '%s\n' "$WALL" > "$THEMES_DIR/saved_wallpaper"
fi

# Pre-scale tiny fast launcher banner (~35 KB) in background so launcher opens with zero lag
if command -v vipsthumbnail >/dev/null 2>&1; then
    (
        TMP_BANNER="${LAUNCHER_BANNER%.jpg}.tmp.jpg"
        if vipsthumbnail "$WALL" --size 960x540 -o "${TMP_BANNER}[Q=84,strip]" >/dev/null 2>&1; then
            mv -f "$TMP_BANNER" "$LAUNCHER_BANNER"
        else
            ln -sfn "$CURRENT_LINK" "$LAUNCHER_BANNER"
        fi
        qs -c switcher ipc call launcher syncWall >/dev/null 2>&1 || true
    ) &
else
    ln -sfn "$CURRENT_LINK" "$LAUNCHER_BANNER"
    qs -c switcher ipc call launcher syncWall >/dev/null 2>&1 || true
fi

if ! swww query >/dev/null 2>&1; then
    setsid -f swww-daemon >/dev/null 2>&1 || true
    sleep 0.35
fi

swww img "$WALL" \
    --transition-type grow \
    --transition-pos 0.5,0.5 \
    --transition-duration 0.65 \
    --transition-fps 120 \
    --transition-bezier 0.16,1,0.3,1 \
    --filter Bilinear \
    --resize crop
