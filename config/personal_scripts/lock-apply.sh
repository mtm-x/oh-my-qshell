#!/usr/bin/env bash
# Hyprlock Layout Preset Generator & Switcher (Hyprlock v0.9.7+)
# Applies either the active theme's native hyprlock.conf ("auto") or one of
# 8 bespoke dark-native OLED lockscreen architectures pigmented to the active theme.
#
# Presets:
#   auto     — Theme's native hyprlock.conf
#   poster   — Crisp live wallpaper + monumental Anurati editorial day poster + bottom scrim
#   curtain  — 50/50 split: live wallpaper left + full-height obsidian studio panel right
#   folio    — Centered obsidian gallery card with framed wallpaper artwork + Georgia serif clock
#   kanji    — Monumental theme kanji watermark + 90-deg vertical date spine & accent rule
#   brutal   — Oversized Alfa Slab One Swiss poster typography + sharp diagonal bottom-right input
#   cinema   — Unobstructed widescreen live wallpaper framed by top & bottom obsidian letterbox bars
#   vinyl    — Centered circular live wallpaper orb + refined light sans clock & glass pill
#   terminal — Pure OLED sharp-framed auth console with mono clock & > prompt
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

VALID_STYLES=(auto poster curtain folio kanji brutal cinema vinyl terminal)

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

