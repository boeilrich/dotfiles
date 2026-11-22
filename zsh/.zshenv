typeset -U path fpath

export EDITOR=nvim
export VISUAL=nvim

path=("$HOME/.local/bin" "$HOME/.opencode/bin" $path)

[[ -f $HOME/.cargo/env ]] && . "$HOME/.cargo/env"
