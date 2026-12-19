#!/usr/bin/env python3
"""Unified calendar & agenda aggregator for Quickshell BarHoverCard + FocusPanel.

Sources (zero mandatory external dependencies — pure Python 3 stdlib):
  1. ~/.config/hypr-themes/tasks.json        (dated tasks with due/time fields)
  2. ~/.config/hypr-themes/calendars.json    (ics_file, ics_dir/vdirsyncer, ics_url, timezones, reminders)
  3. Optional `khal` CLI if installed and enabled.

Subcommands:
  --query [--month YYYY-MM] [--horizon 7]    Print normalized JSON for BarHoverCard
  --sync-urls                                Refresh cached remote ICS feeds
  --check-reminders                          Fire notify-send for upcoming events & report meeting DND state
"""

from __future__ import annotations

import argparse
import calendar
import datetime as dt
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import urllib.request
from pathlib import Path
from typing import Any
from zoneinfo import ZoneInfo

HOME = Path.home()
THEMES_DIR = HOME / ".config" / "hypr-themes"
TASKS_FILE = THEMES_DIR / "tasks.json"
CAL_CONFIG = THEMES_DIR / "calendars.json"
CACHE_DIR = HOME / ".cache" / "hypr-agenda"
URL_CACHE_DIR = CACHE_DIR / "ics"
NOTIFIED_FILE = CACHE_DIR / "notified.json"

MEETING_URL_RE = re.compile(
    r"https?://(?:meet\.google\.com/[a-z0-9-]+|"
    r"[a-z0-9.-]*zoom\.us/[jw]/[^\s<>\"')]+|"
    r"teams\.microsoft\.com/l/meetup-join/[^\s<>\"')]+|"
    r"teams\.live\.com/meet/[^\s<>\"')]+|"
    r"meet\.jit\.si/[^\s<>\"')]+|"
    r"[a-z0-9.-]*webex\.com/[^\s<>\"')]+|"
    r"whereby\.com/[^\s<>\"')]+|"
    r"cal\.com/[^\s<>\"')]+)",
    re.IGNORECASE,
)

ANY_URL_RE = re.compile(r"https?://[^\s<>\"')]+", re.IGNORECASE)

WEEKDAY_MAP = {"MO": 0, "TU": 1, "WE": 2, "TH": 3, "FR": 4, "SA": 5, "SU": 6}


def local_tz() -> dt.tzinfo:
    return dt.datetime.now().astimezone().tzinfo or dt.timezone.utc


def load_json(path: Path, default: Any) -> Any:
    try:
        if path.is_file():
            return json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        pass
    return default


def load_config() -> dict[str, Any]:
    cfg = load_json(CAL_CONFIG, {})
    if not isinstance(cfg, dict):
        cfg = {}
    return {
        "sources": cfg.get("sources") if isinstance(cfg.get("sources"), list) else [],
        "reminders": cfg.get("reminders") if isinstance(cfg.get("reminders"), list) else [10, 1],
        "autoDndInMeetings": bool(cfg.get("autoDndInMeetings", False)),
        "timezones": cfg.get("timezones") if isinstance(cfg.get("timezones"), list) else [],
        "useKhal": bool(cfg.get("useKhal", True)),
    }


def url_cache_path(url: str) -> Path:
    digest = hashlib.sha256(url.encode("utf-8")).hexdigest()[:16]
    return URL_CACHE_DIR / f"{digest}.ics"


def sync_urls(cfg: dict[str, Any], force: bool = True) -> int:
    URL_CACHE_DIR.mkdir(parents=True, exist_ok=True)
    updated = 0
    for src in cfg["sources"]:
        if not isinstance(src, dict) or src.get("type") != "ics_url":
            continue
        url = str(src.get("url") or "").strip()
        if not url:
            continue
        target = url_cache_path(url)
        if not force and target.is_file():
            age = dt.datetime.now().timestamp() - target.stat().st_mtime
            if age < 900:
                continue
        try:
            req = urllib.request.Request(
                url,
                headers={"User-Agent": "Quickshell-Agenda/1.0"},
            )
            with urllib.request.urlopen(req, timeout=8) as resp:
                data = resp.read()
            if data and b"BEGIN:VCALENDAR" in data:
                tmp = target.with_suffix(".ics.tmp")
                tmp.write_bytes(data)
                tmp.replace(target)
                updated += 1
        except Exception:
            pass
    return updated


