setopt INTERACTIVE_COMMENTS

# History
HISTFILE="$HOME/.zsh_history"
HISTSIZE=50000
SAVEHIST=50000
setopt HIST_IGNORE_ALL_DUPS
setopt SHARE_HISTORY
setopt HIST_IGNORE_SPACE
setopt HIST_REDUCE_BLANKS
setopt EXTENDED_HISTORY

# Keybinds
bindkey -e

# Word movement (Ctrl/Alt + Left/Right)
bindkey '^[[1;5C' forward-word
bindkey '^[[1;5D' backward-word
bindkey '^[[1;3C' forward-word
bindkey '^[[1;3D' backward-word

# Line navigation (Home/End, normal + application mode)
bindkey '^[[H' beginning-of-line
bindkey '^[OH' beginning-of-line
bindkey '^[[F' end-of-line
bindkey '^[OF' end-of-line

# Deletion
bindkey '^[[3~'   delete-char        # Delete
bindkey '^H'      backward-kill-word # Ctrl+Backspace
bindkey '^[[3;5~' kill-word          # Ctrl+Delete

# Completion
bindkey '^[[Z' reverse-menu-complete # Shift+Tab

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"

# Completion directories (must come before compinit)
fpath=("$HOME/.docker/completions" $fpath)

# Autocompletion
mkdir -p "$HOME/.cache/zsh/compcache"
autoload -Uz compinit

# Full check only when the cache is older than a day; touch it, because compinit leaves an unchanged cache as it is
zcompdump="${ZDOTDIR:-$HOME}/.zcompdump"
if [ -n "$(find "$zcompdump" -mmin +1440 2>/dev/null)" ]; then compinit && touch "$zcompdump"; else compinit -C; fi
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' completer _complete _approximate
zstyle ':completion:*' special-dirs true

zstyle ':completion:*' use-cache yes
zstyle ':completion:*' cache-path "$HOME/.cache/zsh/compcache"

command -v fzf >/dev/null && source <(fzf --zsh)

# SSH agent: keep a working agent (forwarded, desktop); otherwise use the systemd user agent if it's running
if [ ! -S "$SSH_AUTH_SOCK" ] && [ -S "$XDG_RUNTIME_DIR/ssh-agent.socket" ]; then
  export SSH_AUTH_SOCK=$XDG_RUNTIME_DIR/ssh-agent.socket
fi

# Starship prompt
eval "$(starship init zsh)"
