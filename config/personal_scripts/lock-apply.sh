#!/usr/bin/env bash
# Hyprlock Layout Preset Generator & Switcher (Hyprlock v0.9.7+)
# Applies either the active theme's native hyprlock.conf ("auto") or one of
# 8 disciplined dark-native OLED lockscreen architectures pigmented to the active theme.
#
# Presets:
#   auto      — Theme's native hyprlock.conf
#   horizon   — Unobstructed live wallpaper + bottom-left Inter Medium type & glass pill
#   atelier   — 68/32 split: live wallpaper left + right-aligned obsidian column with ExtraBold stacked time
#   gallery   — Centered obsidian folio with true 4:5 cropped live wallpaper print + Inter SemiBold
#   monument  — Monumental 176px Inter ExtraBold centerpiece over dimmed wallpaper + floating pill
#   editorial — Inter SemiBold top-left + diagonal bottom-right passphrase across calm negative space
#   medallion — True 1:1 circular live wallpaper disc + Inter Medium clock & pill
#   sumi      — Japanese washi layout: quiet right kanji seal + left-aligned JetBrainsMono SemiBold stack
#   monolith  — Centered dark-native obsidian glass monolith card with JetBrainsMono SemiBold clock
#
# Usage:
#   lock-apply.sh <style-id> [theme-id]
#   lock-apply.sh --sync [theme-id]
#   lock-apply.sh --current

set -euo pipefail

THEMES_DIR="$HOME/.config/hypr-themes"
STYLE_FILE="$THEMES_DIR/lock_style"
CURRENT_THEME_FILE="$THEMES_DIR/current"
GEN_CONF="$THEMES_DIR/hyprlock_generated.conf"
TARGET_LINK="$HOME/.config/hypr/hyprlock.conf"
WALL_LINK="$HOME/.config/hypr/current_wallpaper"

ART_SQUARE="$THEMES_DIR/lock_art_square.jpg"
ART_PORTRAIT="$THEMES_DIR/lock_art_portrait.jpg"
ART_STAMP="$THEMES_DIR/.lock_art_src"

VALID_STYLES=(auto horizon atelier gallery monument editorial medallion sumi monolith)

is_valid_style() {
    local s="$1" item
    for item in "${VALID_STYLES[@]}"; do
        [[ "$item" == "$s" ]] && return 0
    done
    return 1
}

get_theme() {
    if [[ -n "${1:-}" ]]; then
        echo "$1"
    elif [[ -f "$CURRENT_THEME_FILE" ]]; then
        tr -d '[:space:]' < "$CURRENT_THEME_FILE"
    else
        echo "sumi-ink"
    fi
}

get_style() {
    if [[ -f "$STYLE_FILE" ]]; then
        local s
        s="$(tr -d '[:space:]' < "$STYLE_FILE")"
        if is_valid_style "$s"; then
            echo "$s"
            return 0
        fi
    fi
    echo "auto"
}

get_wall_path() {
    if [[ -f "$WALL_LINK" ]]; then
        echo '$HOME/.config/hypr/current_wallpaper'
    else
        echo 'screenshot'
    fi
}

# Pre-crop live wallpaper into true 1:1 (640x640) and 4:5 (520x650) crops so
# Hyprlock's `image` widget never stretches/overflows 16:9 wallpapers.
ensure_cropped_art() {
    [[ -f "$WALL_LINK" ]] || return 0
    command -v magick >/dev/null 2>&1 || return 0

    local real_wall prev=""
    real_wall="$(realpath "$WALL_LINK" 2>/dev/null || echo "")"
    [[ -n "$real_wall" && -f "$real_wall" ]] || return 0

    [[ -f "$ART_STAMP" ]] && prev="$(tr -d '\r\n' < "$ART_STAMP")"
    if [[ "$prev" == "$real_wall" && -s "$ART_SQUARE" && -s "$ART_PORTRAIT" ]]; then
        return 0
    fi

    mkdir -p "$THEMES_DIR"
    magick "$real_wall" -auto-orient -gravity center -resize 640x640^ -extent 640x640 -quality 90 "$ART_SQUARE" 2>/dev/null || true
    magick "$real_wall" -auto-orient -gravity center -resize 520x650^ -extent 520x650 -quality 90 "$ART_PORTRAIT" 2>/dev/null || true
    printf '%s\n' "$real_wall" > "$ART_STAMP"
}

