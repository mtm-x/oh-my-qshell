#!/usr/bin/env bash
# Open Kitty scrollback in fast minimal Vim.
# Any yank (yy, v+y, V+y, Ctrl+v+y, yiw, 3yy, etc.) copies to Wayland clipboard and closes immediately.

set -euo pipefail

tmp="$(mktemp /tmp/kitty-sb.XXXXXX)"
vimrc="$(mktemp /tmp/kitty-sb-rc.XXXXXX)"
trap 'rm -f "$tmp" "$vimrc"' EXIT

# Strip ANSI escapes and trailing blank lines so cursor lands on the last real output line
sed -E 's/\x1b\[[0-9;]*[a-zA-Z]//g' \
    | awk '{ lines[NR] = $0; if ($0 ~ /[^[:space:]]/) last = NR } END { for (i = 1; i <= last; i++) print lines[i] }' > "$tmp"

cat <<'EOF' > "$vimrc"
set nocompatible
set nomodifiable noswapfile nowrap
set ignorecase smartcase incsearch hlsearch
set laststatus=0 nonumber norelativenumber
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
  let l:clip = tempname()
  call writefile(split(l:text, "\n", 1), l:clip, 'b')
  call system('setsid -f sh -c ''wl-copy < "$1"; rm -f "$1"'' _ ' . shellescape(l:clip) . ' </dev/null >/dev/null 2>&1')
  call timer_start(0, {-> execute('qa!')})
endfunction

autocmd TextYankPost * call s:CopyAndQuit()
nnoremap <silent> q :qa!<CR>
nnoremap <silent> <Esc> :qa!<CR>
EOF

vim -N -u "$vimrc" -n -c 'normal! G$' "$tmp" </dev/tty
