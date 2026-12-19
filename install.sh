#!/usr/bin/env bash
#
# install.sh - set up these dotfiles on Fedora (dnf) or macOS (Homebrew).
#
# USAGE
#   ./install.sh                  interactive picker (needs a terminal)
#   ./install.sh nvim zsh         install the named components, no picker
#   ./install.sh --all --yes      everything, no questions
#   ./install.sh --dry-run ...    print the plan and stop
#   ./install.sh --help
#
# CONCEPTS
#   A *component* is one thing you can choose to install (nvim, zsh, ...). Installing one means:
#   system packages -> tools that have no package -> symlinks into $HOME (GNU stow) -> setup.
#   Every component is declared in the registry below; adding one is a registry entry plus an
#   `install_<name>` function plus a name in COMPONENTS and RUN_ORDER, and a directory of the same
#   name in this repo if it has dotfiles. INSTALL.md lists exactly what each component installs.
#
# GUARANTEES
#   * Re-runnable: whatever is already in place is detected and skipped.
#   * Nothing is deleted: a file that is in the way of a symlink is moved to
#     ~/.dotfiles-backup/<timestamp>/ first.
#   * Third-party installers never edit tracked files: ~/.zshenv and ~/.zshrc are symlinks into this
#     repo, and rustup/nvm would append to them, so both are invoked in a way that avoids that.
#   * Tracked files are left as they were: the nvim step restores lazy-lock.json afterwards.
#
# PORTABILITY
#   Written for bash 3.2, which is what macOS ships: no associative arrays, no mapfile, no namerefs.
#   Lookup tables are therefore plain variables read through indirect expansion (see `comp`).

# The component registry below is read through indirect expansion (see `comp`), which shellcheck
# cannot follow, so it reports every registry variable as unused. It applies to this whole file.
# shellcheck disable=SC2034

set -euo pipefail

# =============================================================================================
# Constants
# =============================================================================================

# Declared and assigned separately so a failing command substitution is not masked by `readonly`.
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
readonly REPO BACKUP

# nvim-treesitter's `main` branch, which the config uses, requires neovim 0.12.
readonly NVIM_MIN_MINOR=12

# nvm is cloned at this tag rather than installed with its script (see GUARANTEES). Deliberately not
# called NVM_*: nvm.sh assigns to many variables with that prefix, and an assignment to a read-only
# variable aborts the script that sourced it.
readonly PINNED_NVM_TAG="v0.42.0"

readonly COMMIT_MONO_URL="https://github.com/eigilnikolajsen/commit-mono/releases/download/v1.143/CommitMono-1.143.zip"

# Mason packages that are not language servers. The servers themselves come from `ensure_installed`
# in nvim/.config/nvim/lua/plugins/mason.lua, which stays the single source of truth.
# (Handed to install/nvim-bootstrap.lua as $MASON_TOOLS; the constant has another name because a
# read-only variable cannot be assigned in a command prefix.)
readonly EXTRA_MASON_PACKAGES="stylua shellcheck shfmt gersemi"

# Components in the order the picker lists them, and the order they must be installed in
# (a component's requirements come before it).
readonly COMPONENTS="nvim zsh starship ghostty git ssh cpp rust node"
readonly RUN_ORDER="rust node starship cpp zsh ssh git ghostty nvim"

# The groups the picker and --list sort components into, in display order (see category_title).
readonly CATEGORIES="software languages"

# =============================================================================================
# Component registry
#
# One block of variables per component, read with `comp <name> <FIELD>`:
#   DESC      one line shown in the picker
#   CATEGORY  which group the picker files it under (one of CATEGORIES)
#   REQUIRES  components that are installed along with it
#   PKGS_dnf  system packages on Fedora   (single words, space separated)
#   PKGS_brew system packages on macOS    ("cask:name" is a Homebrew cask)
# `base` is not a component: its packages are installed whatever is selected.
#
# Dotfiles: a component's config lives in the top-level directory of this repo with the same name
# (nvim/, zsh/, cpp/, ...), a stow package that mirrors $HOME. Components without such a directory
# (rust, node) have no config to link.
# =============================================================================================

COMP_base_PKGS_dnf="stow git curl unzip tar gzip xz"
COMP_base_PKGS_brew="stow git"

COMP_nvim_DESC="Neovim: config, plugins, treesitter parsers, LSP servers, formatters"
COMP_nvim_CATEGORY="software"
# blink.cmp is compiled with cargo; mason installs some servers with npm; clangd and clang-format
# come from cpp.
COMP_nvim_REQUIRES="rust node cpp"
COMP_nvim_PKGS_dnf="neovim ripgrep fd-find tree-sitter-cli gcc gcc-c++ make cmake python3 python3-pip glslang"
COMP_nvim_PKGS_brew="neovim ripgrep fd tree-sitter-cli cmake glslang"

