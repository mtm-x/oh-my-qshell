#!/usr/bin/env bash
set -u

STATE_DIR="${XDG_RUNTIME_DIR:-/tmp}/qs-notify-silent"
PIDFILE="$STATE_DIR/watch.pid"
STATEFILE="$STATE_DIR/muted_ids"
LOCKFILE="$STATE_DIR/state.lock"
MODE="${1:-}"

mkdir -p "$STATE_DIR"

set_gsettings() {
    local enabled="$1"
    if command -v gsettings >/dev/null 2>&1; then
        gsettings set org.gnome.desktop.sound event-sounds "$enabled" >/dev/null 2>&1 || true
    fi
}

stop_watcher() {
    if [ -f "$PIDFILE" ]; then
        local old_pid
        old_pid="$(cat "$PIDFILE" 2>/dev/null || true)"
        if [ -n "$old_pid" ] && kill -0 "$old_pid" 2>/dev/null; then
            pkill -P "$old_pid" 2>/dev/null || true
            kill "$old_pid" 2>/dev/null || true
        fi
        rm -f "$PIDFILE"
    fi
}

run_py() {
    python3 - "$STATEFILE" "$LOCKFILE" "$@" <<'PY'
import fcntl
import json
import os
import re
import subprocess
import sys
import time

state_file = sys.argv[1]
lock_file = sys.argv[2]
action = sys.argv[3] if len(sys.argv) > 3 else ""
extra_args = sys.argv[4:]

ROLE_RE = re.compile(r"\b(notification|event|alert|system[-_ ]?sound)\b", re.I)
CHAT_APP_RE = re.compile(
    r"(discord|vesktop|webcord|armcord|equibop|legcord|dorion|vencord|"
    r"telegram|slack|signal|element[-_ ]?desktop|\belement\b|thunderbird|"
    r"\bteams\b|teams[-_ ]for[-_ ]linux|whatsapp|mattermost|\bzulip\b|"
    r"\brevolt\b|\baerc\b|neomutt|weechat)",
    re.I,
)
VOICE_ENGINE_RE = re.compile(r"webrtc\s*voiceengine", re.I)
SKIP_BURST_RE = re.compile(
    r"^$|^(system|power|bluetooth|capture|focus)$|"
    r"\b(spotify|mpv|vlc|cliamp|rhythmbox|celluloid|clementine|elisa|"
    r"amberol|audacious|strawberry|feishin|chrome|chromium|google[-_ ]chrome|"
    r"brave|firefox|zen|zen[-_ ]browser|librewolf|vivaldi|edge|microsoft[-_ ]edge|opera)\b",
    re.I,
)

def load_state():
    if not os.path.exists(state_file):
        return set()
    try:
        with open(state_file, "r", encoding="utf-8") as f:
            data = json.load(f)
        if isinstance(data, list):
            return {str(x) for x in data}
    except Exception:
        pass
    return set()

def save_state(ids):
    tmp = state_file + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(sorted(ids, key=lambda s: int(s) if s.isdigit() else 0), f)
    os.replace(tmp, state_file)

def with_lock(fn):
    with open(lock_file, "a+", encoding="utf-8") as lf:
        fcntl.flock(lf.fileno(), fcntl.LOCK_EX)
        try:
            return fn()
        finally:
            fcntl.flock(lf.fileno(), fcntl.LOCK_UN)

def list_sink_inputs():
    try:
        res = subprocess.run(
            ["pactl", "list", "sink-inputs"],
            capture_output=True,
            text=True,
            timeout=3,
        )
    except Exception:
        return []
    if res.returncode != 0:
        return []
    return parse_sink_inputs(res.stdout)

def parse_sink_inputs(text):
    items = []
    cur = None
    for raw in text.splitlines():
        m = re.match(r"^Sink Input #(\d+)", raw)
        if m:
            if cur is not None:
                items.append(cur)
            cur = {"id": m.group(1), "muted": False, "props": {}}
            continue
        if cur is None:
            continue
        stripped = raw.strip()
        if stripped.startswith("Mute:"):
            cur["muted"] = stripped.split(":", 1)[1].strip().lower() == "yes"
        else:
            pm = re.match(r'^([a-zA-Z0-9._-]+)\s*=\s*"(.*)"$', stripped)
            if pm:
                cur["props"][pm.group(1)] = pm.group(2)
    if cur is not None:
        items.append(cur)
    return items

def proc_ancestry_text(pid_str):
    parts = []
    cur = pid_str.strip()
    seen = set()
    for _ in range(5):
        if not cur.isdigit() or cur == "0" or cur == "1" or cur in seen:
            break
        seen.add(cur)
        base = f"/proc/{cur}"
        try:
            with open(f"{base}/comm", "r", encoding="utf-8", errors="ignore") as f:
                parts.append(f.read().strip())
            with open(f"{base}/cmdline", "rb") as f:
                cmd = f.read().replace(b"\x00", b" ").decode("utf-8", errors="ignore").strip()
                if cmd:
                    parts.append(cmd)
            with open(f"{base}/stat", "r", encoding="utf-8", errors="ignore") as f:
                stat = f.read()
            rp = stat.rfind(")")
            if rp == -1:
                break
            fields = stat[rp + 2:].split()
            cur = fields[1] if len(fields) > 1 else ""
        except Exception:
            break
    return " ".join(parts)

def is_voice_engine(entry):
    p = entry["props"]
    hay = " ".join([
        p.get("application.name", ""),
        p.get("node.name", ""),
        p.get("media.name", ""),
    ])
    return bool(VOICE_ENGINE_RE.search(hay))

def matches_silent_target(entry):
    p = entry["props"]
    role = p.get("media.role", "")
    if role and ROLE_RE.search(role):
        return True
    if is_voice_engine(entry):
        return False
    hay = " ".join([
        p.get("application.name", ""),
        p.get("application.process.binary", ""),
        p.get("node.name", ""),
        p.get("media.name", ""),
        p.get("application.icon_name", ""),
    ])
    if CHAT_APP_RE.search(hay):
        return True
    pid = p.get("application.process.id", "")
    if pid:
        anc = proc_ancestry_text(pid)
        if anc and CHAT_APP_RE.search(anc) and not is_voice_engine(entry):
            return True
    return False

def set_mute(sid, muted):
    val = "1" if muted else "0"
    subprocess.run(
        ["pactl", "set-sink-input-mute", str(sid), val],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        timeout=2,
    )

def mute_matching(only_id=None):
    inputs = list_sink_inputs()
    if not inputs:
        return
    newly_muted = []
    for entry in inputs:
        sid = entry["id"]
        if only_id is not None and sid != only_id:
            continue
        if entry["muted"]:
            continue
        if matches_silent_target(entry):
            set_mute(sid, True)
            newly_muted.append(sid)
    if newly_muted:
        def update():
            ids = load_state()
            ids.update(newly_muted)
            save_state(ids)
        with_lock(update)

def unmute_saved():
    def pop_all():
        ids = load_state()
        save_state(set())
        return ids
    saved = with_lock(pop_all)
    if not saved:
        return
    active_ids = {e["id"] for e in list_sink_inputs()}
    for sid in saved:
        if sid in active_ids:
            set_mute(sid, False)

def run_watch():
    mute_matching()
    try:
        proc = subprocess.Popen(
            ["pactl", "subscribe"],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            bufsize=1,
        )
    except Exception:
        return
    ev_re = re.compile(r"Event '(new|change)' on sink-input #(\d+)")
    try:
        assert proc.stdout is not None
        for line in proc.stdout:
            m = ev_re.search(line)
            if m:
                mute_matching(only_id=m.group(2))
    except KeyboardInterrupt:
        pass
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=1)
        except Exception:
            proc.kill()

