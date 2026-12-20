# shellcheck shell=bash disable=SC2034,SC2088 # read through indirect expansion; ~ is expanded by install.sh
DESC_nvim="Neovim config: plugins, treesitter parsers, LSP servers, formatters (Neovim itself is not installed)"
GROUP_nvim=software
REQ_nvim="rust node cpp"
PKGS_nvim_dnf="ripgrep fd-find tree-sitter-cli gcc gcc-c++ make cmake python3 python3-pip glslang"
PKGS_nvim_brew="ripgrep fd tree-sitter-cli cmake glslang"
LINKS_nvim="nvim/.config/nvim:~/.config/nvim"

setup_nvim() {
    # First: every nvim start below loads the config, and lazy.nvim rewrites the lock file; it
    # must stay as committed.
    preserve nvim/.config/nvim/lazy-lock.json
    have nvim || die "neovim is not installed"
    nvim --headless -c 'if !has("nvim-0.12") | cquit | endif' -c qa </dev/null || die "neovim 0.12 or newer is needed"
    # lazy.nvim's own bootstrap waits for a keypress on failure, so clone it here.
    git_clone https://github.com/folke/lazy.nvim.git stable ~/.local/share/nvim/lazy/lazy.nvim
    nvim --headless '+Lazy! restore' +qa </dev/null
    MASON_TOOLS='stylua shellcheck shfmt gersemi' nvim --headless -c "luafile $REPO/installer/nvim-bootstrap.lua" +qa </dev/null
}
