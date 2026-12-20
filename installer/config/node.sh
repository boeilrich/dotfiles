# shellcheck shell=bash disable=SC2034,SC2088 # read through indirect expansion; ~ is expanded by install.sh
DESC_node="Node for the editor: nvm and the current LTS release"
GROUP_node=languages

setup_node() {
    # A clone, not nvm's install script: that would edit ~/.zshrc, a link into the repo.
    git_clone https://github.com/nvm-sh/nvm.git v0.42.0 ~/.nvm
    if ! nvm_run which default >/dev/null 2>&1; then
        nvm_run install --lts
        nvm_run alias default 'lts/*'
    fi
}