COMP_zsh_DESC="zsh: shell config, history, completion, fzf keybinds; makes zsh the login shell"
COMP_zsh_CATEGORY="software"
# .zshrc runs `starship init` unconditionally.
COMP_zsh_REQUIRES="starship"
COMP_zsh_PKGS_dnf="zsh fzf"
COMP_zsh_PKGS_brew="fzf"

COMP_starship_DESC="starship: shell prompt"
COMP_starship_CATEGORY="software"
COMP_starship_PKGS_brew="starship" # on Fedora it is a release tarball, see install_starship

COMP_ghostty_DESC="Ghostty: terminal config, cursor shader, CommitMono font"
COMP_ghostty_CATEGORY="software"
COMP_ghostty_PKGS_dnf="ghostty fontconfig"
COMP_ghostty_PKGS_brew="cask:ghostty cask:font-commit-mono"

COMP_git_DESC="git: config, per-folder identities, ssh commit signing"
COMP_git_CATEGORY="software"
# Commits are signed with ssh keys, which the ssh component sets up.
COMP_git_REQUIRES="ssh"
COMP_git_PKGS_dnf="git-lfs openssh-clients"
COMP_git_PKGS_brew="git-lfs"

COMP_ssh_DESC="ssh: client config, public keys, ssh-agent"
COMP_ssh_CATEGORY="software"
COMP_ssh_PKGS_dnf="openssh-clients"

COMP_cpp_DESC="C/C++: clang, clangd, clang-format, clang-tidy and their configs"
COMP_cpp_CATEGORY="languages"
COMP_cpp_PKGS_dnf="clang clang-tools-extra"
COMP_cpp_PKGS_brew="llvm"

COMP_rust_DESC="Rust: rustup, stable toolchain, rust-analyzer, clippy, rustfmt"
COMP_rust_CATEGORY="languages"
COMP_rust_PKGS_dnf="gcc" # rustc needs a C linker

COMP_node_DESC="Node: nvm and the current LTS release"
COMP_node_CATEGORY="languages"

# comp NAME FIELD
#   Print the registry value COMP_<NAME>_<FIELD>, or nothing if it is not set.
comp() {
    local var="COMP_$1_$2"
    printf '%s' "${!var:-}"
}

# category_title CATEGORY - print the heading shown for a category.
category_title() {
    case $1 in
    software) echo "Software" ;;
    languages) echo "Languages" ;;
    *) echo "$1" ;;
    esac
}

# deps_of COMPONENT
#   Print every component COMPONENT needs, directly or through another requirement (space
#   separated, not including COMPONENT itself).
deps_of() {
    local queue=$1 current dep out=""
    while [[ -n $queue ]]; do
        current=${queue%% *}
        queue=${queue#"$current"}
        queue=${queue# }
        for dep in $(comp "$current" REQUIRES); do
            if ! has_word "$out" "$dep"; then
                out="$out $dep"
                queue="${queue:+$queue }$dep"
            fi
        done
    done
    printf '%s\n' "${out# }"
}

# =============================================================================================
# Global state
# =============================================================================================

# Set by detect_platform.
OS=""   # linux | macos
PM=""   # dnf | brew
ARCH="" # x86_64 | aarch64

# Set from the command line.
ASSUME_YES=0
DRY_RUN=0

SELECTED="" # components to install (space separated), after dependency resolution
ADDED=""    # the part of SELECTED that was added because something else requires it
FAILED=0    # 1 if a non-fatal step failed; becomes the exit status

# lazy.nvim rewrites lazy-lock.json while installing, which would leave a tracked file modified.
# install_nvim snapshots the file; restore_lockfile (also run on exit) puts it back.
LOCKFILE=""

TMP="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles.XXXXXX")" # scratch space, removed on exit

# =============================================================================================
# Output and small helpers
# =============================================================================================

if [[ -t 1 ]]; then
    readonly C_BLUE=$'\033[1;34m' C_YELLOW=$'\033[1;33m' C_RED=$'\033[1;31m' C_DIM=$'\033[2m' C_CYAN=$'\033[1;36m' C_OFF=$'\033[0m'
else
    readonly C_BLUE="" C_YELLOW="" C_RED="" C_DIM="" C_CYAN="" C_OFF=""
fi

log() { printf '%s==>%s %s\n' "$C_BLUE" "$C_OFF" "$*"; }
warn() { printf '%swarning:%s %s\n' "$C_YELLOW" "$C_OFF" "$*" >&2; }
die() {
    printf '%serror:%s %s\n' "$C_RED" "$C_OFF" "$*" >&2
    exit 1
}

# have CMD - is CMD on PATH?
have() { command -v "$1" >/dev/null 2>&1; }

# has_word LIST WORD - is WORD one of the space separated words in LIST?
has_word() { [[ " $1 " == *" $2 "* ]]; }

# restore_lockfile
#   Put lazy-lock.json back as install_nvim found it. A no-op unless a snapshot exists and the file
#   changed, so it is safe to call more than once.
restore_lockfile() {
    if [[ -n $LOCKFILE && -f $TMP/lazy-lock.json ]] && ! cmp -s "$TMP/lazy-lock.json" "$LOCKFILE"; then
        cat "$TMP/lazy-lock.json" >"$LOCKFILE"
    fi
}

# cleanup - EXIT trap, so it runs however the script ends (success, error, Ctrl-C): restore the
# lockfile, remove scratch space, and make the terminal cursor visible again (the picker hides it).
cleanup() {
    restore_lockfile
    rm -rf "$TMP"
    if ((PICK_SHOWN)); then printf '\033[%dA\033[J' $((PICK_LINES + 2)); fi # the picker and its title
    if [[ -t 1 ]]; then printf '\033[?25h'; fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM

# confirm QUESTION
#   Ask a yes/no question, default yes. Returns 0 without asking when --yes was given or stdin is
#   not a terminal, so unattended runs never block.
confirm() {
    local answer
    if ((ASSUME_YES)) || [[ ! -t 0 ]]; then return 0; fi
    read -rp "$1 [Y/n] " answer
    [[ ${answer:-y} =~ ^[Yy] ]]
}

# =============================================================================================
# Platform and package manager
# =============================================================================================

# detect_platform
#   Set OS, PM and ARCH; die on anything that is not Fedora or macOS.
detect_platform() {
    case "$(uname -m)" in
    x86_64 | amd64) ARCH=x86_64 ;;
    aarch64 | arm64) ARCH=aarch64 ;;
    *) die "unsupported architecture: $(uname -m)" ;;
    esac

    case "$(uname -s)" in
    Darwin) OS=macos PM=brew ;;
    Linux)
        # ID_LIKE covers Fedora derivatives; /etc/os-release is a shell-sourceable file.
        if [[ -r /etc/os-release ]] && [[ "$(. /etc/os-release && echo "${ID:-} ${ID_LIKE:-}")" == *fedora* ]]; then
            OS=linux PM=dnf
        else
            die "unsupported Linux distribution: only Fedora is supported"
        fi
        ;;
    *) die "unsupported OS: $(uname -s)" ;;
    esac
}

