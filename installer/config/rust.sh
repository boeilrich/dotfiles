# shellcheck shell=bash disable=SC2034,SC2088 # read through indirect expansion; ~ is expanded by install.sh
DESC_rust="Rust toolchain for the editor: rustup, stable, rust-analyzer, clippy, rustfmt"
GROUP_rust=languages
PKGS_rust_dnf="gcc"

setup_rust() {
    local url
    if have rustup; then
        log "skipping rustup-init: rustup is already installed"
    else
        if [[ $OS == macos ]]; then
            url="https://static.rust-lang.org/rustup/dist/$ARCH-apple-darwin/rustup-init"
        else
            url="https://static.rust-lang.org/rustup/dist/$ARCH-unknown-linux-gnu/rustup-init"
        fi
        fetch "$url" "$url.sha256"
        chmod +x "$FETCHED"
        # --no-modify-path: ~/.zshenv and ~/.zshrc are links into the repo.
        "$FETCHED" -y --no-modify-path --default-toolchain stable </dev/null
    fi
    rustup show active-toolchain >/dev/null 2>&1 || rustup default stable
    rustup component add rust-analyzer rust-src clippy rustfmt
}
