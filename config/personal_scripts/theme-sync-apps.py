#!/usr/bin/env python3
"""Sync active Hyprland desktop theme palette to terminal & TUI apps.

Targets:
  - btop : ~/.config/btop/themes/hypr-theme.theme
  - yazi : ~/.config/yazi/theme.toml
  - cava : ~/.config/cava/themes/hypr-theme
"""

from __future__ import annotations

import os
import re
import signal
import sys
import tempfile
from pathlib import Path

CONFIG_DIR = Path.home() / ".config"
THEMES_DIR = CONFIG_DIR / "hypr-themes"
CURRENT_FILE = THEMES_DIR / "current"

# Curated OLED pitch-dark surfaces matching shell.qml themeCatalog
THEME_SURFACES: dict[str, dict[str, str]] = {
    "sumi-ink": {
        "bg": "#040406",
        "surface": "#0b0b0f",
        "elevated": "#14141a",
        "border": "#2a2a32",
        "fg": "#ece7df",
        "muted": "#7d7973",
        "muted_hi": "#a8a39b",
        "accent": "#dc2626",
        "signal": "#ef4444",
    },
    "monolith": {
        "bg": "#060608",
        "surface": "#0e0e12",
        "elevated": "#18181e",
        "border": "#2e2e36",
        "fg": "#f4f1ea",
        "muted": "#7c7a76",
        "muted_hi": "#b0ada6",
        "accent": "#f4f1ea",
        "signal": "#dc2626",
    },
    "kintsugi": {
        "bg": "#07070b",
        "surface": "#0f0f16",
        "elevated": "#181822",
        "border": "#2d2b3b",
        "fg": "#ebe9f2",
        "muted": "#7c788d",
        "muted_hi": "#aba6be",
        "accent": "#9a8ec2",
        "signal": "#c0b8d8",
    },
    "nordic": {
        "bg": "#080b10",
        "surface": "#10151e",
        "elevated": "#18202c",
        "border": "#2b3647",
        "fg": "#e5ecf4",
        "muted": "#728194",
        "muted_hi": "#9fb1c7",
        "accent": "#7aa2c4",
        "signal": "#d97777",
    },
    "matcha": {
        "bg": "#060806",
        "surface": "#0d120e",
        "elevated": "#151d17",
        "border": "#263329",
        "fg": "#f1efe6",
        "muted": "#6e786b",
        "muted_hi": "#a5b0a0",
        "accent": "#a3c962",
        "signal": "#e06c65",
    },
    "terracotta": {
        "bg": "#080605",
        "surface": "#110d0b",
        "elevated": "#1a1411",
        "border": "#332823",
        "fg": "#f5ede4",
        "muted": "#75665b",
        "muted_hi": "#b5a395",
        "accent": "#e05a33",
        "signal": "#e6c296",
    },
    "yozakura": {
        "bg": "#09070b",
        "surface": "#120e15",
        "elevated": "#1c1521",
        "border": "#33283a",
        "fg": "#f5eef2",
        "muted": "#827280",
        "muted_hi": "#b8a6b4",
        "accent": "#dfa3b7",
        "signal": "#f0c6d5",
    },
    "saffron": {
        "bg": "#080705",
        "surface": "#110f0a",
        "elevated": "#1a1710",
        "border": "#332e21",
        "fg": "#f7f3e6",
        "muted": "#827b6a",
        "muted_hi": "#b8b09a",
        "accent": "#f4c430",
        "signal": "#e06c5a",
    },
}


def hex_to_rgb(hx: str) -> tuple[int, int, int]:
    hx = hx.strip().lstrip("#")
    if len(hx) != 6:
        return (220, 38, 38)
    return (int(hx[0:2], 16), int(hx[2:4], 16), int(hx[4:6], 16))


def rgb_to_hex(rgb: tuple[int, int, int]) -> str:
    return "#{:02x}{:02x}{:02x}".format(
        max(0, min(255, rgb[0])),
        max(0, min(255, rgb[1])),
        max(0, min(255, rgb[2])),
    )


def blend(c1: str, c2: str, t: float) -> str:
    r1, g1, b1 = hex_to_rgb(c1)
    r2, g2, b2 = hex_to_rgb(c2)
    return rgb_to_hex((
        round(r1 + (r2 - r1) * t),
        round(g1 + (g2 - g1) * t),
        round(b1 + (b2 - b1) * t),
    ))