load_palette() {
    local tid="$1"
    case "$tid" in
        monolith)
            P_NAME="Monolith"; P_JP="零"
            P_BG_RGB="9, 9, 11";       P_TONAL_RGB="22, 22, 27"
            P_ACCENT_HEX="f4f1ea";     P_ACCENT_RGB="244, 241, 234"
            P_ALT_RGB="182, 178, 170"
            P_FG_RGB="244, 241, 234";  P_MUTED_RGB="176, 172, 164"; P_DIM_HEX="88847c"; P_DIM_RGB="136, 132, 124"
            P_FAIL_HEX="dc2626";       P_FAIL_RGB="220, 38, 38"
            P_ROUND="12"
            ;;
        kintsugi)
            P_NAME="Velvet"; P_JP="紫"
            P_BG_RGB="11, 11, 15";     P_TONAL_RGB="22, 22, 31"
            P_ACCENT_HEX="9a8ec2";     P_ACCENT_RGB="154, 142, 194"
            P_ALT_RGB="198, 191, 222"
            P_FG_RGB="235, 233, 242";  P_MUTED_RGB="184, 178, 206"; P_DIM_HEX="898599"; P_DIM_RGB="137, 133, 153"
            P_FAIL_HEX="d9778b";       P_FAIL_RGB="217, 119, 139"
            P_ROUND="14"
            ;;
        nordic)
            P_NAME="Nordic"; P_JP="霜"
            P_BG_RGB="15, 19, 26";     P_TONAL_RGB="25, 34, 48"
            P_ACCENT_HEX="7aa2c4";     P_ACCENT_RGB="122, 162, 196"
            P_ALT_RGB="174, 203, 226"
            P_FG_RGB="229, 236, 244";  P_MUTED_RGB="186, 200, 214"; P_DIM_HEX="8696aa"; P_DIM_RGB="134, 150, 170"
            P_FAIL_HEX="d1777f";       P_FAIL_RGB="209, 119, 127"
            P_ROUND="12"
            ;;
        matcha)
            P_NAME="Matcha"; P_JP="茶"
            P_BG_RGB="9, 12, 10";      P_TONAL_RGB="20, 29, 22"
            P_ACCENT_HEX="a3c962";     P_ACCENT_RGB="163, 201, 98"
            P_ALT_RGB="205, 224, 160"
            P_FG_RGB="241, 239, 230";  P_MUTED_RGB="182, 190, 176"; P_DIM_HEX="7f8a7c"; P_DIM_RGB="127, 138, 124"
            P_FAIL_HEX="e06c65";       P_FAIL_RGB="224, 108, 101"
            P_ROUND="14"
            ;;
        terracotta)
            P_NAME="Terracotta"; P_JP="陶"
            P_BG_RGB="10, 8, 7";       P_TONAL_RGB="28, 21, 18"
            P_ACCENT_HEX="e05a33";     P_ACCENT_RGB="224, 90, 51"
            P_ALT_RGB="230, 194, 150"
            P_FG_RGB="245, 237, 228";  P_MUTED_RGB="194, 178, 164"; P_DIM_HEX="8c7b6e"; P_DIM_RGB="140, 123, 110"
            P_FAIL_HEX="e04840";       P_FAIL_RGB="224, 72, 64"
            P_ROUND="10"
            ;;
        yozakura)
            P_NAME="Yozakura"; P_JP="桜"
            P_BG_RGB="14, 11, 16";     P_TONAL_RGB="28, 21, 33"
            P_ACCENT_HEX="dfa3b7";     P_ACCENT_RGB="223, 163, 183"
            P_ALT_RGB="238, 218, 226"
            P_FG_RGB="245, 238, 242";  P_MUTED_RGB="198, 178, 190"; P_DIM_HEX="9a8290"; P_DIM_RGB="154, 130, 144"
            P_FAIL_HEX="d97a8c";       P_FAIL_RGB="217, 122, 140"
            P_ROUND="16"
            ;;
        saffron)
            P_NAME="Saffron"; P_JP="黄"
            P_BG_RGB="11, 10, 7";      P_TONAL_RGB="26, 23, 16"
            P_ACCENT_HEX="f4c430";     P_ACCENT_RGB="244, 196, 48"
            P_ALT_RGB="253, 230, 138"
            P_FG_RGB="247, 243, 230";  P_MUTED_RGB="200, 192, 172"; P_DIM_HEX="948c76"; P_DIM_RGB="148, 140, 118"
            P_FAIL_HEX="e06c5a";       P_FAIL_RGB="224, 108, 90"
            P_ROUND="12"
            ;;
        *)
            P_NAME="Sumi-Ink"; P_JP="墨"
            P_BG_RGB="7, 7, 10";       P_TONAL_RGB="19, 19, 25"
            P_ACCENT_HEX="dc2626";     P_ACCENT_RGB="220, 38, 38"
            P_ALT_RGB="236, 231, 223"
            P_FG_RGB="236, 231, 223";  P_MUTED_RGB="172, 166, 160"; P_DIM_HEX="88837e"; P_DIM_RGB="136, 131, 126"
            P_FAIL_HEX="dc2626";       P_FAIL_RGB="220, 38, 38"
            P_ROUND="6"
            ;;
    esac
}