# prepare_pm
#   Make sure the package manager can be used. On macOS that means finding Homebrew (it is not on
#   PATH in non-login shells) and the Xcode command line tools it needs. Neither is installed
#   here: both are large, interactive installs that belong to the user.
prepare_pm() {
    [[ $PM == brew ]] || return 0
    if ! have brew; then
        if [[ -x /opt/homebrew/bin/brew ]]; then
            eval "$(/opt/homebrew/bin/brew shellenv)"
        elif [[ -x /usr/local/bin/brew ]]; then
            eval "$(/usr/local/bin/brew shellenv)"
        else
            die "Homebrew is not installed. Install it from https://brew.sh and run this again."
        fi
    fi
    xcode-select -p >/dev/null 2>&1 ||
        die "Xcode command line tools are missing: run 'xcode-select --install', then run this again."
}

# The package manager is a small interface, one implementation per backend, called through the
# dispatchers below:
#   pm_<PM>_has PKG        exit 0 if PKG is installed
#   pm_<PM>_install PKG... install the given packages (all of them are known to be missing)

pm_dnf_has() { rpm -q --quiet "$1"; }
pm_dnf_install() { sudo dnf install -y "$@"; }

pm_brew_has() {
    case $1 in
    cask:*) brew list --cask "${1#cask:}" >/dev/null 2>&1 ;;
    *) brew list --formula "$1" >/dev/null 2>&1 ;;
    esac
}
pm_brew_install() {
    local formulae="" casks="" pkg
    for pkg in "$@"; do
        case $pkg in
        cask:*) casks="$casks ${pkg#cask:}" ;;
        *) formulae="$formulae $pkg" ;;
        esac
    done
    # The unquoted expansions are intentional: one argument per package.
    # shellcheck disable=SC2086
    {
        if [[ -n $formulae ]]; then brew install $formulae; fi
        if [[ -n $casks ]]; then brew install --cask $casks; fi
    }
}

pm_has() { "pm_${PM}_has" "$@"; }

# pm_missing PKG...
#   Print, space separated, the packages that are not installed yet.
pm_missing() {
    local pkg missing=""
    for pkg in "$@"; do
        if ! pm_has "$pkg"; then missing="$missing $pkg"; fi
    done
    printf '%s\n' "${missing# }"
}

# pm_install PKG...
#   Install whichever of the given packages are missing, in one package-manager call.
pm_install() {
    local missing
    missing=$(pm_missing "$@")
    if [[ -z $missing ]]; then
        log "system packages already installed"
        return 0
    fi
    log "installing: $missing"
    # shellcheck disable=SC2086
    "pm_${PM}_install" $missing
}