load_palette() {
    local tid="$1"
    case "$tid" in
        monolith)
            P_NAME="Monolith"; P_JP="零"
            P_BG_RGB="9, 9, 11";       P_TONAL_RGB="20, 20, 24"
            P_ACCENT_HEX="f4f1ea";     P_ACCENT_RGB="244, 241, 234"
            P_ALT_RGB="168, 164, 156"
            P_FG_RGB="244, 241, 234";  P_MUTED_RGB="182, 178, 170"; P_DIM_HEX="7a766e"; P_DIM_RGB="122, 118, 110"
            P_FAIL_HEX="dc2626";       P_FAIL_RGB="220, 38, 38"
            P_ROUND="12"
            ;;
        kintsugi)
            P_NAME="Velvet"; P_JP="紫"
            P_BG_RGB="11, 11, 15";     P_TONAL_RGB="20, 20, 28"
            P_ACCENT_HEX="9a8ec2";     P_ACCENT_RGB="154, 142, 194"
            P_ALT_RGB="192, 184, 216"
            P_FG_RGB="235, 233, 242";  P_MUTED_RGB="192, 184, 216"; P_DIM_HEX="7b788a"; P_DIM_RGB="123, 120, 138"
            P_FAIL_HEX="d9778b";       P_FAIL_RGB="217, 119, 139"
            P_ROUND="14"
            ;;
        nordic)
            P_NAME="Nordic"; P_JP="霜"
            P_BG_RGB="15, 19, 26";     P_TONAL_RGB="23, 32, 46"
            P_ACCENT_HEX="7aa2c4";     P_ACCENT_RGB="122, 162, 196"
            P_ALT_RGB="168, 199, 224"
            P_FG_RGB="229, 236, 244";  P_MUTED_RGB="207, 217, 229"; P_DIM_HEX="7b8a9c"; P_DIM_RGB="123, 138, 156"
            P_FAIL_HEX="d1777f";       P_FAIL_RGB="209, 119, 127"
            P_ROUND="12"
            ;;
        matcha)
            P_NAME="Matcha"; P_JP="茶"
            P_BG_RGB="9, 12, 10";      P_TONAL_RGB="19, 27, 21"
            P_ACCENT_HEX="a3c962";     P_ACCENT_RGB="163, 201, 98"
            P_ALT_RGB="205, 224, 160"
            P_FG_RGB="241, 239, 230";  P_MUTED_RGB="185, 192, 180"; P_DIM_HEX="6e786b"; P_DIM_RGB="110, 120, 107"
            P_FAIL_HEX="e06c65";       P_FAIL_RGB="224, 108, 101"
            P_ROUND="14"
            ;;
        terracotta)
            P_NAME="Terracotta"; P_JP="陶"
            P_BG_RGB="10, 8, 7";       P_TONAL_RGB="26, 20, 17"
            P_ACCENT_HEX="e05a33";     P_ACCENT_RGB="224, 90, 51"
            P_ALT_RGB="230, 194, 150"
            P_FG_RGB="245, 237, 228";  P_MUTED_RGB="191, 174, 160"; P_DIM_HEX="75665b"; P_DIM_RGB="117, 102, 91"
            P_FAIL_HEX="e04840";       P_FAIL_RGB="224, 72, 64"
            P_ROUND="10"
            ;;
        yozakura)
            P_NAME="Yozakura"; P_JP="桜"
            P_BG_RGB="14, 11, 16";     P_TONAL_RGB="26, 20, 30"
            P_ACCENT_HEX="dfa3b7";     P_ACCENT_RGB="223, 163, 183"
            P_ALT_RGB="245, 238, 242"
            P_FG_RGB="245, 238, 242";  P_MUTED_RGB="199, 179, 190"; P_DIM_HEX="8e7684"; P_DIM_RGB="142, 118, 132"
            P_FAIL_HEX="d97a8c";       P_FAIL_RGB="217, 122, 140"
            P_ROUND="16"
            ;;
        saffron)
            P_NAME="Saffron"; P_JP="黄"
            P_BG_RGB="11, 10, 7";      P_TONAL_RGB="23, 21, 15"
            P_ACCENT_HEX="f4c430";     P_ACCENT_RGB="244, 196, 48"
            P_ALT_RGB="253, 230, 138"
            P_FG_RGB="247, 243, 230";  P_MUTED_RGB="201, 193, 173"; P_DIM_HEX="827a66"; P_DIM_RGB="130, 122, 102"
            P_FAIL_HEX="e06c5a";       P_FAIL_RGB="224, 108, 90"
            P_ROUND="12"
            ;;
        *)
            P_NAME="Sumi-Ink"; P_JP="墨"
            P_BG_RGB="7, 7, 10";       P_TONAL_RGB="17, 17, 22"
            P_ACCENT_HEX="dc2626";     P_ACCENT_RGB="220, 38, 38"
            P_ALT_RGB="236, 231, 223"
            P_FG_RGB="236, 231, 223";  P_MUTED_RGB="168, 162, 158"; P_DIM_HEX="7a7572"; P_DIM_RGB="122, 117, 114"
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
\$sans = Inter
\$plex = IBM Plex Sans
\$plexLight = IBM Plex Sans Light
\$firaBold = Fira Sans ExtraBold
\$serif = Georgia
\$slab = Alfa Slab One
\$anurati = Anurati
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
    load_palette "$tid"

    mkdir -p "$THEMES_DIR" "$(dirname "$TARGET_LINK")"

    {
        write_preamble "$style"

        case "$style" in
            # ==================================================================
            # 01. POSTER — Crisp Live Wallpaper + Monumental Anurati Day Poster
            # ==================================================================
            poster)
                cat <<EOF

background {
    monitor =
    path = ${wall}
    blur_passes = 0
    contrast = 1.02
    brightness = 0.68
    vibrancy = 0.18
}

# Bottom subtle dark obsidian scrim band for crisp legibility over bright wallpaper art
shape {
    monitor =
    size = 4000, 210
    color = rgba(${P_BG_RGB}, 0.72)
    border_size = 1
    border_color = rgba(${P_FG_RGB}, 0.08)
    rounding = 0
    position = 0, 0
    halign = center
    valign = bottom
    zindex = 1
}

