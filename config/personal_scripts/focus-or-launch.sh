#!/usr/bin/env bash
# Focus or cycle app instances across workspaces without breaking fullscreen/groups,
# or launch the command if no matching window exists.
# Usage: focus-or-launch.sh <class-regex> <command...>

set -euo pipefail

if [ "$#" -lt 2 ]; then
    echo "Usage: $0 <class-regex> <command...>" >&2
    exit 1
fi

regex="$1"
shift

active_json="$(hyprctl activewindow -j 2>/dev/null || echo '{}')"
active_addr="$(printf '%s' "$active_json" | jq -r '.address // empty')"
active_ws="$(printf '%s' "$active_json" | jq -r '.workspace.id // 0')"
clients_json="$(hyprctl clients -j 2>/dev/null || echo '[]')"

# Output: "<mode> <value>"
#   launch              -> no matching windows
#   workspace <id>      -> switch to workspace (preserves fullscreen & group state)
#   group 1             -> only 1 workspace has matches and active window is in a group
#   focus <address>     -> focus specific non-fullscreen, non-grouped window
read -r mode value < <(printf '%s' "$clients_json" | jq -r \
    --arg re "$regex" \
    --arg active "$active_addr" \
    --argjson activeWs "${active_ws:-0}" '
    [ .[] | select((.workspace.id // 0) > 0 and ((.class // "") | test($re; "i"))) ] as $m
    | if ($m | length) == 0 then
        "launch -"
      else
        # One representative per workspace (most recently used on that workspace), sorted by workspace ID
        ($m | group_by(.workspace.id) | map(sort_by(.focusHistoryID // 999)[0]) | sort_by(.workspace.id)) as $byWs
        | ($m | any(.address == $active)) as $activeMatches
        | if ($byWs | length) > 1 then
            # Multiple workspaces have this app: cycle by workspace
            (if $activeMatches then
                (($byWs | map(.workspace.id) | index($activeWs)) as $wIdx
                 | if $wIdx != null then $byWs[($wIdx + 1) % ($byWs | length)] else ($m | sort_by(.focusHistoryID // 999)[0]) end)
             else
                ($m | sort_by(.focusHistoryID // 999)[0])
             end) as $target
            | if (($target.fullscreen // 0) > 0) or ((($target.grouped // []) | length) > 0) then
                "workspace \($target.workspace.id)"
              else
                "focus \($target.address)"
              end
          else
            # All matches live on a single workspace
            ($byWs[0]) as $only
            | if $activeMatches then
                (($m | map(select(.address == $active)) | .[0]) as $actObj
                 | if ((($actObj.grouped // []) | length) > 1) then
                     "group 1"
                   elif (($m | length) > 1) then
                     (($m | sort_by([(.at[0] // 0), (.at[1] // 0), .address])) as $ord
                      | (($ord | map(.address) | index($active)) // 0) as $i
                      | "focus \($ord[($i + 1) % ($ord | length)].address)")
                   else
                     "noop -"
                   end)
              else
                if (($only.fullscreen // 0) > 0) or ((($only.grouped // []) | length) > 0) then
                    "workspace \($only.workspace.id)"
                else
                    "focus \($only.address)"
                end
              end
          end
      end
')

case "$mode" in
    launch)
        exec "$@"
        ;;
    workspace)
        hyprctl eval "hl.dispatch(hl.dsp.focus({ workspace = ${value} }))" >/dev/null
        ;;
    group)
        hyprctl eval "hl.dispatch(hl.dsp.group.next())" >/dev/null
        ;;
    focus)
        [[ "$value" == 0x* ]] || value="0x${value}"
        hyprctl eval "hl.dispatch(hl.dsp.focus({ window = 'address:${value}' }))" >/dev/null
        ;;
    noop)
        ;;
esac