# =============================================================================================
# Downloads
# =============================================================================================

# download URL DEST - fetch URL to DEST, failing on HTTP errors and retrying transient ones.
download() { curl -fsSL --retry 3 -o "$2" "$1"; }

# sha256_of FILE - print the SHA-256 of FILE (sha256sum on Linux, shasum on macOS).
sha256_of() {
    if have sha256sum; then
        sha256sum "$1" | cut -d' ' -f1
    else
        shasum -a 256 "$1" | cut -d' ' -f1
    fi
}

# download_verified URL DEST
#   Fetch URL to DEST and check it against the hash published at URL.sha256 (first field of the
#   file; both rustup and starship publish theirs that way). Dies on a mismatch.
download_verified() {
    local url=$1 dest=$2 expected
    download "$url" "$dest"
    download "$url.sha256" "$dest.sha256"
    expected=$(cut -d' ' -f1 "$dest.sha256")
    [[ $(sha256_of "$dest") == "$expected" ]] || die "checksum mismatch for $url"
}

# =============================================================================================
# Symlinking with stow
# =============================================================================================

# backup_conflicts PACKAGE STOW_OPTION...
#   Dry-run stowing PACKAGE and move every file that would block it to $BACKUP, keeping its path
#   relative to $HOME. Returns quietly if nothing is in the way; dies if stow fails for any other
#   reason.
backup_conflicts() {
    local package=$1 output targets target
    shift
    if output=$(LC_ALL=C stow "$@" --restow --simulate "$package" 2>&1); then return 0; fi

    # stow words a conflict one of two ways depending on what is in the way; both name the target
    # relative to $HOME.
    targets=$(printf '%s\n' "$output" | sed -nE \
        -e 's/^ *\* cannot stow .* over existing target (.*) since neither a link nor a directory.*/\1/p' \
        -e 's/^ *\* existing target is (not owned by stow|neither a link nor a directory): //p')
    [[ -n $targets ]] || die "stow '$package' failed:"$'\n'"$output"

    while IFS= read -r target; do
        mkdir -p "$BACKUP/$(dirname "$target")"
        mv -- "$HOME/$target" "$BACKUP/$target"
        log "backed up ~/$target -> $BACKUP/$target"
    done <<<"$targets"
}

# stow_pkgs PACKAGE...
#   Symlink each stow package of this repo into $HOME, backing up conflicting files first.
stow_pkgs() {
    local package options
    have stow || die "stow is missing"

    # Create these first. If a directory is missing, stow links the whole directory into the repo
    # ("folding"), and everything written there later would end up in the repo. For ~/.ssh that
    # means private keys.
    mkdir -p "$HOME/.config" "$HOME/.local/bin" "$HOME/.ssh"
    chmod 700 "$HOME/.ssh"

    for package in "$@"; do
        options="-d $REPO -t $HOME"
        # Even with ~/.ssh existing, never let ssh fold: always link files individually.
        if [[ $package == ssh ]]; then options="$options --no-folding"; fi
        # shellcheck disable=SC2086
        backup_conflicts "$package" $options
        # shellcheck disable=SC2086
        stow $options --restow "$package"
        log "linked $package"
    done
}

# =============================================================================================
# Toolchain environment
# =============================================================================================

# nvm_run ARG...
#   Run `nvm ARG...` in a subshell. nvm.sh is written for interactive shells: it is not safe under
#   `set -eu` and defines many variables and functions. A subshell keeps that away from this
#   script's shell options and variables. (Read-only variables are inherited by subshells, hence
#   the naming rule at PINNED_NVM_TAG.)
nvm_run() {
    (
        set +eu
        # shellcheck disable=SC1091
        . "$NVM_DIR/nvm.sh"
        nvm "$@"
    )
}

# env_tools
#   Put ~/.local/bin, cargo and nvm's default node on this script's PATH, the way .zshenv and
#   .zshrc do for interactive shells. Safe to call repeatedly.
env_tools() {
    local node
    export NVM_DIR="$HOME/.nvm"
    export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"
    if [[ -s $NVM_DIR/nvm.sh ]] && node=$(nvm_run which default 2>/dev/null); then
        node=$(dirname "$node")
        export PATH="$node:$PATH"
    fi
}

# =============================================================================================
# Component installers
#
# Each install_<component> runs after the system packages are installed and does everything that
# is left: tools without a package, symlinks, and setup. They are idempotent.
# =============================================================================================