def contrast_fg(bg_hex: str) -> str:
    r, g, b = hex_to_rgb(bg_hex)
    lum = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0
    return "#040406" if lum > 0.45 else "#f7f7f5"


def parse_meta(meta_path: Path) -> dict[str, str]:
    out: dict[str, str] = {}
    if not meta_path.is_file():
        return out
    for line in meta_path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        v = v.strip()
        if len(v) >= 2 and v[0] == v[-1] and v[0] in ('"', "'"):
            v = v[1:-1]
        out[k.strip()] = v
    return out


def resolve_palette(theme_id: str) -> dict[str, str]:
    meta = parse_meta(THEMES_DIR / theme_id / "meta.conf")
    base = dict(THEME_SURFACES.get(theme_id, THEME_SURFACES["sumi-ink"]))
    # Respect meta.conf accent/signal if present
    if re.fullmatch(r"#[0-9a-fA-F]{6}", meta.get("THEME_ACCENT", "")):
        base["accent"] = meta["THEME_ACCENT"].lower()
    if re.fullmatch(r"#[0-9a-fA-F]{6}", meta.get("THEME_SIGNAL", "")):
        base["signal"] = meta["THEME_SIGNAL"].lower()

    base["id"] = theme_id
    base["name"] = meta.get("THEME_NAME", theme_id)
    base["accent_fg"] = contrast_fg(base["accent"])
    base["signal_fg"] = contrast_fg(base["signal"])
    base["accent_dim"] = blend(base["bg"], base["accent"], 0.35)
    base["accent_mid"] = blend(base["bg"], base["accent"], 0.68)
    base["accent_hi"] = blend(base["accent"], base["fg"], 0.30)
    base["signal_dim"] = blend(base["bg"], base["signal"], 0.40)
    return base