def unfold_ics(text: str) -> list[str]:
    lines = text.replace("\r\n", "\n").replace("\r", "\n").split("\n")
    out: list[str] = []
    for line in lines:
        if (line.startswith(" ") or line.startswith("\t")) and out:
            out[-1] += line[1:]
        else:
            out.append(line)
    return out


def unescape_ics(val: str) -> str:
    return (
        val.replace("\\n", "\n")
        .replace("\\N", "\n")
        .replace("\\,", ",")
        .replace("\\;", ";")
        .replace("\\\\", "\\")
        .strip()
    )


def parse_ics_prop(line: str) -> tuple[str, dict[str, str], str]:
    if ":" not in line:
        return "", {}, ""
    head, val = line.split(":", 1)
    parts = head.split(";")
    name = parts[0].upper().strip()
    params: dict[str, str] = {}
    for p in parts[1:]:
        if "=" in p:
            k, v = p.split("=", 1)
            params[k.upper().strip()] = v.strip().strip('"')
    return name, params, val.strip()


def parse_ics_dt(val: str, params: dict[str, str], tz_local: dt.tzinfo) -> tuple[dt.datetime | None, bool]:
    """Return (aware_local_datetime, is_all_day)."""
    raw = val.strip()
    if not raw:
        return None, False

    if params.get("VALUE", "").upper() == "DATE" or (len(raw) == 8 and raw.isdigit()):
        try:
            d = dt.date(int(raw[0:4]), int(raw[4:6]), int(raw[6:8]))
            return dt.datetime(d.year, d.month, d.day, 0, 0, tzinfo=tz_local), True
        except Exception:
            return None, False

    m = re.match(r"^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})?(Z)?$", raw)
    if not m:
        return None, False
    y, mo, da, hh, mm = int(m.group(1)), int(m.group(2)), int(m.group(3)), int(m.group(4)), int(m.group(5))
    ss = int(m.group(6) or "0")
    is_utc = m.group(7) == "Z"
    try:
        naive = dt.datetime(y, mo, da, hh, mm, ss)
    except Exception:
        return None, False

    if is_utc:
        return naive.replace(tzinfo=dt.timezone.utc).astimezone(tz_local), False

    tzid = params.get("TZID", "")
    if tzid:
        try:
            return naive.replace(tzinfo=ZoneInfo(tzid)).astimezone(tz_local), False
        except Exception:
            pass
    return naive.replace(tzinfo=tz_local), False


def parse_ics_duration(raw: str) -> dt.timedelta | None:
    m = re.match(
        r"^([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$",
        raw.strip(),
        re.IGNORECASE,
    )
    if not m:
        return None
    sign = -1 if m.group(1) == "-" else 1
    weeks = int(m.group(2) or 0)
    days = int(m.group(3) or 0)
    hours = int(m.group(4) or 0)
    mins = int(m.group(5) or 0)
    secs = int(m.group(6) or 0)
    return sign * dt.timedelta(weeks=weeks, days=days, hours=hours, minutes=mins, seconds=secs)


def parse_rrule(raw: str) -> dict[str, str]:
    out: dict[str, str] = {}
    for part in raw.split(";"):
        if "=" in part:
            k, v = part.split("=", 1)
            out[k.upper().strip()] = v.strip()
    return out