# Monumental Anurati wide-tracked weekday title
label {
    monitor =
    text = cmd[update:60000] date +"%A" | tr '[:lower:]' '[:upper:]' | sed 's/./& /g; s/ $//'
    color = rgba(${P_FG_RGB}, 0.96)
    font_size = 64
    font_family = \$anurati
    shadow_passes = 2
    shadow_size = 12
    shadow_color = rgba(${P_BG_RGB}, 0.85)
    position = 0, 210
    halign = center
    valign = center
    zindex = 2
}

# Crisp accent hairline rule
shape {
    monitor =
    size = 140, 2
    color = rgba(${P_ACCENT_RGB}, 0.85)
    rounding = 1
    position = 0, 146
    halign = center
    valign = center
    zindex = 2
}

# Thin editorial date caption
label {
    monitor =
    text = cmd[update:60000] date +"%d  ·  %B  ·  %Y" | tr '[:lower:]' '[:upper:]'
    color = rgba(${P_ALT_RGB}, 0.92)
    font_size = 14
    font_family = \$plexLight
    shadow_passes = 2
    shadow_size = 6
    shadow_color = rgba(${P_BG_RGB}, 0.80)
    position = 0, 118
    halign = center
    valign = center
    zindex = 2
}

# Clean monumental time in bottom obsidian band (left)
label {
    monitor =
    text = cmd[update:1000] date +"%H<span foreground='##${P_ACCENT_HEX}'>:</span>%M"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 76
    font_family = \$plexLight
    position = 88, 62
    halign = left
    valign = bottom
    zindex = 2
}

# Pill passphrase input anchored center of bottom band
input-field {
    monitor =
    size = 304, 48
    outline_thickness = 1
    inner_color = rgba(${P_TONAL_RGB}, 0.95)
    outer_color = rgba(${P_ACCENT_RGB}, 0.62)
    check_color = rgba(${P_ALT_RGB}, 0.95)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = 99
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Unlock session</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.25
    dots_spacing = 0.36
    dots_center = true
    position = 0, 82
    halign = center
    valign = bottom
    zindex = 3
}

# Now playing & battery stacked right in bottom band
label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.94)
    font_size = 13
    font_family = \$sans
    position = -88, 108
    halign = right
    valign = bottom
    zindex = 2
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap% · \$st" || echo ""'
    color = rgba(${P_MUTED_RGB}, 0.85)
    font_size = 12
    font_family = \$mono
    position = -88, 76
    halign = right
    valign = bottom
    zindex = 2
}
EOF
                ;;

            # ==================================================================
            # 02. CURTAIN — 50/50 Asymmetric Live Wallpaper + Obsidian Studio Curtain
            # ==================================================================
            curtain)
                cat <<EOF

background {
    monitor =
    path = ${wall}
    blur_passes = 0
    contrast = 1.02
    brightness = 0.84
    vibrancy = 0.16
}

# Full-height opaque pigmented obsidian studio curtain anchored right
shape {
    monitor =
    size = 560, 2400
    color = rgba(${P_BG_RGB}, 0.96)
    border_size = 1
    border_color = rgba(${P_ACCENT_RGB}, 0.28)
    rounding = 0
    position = 0, 0
    halign = right
    valign = center
    zindex = 1
}

# Subtle monumental theme kanji watermark inside the obsidian curtain
label {
    monitor =
    text = ${P_JP}
    color = rgba(${P_ACCENT_RGB}, 0.08)
    font_size = 260
    font_family = \$jp
    position = -140, 220
    halign = right
    valign = center
    zindex = 2
}

# Vertical accent architectural pin on top-right
shape {
    monitor =
    size = 3, 44
    color = rgba(${P_ACCENT_RGB}, 0.92)
    rounding = 2
    position = -470, -84
    halign = right
    valign = top
    zindex = 3
}

label {
    monitor =
    text = ${P_NAME}  ·  ${P_JP}
    color = rgba(${P_MUTED_RGB}, 0.85)
    font_size = 13
    font_family = \$plex
    position = -336, -96
    halign = right
    valign = top
    zindex = 3
}