def atomic_write(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(content)
        os.replace(tmp_name, path)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise


def write_btop(p: dict[str, str]) -> None:
    content = f"""# Auto-generated by theme-sync-apps.py — Theme: {p['name']} ({p['id']})
# Pitch-black OLED background with surgical theme accents

theme[main_bg]=""
theme[main_fg]="{p['fg']}"
theme[title]="{p['accent']}"
theme[hi_fg]="{p['accent']}"
theme[selected_bg]="{p['accent']}"
theme[selected_fg]="{p['accent_fg']}"
theme[inactive_fg]="{p['muted']}"
theme[graph_text]="{p['muted_hi']}"
theme[meter_bg]="{p['elevated']}"
theme[proc_misc]="{p['accent_hi']}"

# Architectural hairline box outlines
theme[cpu_box]="{p['border']}"
theme[mem_box]="{p['border']}"
theme[net_box]="{p['border']}"
theme[proc_box]="{p['border']}"
theme[div_line]="{p['elevated']}"

# CPU & temperature gradients (deep obsidian -> theme accent -> signal)
theme[temp_start]="{p['accent_dim']}"
theme[temp_mid]="{p['accent']}"
theme[temp_end]="{p['signal']}"

theme[cpu_start]="{p['accent_dim']}"
theme[cpu_mid]="{p['accent']}"
theme[cpu_end]="{p['accent_hi']}"

# Memory / disk meters
theme[free_start]="{p['muted']}"
theme[free_mid]=""
theme[free_end]="{p['muted_hi']}"

theme[cached_start]="{p['accent_dim']}"
theme[cached_mid]=""
theme[cached_end]="{p['accent_mid']}"

theme[available_start]="{p['accent_mid']}"
theme[available_mid]=""
theme[available_end]="{p['accent']}"

theme[used_start]="{p['accent']}"
theme[used_mid]=""
theme[used_end]="{p['signal']}"

# Network graphs
theme[download_start]="{p['accent_dim']}"
theme[download_mid]="{p['accent']}"
theme[download_end]="{p['accent_hi']}"

theme[upload_start]="{p['signal_dim']}"
theme[upload_mid]="{p['signal']}"
theme[upload_end]="{p['fg']}"

# Process mini-graphs
theme[process_start]="{p['accent_dim']}"
theme[process_mid]="{p['accent']}"
theme[process_end]="{p['signal']}"
"""
    atomic_write(CONFIG_DIR / "btop" / "themes" / "hypr-theme.theme", content)


def write_yazi(p: dict[str, str]) -> None:
    content = f"""# Auto-generated by theme-sync-apps.py — Theme: {p['name']} ({p['id']})
# Pitch-black OLED glass aesthetic with surgical theme accents

[mgr]
cwd = {{ fg = "{p['accent']}", bold = true }}

hovered = {{ fg = "{p['accent_fg']}", bg = "{p['accent']}", bold = true }}
preview_hovered = {{ bg = "{p['elevated']}", underline = true }}

find_keyword = {{ fg = "{p['accent_fg']}", bg = "{p['accent']}", bold = true }}
find_position = {{ fg = "{p['accent']}", bg = "reset", bold = true }}

symlink_target = {{ fg = "{p['muted_hi']}", italic = true }}

marker_copied = {{ fg = "{p['accent']}", bg = "{p['accent']}" }}
marker_cut = {{ fg = "{p['signal']}", bg = "{p['signal']}" }}
marker_marked = {{ fg = "{p['accent_hi']}", bg = "{p['accent_hi']}" }}
marker_selected = {{ fg = "{p['accent']}", bg = "{p['accent']}" }}

count_copied = {{ fg = "{p['accent_fg']}", bg = "{p['accent']}" }}
count_cut = {{ fg = "{p['signal_fg']}", bg = "{p['signal']}" }}
count_selected = {{ fg = "{p['accent_fg']}", bg = "{p['accent_hi']}" }}

border_symbol = "│"
border_style = {{ fg = "{p['border']}" }}

[tabs]
active = {{ fg = "{p['accent_fg']}", bg = "{p['accent']}", bold = true }}
inactive = {{ fg = "{p['muted_hi']}", bg = "{p['surface']}" }}
sep_inner = {{ open = "", close = "" }}
sep_outer = {{ open = "", close = "" }}

[mode]
normal_main = {{ fg = "{p['accent_fg']}", bg = "{p['accent']}", bold = true }}
normal_alt = {{ fg = "{p['accent']}", bg = "{p['elevated']}" }}

select_main = {{ fg = "{p['accent_fg']}", bg = "{p['accent_hi']}", bold = true }}
select_alt = {{ fg = "{p['accent_hi']}", bg = "{p['elevated']}" }}

unset_main = {{ fg = "{p['signal_fg']}", bg = "{p['signal']}", bold = true }}
unset_alt = {{ fg = "{p['signal']}", bg = "{p['elevated']}" }}

[status]
overall = {{ fg = "{p['fg']}", bg = "{p['surface']}" }}
sep_left = {{ open = "", close = "" }}
sep_right = {{ open = "", close = "" }}

perm_sep = {{ fg = "{p['border']}" }}
perm_type = {{ fg = "{p['accent']}" }}
perm_read = {{ fg = "{p['fg']}" }}
perm_write = {{ fg = "{p['signal']}" }}
perm_exec = {{ fg = "{p['accent_hi']}" }}

progress_label = {{ fg = "{p['fg']}", bold = true }}
progress_normal = {{ fg = "{p['accent']}", bg = "{p['elevated']}" }}
progress_error = {{ fg = "{p['signal']}", bg = "{p['elevated']}" }}

[which]
cols = 3
mask = {{ bg = "{p['bg']}" }}
cand = {{ fg = "{p['accent']}", bold = true }}
rest = {{ fg = "{p['muted']}" }}
desc = {{ fg = "{p['fg']}" }}
separator = " · "
separator_style = {{ fg = "{p['border']}" }}

[confirm]
border = {{ fg = "{p['accent']}" }}
title = {{ fg = "{p['accent']}", bold = true }}
content = {{ fg = "{p['fg']}" }}
list = {{ fg = "{p['muted_hi']}" }}
btn_yes = {{ fg = "{p['accent_fg']}", bg = "{p['accent']}", bold = true }}
btn_no = {{ fg = "{p['muted_hi']}" }}

[spot]
border = {{ fg = "{p['accent']}" }}
title = {{ fg = "{p['accent']}", bold = true }}
tbl_col = {{ fg = "{p['muted_hi']}" }}
tbl_cell = {{ fg = "{p['accent_fg']}", bg = "{p['accent']}", bold = true }}

[notify]
title_info = {{ fg = "{p['accent']}" }}
title_warn = {{ fg = "{p['accent_hi']}" }}
title_error = {{ fg = "{p['signal']}" }}

[pick]
border = {{ fg = "{p['accent']}" }}
active = {{ fg = "{p['accent']}", bold = true }}
inactive = {{ fg = "{p['fg']}" }}

[input]
border = {{ fg = "{p['accent']}" }}
title = {{ fg = "{p['accent']}" }}
value = {{ fg = "{p['fg']}" }}
selected = {{ reversed = true }}

[cmp]
border = {{ fg = "{p['accent']}" }}
active = {{ fg = "{p['accent_fg']}", bg = "{p['accent']}", bold = true }}
inactive = {{ fg = "{p['fg']}" }}

[tasks]
border = {{ fg = "{p['accent']}" }}
title = {{ fg = "{p['accent']}", bold = true }}
hovered = {{ fg = "{p['accent']}", underline = true }}

[help]
on = {{ fg = "{p['accent']}", bold = true }}
run = {{ fg = "{p['accent_hi']}" }}
desc = {{ fg = "{p['fg']}" }}
hovered = {{ fg = "{p['accent_fg']}", bg = "{p['accent']}", bold = true }}
footer = {{ fg = "{p['accent_fg']}", bg = "{p['fg']}" }}

[filetype]
rules = [
  {{ mime = "image/*", fg = "{p['accent_hi']}" }},
  {{ mime = "{{video}}/*", fg = "{p['accent']}" }},
  {{ mime = "{{audio}}/*", fg = "{p['muted_hi']}" }},
  {{ mime = "application/{{zip,rar,7z*,tar,gzip,xz,zstd,bzip*,lzma,compress,archive,cpio,arj,xar,ms-cab*}}", fg = "{p['signal']}" }},
  {{ mime = "application/{{pdf,doc,rtf}}", fg = "{p['fg']}" }},
  {{ mime = "inode/empty", fg = "{p['muted']}" }},
  {{ url = "*/", fg = "{p['accent']}", bold = true }},
]
"""
    atomic_write(CONFIG_DIR / "yazi" / "theme.toml", content)


def write_cava(p: dict[str, str]) -> None:
    content = f"""# Auto-generated by theme-sync-apps.py — Theme: {p['name']} ({p['id']})
[color]
background = 'default'
foreground = '{p['accent']}'

gradient = 1
gradient_count = 4
gradient_color_1 = '{p['accent_dim']}'
gradient_color_2 = '{p['accent_mid']}'
gradient_color_3 = '{p['accent']}'
gradient_color_4 = '{p['accent_hi']}'
"""
    atomic_write(CONFIG_DIR / "cava" / "themes" / "hypr-theme", content)


def reload_live_apps() -> None:
    """Safely signal running standalone btop and cava without touching MediaStudio."""
    proc_root = Path("/proc")
    if not proc_root.is_dir():
        return

    my_uid = os.getuid()
    for entry in proc_root.iterdir():
        if not entry.name.isdigit():
            continue
        pid = int(entry.name)
        try:
            if entry.stat().st_uid != my_uid:
                continue
            comm = (entry / "comm").read_text(encoding="utf-8", errors="ignore").strip()
            if comm == "btop":
                os.kill(pid, signal.SIGUSR2)
            elif comm == "cava":
                cmdline = (entry / "cmdline").read_bytes().decode("utf-8", errors="ignore")
                # Never interrupt MediaStudio.qml's background PipeWire spectrum feeder
                if "qs-mediastudio-cava.conf" in cmdline:
                    continue
                os.kill(pid, signal.SIGUSR2)
        except OSError:
            continue


def main(argv: list[str]) -> int:
    reload_flag = False
    reload_only = False
    theme_id = ""
    for arg in argv:
        if arg == "--reload":
            reload_flag = True
        elif arg == "--reload-only":
            reload_only = True
        elif not arg.startswith("-"):
            theme_id = arg

    if reload_only:
        reload_live_apps()
        return 0

    if not theme_id:
        if CURRENT_FILE.is_file():
            theme_id = CURRENT_FILE.read_text(encoding="utf-8").strip()
        else:
            theme_id = "sumi-ink"

    if not (THEMES_DIR / theme_id / "meta.conf").is_file():
        print(f"theme-sync-apps.py: theme not found: {theme_id}", file=sys.stderr)
        return 1

    palette = resolve_palette(theme_id)
    write_btop(palette)
    write_yazi(palette)
    write_cava(palette)

    if reload_flag:
        reload_live_apps()

    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
