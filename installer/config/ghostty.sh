# shellcheck shell=bash disable=SC2034,SC2088 # read through indirect expansion; ~ is expanded by install.sh
DESC_ghostty="Ghostty config: themes, cursor shader, CommitMono font (Ghostty itself is not installed)"
GROUP_ghostty=software
PKGS_ghostty_dnf="fontconfig"
PKGS_ghostty_brew="cask:font-commit-mono"
LINKS_ghostty="ghostty/.config/ghostty:~/.config/ghostty"

setup_ghostty() {
    local fonts=~/.local/share/fonts/CommitMono
    [[ $OS == linux ]] || return 0
    # Not "fc-list | grep -q": grep exiting early SIGPIPEs fc-list, which pipefail reports as failure.
    if [[ $(fc-list : family) == *CommitMono* ]]; then
        log "skipping CommitMono: the font is already installed"
    else
        fetch https://github.com/eigilnikolajsen/commit-mono/releases/download/v1.143/CommitMono-1.143.zip \
            f7d1f26a7c7554800a996f76f5d706bf0648b936ca2a66b5bc4d46e3a2c49ed0
        mkdir -p "$fonts"
        unzip -joq "$FETCHED" '*.otf' -d "$fonts"
    fi
    if [[ -d $fonts ]]; then fc-cache -f "$fonts"; fi
}
