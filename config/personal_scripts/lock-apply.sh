#!/usr/bin/env bash
# Hyprlock Layout Preset Generator & Switcher
# Applies either the active theme's native hyprlock.conf ("auto") or one of
# 8 dark-native OLED layout presets dynamically pigmented with the active theme.
#
# Usage:
#   lock-apply.sh <style-id>            # Set & apply lock style (auto|center|stacked|studio|split|corner|card|serif|whisper)
#   lock-apply.sh --sync [theme-id]     # Re-apply persisted lock style for theme
#   lock-apply.sh --current             # Print persisted lock style

set -euo pipefail

THEMES_DIR="$HOME/.config/hypr-themes"
STYLE_FILE="$THEMES_DIR/lock_style"
CURRENT_THEME_FILE="$THEMES_DIR/current"
GEN_CONF="$THEMES_DIR/hyprlock_generated.conf"
TARGET_LINK="$HOME/.config/hypr/hyprlock.conf"

VALID_STYLES=(auto center stacked studio split corner card serif whisper)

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

write_header() {
    local style="$1"
    cat <<EOF
# Generated Hyprlock Configuration — Layout: ${style} · Theme: ${P_NAME} (${P_JP})

\$mono = JetBrainsMono Nerd Font
\$sans = Inter
\$serif = Georgia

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

background {
    monitor =
    path = screenshot
    blur_passes = 3
    blur_size = 6
    noise = 0.012
    contrast = 0.97
    brightness = 0.36
    vibrancy = 0.14
}
EOF
}

write_footer_telemetry() {
    local halign="${1:-center}"
    local xoff="${2:-0}"
    cat <<EOF

# NOW PLAYING (auto-hides when silent)
label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.90)
    font_size = 13
    font_family = \$sans
    position = ${xoff}, 62
    halign = ${halign}
    valign = bottom
}

# BATTERY
label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap% · \$st" || echo ""'
    color = rgba(${P_DIM_RGB}, 0.88)
    font_size = 11
    font_family = \$mono
    position = ${xoff}, 32
    halign = ${halign}
    valign = bottom
}
EOF
}

generate_layout() {
    local style="$1"
    local tid="$2"
    load_palette "$tid"

    mkdir -p "$THEMES_DIR" "$(dirname "$TARGET_LINK")"

    {
        write_header "$style"
        case "$style" in
            center)
                cat <<EOF

label {
    monitor =
    text = cmd[update:1000] date +"%H<span foreground='##${P_ACCENT_HEX}'>:</span>%M"
    color = rgba(${P_FG_RGB}, 0.96)
    font_size = 114
    font_family = \$mono
    shadow_passes = 2
    shadow_size = 8
    shadow_color = rgba(${P_BG_RGB}, 0.82)
    position = 0, 120
    halign = center
    valign = center
}

label {
    monitor =
    text = cmd[update:60000] date +"%A  ·  %d %B %Y"
    color = rgba(${P_MUTED_RGB}, 0.88)
    font_size = 14
    font_family = \$sans
    position = 0, 22
    halign = center
    valign = center
}

input-field {
    monitor =
    size = 290, 46
    outline_thickness = 1
    inner_color = rgba(${P_BG_RGB}, 0.90)
    outer_color = rgba(${P_ACCENT_RGB}, 0.56)
    check_color = rgba(${P_ALT_RGB}, 0.94)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.25
    dots_spacing = 0.35
    dots_center = true
    position = 0, -74
    halign = center
    valign = center
}
EOF
                write_footer_telemetry center 0
                ;;

            stacked)
                cat <<EOF

label {
    monitor =
    text = cmd[update:1000] date +"%H"
    color = rgba(${P_FG_RGB}, 0.97)
    font_size = 128
    font_family = \$mono
    shadow_passes = 2
    shadow_size = 10
    shadow_color = rgba(${P_BG_RGB}, 0.84)
    position = 0, 178
    halign = center
    valign = center
}

label {
    monitor =
    text = cmd[update:1000] date +"%M"
    color = rgba(${P_ACCENT_RGB}, 0.96)
    font_size = 128
    font_family = \$mono
    shadow_passes = 2
    shadow_size = 10
    shadow_color = rgba(${P_BG_RGB}, 0.84)
    position = 0, 56
    halign = center
    valign = center
}

shape {
    monitor =
    size = 72, 2
    color = rgba(${P_ACCENT_RGB}, 0.65)
    rounding = 1
    position = 0, -26
    halign = center
    valign = center
}

label {
    monitor =
    text = cmd[update:60000] date +"%a · %d %b"
    color = rgba(${P_MUTED_RGB}, 0.88)
    font_size = 13
    font_family = \$sans
    position = 0, -56
    halign = center
    valign = center
}

