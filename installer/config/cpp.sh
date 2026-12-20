# shellcheck shell=bash disable=SC2034,SC2088 # read through indirect expansion; ~ is expanded by install.sh
DESC_cpp="C/C++ configs (.clang-format, .clang-tidy, clangd) and the clang tools"
GROUP_cpp=languages
PKGS_cpp_dnf="clang clang-tools-extra"
PKGS_cpp_brew="llvm"
LINKS_cpp="
    cpp/.clang-format:~/.clang-format
    cpp/.clang-tidy:~/.clang-tidy
    cpp/.config/clangd:~/.config/clangd
"

setup_cpp() {
    # Homebrew's llvm is keg-only: its tools are not on PATH.
    if [[ $OS == macos ]]; then
        mkdir -p ~/.local/bin
        for t in clangd clang-format clang-tidy; do ln -sf "$(brew --prefix llvm)/bin/$t" ~/.local/bin/$t; done
    fi
}