# Stacked monumental hours & minutes inside curtain
label {
    monitor =
    text = cmd[update:1000] date +"%H"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 136
    font_family = \$firaBold
    position = -290, 152
    halign = right
    valign = center
    zindex = 3
}

label {
    monitor =
    text = cmd[update:1000] date +"%M"
    color = rgba(${P_ACCENT_RGB}, 0.98)
    font_size = 136
    font_family = \$firaBold
    position = -290, 24
    halign = right
    valign = center
    zindex = 3
}

label {
    monitor =
    text = cmd[update:60000] date +"%A, %d %B %Y"
    color = rgba(${P_MUTED_RGB}, 0.92)
    font_size = 14
    font_family = \$plex
    position = -196, -74
    halign = right
    valign = center
    zindex = 3
}

# Tactile obsidian passphrase field with diamond dots
input-field {
    monitor =
    size = 360, 50
    outline_thickness = 1
    inner_color = rgba(${P_TONAL_RGB}, 0.98)
    outer_color = rgba(${P_ACCENT_RGB}, 0.56)
    check_color = rgba(${P_ALT_RGB}, 0.95)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$plex
    placeholder_text = <span foreground="##${P_DIM_HEX}">Passphrase · \$USER</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_text_format = ◆
    dots_size = 0.24
    dots_spacing = 0.42
    dots_center = false
    position = -100, -150
    halign = right
    valign = center
    zindex = 3
}

# Footer telemetry inside curtain
label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.92)
    font_size = 13
    font_family = \$sans
    position = -100, 82
    halign = right
    valign = bottom
    zindex = 3
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap% · \$st" || echo ""'
    color = rgba(${P_DIM_RGB}, 0.90)
    font_size = 11
    font_family = \$mono
    position = -100, 52
    halign = right
    valign = bottom
    zindex = 3
}
EOF
                ;;

            # ==================================================================
            # 03. FOLIO — Centered Obsidian Gallery Card + Framed Live Artwork
            # ==================================================================
            folio)
                cat <<EOF

background {
    monitor =
    path = screenshot
    blur_passes = 4
    blur_size = 8
    noise = 0.012
    contrast = 0.96
    brightness = 0.24
    vibrancy = 0.14
}

# Centered obsidian gallery folio card
shape {
    monitor =
    size = 780, 390
    color = rgba(${P_BG_RGB}, 0.95)
    border_size = 1
    border_color = rgba(${P_ACCENT_RGB}, 0.30)
    rounding = $(( P_ROUND + 10 ))
    shadow_passes = 2
    shadow_size = 28
    shadow_color = rgba(0, 0, 0, 0.80)
    position = 0, 0
    halign = center
    valign = center
    zindex = 1
}

# Framed live wallpaper art square on left half of the folio
image {
    monitor =
    path = ${wall}
    size = 316
    rounding = $(( P_ROUND + 2 ))
    border_size = 1
    border_color = rgba(${P_ACCENT_RGB}, 0.45)
    position = -194, 0
    halign = center
    valign = center
    zindex = 2
}

# Sculpted Georgia serif clock on right half
label {
    monitor =
    text = cmd[update:1000] date +"%H<span foreground='##${P_ACCENT_HEX}'>:</span>%M"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 82
    font_family = \$serif
    position = 172, 92
    halign = center
    valign = center
    zindex = 2
}

# Editorial date line
label {
    monitor =
    text = cmd[update:60000] date +"%A  ◆  %d %B"
    color = rgba(${P_ALT_RGB}, 0.90)
    font_size = 14
    font_family = \$plex
    position = 172, 16
    halign = center
    valign = center
    zindex = 2
}

# Subtle divider hairline inside right pane
shape {
    monitor =
    size = 288, 1
    color = rgba(${P_FG_RGB}, 0.12)
    rounding = 0
    position = 172, -14
    halign = center
    valign = center
    zindex = 2
}