# install_rust - rustup with the stable toolchain and the components the editor setup uses.
install_rust() {
    env_tools
    if ! have rustup; then
        local triple
        case "$OS:$ARCH" in
        linux:x86_64) triple=x86_64-unknown-linux-gnu ;;
        linux:aarch64) triple=aarch64-unknown-linux-gnu ;;
        macos:x86_64) triple=x86_64-apple-darwin ;;
        macos:aarch64) triple=aarch64-apple-darwin ;;
        esac
        log "installing rustup"
        download_verified "https://static.rust-lang.org/rustup/dist/$triple/rustup-init" "$TMP/rustup-init"
        chmod +x "$TMP/rustup-init"
        # --no-modify-path: otherwise rustup appends to ~/.zshenv, a symlink into this repo.
        "$TMP/rustup-init" -y --no-modify-path --default-toolchain stable
    fi
    rustup show active-toolchain >/dev/null 2>&1 || rustup default stable
    rustup component add rust-analyzer rust-src clippy rustfmt
}

# install_node - nvm, and the current LTS node as its default.
install_node() {
    env_tools
    # Cloned instead of using nvm's install script, which appends to ~/.zshrc (see GUARANTEES).
    # GIT_CONFIG_GLOBAL=/dev/null: ignore the stowed git config, so a download can never depend on
    # its ssh settings, which cannot work before the keys have been copied over.
    if [[ ! -d $NVM_DIR ]]; then
        GIT_CONFIG_GLOBAL=/dev/null git -c advice.detachedHead=false clone -q --depth 1 \
            --branch "$PINNED_NVM_TAG" https://github.com/nvm-sh/nvm.git "$NVM_DIR"
    fi

    if ! nvm_run which default >/dev/null 2>&1; then
        log "installing node LTS"
        if ! nvm_run install --lts || ! nvm_run alias default 'lts/*'; then die "nvm could not install node"; fi
    fi
    env_tools # pick up the node that was just installed
}

# install_starship - the prompt. Homebrew provides it on macOS; on Fedora it is not packaged, so
# the official release tarball goes to ~/.local/bin.
install_starship() {
    env_tools
    stow_pkgs starship
    if have starship; then
        log "starship already installed"
        return 0
    fi

    local file="starship-$ARCH-unknown-linux-musl.tar.gz"
    log "installing starship"
    download_verified "https://github.com/starship/starship/releases/latest/download/$file" "$TMP/$file"
    mkdir -p "$HOME/.local/bin"
    tar -xzf "$TMP/$file" -C "$HOME/.local/bin" starship
}

# install_cpp - clang tooling and its configs.
install_cpp() {
    env_tools
    if [[ $PM == brew ]]; then
        # llvm is keg-only (not linked into PATH). Expose just the editor tools, so Apple's clang
        # stays the compiler.
        local tool prefix
        prefix=$(brew --prefix llvm)
        mkdir -p "$HOME/.local/bin"
        for tool in clangd clang-format clang-tidy; do
            ln -sf "$prefix/bin/$tool" "$HOME/.local/bin/$tool"
        done
    fi
    stow_pkgs cpp
}

# login_shell - print the current user's login shell.
login_shell() {
    if have getent; then
        getent passwd "$(id -un)" | cut -d: -f7
    elif have dscl; then
        dscl . -read "/Users/$(id -un)" UserShell | awk '{print $2}'
    else
        printf '%s\n' "${SHELL:-}"
    fi
}

# install_zsh - zsh config, and zsh as the login shell (macOS already has it).
install_zsh() {
    env_tools
    stow_pkgs zsh

    local current zsh_path
    current=$(login_shell)
    case $current in
    */zsh)
        log "zsh is already the login shell"
        return 0
        ;;
    esac
    zsh_path=$(command -v zsh) || die "zsh is missing"
    if confirm "Change login shell from $current to $zsh_path?"; then
        if [[ $OS == linux ]]; then sudo usermod -s "$zsh_path" "$(id -un)"; else chsh -s "$zsh_path"; fi
        log "login shell is now zsh (takes effect on next login)"
    fi
}

# install_ssh - client config, and (Linux) the systemd user agent that .zshrc looks for.
install_ssh() {
    stow_pkgs ssh
    [[ $OS == linux ]] || return 0 # macOS runs its own agent

    if have systemctl && systemctl --user cat ssh-agent.socket >/dev/null 2>&1; then
        systemctl --user enable --now ssh-agent.socket || warn "could not enable ssh-agent.socket"
    else
        warn "no systemd user ssh-agent.socket here; skipping (.zshrc falls back to the existing agent)"
    fi
}

# install_git - git config. Signing keys are copied by the user, see summary.
install_git() {
    stow_pkgs git
}

# install_commit_mono - the terminal font on Linux (macOS gets it as a cask).
install_commit_mono() {
    [[ $OS == linux ]] || return 0
    have fc-cache || die "fontconfig is missing"
    # Not "fc-list | grep -q": grep exiting early SIGPIPEs fc-list, which pipefail reports as failure.
    if [[ $(fc-list 2>/dev/null) == *[Cc]ommit[Mm]ono* ]]; then
        log "CommitMono already installed"
        return 0
    fi

    local dest="$HOME/.local/share/fonts/CommitMono"
    log "installing CommitMono"
    download "$COMMIT_MONO_URL" "$TMP/commitmono.zip"
    mkdir -p "$dest"
    unzip -joq "$TMP/commitmono.zip" '*.otf' -d "$dest"
    fc-cache -f "$dest"
}