write_preamble() {
    local style="$1"
    cat <<EOF
# Generated Hyprlock Configuration — Layout: ${style} · Theme: ${P_NAME} (${P_JP})

\$mono = JetBrainsMono Nerd Font
\$mono_semi = JetBrainsMono NF SemiBold
\$sans = Inter
\$disp_med = Inter 28pt Medium
\$disp_semi = Inter 28pt SemiBold
\$disp_bold = Inter 28pt ExtraBold
\$jp = Noto Sans CJK JP

general {
    hide_cursor = true
    ignore_empty_input = true
}

animations {
    enabled = true
    bezier = expoOut, 0.16, 1.0, 0.30, 1.0
    animation = fadeIn, 1, 3, expoOut
    animation = fadeOut, 1, 2, expoOut
    animation = inputFieldDots, 1, 2, expoOut
}
EOF
}

generate_layout() {
    local style="$1"
    local tid="$2"
    local wall
    wall="$(get_wall_path)"
    ensure_cropped_art
    load_palette "$tid"

    local art_sq='$HOME/.config/hypr-themes/lock_art_square.jpg'
    local art_pt='$HOME/.config/hypr-themes/lock_art_portrait.jpg'
    [[ -s "$ART_SQUARE" ]] || art_sq="$wall"
    [[ -s "$ART_PORTRAIT" ]] || art_pt="$wall"

    mkdir -p "$THEMES_DIR" "$(dirname "$TARGET_LINK")"

    {
        write_preamble "$style"

        case "$style" in
            # ==================================================================
            # 01. HORIZON — Crisp Live Wallpaper + Quiet Bottom-Left Editorial Stack
            # ==================================================================
            horizon)
                cat <<EOF

background {
    monitor =
    path = ${wall}
    blur_passes = 0
    contrast = 1.02
    brightness = 0.72
    vibrancy = 0.16
}

label {
    monitor =
    text = cmd[update:1000] date +"%H:%M"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 112
    font_family = \$disp_med
    shadow_passes = 2
    shadow_size = 14
    shadow_color = rgba(${P_BG_RGB}, 0.80)
    position = 88, 176
    halign = left
    valign = bottom
    zindex = 2
}

label {
    monitor =
    text = cmd[update:60000] date +"%A, %d %B"
    color = rgba(${P_FG_RGB}, 0.86)
    font_size = 16
    font_family = \$sans
    shadow_passes = 2
    shadow_size = 8
    shadow_color = rgba(${P_BG_RGB}, 0.82)
    position = 94, 146
    halign = left
    valign = bottom
    zindex = 2
}

input-field {
    monitor =
    size = 280, 44
    outline_thickness = 1
    inner_color = rgba(${P_BG_RGB}, 0.82)
    outer_color = rgba(${P_FG_RGB}, 0.22)
    check_color = rgba(${P_ACCENT_RGB}, 0.92)
    fail_color = rgba(${P_FAIL_RGB}, 0.95)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = 22
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.24
    dots_spacing = 0.36
    dots_center = false
    position = 88, 76
    halign = left
    valign = bottom
    zindex = 3
}

label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_FG_RGB}, 0.90)
    font_size = 13
    font_family = \$sans
    shadow_passes = 2
    shadow_size = 8
    shadow_color = rgba(${P_BG_RGB}, 0.82)
    position = -88, 102
    halign = right
    valign = bottom
    zindex = 2
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap%  \$st" || echo ""'
    color = rgba(${P_MUTED_RGB}, 0.86)
    font_size = 12
    font_family = \$mono
    shadow_passes = 1
    shadow_size = 6
    shadow_color = rgba(${P_BG_RGB}, 0.80)
    position = -88, 76
    halign = right
    valign = bottom
    zindex = 2
}
EOF
                ;;

            # ==================================================================
            # 02. ATELIER — 68/32 Split: Live Wallpaper Left + Right Obsidian Studio Column
            # Every text & control shares ONE strict right-aligned edge (-96px)
            # ==================================================================
            atelier)
                cat <<EOF