def run_burst(tokens):
    clean = []
    for t in tokens:
        t = (t or "").strip().lower()
        t = re.sub(r"\.desktop$", "", t)
        if not t or SKIP_BURST_RE.search(t):
            continue
        clean.append(t)
    if not clean:
        return

    inputs = list_sink_inputs()
    saved = with_lock(load_state)
    burst_ids = []
    for entry in inputs:
        sid = entry["id"]
        if entry["muted"] or sid in saved or is_voice_engine(entry):
            continue
        p = entry["props"]
        hay = " ".join([
            p.get("application.name", ""),
            p.get("application.process.binary", ""),
            p.get("node.name", ""),
            p.get("application.icon_name", ""),
        ]).lower()
        if p.get("application.process.id"):
            hay += " " + proc_ancestry_text(p["application.process.id"]).lower()
        if any(tok in hay for tok in clean if len(tok) >= 3):
            set_mute(sid, True)
            burst_ids.append(sid)

    if not burst_ids:
        return

    time.sleep(2.5)
    still_saved = with_lock(load_state)
    active = {e["id"] for e in list_sink_inputs()}
    for sid in burst_ids:
        if sid in active and sid not in still_saved:
            set_mute(sid, False)

def run_status():
    saved = with_lock(load_state)
    print(f"muted_ids={sorted(saved)}")

