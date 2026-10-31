HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt HIST_IGNORE_ALL_DUPS SHARE_HISTORY

export EDITOR=nvim
export VISUAL=nvim
bindkey -e

if [[ $OSTYPE != darwin* ]]; then
  export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/ssh-agent.socket"
fi

typeset -U path
path=($HOME/.cargo/bin $path)
[[ -f $HOME/.cargo/env ]] && . "$HOME/.cargo/env"

autoload -Uz compinit && compinit
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'

# autosuggestions (path probe from before)
# prompt
eval "$(starship init zsh)"