background {
    monitor =
    path = ${wall}
    blur_passes = 0
    contrast = 1.02
    brightness = 0.84
    vibrancy = 0.14
}

# Full-height opaque obsidian studio column on the right (100% viewport height)
shape {
    monitor =
    size = 540, 100%
    color = rgba(${P_BG_RGB}, 0.96)
    border_size = 0
    rounding = 0
    position = 0, 0
    halign = right
    valign = center
    zindex = 1
}

# Crisp 1px vertical hairline separating wallpaper and studio column
shape {
    monitor =
    size = 1, 100%
    color = rgba(${P_FG_RGB}, 0.12)
    border_size = 0
    rounding = 0
    position = -540, 0
    halign = right
    valign = center
    zindex = 2
}

# Quiet top-right theme seal
label {
    monitor =
    text = ${P_JP}
    color = rgba(${P_ACCENT_RGB}, 0.88)
    font_size = 20
    font_family = \$jp
    position = -96, -76
    halign = right
    valign = top
    zindex = 2
}

# Clean stacked hours & minutes (142px vertical separation -> zero overlap)
label {
    monitor =
    text = cmd[update:1000] date +"%H"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 118
    font_family = \$disp_bold
    position = -92, 174
    halign = right
    valign = center
    zindex = 2
}

label {
    monitor =
    text = cmd[update:1000] date +"%M"
    color = rgba(${P_ACCENT_RGB}, 0.98)
    font_size = 118
    font_family = \$disp_bold
    position = -92, 32
    halign = right
    valign = center
    zindex = 2
}

label {
    monitor =
    text = cmd[update:60000] date +"%A, %d %B"
    color = rgba(${P_MUTED_RGB}, 0.92)
    font_size = 15
    font_family = \$sans
    position = -96, -66
    halign = right
    valign = center
    zindex = 2
}

input-field {
    monitor =
    size = 348, 46
    outline_thickness = 1
    inner_color = rgba(${P_TONAL_RGB}, 0.98)
    outer_color = rgba(${P_FG_RGB}, 0.16)
    check_color = rgba(${P_ACCENT_RGB}, 0.94)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.24
    dots_spacing = 0.36
    dots_center = false
    position = -96, -138
    halign = right
    valign = center
    zindex = 3
}

label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.92)
    font_size = 13
    font_family = \$sans
    position = -96, 86
    halign = right
    valign = bottom
    zindex = 2
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap%  \$st" || echo ""'
    color = rgba(${P_DIM_RGB}, 0.90)
    font_size = 12
    font_family = \$mono
    position = -96, 56
    halign = right
    valign = bottom
    zindex = 2
}
EOF
                ;;

            # ==================================================================
            # 03. GALLERY — Centered Obsidian Folio + True 4:5 Portrait Art Print
            # ==================================================================
            gallery)
                cat <<EOF

background {
    monitor =
    path = screenshot
    blur_passes = 4
    blur_size = 9
    noise = 0.010
    contrast = 0.96
    brightness = 0.22
    vibrancy = 0.12
}

# Centered pigmented obsidian folio (border only, no competing glow)
shape {
    monitor =
    size = 740, 420
    color = rgba(${P_BG_RGB}, 0.96)
    border_size = 1
    border_color = rgba(${P_FG_RGB}, 0.10)
    rounding = $(( P_ROUND + 8 ))
    position = 0, 0
    halign = center
    valign = center
    zindex = 1
}

# Hyprlock `image.size` scales the SHORTER side: on a 520x650 (4:5) crop,
# size=290 renders exact 290x362.5px -> 28.5px top/bottom & 28px left inset inside 740x420 folio.
image {
    monitor =
    path = ${art_pt}
    size = 290
    rounding = ${P_ROUND}
    border_size = 1
    border_color = rgba(${P_FG_RGB}, 0.12)
    position = -197, 0
    halign = center
    valign = center
    zindex = 2
}

