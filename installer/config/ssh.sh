# shellcheck shell=bash disable=SC2034,SC2088 # read through indirect expansion; ~ is expanded by install.sh
DESC_ssh="ssh config: client config, public keys, ssh-agent (file by file: ~/.ssh holds private keys)"
GROUP_ssh=software
LINKS_ssh="
    ssh/.ssh/config:~/.ssh/config
    ssh/.ssh/personal_ed25519.pub:~/.ssh/personal_ed25519.pub
    ssh/.ssh/work_ed25519.pub:~/.ssh/work_ed25519.pub
    ssh/.ssh/uni_ed25519.pub:~/.ssh/uni_ed25519.pub
"

setup_ssh() {
    chmod 700 ~/.ssh
    [[ $OS == linux ]] || return 0
    if systemctl --user cat ssh-agent.socket >/dev/null 2>&1; then
        systemctl --user enable --now ssh-agent.socket
    else
        warn "no systemd user ssh-agent.socket here; .zshrc falls back to the existing agent"
    fi
}
