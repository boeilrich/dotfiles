# shellcheck shell=bash disable=SC2034,SC2088 # read through indirect expansion; ~ is expanded by install.sh
DESC_zsh="zsh config: history, completion, fzf keys, prompt; makes zsh the login shell"
GROUP_zsh=software
REQ_zsh="starship"
PKGS_zsh_dnf="fzf"
PKGS_zsh_brew="fzf"
LINKS_zsh="
    zsh/.zshenv:~/.zshenv
    zsh/.zshrc:~/.zshrc
"

setup_zsh() {
    local shell
    if [[ $OS == macos ]]; then
        shell=$(dscl . -read "/Users/$(id -un)" UserShell | awk '{print $2}')
    else
        shell=$(getent passwd "$(id -un)" | cut -d: -f7)
    fi
    case $shell in
    */zsh) ;;
    *) if [[ $OS == macos ]]; then chsh -s /bin/zsh; else sudo usermod -s "$(command -v zsh)" "$(id -un)"; fi ;;
    esac
}