# Integrated tonal password field on right pane
input-field {
    monitor =
    size = 304, 46
    outline_thickness = 1
    inner_color = rgba(${P_TONAL_RGB}, 0.98)
    outer_color = rgba(${P_ACCENT_RGB}, 0.56)
    check_color = rgba(${P_ALT_RGB}, 0.95)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$plex
    placeholder_text = <span foreground="##${P_DIM_HEX}">\$USER</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.24
    dots_spacing = 0.36
    dots_center = true
    position = 172, -68
    halign = center
    valign = center
    zindex = 3
}

# Now playing tucked neatly below input inside folio
label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.90)
    font_size = 12
    font_family = \$sans
    position = 172, -134
    halign = center
    valign = center
    zindex = 2
}

# Quiet battery line below folio
label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap% · \$st" || echo ""'
    color = rgba(${P_DIM_RGB}, 0.90)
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
            # 04. KANJI — Japanese Editorial Watermark + 90-Deg Vertical Spine
            # ==================================================================
            kanji)
                cat <<EOF

background {
    monitor =
    path = ${wall}
    blur_passes = 2
    blur_size = 5
    noise = 0.014
    contrast = 0.98
    brightness = 0.30
    vibrancy = 0.12
}

# Monumental centered kanji watermark behind the clock
label {
    monitor =
    text = ${P_JP}
    color = rgba(${P_ACCENT_RGB}, 0.14)
    font_size = 340
    font_family = \$jp
    position = 0, 40
    halign = center
    valign = center
    zindex = 1
}

# Left vertical architectural rule
shape {
    monitor =
    size = 2, 340
    color = rgba(${P_ACCENT_RGB}, 0.72)
    rounding = 1
    position = 86, 0
    halign = left
    valign = center
    zindex = 2
}

# 90-degree rotated vertical editorial date spine on left margin
label {
    monitor =
    text = cmd[update:60000] date +"%Y · %m · %d  —  %A" | tr '[:lower:]' '[:upper:]'
    color = rgba(${P_ALT_RGB}, 0.88)
    font_size = 13
    font_family = \$mono
    rotate = 90
    position = 112, 0
    halign = left
    valign = center
    zindex = 2
}

# Crisp centered clock layered cleanly over the kanji watermark
label {
    monitor =
    text = cmd[update:1000] date +"%H<span foreground='##${P_ACCENT_HEX}'>:</span>%M"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 118
    font_family = \$mono
    shadow_passes = 2
    shadow_size = 12
    shadow_color = rgba(${P_BG_RGB}, 0.85)
    position = 0, 86
    halign = center
    valign = center
    zindex = 3
}

# Seconds & weekday accent line
label {
    monitor =
    text = cmd[update:1000] date +"%S  ·  %d %B"
    color = rgba(${P_MUTED_RGB}, 0.90)
    font_size = 14
    font_family = \$plex
    position = 0, -4
    halign = center
    valign = center
    zindex = 3
}

# Sharp obsidian passphrase box
input-field {
    monitor =
    size = 296, 46
    outline_thickness = 1
    inner_color = rgba(${P_BG_RGB}, 0.92)
    outer_color = rgba(${P_ACCENT_RGB}, 0.62)
    check_color = rgba(${P_ALT_RGB}, 0.95)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$mono
    placeholder_text = <span foreground="##${P_DIM_HEX}">[ ${P_JP} ]  unlock</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_text_format = ✦
    dots_size = 0.24
    dots_spacing = 0.40
    dots_center = true
    position = 0, -96
    halign = center
    valign = center
    zindex = 3
}

label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.92)
    font_size = 13
    font_family = \$sans
    position = 0, 62
    halign = center
    valign = bottom
    zindex = 3
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap% · \$st" || echo ""'
    color = rgba(${P_DIM_RGB}, 0.88)
    font_size = 11
    font_family = \$mono
    position = 0, 32
    halign = center
    valign = bottom
    zindex = 3
}
EOF
                ;;

            # ==================================================================
            # 05. BRUTAL — Swiss Architectural Slab Poster (Alfa Slab One)
            # ==================================================================
            brutal)
                cat <<EOF