# install_ghostty - terminal config and its font.
install_ghostty() {
    stow_pkgs ghostty
    install_commit_mono
}

# nvim_minor - print the minor version of the installed neovim (0.<minor>.x), or nothing.
nvim_minor() {
    nvim --version 2>/dev/null | sed -n '1s/^NVIM v0\.\([0-9]*\).*/\1/p'
}

# run_nvim ARG...
#   Run neovim headless, the way the installer needs it:
#     * GIT_CONFIG_GLOBAL=/dev/null: ignore the stowed git config (see install_node);
#     * stdin from /dev/null: nothing may wait for a keypress.
run_nvim() {
    GIT_CONFIG_GLOBAL=/dev/null nvim --headless "$@" </dev/null
}

# install_nvim - link the config, install the plugins at the versions in lazy-lock.json, then the
# treesitter parsers and mason packages (install/nvim-bootstrap.lua).
install_nvim() {
    env_tools
    local minor
    minor=$(nvim_minor)
    if [[ -z $minor ]] || ((minor < NVIM_MIN_MINOR)); then
        die "neovim >= 0.$NVIM_MIN_MINOR is required (found: $(nvim --version 2>/dev/null | head -1 || echo none))"
    fi
    stow_pkgs nvim

    # lazy.nvim records its own bootstrap commit in the lockfile; see restore_lockfile.
    LOCKFILE="$HOME/.config/nvim/lazy-lock.json"
    if [[ -f $LOCKFILE ]]; then cp "$LOCKFILE" "$TMP/lazy-lock.json"; fi

    # Clone lazy.nvim here rather than leaving it to the config: its own bootstrap waits for a
    # keypress when the clone fails, which would hang an unattended run.
    local lazy_dir="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy/lazy.nvim"
    if [[ ! -d $lazy_dir ]]; then
        GIT_CONFIG_GLOBAL=/dev/null git clone -q --filter=blob:none --branch=stable \
            https://github.com/folke/lazy.nvim.git "$lazy_dir" || die "could not clone lazy.nvim (network?)"
    fi

    log "installing neovim plugins (versions from lazy-lock.json)"
    run_nvim "+Lazy! restore" +qa ||
        {
            warn "plugin install failed (see above); re-run './install.sh nvim'"
            FAILED=1
        }

    log "installing treesitter parsers, LSP servers and tools (a few minutes)"
    MASON_TOOLS="$EXTRA_MASON_PACKAGES" run_nvim -c "luafile $REPO/install/nvim-bootstrap.lua" +qa ||
        {
            warn "some neovim tools failed to install (see above); re-run './install.sh nvim'"
            FAILED=1
        }
    restore_lockfile
}

# =============================================================================================
# Interactive picker
#
# A checklist drawn in place with ANSI escapes. State lives in globals because bash 3.2 has no
# namerefs: PICK_NAMES/PICK_SEL are parallel arrays (component name, 1 = selected).
# =============================================================================================

PICK_NAMES=()
PICK_CAT=() # the category of each entry; entries are sorted by category
PICK_SEL=()
PICK_COUNT=0
PICK_CURSOR=0
PICK_LINES=0 # lines the last pick_draw printed, so pick can move back up over them
PICK_SHOWN=0 # 1 while the picker is on screen; cleanup erases it if the script exits then

# pick_needed_by NAME
#   Print the selected entries that need NAME, directly or through another requirement.
pick_needed_by() {
    local i out=""
    for ((i = 0; i < PICK_COUNT; i++)); do
        if ((PICK_SEL[i])) && has_word "$(deps_of "${PICK_NAMES[$i]}")" "$1"; then
            out="$out ${PICK_NAMES[$i]}"
        fi
    done
    printf '%s\n' "${out# }"
}

