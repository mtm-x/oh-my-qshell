#!/usr/bin/env bash
# Toggle special:scratchpad; if empty, spawn a Kitty terminal inside it first.

set -euo pipefail

has_win="$(hyprctl clients -j 2>/dev/null | jq -r '[.[] | select(.workspace.name == "special:scratchpad")] | length')"

if [ "${has_win:-0}" -gt 0 ]; then
    hyprctl eval "hl.dispatch(hl.dsp.workspace.toggle_special('scratchpad'))" >/dev/null
    exit 0
fi

setsid -f kitty --single-instance --class kitty-ws-scratchpad >/dev/null 2>&1
hyprctl eval "hl.dispatch(hl.dsp.workspace.toggle_special('scratchpad'))" >/dev/null