background {
    monitor =
    path = screenshot
    blur_passes = 3
    blur_size = 6
    noise = 0.015
    contrast = 1.06
    brightness = 0.26
    vibrancy = 0.10
}

# Oversized Swiss slab hours (top-left monumental anchor)
label {
    monitor =
    text = cmd[update:1000] date +"%H"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 174
    font_family = \$slab
    shadow_passes = 2
    shadow_size = 10
    shadow_color = rgba(${P_BG_RGB}, 0.82)
    position = 108, -72
    halign = left
    valign = top
    zindex = 2
}

# Oversized Swiss slab minutes in bold accent color
label {
    monitor =
    text = cmd[update:1000] date +"%M"
    color = rgba(${P_ACCENT_RGB}, 0.98)
    font_size = 174
    font_family = \$slab
    shadow_passes = 2
    shadow_size = 10
    shadow_color = rgba(${P_BG_RGB}, 0.82)
    position = 108, -238
    halign = left
    valign = top
    zindex = 2
}

# Bold 4px architectural horizontal rule
shape {
    monitor =
    size = 240, 4
    color = rgba(${P_ACCENT_RGB}, 0.94)
    rounding = 0
    position = 112, -456
    halign = left
    valign = top
    zindex = 2
}

# Bold Swiss uppercase date beneath rule
label {
    monitor =
    text = cmd[update:60000] date +"%A / %d %b %Y" | tr '[:lower:]' '[:upper:]'
    color = rgba(${P_MUTED_RGB}, 0.94)
    font_size = 16
    font_family = \$firaBold
    position = 112, -482
    halign = left
    valign = top
    zindex = 2
}

# Sharp brutalist passphrase input anchored diagonally bottom-right
input-field {
    monitor =
    size = 340, 52
    outline_thickness = 2
    inner_color = rgba(${P_BG_RGB}, 0.95)
    outer_color = rgba(${P_ACCENT_RGB}, 0.85)
    check_color = rgba(${P_ALT_RGB}, 0.98)
    fail_color = rgba(${P_FAIL_RGB}, 0.98)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = 4
    font_family = \$mono
    placeholder_text = <span foreground="##${P_DIM_HEX}">AUTH // \$USER</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_text_format = ■
    dots_size = 0.24
    dots_spacing = 0.42
    dots_center = false
    position = -108, 118
    halign = right
    valign = bottom
    zindex = 3
}

# Diagonal telemetry bottom-right + bottom-left
label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.92)
    font_size = 13
    font_family = \$sans
    position = -108, 72
    halign = right
    valign = bottom
    zindex = 2
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "BAT \$cap% // \$st" || echo ""'
    color = rgba(${P_DIM_RGB}, 0.92)
    font_size = 12
    font_family = \$mono
    position = 112, 72
    halign = left
    valign = bottom
    zindex = 2
}
EOF
                ;;

            # ==================================================================
            # 06. CINEMA — Widescreen Unobstructed Wallpaper + Top/Bottom Letterbox
            # ==================================================================
            cinema)
                cat <<EOF

background {
    monitor =
    path = ${wall}
    blur_passes = 0
    contrast = 1.03
    brightness = 0.82
    vibrancy = 0.16
}

# Top cinema obsidian letterbox bar
shape {
    monitor =
    size = 4000, 96
    color = rgba(${P_BG_RGB}, 0.98)
    border_size = 1
    border_color = rgba(${P_FG_RGB}, 0.10)
    rounding = 0
    position = 0, 0
    halign = center
    valign = top
    zindex = 1
}

# Bottom cinema obsidian letterbox bar
shape {
    monitor =
    size = 4000, 128
    color = rgba(${P_BG_RGB}, 0.98)
    border_size = 1
    border_color = rgba(${P_FG_RGB}, 0.10)
    rounding = 0
    position = 0, 0
    halign = center
    valign = bottom
    zindex = 1
}