# pick_draw
#   Draw the list under its category headings, then the description of the highlighted entry and
#   the key help. An entry that is not selected but is needed by one that is shows [+] and is
#   highlighted, because it will be installed anyway. Sets PICK_LINES.
pick_draw() {
    local i mark name line cols needed_by category="" lead style color note
    cols=$(tput cols 2>/dev/null || echo 80)
    PICK_LINES=0

    for ((i = 0; i < PICK_COUNT; i++)); do
        name=${PICK_NAMES[$i]}
        if [[ ${PICK_CAT[$i]} != "$category" ]]; then
            category=${PICK_CAT[$i]}
            printf '\033[2K\n\033[2K  \033[1;4m%s\033[0m\n' "$(category_title "$category")"
            PICK_LINES=$((PICK_LINES + 2))
        fi

        needed_by=$(pick_needed_by "$name")
        mark="[ ]"
        if ((PICK_SEL[i])); then
            mark="[x]"
        elif [[ -n $needed_by ]]; then
            mark="[+]"
        fi
        lead="  "
        style=""
        if ((i == PICK_CURSOR)); then
            lead="> "
            style=$'\033[1m'
        fi
        color=""
        note=""
        if [[ -n $needed_by ]]; then
            color=$C_CYAN
            note="  needed by $needed_by"
        fi
        printf '\033[2K  %s%s%s%s %-9s%s%s\n' "$style" "$color" "$lead" "$mark" "$name" "$note" "$C_OFF"
        PICK_LINES=$((PICK_LINES + 1))
    done

    name=${PICK_NAMES[$PICK_CURSOR]}
    line=$(comp "$name" DESC)
    if [[ -n $(comp "$name" REQUIRES) ]]; then line="$line (also installs: $(comp "$name" REQUIRES))"; fi
    # Truncate to the terminal width: a wrapped line would break the redraw arithmetic.
    printf '\033[2K\n\033[2K  %s%s%s\n' "$C_DIM" "${line:0:$((cols - 4))}" "$C_OFF"
    printf '\033[2K  %sup/down move   space toggle   a all   n none   enter confirm   esc quit%s\n' "$C_DIM" "$C_OFF"
    PICK_LINES=$((PICK_LINES + 3))
}

# pick_read_key - read one keypress and print its meaning: up down space enter all none quit other.
# Arrow keys arrive as ESC [ A/B and Esc alone quits. The two are told apart by whether more bytes
# follow straight away (they arrive together over a terminal or ssh).
pick_read_key() {
    local key rest="" rc=0
    IFS= read -rsn1 key || {
        echo quit; return
    }
    case $key in
    $'\033')
        # bash 3.2 (macOS) only takes whole seconds and rejects 0.1 with status 1, whereas a real
        # timeout is above 128. In that case wait a second: Esc is slower there, but works.
        read -rsn2 -t 0.1 rest 2>/dev/null || rc=$?
        if ((rc == 1)); then read -rsn2 -t 1 rest || true; fi
        case $rest in
        '[A') echo up ;;
        '[B') echo down ;;
        '') echo quit ;;
        *) echo other ;;
        esac
        ;;
    k) echo up ;;
    j) echo down ;;
    ' ') echo space ;;
    '') echo enter ;;
    a) echo all ;;
    n) echo none ;;
    *) echo other ;;
    esac
}

# pick - run the picker; every component starts selected. Sets SELECTED, or exits if the user quits.
pick() {
    local category component i

    PICK_COUNT=0
    for category in $CATEGORIES; do
        for component in $COMPONENTS; do
            if [[ $(comp "$component" CATEGORY) == "$category" ]]; then
                PICK_NAMES[PICK_COUNT]=$component
                PICK_CAT[PICK_COUNT]=$category
                PICK_SEL[PICK_COUNT]=1
                PICK_COUNT=$((PICK_COUNT + 1))
            fi
        done
    done

    printf '\n  Select what to install (%s, %s)   %s[+]%s = needed by something you selected\n' \
        "$OS" "$PM" "$C_CYAN" "$C_OFF"
    printf '\033[?25l' # hide the cursor while the list is up
    pick_draw
    PICK_SHOWN=1
    while true; do
        case $(pick_read_key) in
        up) if ((PICK_CURSOR > 0)); then PICK_CURSOR=$((PICK_CURSOR - 1)); fi ;;
        down) if ((PICK_CURSOR < PICK_COUNT - 1)); then PICK_CURSOR=$((PICK_CURSOR + 1)); fi ;;
        space) PICK_SEL[PICK_CURSOR]=$((1 - PICK_SEL[PICK_CURSOR])) ;;
        all) for ((i = 0; i < PICK_COUNT; i++)); do PICK_SEL[i]=1; done ;;
        none) for ((i = 0; i < PICK_COUNT; i++)); do PICK_SEL[i]=0; done ;;
        quit) exit 0 ;; # cleanup erases the picker
        enter)
            PICK_SHOWN=0; break
            ;; # keep the final list on screen
        esac
        printf '\033[%dA' "$PICK_LINES" # back to the top of the list
        pick_draw
    done
    printf '\033[?25h\n'

    SELECTED=""
    for ((i = 0; i < PICK_COUNT; i++)); do
        if ((PICK_SEL[i])); then SELECTED="$SELECTED ${PICK_NAMES[$i]}"; fi
    done
    SELECTED=${SELECTED# }
}

# =============================================================================================
# Planning
# =============================================================================================