input-field {
    monitor =
    size = 264, 44
    outline_thickness = 1
    inner_color = rgba(${P_BG_RGB}, 0.90)
    outer_color = rgba(${P_ACCENT_RGB}, 0.45)
    check_color = rgba(${P_ALT_RGB}, 0.94)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Unlock</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.24
    dots_spacing = 0.36
    dots_center = true
    position = 0, -124
    halign = center
    valign = center
}
EOF
                write_footer_telemetry center 0
                ;;

            studio)
                cat <<EOF

shape {
    monitor =
    size = 3, 210
    color = rgba(${P_ACCENT_RGB}, 0.88)
    rounding = 2
    position = 112, 16
    halign = left
    valign = center
}

label {
    monitor =
    text = cmd[update:1000] date +"%H:%M"
    color = rgba(${P_FG_RGB}, 0.97)
    font_size = 108
    font_family = \$mono
    shadow_passes = 2
    shadow_size = 8
    shadow_color = rgba(${P_BG_RGB}, 0.80)
    position = 140, 68
    halign = left
    valign = center
}

label {
    monitor =
    text = cmd[update:60000] date +"%A, %d %B %Y"
    color = rgba(${P_MUTED_RGB}, 0.90)
    font_size = 15
    font_family = \$sans
    position = 144, -14
    halign = left
    valign = center
}

input-field {
    monitor =
    size = 296, 46
    outline_thickness = 1
    inner_color = rgba(${P_TONAL_RGB}, 0.92)
    outer_color = rgba(${P_ACCENT_RGB}, 0.56)
    check_color = rgba(${P_ALT_RGB}, 0.94)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Passphrase</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.24
    dots_spacing = 0.35
    dots_center = false
    position = 140, -78
    halign = left
    valign = center
}
EOF
                write_footer_telemetry left 140
                ;;

            split)
                cat <<EOF

label {
    monitor =
    text = cmd[update:1000] date +"%H<span foreground='##${P_ACCENT_HEX}'>:</span>%M"
    color = rgba(${P_FG_RGB}, 0.97)
    font_size = 122
    font_family = \$mono
    shadow_passes = 2
    shadow_size = 10
    shadow_color = rgba(${P_BG_RGB}, 0.80)
    position = 96, -84
    halign = left
    valign = top
}

label {
    monitor =
    text = cmd[update:60000] date +"%A  ·  %d %B %Y"
    color = rgba(${P_MUTED_RGB}, 0.88)
    font_size = 15
    font_family = \$sans
    position = 102, -230
    halign = left
    valign = top
}

input-field {
    monitor =
    size = 296, 46
    outline_thickness = 1
    inner_color = rgba(${P_BG_RGB}, 0.92)
    outer_color = rgba(${P_ACCENT_RGB}, 0.58)
    check_color = rgba(${P_ALT_RGB}, 0.94)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.25
    dots_spacing = 0.35
    dots_center = true
    position = -96, 108
    halign = right
    valign = bottom
}

label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.90)
    font_size = 13
    font_family = \$sans
    position = -96, 62
    halign = right
    valign = bottom
}

label {
    monitor =
    text = cmd[update:30000] sh -c 'cap=\$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null); st=\$(cat /sys/class/power_supply/BAT0/status 2>/dev/null); [ -n "\$cap" ] && echo "󰁹 \$cap% · \$st" || echo ""'
    color = rgba(${P_DIM_RGB}, 0.88)
    font_size = 11
    font_family = \$mono
    position = 96, 62
    halign = left
    valign = bottom
}
EOF
                ;;

            corner)
                cat <<EOF

label {
    monitor =
    text = cmd[update:1000] date +"%H<span foreground='##${P_ACCENT_HEX}'>:</span>%M"
    color = rgba(${P_FG_RGB}, 0.97)
    font_size = 86
    font_family = \$mono
    shadow_passes = 2
    shadow_size = 8
    shadow_color = rgba(${P_BG_RGB}, 0.80)
    position = 72, 168
    halign = left
    valign = bottom
}

label {
    monitor =
    text = cmd[update:60000] date +"%A  ·  %d %B"
    color = rgba(${P_MUTED_RGB}, 0.90)
    font_size = 14
    font_family = \$sans
    position = 76, 136
    halign = left
    valign = bottom
}

input-field {
    monitor =
    size = 276, 44
    outline_thickness = 1
    inner_color = rgba(${P_BG_RGB}, 0.92)
    outer_color = rgba(${P_ACCENT_RGB}, 0.56)
    check_color = rgba(${P_ALT_RGB}, 0.94)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.24
    dots_spacing = 0.35
    dots_center = false
    position = 72, 72
    halign = left
    valign = bottom
}