# Top bar left: theme seal + session user
label {
    monitor =
    text = ${P_JP}   <span foreground='##${P_ACCENT_HEX}'>·</span>   \$USER
    color = rgba(${P_FG_RGB}, 0.92)
    font_size = 14
    font_family = \$mono
    position = 56, -38
    halign = left
    valign = top
    zindex = 2
}

# Top bar right: crisp date + battery
label {
    monitor =
    text = cmd[update:30000] sh -c 'd=\$(date +"%a %d %b %Y"); cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); [ -n "\$cap" ] && echo "\$d  ·  󰁹 \$cap%" || echo "\$d"'
    color = rgba(${P_MUTED_RGB}, 0.90)
    font_size = 13
    font_family = \$mono
    position = -56, -38
    halign = right
    valign = top
    zindex = 2
}

# Bottom bar left: live cinema timecode HH:MM:SS
label {
    monitor =
    text = cmd[update:1000] date +"%H<span foreground='##${P_ACCENT_HEX}'>:</span>%M<span foreground='##${P_DIM_HEX}'>:%S</span>"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 44
    font_family = \$mono
    position = 56, 36
    halign = left
    valign = bottom
    zindex = 2
}

# Bottom bar center: sleek capsule input with dash dots
input-field {
    monitor =
    size = 310, 44
    outline_thickness = 1
    inner_color = rgba(${P_TONAL_RGB}, 0.98)
    outer_color = rgba(${P_ACCENT_RGB}, 0.58)
    check_color = rgba(${P_ALT_RGB}, 0.95)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = 99
    font_family = \$mono
    placeholder_text = <span foreground="##${P_DIM_HEX}">password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_text_format = ━
    dots_size = 0.26
    dots_spacing = 0.40
    dots_center = true
    position = 0, 42
    halign = center
    valign = bottom
    zindex = 3
}

# Bottom bar right: live now playing
label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.92)
    font_size = 13
    font_family = \$sans
    position = -56, 52
    halign = right
    valign = bottom
    zindex = 2
}
EOF
                ;;

            # ==================================================================
            # 07. VINYL — Circular Live Wallpaper Art Orb + Light Editorial Glass
            # ==================================================================
            vinyl)
                cat <<EOF

background {
    monitor =
    path = screenshot
    blur_passes = 4
    blur_size = 8
    noise = 0.012
    contrast = 0.96
    brightness = 0.25
    vibrancy = 0.16
}

# Circular live wallpaper art orb (rounding = -1 for exact circle)
image {
    monitor =
    path = ${wall}
    size = 196
    rounding = -1
    border_size = 2
    border_color = rgba(${P_ACCENT_RGB}, 0.72)
    shadow_passes = 2
    shadow_size = 20
    shadow_color = rgba(0, 0, 0, 0.78)
    position = 0, 178
    halign = center
    valign = center
    zindex = 2
}

# Refined light sans clock beneath orb
label {
    monitor =
    text = cmd[update:1000] date +"%H<span foreground='##${P_ACCENT_HEX}'>:</span>%M"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 88
    font_family = \$plexLight
    shadow_passes = 2
    shadow_size = 8
    shadow_color = rgba(${P_BG_RGB}, 0.78)
    position = 0, 8
    halign = center
    valign = center
    zindex = 2
}

# Spaced Anurati weekday + date
label {
    monitor =
    text = cmd[update:60000] date +"%A  ·  %d %B" | tr '[:lower:]' '[:upper:]'
    color = rgba(${P_ALT_RGB}, 0.88)
    font_size = 14
    font_family = \$plex
    position = 0, -64
    halign = center
    valign = center
    zindex = 2
}