# resolve_deps
#   Add everything the selected components need (see deps_of) to SELECTED and record what was added
#   in ADDED.
resolve_deps() {
    local component dep
    ADDED=""
    for component in $SELECTED; do
        for dep in $(deps_of "$component"); do
            if ! has_word "$SELECTED" "$dep"; then
                SELECTED="$SELECTED $dep"
                ADDED="$ADDED $dep"
            fi
        done
    done
}

# all_pkgs
#   Print the deduplicated system packages needed by `base` and every selected component.
all_pkgs() {
    local component pkg out=""
    for component in base $SELECTED; do
        for pkg in $(comp "$component" "PKGS_$PM"); do
            if ! has_word "$out" "$pkg"; then out="$out $pkg"; fi
        done
    done
    printf '%s\n' "${out# }"
}

# show_plan - tell the user what is about to happen.
show_plan() {
    local component ordered="" links=""
    for component in $RUN_ORDER; do
        if has_word "$SELECTED" "$component"; then
            if has_word "$ADDED" "$component"; then
                ordered="$ordered $C_CYAN$component$C_OFF"
            else
                ordered="$ordered $component"
            fi
            if [[ -d $REPO/$component ]]; then links="$links $component"; fi
        fi
    done

    log "Plan for $OS ($PM)"
    printf '    install:   %s\n' "${ordered# }"
    if [[ -n $ADDED ]]; then printf '    %sneeded by your selection (highlighted above): %s%s\n' "$C_CYAN" "${ADDED# }" "$C_OFF"; fi
    # shellcheck disable=SC2046
    printf '    packages:  %s\n' "$(pm_missing $(all_pkgs))"
    printf '    link:      %s\n' "${links# }"
}

# summary - closing notes: what the installer cannot do for the user.
summary() {
    local key missing=""
    echo
    log "done"

    if has_word "$SELECTED" ssh; then
        for key in personal work uni; do
            if [[ ! -f $HOME/.ssh/${key}_ed25519 ]]; then missing="$missing $HOME/.ssh/${key}_ed25519"; fi
        done
        if [[ -n $missing ]]; then
            warn "private ssh keys not found; copy them over (chmod 600), git signing and pushes need them:"
            for key in $missing; do printf '    %s\n' "$key" >&2; done
        fi
    fi
    if [[ -d $BACKUP ]]; then warn "replaced files were moved to $BACKUP"; fi
    log "open a new shell to pick up the changes"
}

# =============================================================================================
# Command line
# =============================================================================================

usage() {
    cat <<EOF
Usage: ./install.sh [options] [component ...]

With no components in a terminal, an interactive picker opens.

Options:
  -a, --all       install every component
  -y, --yes       do not ask for confirmation
  -n, --dry-run   show what would be installed and stop
  -l, --list      list the components
  -h, --help      show this help

Components: $COMPONENTS
EOF
}

list_components() {
    local category component
    for category in $CATEGORIES; do
        printf '%s\n' "$(category_title "$category")"
        for component in $COMPONENTS; do
            if [[ $(comp "$component" CATEGORY) == "$category" ]]; then
                printf '  %-10s %s\n' "$component" "$(comp "$component" DESC)"
            fi
        done
    done
}

main() {
    local all=0 given="" component

    while (($#)); do
        case $1 in
        -a | --all) all=1 ;;
        -y | --yes) ASSUME_YES=1 ;;
        -n | --dry-run) DRY_RUN=1 ;;
        -l | --list)
            list_components; return 0
            ;;
        -h | --help)
            usage; return 0
            ;;
        -*)
            usage >&2
            die "unknown option: $1"
            ;;
        *) given="$given $1" ;;
        esac
        shift
    done
    given=${given# }

    [[ $EUID -ne 0 ]] || die "run as your normal user, not root (sudo is used where needed)"
    detect_platform
    prepare_pm

    # Where the selection comes from: --all, names on the command line, or the picker.
    if ((all)); then
        SELECTED=$COMPONENTS
    elif [[ -n $given ]]; then
        SELECTED=$given
    elif [[ -t 0 && -t 1 ]]; then
        pick
    else
        die "nothing selected: run in a terminal for the picker, or pass component names or --all"
    fi
    for component in $SELECTED; do
        has_word "$COMPONENTS" "$component" || die "unknown component '$component' (components: $COMPONENTS)"
    done
    if [[ -z $SELECTED ]]; then
        log "nothing selected"
        return 0
    fi

    resolve_deps
    show_plan
    if ((DRY_RUN)); then return 0; fi
    confirm "Proceed?" || {
        log "aborted"; return 0
    }

    # shellcheck disable=SC2046
    pm_install $(all_pkgs)
    for component in $RUN_ORDER; do
        if has_word "$SELECTED" "$component"; then
            log "component: $component"
            "install_$component"
        fi
    done

    summary
    return "$FAILED"
}

# Run main unless this file is being sourced (which lets the functions be tested one by one).
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