label {
    monitor =
    text = cmd[update:3000] \$HOME/.config/personal_scripts/now-playing.sh
    color = rgba(${P_ACCENT_RGB}, 0.90)
    font_size = 13
    font_family = \$sans
    position = -72, 82
    halign = right
    valign = bottom
}
EOF
                ;;

            card)
                cat <<EOF

shape {
    monitor =
    size = 384, 300
    color = rgba(${P_BG_RGB}, 0.94)
    border_size = 1
    border_color = rgba(${P_ACCENT_RGB}, 0.30)
    rounding = $(( P_ROUND + 8 ))
    shadow_passes = 2
    shadow_size = 18
    shadow_color = rgba(0, 0, 0, 0.72)
    position = 0, 0
    halign = center
    valign = center
}

label {
    monitor =
    text = cmd[update:1000] date +"%H<span foreground='##${P_ACCENT_HEX}'>:</span>%M"
    color = rgba(${P_FG_RGB}, 0.97)
    font_size = 80
    font_family = \$mono
    position = 0, 56
    halign = center
    valign = center
}

label {
    monitor =
    text = cmd[update:60000] date +"%A  ·  %d %B"
    color = rgba(${P_MUTED_RGB}, 0.88)
    font_size = 13
    font_family = \$sans
    position = 0, -8
    halign = center
    valign = center
}

input-field {
    monitor =
    size = 304, 46
    outline_thickness = 1
    inner_color = rgba(${P_TONAL_RGB}, 0.98)
    outer_color = rgba(${P_ACCENT_RGB}, 0.55)
    check_color = rgba(${P_ALT_RGB}, 0.94)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Password</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.25
    dots_spacing = 0.35
    dots_center = true
    position = 0, -78
    halign = center
    valign = center
}
EOF
                write_footer_telemetry center 0
                ;;

            serif)
                cat <<EOF

label {
    monitor =
    text = cmd[update:1000] date +"%H<span foreground='##${P_ACCENT_HEX}'>:</span>%M"
    color = rgba(${P_FG_RGB}, 0.97)
    font_size = 120
    font_family = \$serif
    shadow_passes = 2
    shadow_size = 10
    shadow_color = rgba(${P_BG_RGB}, 0.84)
    position = 0, 122
    halign = center
    valign = center
}

label {
    monitor =
    text = cmd[update:60000] date +"%A  ◆  %d %B %Y"
    color = rgba(${P_ALT_RGB}, 0.88)
    font_size = 14
    font_family = \$sans
    position = 0, 22
    halign = center
    valign = center
}

input-field {
    monitor =
    size = 290, 46
    outline_thickness = 1
    inner_color = rgba(${P_BG_RGB}, 0.92)
    outer_color = rgba(${P_ACCENT_RGB}, 0.62)
    check_color = rgba(${P_ALT_RGB}, 0.95)
    fail_color = rgba(${P_FAIL_RGB}, 0.96)
    font_color = rgb(${P_FG_RGB})
    fade_on_empty = false
    rounding = ${P_ROUND}
    font_family = \$sans
    placeholder_text = <span foreground="##${P_DIM_HEX}">Passphrase</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.25
    dots_spacing = 0.36
    dots_center = true
    position = 0, -74
    halign = center
    valign = center
}
EOF
                write_footer_telemetry center 0
                ;;

            whisper)
                cat <<EOF

label {
    monitor =
    text = cmd[update:1000] date +"%H:%M"
    color = rgba(${P_FG_RGB}, 0.92)
    font_size = 68
    font_family = \$mono
    position = 0, 74
    halign = center
    valign = center
}

label {
    monitor =
    text = cmd[update:60000] date +"%d · %m · %Y"
    color = rgba(${P_DIM_RGB}, 0.92)
    font_size = 12
    font_family = \$mono
    position = 0, 14
    halign = center
    valign = center
}

input-field {
    monitor =
    size = 220, 40
    outline_thickness = 0
    inner_color = rgba(${P_BG_RGB}, 0.0)
    outer_color = rgba(${P_ACCENT_RGB}, 0.0)
    check_color = rgba(${P_ACCENT_RGB}, 0.85)
    fail_color = rgba(${P_FAIL_RGB}, 0.92)
    font_color = rgb(${P_ACCENT_RGB})
    fade_on_empty = false
    rounding = 0
    font_family = \$mono
    placeholder_text = <span foreground="##${P_DIM_HEX}">· · ·</span>
    fail_text = <span foreground="##${P_FAIL_HEX}">\$PAMFAIL</span>
    dots_size = 0.28
    dots_spacing = 0.45
    dots_center = true
    position = 0, -48
    halign = center
    valign = center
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
