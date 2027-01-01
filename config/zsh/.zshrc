# Standalone interactive Zsh configuration

# History
export HISTFILE="${HISTFILE:-$ZDOTDIR/.zsh_history}"
export HISTSIZE=10000
export SAVEHIST=10000

# Optional terminal startup art
if command -v pokego >/dev/null 2>&1; then
    pokego --no-title -r 1,3,6
elif command -v pokemon-colorscripts >/dev/null 2>&1; then
    pokemon-colorscripts --no-title -r 1,3,6
fi

# Oh-My-Zsh & plugins
for _zsh_path in /usr/share/oh-my-zsh /usr/local/share/oh-my-zsh "$HOME/.oh-my-zsh"; do
    [[ -d $_zsh_path ]] && export ZSH="$_zsh_path" && break
done
unset _zsh_path

ZSH_DISABLE_COMPFIX=true
DISABLE_AUTO_UPDATE=true
DISABLE_AUTO_TITLE=true
ZSH_COMPDUMP="${ZDOTDIR:-$HOME/.config/zsh}/.zcompdump"
ZSH_AUTOSUGGEST_MANUAL_REBIND=1
export ZSH_AUTOSUGGEST_STRATEGY=(history completion)
zstyle ':omz:alpha:lib:git' async-prompt no

plugins=(git sudo zsh-autosuggestions zsh-syntax-highlighting)

if [[ -r "$ZSH/oh-my-zsh.sh" ]]; then
    source "$ZSH/oh-my-zsh.sh"
    _comp_options+=(globdots)
fi

# Replace harsh green background on world-writable dirs (ow/tw) with underlined bold blue
if [[ -z "$LS_COLORS" ]] && command -v dircolors >/dev/null 2>&1; then
    eval "$(dircolors -b)"
fi
LS_COLORS="${LS_COLORS%:}"
LS_COLORS="${LS_COLORS%:ow=01;04;34:tw=01;04;34}:ow=01;04;34:tw=01;04;34"
export LS_COLORS
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

# Starship prompt (cached init + static pre-render per precmd)
if command -v starship >/dev/null 2>&1; then
    export STARSHIP_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/starship"
    export STARSHIP_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/starship/starship.toml"
    _starship_init="$STARSHIP_CACHE/init.zsh"
    _starship_bin="$(command -v starship)"
    if [[ ! -r "$_starship_init" || "$_starship_bin" -nt "$_starship_init" ]]; then
        mkdir -p "$STARSHIP_CACHE"
        starship init zsh >| "$_starship_init"
    fi
    export _STARSHIP_BIN="$_starship_bin"
    source "$_starship_init"
    unset _starship_init _starship_bin
    _starship_render_static() {
        PROMPT="$("$_STARSHIP_BIN" prompt --terminal-width="$COLUMNS" --keymap="${KEYMAP:-}" --status="${STARSHIP_CMD_STATUS:-}" --pipestatus="${STARSHIP_PIPE_STATUS[*]:-}" --cmd-duration="${STARSHIP_DURATION:-}" --jobs="$STARSHIP_JOBS_COUNT")"
        RPROMPT=""
    }
    add-zsh-hook precmd _starship_render_static
    RPROMPT=""
fi

# Custom keybindings, helper functions & completions
[[ -r "$ZDOTDIR/conf.d/binds.zsh" ]] && source "$ZDOTDIR/conf.d/binds.zsh"
for _file in "$ZDOTDIR/functions/"*.zsh "$ZDOTDIR/completions/"*.zsh; do
    [[ -r "$_file" ]] && source "$_file"
done
unset _file

# Package manager & navigation helpers
alias c='clear' \
    in='yay -S' \
    un='yay -Rns' \
    up='yay -Syu' \
    pl='yay -Qs' \
    pa='yay -Ss' \
    vc='code' \
    ..='cd ..' \
    ...='cd ../..' \
    .3='cd ../../..' \
    .4='cd ../../../..' \
    .5='cd ../../../../..' \
    mkdir='mkdir -p'

# User environment & aliases
export EDITOR=vim
export CSCOPE_EDITOR=vim
export DOCKER_CLI_EXPERIMENTAL=enabled

