#!/usr/bin/env bash
# Open Kitty scrollback in fast minimal Vim; y / yy copies straight to Wayland clipboard and exits.

set -euo pipefail

tmp="$(mktemp /tmp/kitty-sb.XXXXXX)"
trap 'rm -f "$tmp"' EXIT

# Strip ANSI escapes and trailing blank lines so cursor lands on the last real output line
sed -E 's/\x1b\[[0-9;]*[a-zA-Z]//g' | awk '{ lines[NR] = $0; if ($0 ~ /[^[:space:]]/) last = NR } END { for (i = 1; i <= last; i++) print lines[i] }' > "$tmp"

exec vim -u NONE -n \
    -c 'set nomodifiable noswapfile nowrap ignorecase smartcase incsearch hlsearch laststatus=0 nonumber norelativenumber' \
    -c 'normal! G$' \
    -c 'nnoremap <silent> q :qa!<CR>' \
    -c 'nnoremap <silent> <Esc> :qa!<CR>' \
    -c 'vnoremap <silent> y y:call system("wl-copy", getreg("\""))<CR>:qa!<CR>' \
    -c 'nnoremap <silent> yy yy:call system("wl-copy", getreg("\""))<CR>:qa!<CR>' \
    -c 'nnoremap <silent> yw yiw:call system("wl-copy", getreg("\""))<CR>:qa!<CR>' \
    "$tmp" </dev/tty