def run_selftest():
    sample = """Sink Input #41
\tMute: no
\tProperties:
\t\tapplication.name = "Discord"
\t\tapplication.process.binary = "Discord"
\t\tapplication.process.id = "999999"
Sink Input #42
\tMute: no
\tProperties:
\t\tapplication.name = "WEBRTC VoiceEngine"
\t\tnode.name = "WEBRTC VoiceEngine"
\t\tapplication.process.id = "999999"
Sink Input #43
\tMute: no
\tProperties:
\t\tapplication.name = "mpv"
\t\tmedia.name = "music.flac"
\t\tapplication.process.id = "999999"
Sink Input #44
\tMute: no
\tProperties:
\t\tapplication.name = "Firefox"
\t\tmedia.role = "Notification"
\t\tapplication.process.id = "999999"
Sink Input #45
\tMute: yes
\tProperties:
\t\tapplication.name = "Telegram Desktop"
\t\tapplication.process.id = "999999"
Sink Input #46
\tMute: no
\tProperties:
\t\tapplication.name = "Steam"
\t\tapplication.process.id = "999999"
"""
    parsed = parse_sink_inputs(sample)
    matched = [e["id"] for e in parsed if not e["muted"] and matches_silent_target(e)]
    assert matched == ["41", "44"], f"Unexpected match: {matched}"
    print("selftest=ok matched=" + ",".join(matched))

if action == "on":
    mute_matching()
elif action == "off":
    unmute_saved()
elif action == "watch":
    run_watch()
elif action == "burst":
    run_burst(extra_args)
elif action == "status":
    run_status()
elif action == "selftest":
    run_selftest()
PY
}

case "$MODE" in
    on)
        set_gsettings false
        run_py on
        stop_watcher
        self="$(readlink -f "$0")"
        setsid -f "$self" _watch >/dev/null 2>&1 < /dev/null
        ;;
    off)
        stop_watcher
        set_gsettings true
        run_py off
        ;;
    burst)
        shift || true
        self="$(readlink -f "$0")"
        setsid -f "$self" _burst "$@" >/dev/null 2>&1 < /dev/null
        ;;
    _burst)
        shift || true
        run_py burst "$@"
        ;;
    _watch)
        echo "$$" > "$PIDFILE"
        trap 'rm -f "$PIDFILE"' EXIT INT TERM
        command -v pactl >/dev/null 2>&1 || exit 0
        run_py watch
        ;;
    status)
        if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE" 2>/dev/null || echo 0)" 2>/dev/null; then
            echo "watcher=running pid=$(cat "$PIDFILE")"
        else
            echo "watcher=stopped"
        fi
        if command -v gsettings >/dev/null 2>&1; then
            echo "event_sounds=$(gsettings get org.gnome.desktop.sound event-sounds 2>/dev/null || echo unknown)"
        fi
        run_py status
        ;;
    selftest)
        run_py selftest
        ;;
    *)
        echo "Usage: $0 {on|off|burst <app> [desktopEntry]|status|selftest}" >&2
        exit 1
        ;;
esac