# Full-pill obsidian glass password input
input-field {
    monitor =
    size = 286, 46
    outline_thickness = 1
    inner_color = rgba(${P_BG_RGB}, 0.90)
    outer_color = rgba(${P_ACCENT_RGB}, 0.56)
    check_color = rgba(${P_ALT_RGB}, 0.95)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = 99
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.25
    dots_spacing = 0.36
    dots_center = true
    position = 0, -138
    halign = center
    valign = center
    zindex = 3
}

label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.92)
    font_size = 13
    font_family = \$sans
    position = 0, 62
    halign = center
    valign = bottom
    zindex = 2
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap% · \$st" || echo ""'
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

            # ==================================================================
            # 08. TERMINAL — Pure OLED Sharp-Framed Auth Console
            # ==================================================================
            terminal)
                cat <<EOF

background {
    monitor =
    path = screenshot
    blur_passes = 3
    blur_size = 6
    noise = 0.010
    contrast = 1.00
    brightness = 0.14
    vibrancy = 0.08
}

# Sharp OLED terminal window frame
shape {
    monitor =
    size = 540, 310
    color = rgba(${P_BG_RGB}, 0.97)
    border_size = 1
    border_color = rgba(${P_ACCENT_RGB}, 0.42)
    rounding = 6
    shadow_passes = 2
    shadow_size = 24
    shadow_color = rgba(0, 0, 0, 0.86)
    position = 0, 0
    halign = center
    valign = center
    zindex = 1
}

# Top 2px accent rule across terminal frame header
shape {
    monitor =
    size = 540, 2
    color = rgba(${P_ACCENT_RGB}, 0.90)
    rounding = 0
    position = 0, 154
    halign = center
    valign = center
    zindex = 2
}

# Console prompt header line
label {
    monitor =
    text = cmd[update:30000] sh -c 'u=\$(id -un); h=\$(uname -n); cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); b=""; [ -n "\$cap" ] && b="  ·  \${cap}%"; echo "[ ${P_JP} ]  \${u}@\${h}\${b}"'
    color = rgba(${P_MUTED_RGB}, 0.90)
    font_size = 12
    font_family = \$mono
    position = 0, 122
    halign = center
    valign = center
    zindex = 2
}

# Crisp monospaced live clock HH:MM:SS
label {
    monitor =
    text = cmd[update:1000] date +"%H<span foreground='##${P_ACCENT_HEX}'>:</span>%M<span foreground='##${P_DIM_HEX}'>:%S</span>"
    color = rgba(${P_FG_RGB}, 0.98)
    font_size = 64
    font_family = \$mono
    position = 0, 44
    halign = center
    valign = center
    zindex = 2
}

# ISO 8601 date & week number
label {
    monitor =
    text = cmd[update:60000] date +"%Y-%m-%d  ·  %a  ·  W%V"
    color = rgba(${P_DIM_RGB}, 0.95)
    font_size = 13
    font_family = \$mono
    position = 0, -16
    halign = center
    valign = center
    zindex = 2
}

# Terminal prompt password field
input-field {
    monitor =
    size = 440, 44
    outline_thickness = 1
    inner_color = rgba(${P_TONAL_RGB}, 0.98)
    outer_color = rgba(${P_ACCENT_RGB}, 0.62)
    check_color = rgba(${P_ALT_RGB}, 0.95)
    fail_color = rgba(${P_FAIL_RGB}, 0.98)
    font_color = rgb(${P_ACCENT_RGB})
    fade_on_empty = false
    rounding = 4
    font_family = \$mono
    placeholder_text = <span foreground="##${P_DIM_HEX}">&gt; authenticate_</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">! \$PAMFAIL</span>
    dots_text_format = ▪
    dots_size = 0.24
    dots_spacing = 0.36
    dots_center = false
    position = 0, -86
    halign = center
    valign = center
    zindex = 3
}

# Live now-playing quiet line below console
label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.88)
    font_size = 12
    font_family = \$mono
    position = 0, 38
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
