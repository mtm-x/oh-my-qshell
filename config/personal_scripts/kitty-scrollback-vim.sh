#!/usr/bin/env bash
# Open Kitty scrollback in fast minimal Vim.
# Any yank (yy, v+y, V+y, Ctrl+v+y, yiw, 3yy, etc.) copies to Wayland clipboard and closes immediately.

set -euo pipefail

tmp="$(mktemp /tmp/kitty-sb.XXXXXX)"
vimrc="$(mktemp /tmp/kitty-sb-rc.XXXXXX)"
clip="$(mktemp -u /tmp/kitty-sb-clip.XXXXXX)"
trap 'rm -f "$tmp" "$vimrc" "$clip"' EXIT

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
  call writefile(split(l:text, "\n", 1), $KITTY_SB_CLIP, 'b')
  call timer_start(0, {-> execute('qa!')})
endfunction

autocmd TextYankPost * call s:CopyAndQuit()
nnoremap <silent> q :qa!<CR>
nnoremap <silent> <Esc> :qa!<CR>
EOF

KITTY_SB_CLIP="$clip" vim -N -u "$vimrc" -n -c 'normal! G$' "$tmp" </dev/tty

# Copy AFTER Vim exits, in a detached session so wl-copy's Wayland owner survives overlay close,
# while waiting synchronously for wl-copy to finish reading $clip before trap deletes it.
if [ -f "$clip" ]; then
    setsid -w wl-copy < "$clip" >/dev/null 2>&1 || wl-copy < "$clip" >/dev/null 2>&1 || true
fi