def expand_rrule(
    start: dt.datetime,
    rrule_raw: str,
    win_start: dt.datetime,
    win_end: dt.datetime,
    exdates: set[dt.date],
    tz_local: dt.tzinfo,
) -> list[dt.datetime]:
    rule = parse_rrule(rrule_raw)
    freq = rule.get("FREQ", "").upper()
    if freq not in ("DAILY", "WEEKLY", "MONTHLY", "YEARLY"):
        return [start]

    interval = max(1, int(rule.get("INTERVAL", "1") or "1"))
    count_limit = int(rule["COUNT"]) if rule.get("COUNT", "").isdigit() else None
    until_dt: dt.datetime | None = None
    if "UNTIL" in rule:
        u_dt, u_all = parse_ics_dt(rule["UNTIL"], {}, tz_local)
        if u_dt:
            until_dt = u_dt + dt.timedelta(days=1) if u_all else u_dt

    effective_end = min(win_end, until_dt) if until_dt else win_end
    if start > effective_end:
        return []

    byday_tokens = [t.strip().upper() for t in rule.get("BYDAY", "").split(",") if t.strip()]
    byday_nums = []
    for tok in byday_tokens:
        code = tok[-2:]
        if code in WEEKDAY_MAP:
            byday_nums.append(WEEKDAY_MAP[code])

    results: list[dt.datetime] = []
    generated = 0
    max_iters = 4000

    if freq == "DAILY":
        cur = start
        if count_limit is None and cur < win_start:
            skip = max(0, ((win_start - cur).days // interval) - 1)
            cur = cur + dt.timedelta(days=skip * interval)
        for _ in range(max_iters):
            if cur > effective_end:
                break
            generated += 1
            if count_limit is not None and generated > count_limit:
                break
            if cur >= win_start and cur.date() not in exdates:
                results.append(cur)
            cur = cur + dt.timedelta(days=interval)

    elif freq == "WEEKLY":
        days_list = sorted(set(byday_nums)) if byday_nums else [start.weekday()]
        week_anchor = start - dt.timedelta(days=start.weekday())
        if count_limit is None and week_anchor < win_start - dt.timedelta(days=7):
            skip_weeks = max(0, (((win_start - week_anchor).days // 7) // interval) - 1)
            week_anchor = week_anchor + dt.timedelta(weeks=skip_weeks * interval)
        for _ in range(max_iters):
            if week_anchor > effective_end + dt.timedelta(days=7):
                break
            for wd in days_list:
                cand = week_anchor + dt.timedelta(days=wd)
                cand = cand.replace(hour=start.hour, minute=start.minute, second=start.second)
                if cand < start:
                    continue
                if cand > effective_end:
                    return results
                generated += 1
                if count_limit is not None and generated > count_limit:
                    return results
                if cand >= win_start and cand.date() not in exdates:
                    results.append(cand)
            week_anchor = week_anchor + dt.timedelta(weeks=interval)

    elif freq == "MONTHLY":
        y, m = start.year, start.month
        for _ in range(max_iters):
            last_day = calendar.monthrange(y, m)[1]
            day = min(start.day, last_day)
            cand = start.replace(year=y, month=m, day=day)
            if cand > effective_end:
                break
            if cand >= start:
                generated += 1
                if count_limit is not None and generated > count_limit:
                    break
                if cand >= win_start and cand.date() not in exdates:
                    results.append(cand)
            total_m = (y * 12 + (m - 1)) + interval
            y, m = divmod(total_m, 12)
            m += 1

    elif freq == "YEARLY":
        y = start.year
        if count_limit is None and y < win_start.year - 1:
            skip_y = max(0, ((win_start.year - 1 - y) // interval))
            y += skip_y * interval
        for _ in range(max_iters):
            last_day = calendar.monthrange(y, start.month)[1]
            cand = start.replace(year=y, day=min(start.day, last_day))
            if cand > effective_end:
                break
            if cand >= start:
                generated += 1
                if count_limit is not None and generated > count_limit:
                    break
                if cand >= win_start and cand.date() not in exdates:
                    results.append(cand)
            y += interval

    return results


def extract_meeting_url(url_prop: str, location: str, description: str) -> str:
    for field in (url_prop, location, description):
        if not field:
            continue
        m = MEETING_URL_RE.search(field)
        if m:
            return m.group(0).rstrip(".,;)")
    if url_prop:
        m = ANY_URL_RE.search(url_prop)
        if m:
            return m.group(0).rstrip(".,;)")
    return ""


def parse_ics_file(
    path: Path,
    source_name: str,
    muted: bool,
    win_start: dt.datetime,
    win_end: dt.datetime,
    tz_local: dt.tzinfo,
) -> list[dict[str, Any]]:
    try:
        raw_text = path.read_text(encoding="utf-8", errors="replace")
    except Exception:
        return []

    events: list[dict[str, Any]] = []
    in_event = False
    in_alarm = False
    cur: dict[str, Any] = {}
    alarm_triggers: list[int] = []

    for line in unfold_ics(raw_text):
        upper = line.strip().upper()
        if upper == "BEGIN:VEVENT":
            in_event = True
            in_alarm = False
            cur = {"exdates": set(), "alarms": []}
            alarm_triggers = []
            continue
        if upper == "END:VEVENT" and in_event:
            in_event = False
            in_alarm = False
            cur["alarms"] = sorted(set(alarm_triggers))
            _emit_ics_event(cur, source_name, muted, win_start, win_end, tz_local, events)
            continue
        if not in_event:
            continue
        if upper == "BEGIN:VALARM":
            in_alarm = True
            continue
        if upper == "END:VALARM":
            in_alarm = False
            continue

        name, params, val = parse_ics_prop(line)
        if not name:
            continue

        if in_alarm:
            if name == "TRIGGER":
                dur = parse_ics_duration(val)
                if dur is not None and dur.total_seconds() < 0:
                    mins = max(0, int(round(-dur.total_seconds() / 60)))
                    if mins <= 1440:
                        alarm_triggers.append(mins)
            continue

        if name == "SUMMARY":
            cur["summary"] = unescape_ics(val)
        elif name == "UID":
            cur["uid"] = val
        elif name == "STATUS":
            cur["status"] = val.upper()
        elif name == "DTSTART":
            cur["dtstart"] = (val, params)
        elif name == "DTEND":
            cur["dtend"] = (val, params)
        elif name == "DURATION":
            cur["duration"] = val
        elif name == "RRULE":
            cur["rrule"] = val
        elif name == "EXDATE":
            for item in val.split(","):
                ex_dt, _ = parse_ics_dt(item.strip(), params, tz_local)
                if ex_dt:
                    cur["exdates"].add(ex_dt.date())
        elif name == "LOCATION":
            cur["location"] = unescape_ics(val)
        elif name == "URL":
            cur["url"] = unescape_ics(val)
        elif name == "DESCRIPTION":
            cur["description"] = unescape_ics(val)

    return events


def _emit_ics_event(
    cur: dict[str, Any],
    source_name: str,
    muted: bool,
    win_start: dt.datetime,
    win_end: dt.datetime,
    tz_local: dt.tzinfo,
    out: list[dict[str, Any]],
) -> None:
    if cur.get("status") == "CANCELLED":
        return
    if "dtstart" not in cur:
        return
    start_dt, all_day = parse_ics_dt(cur["dtstart"][0], cur["dtstart"][1], tz_local)
    if not start_dt:
        return

    duration = dt.timedelta(days=1 if all_day else 0, hours=0 if all_day else 1)
    if "dtend" in cur:
        end_dt, _ = parse_ics_dt(cur["dtend"][0], cur["dtend"][1], tz_local)
        if end_dt and end_dt > start_dt:
            duration = end_dt - start_dt
    elif "duration" in cur:
        d = parse_ics_duration(cur["duration"])
        if d and d.total_seconds() > 0:
            duration = d

    title = (cur.get("summary") or "").strip() or "(Untitled)"
    uid = cur.get("uid") or hashlib.md5(f"{source_name}:{title}:{start_dt.isoformat()}".encode()).hexdigest()[:12]
    meet_url = extract_meeting_url(
        cur.get("url", ""),
        cur.get("location", ""),
        cur.get("description", ""),
    )

    if "rrule" in cur:
        starts = expand_rrule(start_dt, cur["rrule"], win_start - duration, win_end, cur["exdates"], tz_local)
    else:
        starts = [start_dt] if (start_dt + duration >= win_start and start_dt <= win_end) else []

    for occ_start in starts:
        occ_end = occ_start + duration
        if all_day:
            # Expand multi-day all-day events across each covered date in window
            day_cur = occ_start.date()
            end_day = (occ_end - dt.timedelta(seconds=1)).date()
            span = 0
            while day_cur <= end_day and span < 14:
                day_dt = dt.datetime(day_cur.year, day_cur.month, day_cur.day, 0, 0, tzinfo=tz_local)
                if win_start.date() <= day_cur <= win_end.date():
                    out.append(
                        {
                            "id": f"ics:{uid}:{day_cur.isoformat()}",
                            "kind": "event",
                            "date": day_cur.isoformat(),
                            "start": "",
                            "end": "",
                            "allDay": True,
                            "title": title,
                            "source": source_name,
                            "muted": muted,
                            "done": False,
                            "urgent": False,
                            "url": meet_url,
                            "taskId": "",
                            "listId": "",
                            "startEpoch": int(day_dt.timestamp()),
                            "endEpoch": int((day_dt + dt.timedelta(days=1)).timestamp()),
                            "alarmMins": cur.get("alarms", []),
                        }
                    )
                day_cur += dt.timedelta(days=1)
                span += 1
        else:
            if occ_end < win_start or occ_start > win_end:
                continue
            out.append(
                {
                    "id": f"ics:{uid}:{int(occ_start.timestamp())}",
                    "kind": "event",
                    "date": occ_start.date().isoformat(),
                    "start": occ_start.strftime("%H:%M"),
                    "end": occ_end.strftime("%H:%M"),
                    "allDay": False,
                    "title": title,
                    "source": source_name,
                    "muted": muted,
                    "done": False,
                    "urgent": False,
                    "url": meet_url,
                    "taskId": "",
                    "listId": "",
                    "startEpoch": int(occ_start.timestamp()),
                    "endEpoch": int(occ_end.timestamp()),
                    "alarmMins": cur.get("alarms", []),
                }
            )


def collect_ics_events(
    cfg: dict[str, Any], win_start: dt.datetime, win_end: dt.datetime, tz_local: dt.tzinfo
) -> tuple[list[dict[str, Any]], bool]:
    events: list[dict[str, Any]] = []
    has_sources = False

    for src in cfg["sources"]:
        if not isinstance(src, dict):
            continue
        stype = str(src.get("type") or "").strip()
        name = str(src.get("name") or "Calendar").strip()
        muted = bool(src.get("muted", False))

        if stype == "ics_file":
            p = Path(os.path.expanduser(str(src.get("path") or "")))
            if p.is_file():
                has_sources = True
                events.extend(parse_ics_file(p, name, muted, win_start, win_end, tz_local))
        elif stype == "ics_dir":
            d = Path(os.path.expanduser(str(src.get("path") or "")))
            if d.is_dir():
                has_sources = True
                for f in sorted(d.rglob("*.ics")):
                    if f.is_file():
                        events.extend(parse_ics_file(f, name, muted, win_start, win_end, tz_local))
        elif stype == "ics_url":
            url = str(src.get("url") or "").strip()
            if url:
                has_sources = True
                cached = url_cache_path(url)
                if cached.is_file():
                    events.extend(parse_ics_file(cached, name, muted, win_start, win_end, tz_local))

    return events, has_sources


def collect_khal_events(
    cfg: dict[str, Any], win_start: dt.datetime, win_end: dt.datetime, tz_local: dt.tzinfo
) -> tuple[list[dict[str, Any]], bool]:
    if not cfg.get("useKhal", True) or not shutil.which("khal"):
        return [], False
    try:
        span_days = max(1, (win_end.date() - win_start.date()).days + 1)
        cmd = [
            "khal",
            "list",
            "--json",
            "title",
            "--json",
            "start-date",
            "--json",
            "start-time",
            "--json",
            "end-time",
            "--json",
            "all-day",
            "--json",
            "calendar",
            "--json",
            "location",
            "--json",
            "url",
            "--json",
            "description",
            win_start.strftime("%Y-%m-%d"),
            f"{span_days}d",
        ]
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=2.5)
        if res.returncode != 0:
            return [], False
        events: list[dict[str, Any]] = []
        for line in res.stdout.splitlines():
            line = line.strip()
            if not line or not line.startswith("["):
                continue
            arr = json.loads(line)
            for item in arr:
                d_str = str(item.get("start-date") or "").strip()
                if not re.match(r"^\d{4}-\d{2}-\d{2}$", d_str):
                    continue
                all_day = str(item.get("all-day", "")).lower() in ("true", "1", "yes")
                st = "" if all_day else str(item.get("start-time") or "")[:5]
                et = "" if all_day else str(item.get("end-time") or "")[:5]
                y, m, d = [int(x) for x in d_str.split("-")]
                if st and ":" in st:
                    hh, mm = [int(x) for x in st.split(":")[:2]]
                    s_dt = dt.datetime(y, m, d, hh, mm, tzinfo=tz_local)
                else:
                    s_dt = dt.datetime(y, m, d, 0, 0, tzinfo=tz_local)
                    all_day = True
                if et and ":" in et and not all_day:
                    eh, em = [int(x) for x in et.split(":")[:2]]
                    e_dt = dt.datetime(y, m, d, eh, em, tzinfo=tz_local)
                    if e_dt <= s_dt:
                        e_dt = s_dt + dt.timedelta(hours=1)
                else:
                    e_dt = s_dt + (dt.timedelta(days=1) if all_day else dt.timedelta(hours=1))
                title = str(item.get("title") or "(Untitled)").strip()
                src_name = str(item.get("calendar") or "khal").strip()
                meet_url = extract_meeting_url(
                    str(item.get("url") or ""),
                    str(item.get("location") or ""),
                    str(item.get("description") or ""),
                )
                events.append(
                    {
                        "id": f"khal:{src_name}:{d_str}:{st}:{title}",
                        "kind": "event",
                        "date": d_str,
                        "start": st,
                        "end": et,
                        "allDay": all_day,
                        "title": title,
                        "source": src_name,
                        "muted": False,
                        "done": False,
                        "urgent": False,
                        "url": meet_url,
                        "taskId": "",
                        "listId": "",
                        "startEpoch": int(s_dt.timestamp()),
                        "endEpoch": int(e_dt.timestamp()),
                        "alarmMins": [],
                    }
                )
        return events, True
    except Exception:
        return [], False


def collect_task_events(
    win_start: dt.datetime, win_end: dt.datetime, tz_local: dt.tzinfo
) -> list[dict[str, Any]]:
    raw = load_json(TASKS_FILE, None)
    if not raw:
        return []
    lists = raw if isinstance(raw, list) else raw.get("lists", [])
    if not isinstance(lists, list):
        return []

    events: list[dict[str, Any]] = []
    for lst in lists:
        if not isinstance(lst, dict):
            continue
        list_id = str(lst.get("id") or "")
        list_title = str(lst.get("title") or "Tasks")
        tasks = lst.get("tasks") or []
        if not isinstance(tasks, list):
            continue
        for t in tasks:
            if not isinstance(t, dict):
                continue
            due = str(t.get("due") or "").strip()
            if not re.match(r"^\d{4}-\d{2}-\d{2}$", due):
                continue
            try:
                y, m, d = [int(x) for x in due.split("-")]
                due_date = dt.date(y, m, d)
            except Exception:
                continue
            if due_date < win_start.date() or due_date > win_end.date():
                continue

            time_str = str(t.get("time") or "").strip()
            all_day = True
            if re.match(r"^\d{2}:\d{2}$", time_str):
                hh, mm = int(time_str[:2]), int(time_str[3:5])
                if 0 <= hh <= 23 and 0 <= mm <= 59:
                    all_day = False
                    s_dt = dt.datetime(y, m, d, hh, mm, tzinfo=tz_local)
                    e_dt = s_dt + dt.timedelta(minutes=30)
                else:
                    time_str = ""
                    s_dt = dt.datetime(y, m, d, 0, 0, tzinfo=tz_local)
                    e_dt = s_dt + dt.timedelta(days=1)
            else:
                time_str = ""
                s_dt = dt.datetime(y, m, d, 0, 0, tzinfo=tz_local)
                e_dt = s_dt + dt.timedelta(days=1)

            tid = str(t.get("id") or "")
            events.append(
                {
                    "id": f"task:{tid}",
                    "kind": "task",
                    "date": due,
                    "start": time_str,
                    "end": "",
                    "allDay": all_day,
                    "title": str(t.get("text") or "").strip(),
                    "source": list_title,
                    "muted": False,
                    "done": bool(t.get("done", False)),
                    "urgent": bool(t.get("urgent", False)),
                    "url": "",
                    "taskId": tid,
                    "listId": list_id,
                    "startEpoch": int(s_dt.timestamp()),
                    "endEpoch": int(e_dt.timestamp()),
                    "alarmMins": [],
                }
            )
    return events


def format_timezones(cfg: dict[str, Any], now_utc: dt.datetime) -> list[dict[str, str]]:
    out: list[dict[str, str]] = []
    for entry in cfg["timezones"][:4]:
        if isinstance(entry, str):
            tz_name = entry.strip()
            label = tz_name.split("/")[-1].replace("_", " ")[:4].upper()
        elif isinstance(entry, dict):
            tz_name = str(entry.get("tz") or "").strip()
            label = str(entry.get("label") or tz_name.split("/")[-1])[:6]
        else:
            continue
        if not tz_name:
            continue
        try:
            z = ZoneInfo(tz_name)
            t = now_utc.astimezone(z).strftime("%H:%M")
            out.append({"label": label, "time": t})
        except Exception:
            pass
    return out


def compute_next_up(events: list[dict[str, Any]], now_epoch: int) -> dict[str, Any] | None:
    best_now: dict[str, Any] | None = None
    best_soon: dict[str, Any] | None = None

    for ev in events:
        if ev["allDay"] or ev["muted"] or ev["done"]:
            continue
        s = ev["startEpoch"]
        e = ev["endEpoch"]
        if s <= now_epoch < e:
            if best_now is None or e < best_now["endEpoch"]:
                best_now = ev
        elif now_epoch < s <= now_epoch + 7200:
            if best_soon is None or s < best_soon["startEpoch"]:
                best_soon = ev

    if best_now is not None:
        left = max(1, int(round((best_now["endEpoch"] - now_epoch) / 60)))
        return {
            "state": "now",
            "title": best_now["title"],
            "mins": left,
            "url": best_now["url"],
            "label": f"Now · {best_now['title']} ({left}m left)",
            "shortLabel": f"Now · {best_now['title']}",
            "startEpoch": best_now["startEpoch"],
        }

    if best_soon is not None:
        wait = max(1, int(round((best_soon["startEpoch"] - now_epoch) / 60)))
        span = f"{wait // 60}h {wait % 60}m" if wait >= 60 else f"{wait}m"
        return {
            "state": "soon",
            "title": best_soon["title"],
            "mins": wait,
            "url": best_soon["url"],
            "label": f"In {span} · {best_soon['title']}",
            "shortLabel": f"In {span} · {best_soon['title']}",
            "startEpoch": best_soon["startEpoch"],
        }
    return None


def sort_events(events: list[dict[str, Any]]) -> list[dict[str, Any]]:
    return sorted(
        events,
        key=lambda e: (
            e["date"],
            1 if e["done"] else 0,
            0 if not e["allDay"] else 1,
            e["start"] or "99:99",
            0 if e["urgent"] else 1,
            0 if e["kind"] == "event" else 1,
            e["title"].lower(),
        ),
    )


def build_query(month_str: str | None, horizon_days: int) -> dict[str, Any]:
    tz_local = local_tz()
    now_local = dt.datetime.now(tz_local)
    now_utc = dt.datetime.now(dt.timezone.utc)
    now_epoch = int(now_local.timestamp())

    if month_str and re.match(r"^\d{4}-\d{2}$", month_str):
        y, m = int(month_str[:4]), int(month_str[5:7])
    else:
        y, m = now_local.year, now_local.month

    month_start = dt.datetime(y, m, 1, 0, 0, tzinfo=tz_local)
    last_d = calendar.monthrange(y, m)[1]
    month_end = dt.datetime(y, m, last_d, 23, 59, 59, tzinfo=tz_local)

    today_start = now_local.replace(hour=0, minute=0, second=0, microsecond=0)
    horizon_end = today_start + dt.timedelta(days=max(7, horizon_days), seconds=-1)

    win_start = min(month_start - dt.timedelta(days=7), today_start)
    win_end = max(month_end + dt.timedelta(days=7), horizon_end)

    cfg = load_config()
    ics_events, has_ics = collect_ics_events(cfg, win_start, win_end, tz_local)
    khal_events, has_khal = collect_khal_events(cfg, win_start, win_end, tz_local)
    task_events = collect_task_events(win_start, win_end, tz_local)

    all_events = sort_events(ics_events + khal_events + task_events)

    month_dates: dict[str, dict[str, Any]] = {}
    for ev in all_events:
        d = ev["date"]
        slot = month_dates.setdefault(
            d, {"events": 0, "tasks": 0, "urgent": False, "active": False, "mutedOnly": True}
        )
        if ev["kind"] == "task":
            if not ev["done"]:
                slot["tasks"] += 1
                slot["active"] = True
                slot["mutedOnly"] = False
                if ev["urgent"]:
                    slot["urgent"] = True
        else:
            slot["events"] += 1
            if not ev["muted"]:
                slot["active"] = True
                slot["mutedOnly"] = False

    next_up = compute_next_up(all_events, now_epoch)
    tz_list = format_timezones(cfg, now_utc)

    # Gap in minutes until next timed event today (for smart Pomodoro auto-sizing)
    next_gap_mins = 0
    for ev in all_events:
        if ev["kind"] == "event" and not ev["allDay"] and not ev["muted"]:
            if ev["startEpoch"] > now_epoch:
                gap = int((ev["startEpoch"] - now_epoch) // 60)
                if 5 <= gap <= 90:
                    next_gap_mins = gap
                break

    return {
        "generatedAt": now_local.isoformat(timespec="seconds"),
        "today": now_local.date().isoformat(),
        "nowEpoch": now_epoch,
        "hasSources": has_ics or has_khal,
        "monthDates": month_dates,
        "events": all_events,
        "nextUp": next_up,
        "nextGapMins": next_gap_mins,
        "timezones": tz_list,
    }


def check_reminders() -> dict[str, Any]:
    tz_local = local_tz()
    now_local = dt.datetime.now(tz_local)
    now_epoch = int(now_local.timestamp())
    win_start = now_local - dt.timedelta(hours=4)
    win_end = now_local + dt.timedelta(hours=24)

    cfg = load_config()
    ics_events, _ = collect_ics_events(cfg, win_start, win_end, tz_local)
    khal_events, _ = collect_khal_events(cfg, win_start, win_end, tz_local)
    task_events = collect_task_events(win_start, win_end, tz_local)
    all_events = ics_events + khal_events + task_events

    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    notified: dict[str, int] = load_json(NOTIFIED_FILE, {})
    if not isinstance(notified, dict):
        notified = {}
    # Prune entries older than 48h
    notified = {k: v for k, v in notified.items() if isinstance(v, (int, float)) and now_epoch - v < 172800}

    default_leads = [int(x) for x in cfg["reminders"] if isinstance(x, (int, float)) and 0 <= x <= 1440]
    in_meeting = False
    sent = 0

    for ev in all_events:
        if ev["allDay"] or ev["muted"] or ev["done"]:
            continue
        s = ev["startEpoch"]
        e = ev["endEpoch"]
        if ev["kind"] == "event" and s <= now_epoch < e:
            in_meeting = True

        leads = ev.get("alarmMins") or default_leads
        for lead in leads:
            trigger_epoch = s - (int(lead) * 60)
            if trigger_epoch <= now_epoch < trigger_epoch + 90 and now_epoch < s + 30:
                key = f"{ev['id']}:L{lead}"
                if key not in notified:
                    when = "Starting now" if lead <= 1 else f"In {lead} min ({ev['start']})"
                    body = f"{ev['title']}" + (f" · {ev['source']}" if ev["source"] else "")
                    urgency = "critical" if (ev["urgent"] or lead <= 1) else "normal"
                    try:
                        subprocess.run(
                            ["notify-send", "-a", "Calendar", "-u", urgency, when, body],
                            check=False,
                            timeout=2,
                        )
                    except Exception:
                        pass
                    notified[key] = now_epoch
                    sent += 1

    try:
        NOTIFIED_FILE.write_text(json.dumps(notified), encoding="utf-8")
    except Exception:
        pass

    return {
        "inMeeting": in_meeting,
        "autoDnd": bool(cfg["autoDndInMeetings"]),
        "sent": sent,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Quickshell unified agenda helper")
    parser.add_argument("--query", action="store_true", help="Output JSON agenda payload")
    parser.add_argument("--month", type=str, default="", help="Target month YYYY-MM")
    parser.add_argument("--horizon", type=int, default=7, help="Upcoming horizon days")
    parser.add_argument("--sync-urls", action="store_true", help="Fetch remote ICS URLs into cache")
    parser.add_argument("--check-reminders", action="store_true", help="Check and fire desktop reminders")
    args = parser.parse_args()

    if args.sync_urls:
        cfg = load_config()
        n = sync_urls(cfg, force=True)
        print(json.dumps({"synced": n}))
        return 0

    if args.check_reminders:
        print(json.dumps(check_reminders()))
        return 0

    payload = build_query(args.month or None, args.horizon)
    print(json.dumps(payload, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
