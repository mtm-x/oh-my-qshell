#!/usr/bin/env bash
# Applies a wallpaper with choreographed 120fps multi-variant swww transitions.
# Usage:
#   wall-apply.sh /path/to/image                      # Apply globally (cycles 8-style picker deck)
#   wall-apply.sh --pin <theme-id> /path/to/image     # Pin wallpaper to theme & apply immediately
#   wall-apply.sh --unpin <theme-id>                  # Remove theme's pinned wallpaper
#   wall-apply.sh --theme-apply /path/to/image [id]   # Apply during theme switch (3 unique styles per theme)
#   wall-apply.sh --prewarm                           # Pre-cache screen-sized images for all pinned themes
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
        PIN_THEME="${3:-}"
        [[ -n "$WALL" && -f "$WALL" ]] || { echo "Usage: $0 --theme-apply /path/to/image [theme-id]" >&2; exit 1; }
        ;;
    --prewarm)
        MODE="prewarm"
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

# Resolve max connected monitor dimensions for exact-size screen wallpaper cache (eliminates 8K decode lag)
get_screen_res() {
    local res=""
    if command -v hyprctl >/dev/null 2>&1; then
        res="$(hyprctl monitors -j 2>/dev/null | python3 -c '
import json, sys
try:
    mons = json.load(sys.stdin)
    w = max((int(m.get("width", 1920)) for m in mons), default=1920)
    h = max((int(m.get("height", 1080)) for m in mons), default=1080)
    print(f"{w}x{h}")
except Exception:
    pass
' 2>/dev/null || true)"
    fi
    echo "${res:-1920x1080}"
}

ensure_screen_cache() {
    local src="$1" res="$2"
    local cache_dir="$HOME/.cache/wallscreen"
    mkdir -p "$cache_dir"
    local key
    key="$(printf '%s@%s' "$src" "$res" | md5sum | cut -c1-16)"
    local dst="$cache_dir/${key}.jpg"

    if [[ -s "$dst" && ! "$src" -nt "$dst" ]]; then
        printf '%s\n' "$dst"
        return 0
    fi

    if command -v vipsthumbnail >/dev/null 2>&1; then
        local tmp="${dst%.jpg}.$$.tmp.jpg"
        if vipsthumbnail "$src" --size "$res" --smartcrop centre -o "${tmp}[Q=94,strip]" >/dev/null 2>&1 && [[ -s "$tmp" ]]; then
            mv -f "$tmp" "$dst"
            printf '%s\n' "$dst"
            return 0
        fi
        rm -f "$tmp"
    fi
    printf '%s\n' "$src"
}

SCREEN_RES="$(get_screen_res)"