alias dock=~/.config/personal_scripts/docker.sh
alias desk="~/.config/personal_scripts/monitor.sh --desk"
alias tv="~/.config/personal_scripts/monitor.sh --tv"
alias d1="docker exec -it training-test /bin/bash"
alias dd="docker exec -it training-test /bin/bash"
alias cscope='EDITOR=vim cscope'
alias lx="cd ~/Linux/linux_mainline/"
alias linux='cd "$HOME/workspace/Linux/linux_mainline"'
alias projects='cd "$HOME/Personal_projects"'
alias config='cd "$HOME/.config"'
alias xv6='cd "$HOME/Personal_projects/os/xv6-riscv"'

# Zephyr exports & helpers
export ZEPHYR_SDK_INSTALL_DIR=/opt/sdk/zephyr-sdk-1.0.0
zep() {
	cd "$HOME/zep/zephyr" || return 1
	source "$HOME/zep/.venv/bin/activate"
}

ws() {
	cd "$HOME/workspace"
}
os() {
	cd "$HOME/Personal_projects/os/my-os"
}

aur() {
	cd "$HOME/zep/zephyr-tricore" || return 1
	source "$HOME/zep/.venv/bin/activate"
	export PATH=/home/mtm/zep/aurix/deps/tricore-gcc/:$PATH && \
	export ZEPHYR_TOOLCHAIN_VARIANT=cross-compile && \
	export CROSS_COMPILE=/home/mtm/zep/aurix/deps/tricore-gcc/bin/tricore-elf- && \
	echo "TriCore Setup: GCC MODE Active"
}

zbuild() {
	local board="${1:-${ZEPHYR_BOARD:-nucleo_f411re}}"
	local build_dir="${2:-build}"
	shift $(( $# > 0 ? 1 : 0 ))
	shift $(( $# > 0 ? 1 : 0 ))
	west build -p auto -b "$board" -d "$build_dir" "$@"
}

zflash() {
	west flash --runner "${ZEPHYR_RUNNER:-openocd}" "$@"
}

ztest() {
	west twister -T . "$@"
}

kbuild() {
	local output_dir="${KBUILD_OUTPUT:-$HOME/.cache/kernel-build}"
	make O="$output_dir" LLVM=1 -j"$(nproc)" "$@"
}

kmenu() {
	local output_dir="${KBUILD_OUTPUT:-$HOME/.cache/kernel-build}"
	make O="$output_dir" LLVM=1 menuconfig
}

unalias md 2>/dev/null
function md {
	export GLOW_TEXT_SIZING=off 
	glow -w "$(tput cols)" -p "$1"
}

rf() {
	[[ -f build/CMakeCache.txt ]] || {
		print "Refusing: build/CMakeCache.txt was not found"
		return 1
	}
	rm -rf -- build
}

venv() {
	source "$HOME/zep/.venv/bin/activate"
}

tas() {
    local bin="/opt/Tools/DAS/8.3.0/bin/tas_server"

    if pgrep -f "$bin" >/dev/null 2>&1; then
        echo "tas_server is already running (PID: $(pgrep -f "$bin" | tr '\n' ' '))"
        return 0
    fi

    setsid nohup "$bin" >/tmp/tas_server.log 2>&1 < /dev/null &
    disown

    local pid=$!
    echo "tas_server started with PID: $pid"
}

alias tricore-gdb="/opt/Tools/tricore-gdb/bin/tricore-elf-gdb"
alias tricore-openocd="/opt/Tools/tricore-openocd/bin/openocd"
alias wb='zbuild'
alias wf='zflash'
alias dualwall="~/.config/personal_scripts/dual_wall.sh --source"
alias dualwallapp="~/.config/personal_scripts/dual_wall.sh --apply-only"
alias TAS_DIR="/home/mtm/aurix/das/TAS_V1_1_0/bin/"
alias hg="kitty +kitten hyperlinked_grep"
alias hp="~/.config/personal_scripts/hypr-profile"
alias vi="vim"
alias rpi="kitten ssh rpi"
