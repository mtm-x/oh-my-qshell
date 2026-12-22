#!/usr/bin/env bash
# Resolve relative / git-root / ~ / file:// paths with optional :line[:col] or #Lline and open in Vim.
# Usage: kitty-open-vim.sh <matched-token>

set -euo pipefail

raw="${1:-}"
if [ -z "$raw" ]; then
    exit 0
fi

# Strip surrounding quotes/backticks/brackets/trailing punctuation
raw="${raw#[\"\'\`\(\[\<]}"
raw="${raw%[\"\'\`\)\]\>,;.]}"

# Open HTTP(S) URLs directly in the default browser (Zen) and exit overlay immediately
if [[ "$raw" =~ ^https?:// ]]; then
    setsid -f xdg-open "$raw" </dev/null >/dev/null 2>&1
    exit 0
fi

line=""
col=""

# Handle file:// URLs and #L123 / #L123-L145
if [[ "$raw" == file://* ]]; then
    raw="${raw#file://}"
fi
if [[ "$raw" =~ ^(.+)#L([0-9]+)(-L[0-9]+)?$ ]]; then
    raw="${BASH_REMATCH[1]}"
    line="${BASH_REMATCH[2]}"
fi

# Handle path:line:col or path:line (only if the raw string itself isn't an existing file)
if [ ! -e "$raw" ]; then
    if [[ "$raw" =~ ^(.+):([0-9]+):([0-9]+):?$ ]]; then
        raw="${BASH_REMATCH[1]}"
        line="${BASH_REMATCH[2]}"
        col="${BASH_REMATCH[3]}"
    elif [[ "$raw" =~ ^(.+):([0-9]+):?$ ]]; then
        raw="${BASH_REMATCH[1]}"
        line="${BASH_REMATCH[2]}"
    fi
fi

# Expand leading ~/ (quote ~/ so bash doesn't tilde-expand the pattern itself)
if [[ "$raw" == "~/"* ]]; then
    raw="${HOME}/${raw#"~/"}"
fi

resolve_path() {
    local cand="$1"
    local stripped=""
    if [[ "$cand" == a/* || "$cand" == b/* ]]; then
        stripped="${cand#[ab]/}"
    fi

    # 1. Exact path (absolute or relative to current working directory)
    if [ -e "$cand" ]; then
        printf '%s\n' "$cand"
        return 0
    fi
    if [ -n "$stripped" ] && [ -e "$stripped" ]; then
        printf '%s\n' "$stripped"
        return 0
    fi

    # Only search bases for relative paths
    if [[ "$cand" != /* ]]; then
        # 2. Git repo root (handles git status / git diff / rg run from a subdirectory)
        local git_root=""
        git_root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
        if [ -n "$git_root" ]; then
            if [ -e "${git_root}/${cand}" ]; then
                printf '%s\n' "${git_root}/${cand}"
                return 0
            fi
            if [ -n "$stripped" ] && [ -e "${git_root}/${stripped}" ]; then
                printf '%s\n' "${git_root}/${stripped}"
                return 0
            fi
        fi

        # 3. Walk up up to 4 parent directories
        local dir="$PWD"
        for _ in 1 2 3 4; do
            dir="$(dirname "$dir")"
            [ "$dir" = "/" ] && break
            if [ -e "${dir}/${cand}" ]; then
                printf '%s\n' "${dir}/${cand}"
                return 0
            fi
            if [ -n "$stripped" ] && [ -e "${dir}/${stripped}" ]; then
                printf '%s\n' "${dir}/${stripped}"
                return 0
            fi
        done

        # 4. Fallback to $HOME and $HOME/.config
        for base in "$HOME" "$HOME/.config"; do
            if [ -e "${base}/${cand}" ]; then
                printf '%s\n' "${base}/${cand}"
                return 0
            fi
        done
    fi

    printf '%s\n' "$cand"
}

target="$(resolve_path "$raw")"

if [ -n "$line" ] && [ -n "$col" ]; then
    exec vim "+call cursor(${line},${col})" "$target"
elif [ -n "$line" ]; then
    exec vim "+${line}" "$target"
else
    exec vim "$target"
fi