# Right pane spans -52..+370 (422px wide) -> exact center x=+159
label {
    monitor =
    text = cmd[update:1000] date +"%H:%M"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 76
    font_family = \$disp_semi
    position = 159, 76
    halign = center
    valign = center
    zindex = 2
}

label {
    monitor =
    text = cmd[update:60000] date +"%A, %d %B"
    color = rgba(${P_MUTED_RGB}, 0.92)
    font_size = 14
    font_family = \$sans
    position = 159, 4
    halign = center
    valign = center
    zindex = 2
}

input-field {
    monitor =
    size = 276, 44
    outline_thickness = 1
    inner_color = rgba(${P_TONAL_RGB}, 0.98)
    outer_color = rgba(${P_ACCENT_RGB}, 0.50)
    check_color = rgba(${P_ALT_RGB}, 0.95)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.24
    dots_spacing = 0.36
    dots_center = true
    position = 159, -68
    halign = center
    valign = center
    zindex = 3
}

label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.90)
    font_size = 12
    font_family = \$sans
    position = 159, -132
    halign = center
    valign = center
    zindex = 2
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap%  \$st" || echo ""'
    color = rgba(${P_DIM_RGB}, 0.88)
    font_size = 11
    font_family = \$mono
    position = 0, 36
    halign = center
    valign = bottom
    zindex = 2
}
EOF
                ;;

            # ==================================================================
            # 04. MONUMENT — Oversized 176px Inter ExtraBold Centerpiece
            # ==================================================================
            monument)
                cat <<EOF

background {
    monitor =
    path = ${wall}
    blur_passes = 2
    blur_size = 4
    noise = 0.010
    contrast = 1.03
    brightness = 0.42
    vibrancy = 0.14
}

label {
    monitor =
    text = cmd[update:60000] date +"%A, %d %B"
    color = rgba(${P_FG_RGB}, 0.84)
    font_size = 17
    font_family = \$sans
    shadow_passes = 2
    shadow_size = 8
    shadow_color = rgba(${P_BG_RGB}, 0.72)
    position = 0, 268
    halign = center
    valign = center
    zindex = 2
}

label {
    monitor =
    text = cmd[update:1000] date +"%H:%M"
    color = rgba(${P_FG_RGB}, 0.96)
    font_size = 176
    font_family = \$disp_bold
    shadow_passes = 2
    shadow_size = 18
    shadow_color = rgba(${P_BG_RGB}, 0.72)
    position = 0, 126
    halign = center
    valign = center
    zindex = 2
}

input-field {
    monitor =
    size = 264, 44
    outline_thickness = 1
    inner_color = rgba(${P_BG_RGB}, 0.78)
    outer_color = rgba(${P_FG_RGB}, 0.22)
    check_color = rgba(${P_ACCENT_RGB}, 0.94)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = 22
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.24
    dots_spacing = 0.36
    dots_center = true
    position = 0, -148
    halign = center
    valign = center
    zindex = 3
}

label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_FG_RGB}, 0.86)
    font_size = 13
    font_family = \$sans
    position = 0, 68
    halign = center
    valign = bottom
    zindex = 2
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap%  \$st" || echo ""'
    color = rgba(${P_MUTED_RGB}, 0.82)
    font_size = 11
    font_family = \$mono
    position = 0, 38
    halign = center
    valign = bottom
    zindex = 2
}
EOF
                ;;

            # ==================================================================
            # 05. EDITORIAL — Inter SemiBold Top-Left + Diagonal Bottom-Right Input
            # ==================================================================
            editorial)
                cat <<EOF

background {
    monitor =
    path = screenshot
    blur_passes = 3
    blur_size = 7
    noise = 0.012
    contrast = 0.98
    brightness = 0.28
    vibrancy = 0.12
}

label {
    monitor =
    text = cmd[update:1000] date +"%H:%M"
    color = rgba(${P_FG_RGB}, 0.97)
    font_size = 124
    font_family = \$disp_semi
    position = 112, -88
    halign = left
    valign = top
    zindex = 2
}

shape {
    monitor =
    size = 160, 1
    color = rgba(${P_ACCENT_RGB}, 0.72)
    rounding = 0
    position = 116, -264
    halign = left
    valign = top
    zindex = 2
}

