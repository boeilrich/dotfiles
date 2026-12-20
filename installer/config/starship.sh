# shellcheck shell=bash disable=SC2034,SC2088 # read through indirect expansion; ~ is expanded by install.sh
DESC_starship="starship prompt and its config"
GROUP_starship=software
PKGS_starship_brew="starship"
LINKS_starship="starship/.config/starship.toml:~/.config/starship.toml"

setup_starship() {
    local url="https://github.com/starship/starship/releases/latest/download/starship-$ARCH-unknown-linux-musl.tar.gz"
    [[ $OS == linux ]] || return 0
    if have starship; then
        log "skipping starship: it is already installed"
        return 0
    fi
    fetch "$url" "$url.sha256"
    mkdir -p ~/.local/bin
    tar -xzf "$FETCHED" -C ~/.local/bin starship
}