if [[ "$MODE" == "prewarm" ]]; then
    if [[ -f "$PINS_FILE" ]]; then
        while IFS= read -r wp; do
            [[ -f "$wp" ]] || continue
            ensure_screen_cache "$(realpath "$wp")" "$SCREEN_RES" >/dev/null &
        done < <(python3 -c '
import json, sys
try:
    d = json.load(open(sys.argv[1], encoding="utf-8"))
    for v in (d.values() if isinstance(d, dict) else []):
        if isinstance(v, str) and v:
            print(v)
except Exception:
    pass
' "$PINS_FILE")
        wait
    fi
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

# Pick a choreographed 120fps swww transition (per-theme 3-style pool on theme switch, 8-style rotating deck on picker)
TX_STATE_FILE="$THEMES_DIR/.wall_tx_idx"
TX_KEY="picker"
if [[ "$MODE" == "theme-apply" && -n "$PIN_THEME" ]]; then
    TX_KEY="theme:$PIN_THEME"
elif [[ "$MODE" == "pin" && -n "$PIN_THEME" ]]; then
    TX_KEY="picker"
fi

mapfile -t SWWW_TX_ARGS < <(python3 - "$TX_STATE_FILE" "$TX_KEY" <<'PY'
import json, os, sys

state_path, key = sys.argv[1:3]

THEME_POOLS = {
    "sumi-ink": [
        ["--transition-type", "wipe",  "--transition-angle", "30",  "--transition-duration", "0.68", "--transition-bezier", "0.14,1,0.28,1"],
        ["--transition-type", "wipe",  "--transition-angle", "210", "--transition-duration", "0.68", "--transition-bezier", "0.14,1,0.28,1"],
        ["--transition-type", "outer", "--transition-pos", "center", "--transition-duration", "0.72", "--transition-bezier", "0.16,1,0.3,1"],
    ],
    "monolith": [
        ["--transition-type", "left",  "--transition-duration", "0.70", "--transition-bezier", "0.22,1,0.36,1"],
        ["--transition-type", "right", "--transition-duration", "0.70", "--transition-bezier", "0.22,1,0.36,1"],
        ["--transition-type", "fade",  "--transition-duration", "0.75", "--transition-bezier", "0.22,1,0.36,1"],
    ],
    "kintsugi": [
        ["--transition-type", "grow",  "--transition-pos", "center", "--transition-duration", "0.78", "--transition-bezier", "0.16,1,0.3,1"],
        ["--transition-type", "wave",  "--transition-angle", "35", "--transition-wave", "28,16", "--transition-duration", "0.82", "--transition-bezier", "0.18,1,0.32,1"],
        ["--transition-type", "outer", "--transition-pos", "center", "--transition-duration", "0.76", "--transition-bezier", "0.16,1,0.3,1"],
    ],
    "nordic": [
        ["--transition-type", "top",   "--transition-duration", "0.74", "--transition-bezier", "0.18,1,0.32,1"],
        ["--transition-type", "wave",  "--transition-angle", "115", "--transition-wave", "36,14", "--transition-duration", "0.82", "--transition-bezier", "0.18,1,0.32,1"],
        ["--transition-type", "wipe",  "--transition-angle", "75",  "--transition-duration", "0.72", "--transition-bezier", "0.18,1,0.32,1"],
    ],
    "matcha": [
        ["--transition-type", "wave",  "--transition-angle", "45",  "--transition-wave", "32,18", "--transition-duration", "0.82", "--transition-bezier", "0.16,1,0.3,1"],
        ["--transition-type", "grow",  "--transition-pos", "bottom-left", "--transition-duration", "0.78", "--transition-bezier", "0.16,1,0.3,1"],
        ["--transition-type", "wipe",  "--transition-angle", "135", "--transition-duration", "0.74", "--transition-bezier", "0.16,1,0.3,1"],
    ],
    "terracotta": [
        ["--transition-type", "left",  "--transition-duration", "0.72", "--transition-bezier", "0.16,1,0.3,1"],
        ["--transition-type", "grow",  "--transition-pos", "left", "--transition-duration", "0.78", "--transition-bezier", "0.16,1,0.3,1"],
        ["--transition-type", "wipe",  "--transition-angle", "165", "--transition-duration", "0.72", "--transition-bezier", "0.16,1,0.3,1"],
    ],
    "yozakura": [
        ["--transition-type", "wave",  "--transition-angle", "25", "--transition-wave", "24,22", "--transition-duration", "0.85", "--transition-bezier", "0.16,1,0.3,1"],
        ["--transition-type", "grow",  "--transition-pos", "top-right", "--transition-duration", "0.80", "--transition-bezier", "0.16,1,0.3,1"],
        ["--transition-type", "outer", "--transition-pos", "top-left", "--transition-duration", "0.78", "--transition-bezier", "0.16,1,0.3,1"],
    ],
    "saffron": [
        ["--transition-type", "top",   "--transition-duration", "0.72", "--transition-bezier", "0.16,1,0.3,1"],
        ["--transition-type", "grow",  "--transition-pos", "top", "--transition-duration", "0.76", "--transition-bezier", "0.16,1,0.3,1"],
        ["--transition-type", "wipe",  "--transition-angle", "60", "--transition-duration", "0.74", "--transition-bezier", "0.16,1,0.3,1"],
    ],
}

PICKER_POOL = [
    ["--transition-type", "grow",  "--transition-pos", "center",      "--transition-duration", "0.72", "--transition-bezier", "0.16,1,0.3,1"],
    ["--transition-type", "wave",  "--transition-angle", "35",  "--transition-wave", "30,18", "--transition-duration", "0.82", "--transition-bezier", "0.18,1,0.32,1"],
    ["--transition-type", "wipe",  "--transition-angle", "45",        "--transition-duration", "0.70", "--transition-bezier", "0.16,1,0.3,1"],
    ["--transition-type", "outer", "--transition-pos", "center",      "--transition-duration", "0.74", "--transition-bezier", "0.16,1,0.3,1"],
    ["--transition-type", "grow",  "--transition-pos", "top-right",   "--transition-duration", "0.76", "--transition-bezier", "0.16,1,0.3,1"],
    ["--transition-type", "wave",  "--transition-angle", "145", "--transition-wave", "26,16", "--transition-duration", "0.82", "--transition-bezier", "0.18,1,0.32,1"],
    ["--transition-type", "wipe",  "--transition-angle", "135",       "--transition-duration", "0.70", "--transition-bezier", "0.16,1,0.3,1"],
    ["--transition-type", "grow",  "--transition-pos", "bottom-left", "--transition-duration", "0.76", "--transition-bezier", "0.16,1,0.3,1"],
]

if key.startswith("theme:"):
    pool = THEME_POOLS.get(key.split(":", 1)[1], PICKER_POOL)
else:
    pool = PICKER_POOL

state = {}
if os.path.isfile(state_path):
    try:
        loaded = json.load(open(state_path, encoding="utf-8"))
        if isinstance(loaded, dict):
            state = loaded
    except Exception:
        state = {}

idx = int(state.get(key, 0)) % len(pool)
chosen = pool[idx]
state[key] = (idx + 1) % len(pool)

try:
    os.makedirs(os.path.dirname(state_path), exist_ok=True)
    tmp = state_path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(state, f)
    os.replace(tmp, state_path)
except Exception:
    pass

for arg in chosen:
    print(arg)
PY
)

APPLY_WALL="$(ensure_screen_cache "$WALL" "$SCREEN_RES")"

swww img "$APPLY_WALL" \
    "${SWWW_TX_ARGS[@]}" \
    --transition-fps 120 \
    --filter Bilinear \
    --resize crop

if [[ -x "$HOME/.config/personal_scripts/lock-apply.sh" ]]; then
    "$HOME/.config/personal_scripts/lock-apply.sh" --sync >/dev/null 2>&1 &
fi