label {
    monitor =
    text = cmd[update:60000] date +"%A, %d %B %Y"
    color = rgba(${P_MUTED_RGB}, 0.92)
    font_size = 15
    font_family = \$sans
    position = 116, -284
    halign = left
    valign = top
    zindex = 2
}

input-field {
    monitor =
    size = 304, 46
    outline_thickness = 1
    inner_color = rgba(${P_BG_RGB}, 0.90)
    outer_color = rgba(${P_ACCENT_RGB}, 0.54)
    check_color = rgba(${P_ALT_RGB}, 0.95)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.24
    dots_spacing = 0.36
    dots_center = false
    position = -112, 118
    halign = right
    valign = bottom
    zindex = 3
}

label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.90)
    font_size = 13
    font_family = \$sans
    position = -112, 74
    halign = right
    valign = bottom
    zindex = 2
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap%  \$st" || echo ""'
    color = rgba(${P_DIM_RGB}, 0.90)
    font_size = 12
    font_family = \$mono
    position = 116, 74
    halign = left
    valign = bottom
    zindex = 2
}
EOF
                ;;

            # ==================================================================
            # 06. MEDALLION — True 1:1 Circular Live Wallpaper Disc + Clean Light Stack
            # ==================================================================
            medallion)
                cat <<EOF

background {
    monitor =
    path = screenshot
    blur_passes = 4
    blur_size = 9
    noise = 0.011
    contrast = 0.96
    brightness = 0.24
    vibrancy = 0.14
}

# True 640x640 square crop -> rounding = -1 renders an exact 184x184px circle
image {
    monitor =
    path = ${art_sq}
    size = 184
    rounding = -1
    border_size = 2
    border_color = rgba(${P_ACCENT_RGB}, 0.65)
    position = 0, 174
    halign = center
    valign = center
    zindex = 2
}

label {
    monitor =
    text = cmd[update:1000] date +"%H:%M"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 84
    font_family = \$disp_med
    position = 0, 12
    halign = center
    valign = center
    zindex = 2
}

label {
    monitor =
    text = cmd[update:60000] date +"%A, %d %B"
    color = rgba(${P_MUTED_RGB}, 0.90)
    font_size = 14
    font_family = \$sans
    position = 0, -54
    halign = center
    valign = center
    zindex = 2
}

input-field {
    monitor =
    size = 276, 44
    outline_thickness = 1
    inner_color = rgba(${P_BG_RGB}, 0.90)
    outer_color = rgba(${P_FG_RGB}, 0.18)
    check_color = rgba(${P_ACCENT_RGB}, 0.94)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = 22
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.24
    dots_spacing = 0.36
    dots_center = true
    position = 0, -124
    halign = center
    valign = center
    zindex = 3
}

label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.90)
    font_size = 13
    font_family = \$sans
    position = 0, 66
    halign = center
    valign = bottom
    zindex = 2
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap%  \$st" || echo ""'
    color = rgba(${P_DIM_RGB}, 0.88)
    font_size = 11
    font_family = \$mono
    position = 0, 36
    halign = center
    valign = bottom
    zindex = 2
}
EOF
                ;;

            # ==================================================================
            # 07. SUMI — Japanese Washi Balance: Quiet Right Kanji + Left-Aligned Stack
            # ==================================================================
            sumi)
                cat <<EOF

background {
    monitor =
    path = ${wall}
    blur_passes = 3
    blur_size = 6
    noise = 0.012
    contrast = 0.98
    brightness = 0.26
    vibrancy = 0.12
}

# Quiet monumental theme kanji anchored right (never collides with left stack)
label {
    monitor =
    text = ${P_JP}
    color = rgba(${P_ACCENT_RGB}, 0.11)
    font_size = 300
    font_family = \$jp
    position = -140, 0
    halign = right
    valign = center
    zindex = 1
}

# Strict left-aligned editorial stack at x=128
label {
    monitor =
    text = cmd[update:1000] date +"%H<span foreground='##${P_ACCENT_HEX}'>:</span>%M"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 104
    font_family = \$mono_semi
    position = 128, 102
    halign = left
    valign = center
    zindex = 2
}

label {
    monitor =
    text = cmd[update:60000] date +"%A, %d %B %Y"
    color = rgba(${P_MUTED_RGB}, 0.92)
    font_size = 15
    font_family = \$sans
    position = 132, 16
    halign = left
    valign = center
    zindex = 2
}

