#!/usr/bin/env bash
# Kitty scrollback_pager using fast minimal Vim.
# Preserves exact scrolled viewport position (INPUT_LINE_NUMBER / CURSOR_LINE / CURSOR_COLUMN).
# Any yank (yy, v+y, V+y, Ctrl+v+y, yiw, 3yy, etc.) copies to Wayland clipboard and closes immediately.

set -euo pipefail

input_line="${1:-0}"
cursor_line="${2:-0}"
cursor_col="${3:-0}"

tmp="$(mktemp /tmp/kitty-sb.XXXXXX)"
vimrc="$(mktemp /tmp/kitty-sb-rc.XXXXXX)"
clip="$(mktemp -u /tmp/kitty-sb-clip.XXXXXX)"
trap 'rm -f "$tmp" "$vimrc" "$clip"' EXIT

# Strip ANSI OSC/DCS/APC/CSI (including colon-separated truecolor SGR like 38:2:R:G:B) and CR while keeping 1:1 line numbers
perl -pe 's/\e[\]P_^][^\a\e]*(?:\a|\e\\)//g; s/\e\[[\x30-\x3f]*[\x20-\x2f]*[\x40-\x7e]//g; s/\e[@-Z\\-_]//g; s/\r//g' > "$tmp"

# Compute exact Vim startup positioning so the viewport never jumps
pos_cmd="normal! G$"
if [[ "$input_line" =~ ^[0-9]+$ ]] && [ "$input_line" -gt 0 ]; then
    if [[ "$cursor_line" =~ ^[0-9]+$ ]] && [ "$cursor_line" -gt 0 ]; then
        target_line=$(( input_line + cursor_line - 1 ))
        target_col=$(( cursor_col > 0 ? cursor_col : 1 ))
        pos_cmd="call winrestview({'topline': ${input_line}, 'lnum': ${target_line}}) | execute 'normal! ${target_col}|'"
    else
        # User scrolled up: lock viewport to the exact scrolled position and put cursor in the middle
        pos_cmd="call cursor(${input_line}, 1) | normal! ztM"
    fi
fi

cat <<'EOF' > "$vimrc"
set nocompatible
set nomodifiable noswapfile nowrap
set ignorecase smartcase incsearch hlsearch
set laststatus=0 nonumber norelativenumber
set scrolloff=0
set ttimeoutlen=10
set clipboard=

function! s:CopyAndQuit() abort
  if v:event.operator !=# 'y'
    return
  endif
  let l:text = getreg(v:event.regname)
  if v:event.regtype ==# 'V' && l:text =~# "\n$"
    let l:text = strpart(l:text, 0, strlen(l:text) - 1)
  endif
  call writefile(split(l:text, "\n", 1), $KITTY_SB_CLIP, 'b')
  call timer_start(0, {-> execute('qa!')})
endfunction

autocmd TextYankPost * call s:CopyAndQuit()
nnoremap <silent> q :qa!<CR>
nnoremap <silent> <Esc> :qa!<CR>
EOF

KITTY_SB_CLIP="$clip" vim -N -u "$vimrc" -n -c "$pos_cmd" "$tmp" </dev/tty

if [ -f "$clip" ]; then
    setsid -w wl-copy < "$clip" >/dev/null 2>&1 || wl-copy < "$clip" >/dev/null 2>&1 || true
fi