input-field {
    monitor =
    size = 308, 46
    outline_thickness = 1
    inner_color = rgba(${P_BG_RGB}, 0.92)
    outer_color = rgba(${P_ACCENT_RGB}, 0.56)
    check_color = rgba(${P_ALT_RGB}, 0.95)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.24
    dots_spacing = 0.36
    dots_center = false
    position = 128, -62
    halign = left
    valign = center
    zindex = 3
}

label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.90)
    font_size = 13
    font_family = \$sans
    position = 132, -124
    halign = left
    valign = center
    zindex = 2
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap%  \$st" || echo ""'
    color = rgba(${P_DIM_RGB}, 0.88)
    font_size = 11
    font_family = \$mono
    position = 132, 48
    halign = left
    valign = bottom
    zindex = 2
}
EOF
                ;;

            # ==================================================================
            # 08. MONOLITH — Pure Sculpted Obsidian Glass Card on Deep OLED Canvas
            # ==================================================================
            monolith)
                cat <<EOF

background {
    monitor =
    path = screenshot
    blur_passes = 4
    blur_size = 10
    noise = 0.010
    contrast = 0.98
    brightness = 0.16
    vibrancy = 0.08
}

shape {
    monitor =
    size = 384, 326
    color = rgba(${P_BG_RGB}, 0.96)
    border_size = 1
    border_color = rgba(${P_FG_RGB}, 0.10)
    rounding = $(( P_ROUND + 8 ))
    position = 0, 0
    halign = center
    valign = center
    zindex = 1
}

label {
    monitor =
    text = ${P_JP}
    color = rgba(${P_ACCENT_RGB}, 0.88)
    font_size = 18
    font_family = \$jp
    position = 0, 114
    halign = center
    valign = center
    zindex = 2
}

label {
    monitor =
    text = cmd[update:1000] date +"%H:%M"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 72
    font_family = \$mono_semi
    position = 0, 42
    halign = center
    valign = center
    zindex = 2
}

label {
    monitor =
    text = cmd[update:60000] date +"%A, %d %B"
    color = rgba(${P_MUTED_RGB}, 0.90)
    font_size = 13
    font_family = \$sans
    position = 0, -22
    halign = center
    valign = center
    zindex = 2
}

input-field {
    monitor =
    size = 304, 46
    outline_thickness = 1
    inner_color = rgba(${P_TONAL_RGB}, 0.98)
    outer_color = rgba(${P_ACCENT_RGB}, 0.50)
    check_color = rgba(${P_ALT_RGB}, 0.95)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.24
    dots_spacing = 0.36
    dots_center = true
    position = 0, -90
    halign = center
    valign = center
    zindex = 3
}

label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.90)
    font_size = 13
    font_family = \$sans
    position = 0, 62
    halign = center
    valign = bottom
    zindex = 2
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap%  \$st" || echo ""'
    color = rgba(${P_DIM_RGB}, 0.88)
    font_size = 11
    font_family = \$mono
    position = 0, 32
    halign = center
    valign = bottom
    zindex = 2
}
EOF
                ;;
        esac
    } > "$GEN_CONF"

    ln -sfn "$GEN_CONF" "$TARGET_LINK"
}

apply_lock_style() {
    local style="$1"
    local tid="$2"
    if [[ "$style" == "auto" ]]; then
        local native="$THEMES_DIR/$tid/hyprlock.conf"
        if [[ -f "$native" ]]; then
            ln -sfn "$native" "$TARGET_LINK"
        fi
    else
        generate_layout "$style" "$tid"
    fi
}

cmd="${1:-}"
case "$cmd" in
    --current)
        get_style
        ;;
    --sync)
        tid="$(get_theme "${2:-}")"
        style="$(get_style)"
        apply_lock_style "$style" "$tid"
        ;;
    *)
        if [[ -z "$cmd" ]] || ! is_valid_style "$cmd"; then
            echo "Invalid lock style: ${cmd:-<empty>}. Valid: ${VALID_STYLES[*]}" >&2
            exit 1
        fi
        mkdir -p "$THEMES_DIR"
        printf '%s\n' "$cmd" > "$STYLE_FILE"
        tid="$(get_theme "${2:-}")"
        apply_lock_style "$cmd" "$tid"
        ;;
esac
