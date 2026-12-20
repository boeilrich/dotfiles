#!/usr/bin/env bash
#
# install.sh - link these dotfiles into $HOME on Fedora (dnf) or macOS (Homebrew), or unlink them.
#
# USAGE
#   ./install.sh nvim zsh             install these configs (and the configs they require)
#   ./install.sh --uninstall nvim     remove their links and put back what they replaced
#   ./install.sh --all --yes          everything, no questions
#   ./install.sh --dry-run ...        print the plan and stop
#   ./install.sh --list [config ...]  every config with its requirements, or details of some
#   ./install.sh --help
#
# CONCEPTS
#   Every config is one bash file, installer/config/<name>.sh, sourced at start. It sets plain
#   variables (DESC_<name>, GROUP_<name>, REQ_<name>, PKGS_<name>_dnf, PKGS_<name>_brew,
#   LINKS_<name>) and may define setup_<name>, which does the downloads and commands. Order per
#   run: packages (all configs together, first), then per config: links, setup_<name>.
#   INSTALL.md describes the format.
#
# FAILURES
#   Pre-flight problems stop the run (`die`). After that every config runs in its own subshell
#   with `set -e`: if it fails, the configs that require it are skipped, the others still run, and
#   the exit status is 1.
#
# GUARANTEES
#   * Re-runnable: links that are already right are left alone; setup functions skip what is there.
#   * Nothing is deleted: a file in the way of a link is moved to ~/.dotfiles-backup/<timestamp>/,
#     and --uninstall moves it back.
#   * Files a setup function passes to `preserve` are restored after it (lazy-lock.json).
#
# PORTABILITY
#   Written for bash 3.2, which is what macOS ships: no associative arrays, no mapfile, no namerefs.
#   Config variables are read through indirect expansion (${!v}).

# Some variables are read only through indirect expansion or by the config files, which the
# linter cannot follow (SC2034); and "~/" in messages and config paths is meant literally
# (SC2088). It applies to this whole file.
# shellcheck disable=SC2034,SC2088

set -euo pipefail

# =============================================================================================
# Constants
# =============================================================================================

# Declared and assigned separately so a failing command substitution is not masked by `readonly`.
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
BACKUP_ROOT="$HOME/.dotfiles-backup"
BACKUP="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)"
readonly REPO BACKUP_ROOT BACKUP

# Always installed with the first config: what downloads and archives need.
readonly BASE_PKGS_dnf="curl unzip tar gzip xz diffutils"
readonly BASE_PKGS_brew=""

# The groups --list sorts configs into, in display order (see group_title). Not called GROUPS:
# that is a bash variable, and assigning to it is silently ignored.
readonly CONFIG_GROUPS="software ai languages"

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
UNINSTALL=0

CONFIGS=""  # every config name, sorted, set by load_configs
WANT=""     # configs to install, from the command line
REMOVE=""   # configs to remove, from --uninstall
ORDER=""    # WANT plus everything it requires, in install order (see order_add)
VISITING="" # order_add's cycle check
ADDED=""    # the part of ORDER that was not in WANT but is required
DONE=""     # configs that installed (or were removed)
FAILED=""   # configs that failed
SKIPPED=""  # configs skipped because something they require failed

GROUP_OUT=""  # out-parameter of group_title
LINK_STATE="" # out-parameter of link_state
FETCHED=""    # out-parameter of fetch: the downloaded file

TMP="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles.XXXXXX")" # scratch space, removed on exit

# =============================================================================================
# Output and small helpers
# =============================================================================================

if [[ -t 1 ]]; then
    readonly C_BLUE=$'\033[1;34m' C_YELLOW=$'\033[1;33m' C_RED=$'\033[1;31m' C_DIM=$'\033[2m' \
        C_CYAN=$'\033[1;36m' C_GREEN=$'\033[32m' C_BOLD=$'\033[1m' C_UL=$'\033[1;4m' C_OFF=$'\033[0m'
else
    readonly C_BLUE="" C_YELLOW="" C_RED="" C_DIM="" C_CYAN="" C_GREEN="" C_BOLD="" C_UL="" C_OFF=""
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

# home PATH - print PATH with a leading ~ replaced by $HOME.
home() { printf '%s\n' "${1/#\~/$HOME}"; }

# preserve FILE
#   For setup functions: snapshot FILE (a path in the repo) so it is put back as it is now after
#   the setup function, and from the EXIT trap. Needs to run before whatever changes FILE.
preserve() {
    local snap="$TMP/preserve-${1//\//_}"
    if [[ -f $REPO/$1 && ! -f $snap ]]; then
        cp "$REPO/$1" "$snap"
        printf '%s\t%s\n' "$snap" "$REPO/$1" >>"$TMP/preserved"
    fi
}

# restore_preserved
#   Put back every file passed to `preserve` (snapshots are recorded in $TMP/preserved). Safe to
#   call more than once.
restore_preserved() {
    local snap orig
    [[ -f $TMP/preserved ]] || return 0
    while IFS=$'\t' read -r snap orig; do
        if ! cmp -s "$snap" "$orig"; then cat "$snap" >"$orig"; fi
    done <"$TMP/preserved"
}

# cleanup - EXIT trap, so it runs however the script ends (success, error, Ctrl-C): restore
# preserved files, remove scratch space.
# Subshells (one per config) do not inherit it, so it runs once, in the main script.
cleanup() {
    restore_preserved
    rm -rf "$TMP"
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
# Configs: loading, ordering, state
# =============================================================================================

# is_config NAME - is there a file for config NAME?
is_config() {
    local re='^[a-z0-9]+$'
    [[ $1 =~ $re ]] && has_word "$CONFIGS" "$1"
}

# group_title GROUP - set GROUP_OUT to the heading shown for a group.
group_title() {
    case $1 in
    software) GROUP_OUT="Software" ;;
    ai) GROUP_OUT="Artificial Intelligence" ;;
    languages) GROUP_OUT="Languages" ;;
    *) GROUP_OUT=$1 ;;
    esac
}

# load_configs
#   Source every installer/config/*.sh, default the fields it did not set to empty, set CONFIGS,
#   and check the files. Dies on any mistake in them, naming the file.
load_configs() {
    local f k r v l from to re='^[a-z0-9]+$'
    for f in "$REPO"/installer/config/*.sh; do
        [[ -e $f ]] || die "no config files in $REPO/installer/config"
        k=${f##*/} && k=${k%.sh}
        [[ $k =~ $re ]] || die "$k.sh: a config name must be lowercase letters and digits"
        # shellcheck source=/dev/null
        . "$f" || die "$k.sh could not be read (see above)"
        for v in "DESC_$k" "GROUP_$k" "REQ_$k" "LINKS_$k" "PKGS_${k}_dnf" "PKGS_${k}_brew"; do
            printf -v "$v" '%s' "${!v:-}"
        done
        CONFIGS="${CONFIGS:+$CONFIGS }$k"
    done

    for k in $CONFIGS; do
        v="GROUP_$k"
        has_word "$CONFIG_GROUPS" "${!v}" || die "$k.sh: GROUP_$k must be one of: $CONFIG_GROUPS"
        v="REQ_$k"
        for r in ${!v}; do is_config "$r" || die "$k.sh: requires '$r', which has no config file"; done
        v="LINKS_$k"
        for l in ${!v}; do
            from=${l%%:*} to=${l#*:}
            [[ $l == *:* && -n $from && $from != /* && $from != *..* && -e $REPO/$from ]] ||
                die "$k.sh: link '$l': the part before ':' must be an existing path inside the repo"
            [[ $to == "~/"?* && $to != *..* ]] || die "$k.sh: link '$l': the part after ':' must start with ~/"
        done
    done
}

# order_add NAME
#   Append NAME to ORDER after everything it requires (depth first), unless it is there already.
#   Dies on a requirement cycle. Callers reset ORDER and VISITING first.
order_add() {
    local v="REQ_$1" r
    if has_word "$ORDER" "$1"; then return 0; fi
    if has_word "$VISITING" "$1"; then die "requirement cycle at $1"; fi
    VISITING="$VISITING $1"
    for r in ${!v}; do order_add "$r"; done
    ORDER="${ORDER:+$ORDER }$1"
}

# link_state NAME - set LINK_STATE to linked (every link points at the repo), partly, or empty
# (none of them, or NAME has no links).
link_state() {
    local v="LINKS_$1" l dst n=0 ok=0
    for l in ${!v}; do
        n=$((n + 1))
        dst=$(home "${l#*:}")
        if [[ -L $dst && $dst -ef $REPO/${l%%:*} ]]; then ok=$((ok + 1)); fi
    done
    LINK_STATE=""
    if ((ok > 0 && ok == n)); then
        LINK_STATE=linked
    elif ((ok > 0)); then
        LINK_STATE=partly
    fi
}

# required_by NAME - print the configs that require NAME directly, space separated.
required_by() {
    local k v out=""
    for k in $CONFIGS; do
        v="REQ_$k"
        if has_word "${!v}" "$1"; then out="$out $k"; fi
    done
    printf '%s\n' "${out# }"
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
    [[ -n $missing ]] || return 0
    log "installing: $missing"
    # shellcheck disable=SC2086
    "pm_${PM}_install" $missing
}

# all_pkgs
#   Print the deduplicated system packages of the base set and of every config in ORDER.
all_pkgs() {
    local k v pkg out=""
    v="BASE_PKGS_$PM"
    for pkg in ${!v}; do out="$out $pkg"; done
    for k in $ORDER; do
        v="PKGS_${k}_$PM"
        for pkg in ${!v}; do
            if ! has_word "$out" "$pkg"; then out="$out $pkg"; fi
        done
    done
    printf '%s\n' "${out# }"
}

# =============================================================================================
# Helpers for setup functions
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

# fetch URL SHA256
#   Download URL and set FETCHED to the file. SHA256 is the expected checksum, or the https URL of
#   a file whose first word is that checksum. Dies on a mismatch, so nothing unverified runs.
#   Each download gets a folder of its own and keeps its file name: rustup-init acts on its name.
fetch() {
    local sha=$2 dir
    dir=$(mktemp -d "$TMP/fetch.XXXXXX")
    FETCHED="$dir/${1##*/}"
    log "downloading $1"
    download "$1" "$FETCHED"
    if [[ $sha == https://* ]]; then
        download "$sha" "$FETCHED.sha256"
        sha=$(cut -d' ' -f1 "$FETCHED.sha256")
    fi
    [[ -n $sha && $(sha256_of "$FETCHED") == "$sha" ]] || die "checksum mismatch for $1"
}

# git_clone URL REF DIR - clone URL at branch or tag REF into DIR, unless DIR is already there.
git_clone() {
    if [[ -d $3 ]]; then
        log "skipping ${1##*/}: $3 is already there"
        return 0
    fi
    log "cloning $1 ($2)"
    git -c advice.detachedHead=false clone -q --filter=blob:none --branch "$2" "$1" "$3"
}

# nvm_run ARG...
#   Run `nvm ARG...` in a subshell. nvm.sh is written for interactive shells: it is not safe under
#   `set -eu` and defines many variables and functions. (Never name a constant NVM_*: nvm.sh
#   assigns to many of those, and read-only variables are inherited by subshells.)
nvm_run() {
    (
        set +eu
        # shellcheck disable=SC1091
        . "$NVM_DIR/nvm.sh"
        nvm "$@"
    )
}

# =============================================================================================
# Links
# =============================================================================================

# link_one SRC DST
#   Make DST a symlink to SRC (absolute). Leaves it alone if it already points there; moves
#   anything else in the way to $BACKUP, keeping its path under $HOME. A directory is linked as
#   one link: everything inside it comes along.
link_one() {
    local src=$1 dst=$2 rel=${2#"$HOME"/} parent
    if [[ -L $dst && $dst -ef $src ]]; then return 0; fi
    parent=$(dirname "$dst")
    mkdir -p "$parent"
    # Never create a link through a directory that is itself a link into the repo: it would land
    # in the repo (for ~/.ssh: private keys in git).
    case "$(cd "$parent" && pwd -P)/" in "$REPO"/*) die "~/${rel%/*} is a link into the repo; remove it first" ;; esac
    if [[ -e $dst || -L $dst ]]; then
        mkdir -p "$BACKUP/$(dirname "$rel")"
        mv -- "$dst" "$BACKUP/$rel"
        log "backed up ~/$rel -> $BACKUP/$rel"
    fi
    ln -s "$src" "$dst"
    log "linked ~/$rel"
}

# unlink_one SRC DST
#   Remove DST if it is a link to SRC, then move back the newest backup of it, if there is one.
unlink_one() {
    local src=$1 dst=$2 rel=${2#"$HOME"/} b found=""
    if ! [[ -L $dst && $dst -ef $src ]]; then
        log "~/$rel is not linked to the repo; left alone"
        return 0
    fi
    rm -- "$dst"
    log "removed ~/$rel"
    # Backup folders are named by timestamp, so the glob lists them oldest first.
    for b in "$BACKUP_ROOT"/*/; do
        if [[ -e $b$rel || -L $b$rel ]]; then found=$b; fi
    done
    if [[ -n $found ]]; then
        mv -- "$found$rel" "$dst"
        log "restored ~/$rel from $found"
    fi
}

# =============================================================================================
# Running configs
# =============================================================================================

# env_tools
#   Put ~/.local/bin, opencode, cargo and nvm's default node on PATH, the way .zshenv and .zshrc
#   do for interactive shells, so setup functions of later configs find them.
env_tools() {
    local node
    export NVM_DIR="$HOME/.nvm"
    export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$HOME/.cargo/bin:$PATH"
    if [[ -s $NVM_DIR/nvm.sh ]] && node=$(nvm_run which default 2>/dev/null); then
        PATH="$(dirname "$node"):$PATH"
    fi
}

# install_config NAME - packages (a no-op if the shared install got them), links, setup_NAME.
# Runs in a subshell with `set -e`: any failing step fails the config.
install_config() {
    local v l
    v="PKGS_$1_$PM"
    # shellcheck disable=SC2086
    if [[ -n ${!v} ]]; then pm_install ${!v}; fi

    v="LINKS_$1"
    for l in ${!v}; do link_one "$REPO/${l%%:*}" "$(home "${l#*:}")"; done

    if declare -F "setup_$1" >/dev/null; then
        env_tools
        # Setup never uses the linked git config: its ssh settings cannot work before the private
        # keys have been copied over.
        export GIT_CONFIG_GLOBAL=/dev/null
        cd "$REPO"
        "setup_$1"
        restore_preserved
    fi
}

# uninstall_config NAME - remove the config's links and put back what they replaced. Packages,
# downloads and the effects of its setup stay.
uninstall_config() {
    local v="LINKS_$1" l
    for l in ${!v}; do unlink_one "$REPO/${l%%:*}" "$(home "${l#*:}")"; done
}

# run_all ACTION LIST
#   Run ACTION (install_config or uninstall_config) for every config of LIST, each in its own
#   subshell. When installing, a config whose requirement failed or was skipped is skipped.
#   Adds to DONE, FAILED and SKIPPED.
run_all() {
    local k r v rc blocked
    for k in $2; do
        blocked=""
        v="REQ_$k"
        if [[ $1 == install_config ]]; then
            for r in ${!v}; do
                if has_word "$FAILED $SKIPPED" "$r"; then blocked=$r && break; fi
            done
        fi
        if [[ -n $blocked ]]; then
            warn "skipping $k: it requires $blocked, which did not install"
            SKIPPED="$SKIPPED $k"
            continue
        fi

        log "${C_BOLD}$k${C_OFF}"
        # Not `if ( ... )`: inside a condition bash ignores set -e, also in the subshell.
        set +e
        (
            set -e
            "$1" "$k"
        )
        rc=$?
        set -e
        if ((rc == 0)); then
            DONE="$DONE $k"
        else
            warn "$k failed (exit status $rc); fix it and re-run './install.sh $k'"
            FAILED="$FAILED $k"
        fi
    done
}

# =============================================================================================
# Overview, plan and summary
# =============================================================================================

# list_configs - print every config, grouped: whether it is linked, its description, what it
# requires and what requires it.
list_configs() {
    local group k v by req
    for group in $CONFIG_GROUPS; do
        group_title "$group"
        printf '%s%s%s\n' "$C_UL" "$GROUP_OUT" "$C_OFF"
        for k in $CONFIGS; do
            v="GROUP_$k"
            [[ ${!v} == "$group" ]] || continue
            link_state "$k"
            v="DESC_$k"
            printf '  %s%-9s%s %-7s %s\n' "$C_BOLD" "$k" "$C_OFF" "$LINK_STATE" "${!v}"
            v="REQ_$k" && req=${!v}
            by=$(required_by "$k")
            if [[ -n $req || -n $by ]]; then
                printf '  %18s%s%s%s%s\n' "" "$C_DIM" "${req:+requires: $req}" "${req:+${by:+   }}${by:+required by: $by}" "$C_OFF"
            fi
        done
    done
}

# show_config NAME - print everything about config NAME: description, requirements, packages,
# links and their state, and whether it has a setup function.
show_config() {
    local v l dst state by
    v="GROUP_$1" && group_title "${!v}"
    v="DESC_$1"
    printf '%s%s%s (%s)\n  %s\n' "$C_BOLD" "$1" "$C_OFF" "$GROUP_OUT" "${!v}"
    v="REQ_$1" && printf '  requires:     %s\n' "${!v:--}"
    by=$(required_by "$1")
    printf '  required by:  %s\n' "${by:--}"
    v="PKGS_$1_dnf" && printf '  dnf:          %s\n' "${!v:--}"
    v="PKGS_$1_brew" && printf '  brew:         %s\n' "${!v:--}"
    v="LINKS_$1"
    for l in ${!v}; do
        dst=$(home "${l#*:}") state="${C_DIM}not linked$C_OFF"
        if [[ -L $dst && $dst -ef $REPO/${l%%:*} ]]; then state="${C_GREEN}linked$C_OFF"; fi
        printf '  link:         %s -> %s  %s\n' "${l#*:}" "${l%%:*}" "$state"
    done
    if declare -F "setup_$1" >/dev/null; then
        printf '  setup:        setup_%s in installer/config/%s.sh\n' "$1" "$1"
    fi
}

# show_plan - tell the user what is about to happen: removals, then installs with their packages
# and the configs whose setup function runs.
show_plan() {
    local k line="" setups=""
    log "Plan for $OS ($PM)"
    if [[ -n $REMOVE ]]; then printf '    remove:   %s%s%s\n' "$C_RED" "$REMOVE" "$C_OFF"; fi
    [[ -n $ORDER ]] || return 0
    for k in $ORDER; do
        if has_word "$ADDED" "$k"; then line="$line $C_CYAN$k$C_OFF"; else line="$line $C_GREEN$k$C_OFF"; fi
        if declare -F "setup_$k" >/dev/null; then setups="$setups $k"; fi
    done
    printf '    install: %s\n' "$line"
    if [[ -n $ADDED ]]; then printf '    %srequired by your selection:%s%s\n' "$C_CYAN" "$ADDED" "$C_OFF"; fi
    # shellcheck disable=SC2046
    printf '    packages: %s\n' "$(pm_missing $(all_pkgs))"
    printf '    setup:   %s\n' "$setups"
}

# summary - what worked, what did not, and what the installer cannot do for the user.
summary() {
    local key missing=""
    echo
    if [[ -n $DONE ]]; then log "done:$DONE"; fi
    if [[ -n $FAILED ]]; then warn "failed:$FAILED (see the errors above)"; fi
    if [[ -n $SKIPPED ]]; then warn "skipped, because something they require failed:$SKIPPED"; fi

    if has_word "$ORDER" ssh && has_word "$DONE" ssh; then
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
Usage: ./install.sh [options] [config ...]

Links the named configs (and the configs they require) into \$HOME, after installing the
packages their installer/config/<name>.sh lists, and runs their setup.

Options:
  -u, --uninstall remove the links of the named configs and put back what they replaced
  -a, --all       every config
  -y, --yes       do not ask for confirmation
  -n, --dry-run   show what would happen and stop
  -l, --list      list the configs and their requirements; with names, show those in detail
  -h, --help      show this help
EOF
}

main() {
    local all=0 list=0 given="" k r v

    while (($#)); do
        case $1 in
        -u | --uninstall) UNINSTALL=1 ;;
        -a | --all) all=1 ;;
        -y | --yes) ASSUME_YES=1 ;;
        -n | --dry-run) DRY_RUN=1 ;;
        -l | --list) list=1 ;;
        -h | --help)
            usage
            return 0
            ;;
        -*)
            usage >&2
            die "unknown option: $1"
            ;;
        *) given="$given $1" ;;
        esac
        shift
    done

    load_configs
    for k in $given; do
        is_config "$k" || die "unknown config '$k' (see ./install.sh --list)"
    done

    if ((list)); then
        if [[ -z $given ]]; then
            list_configs
        else
            for k in $given; do show_config "$k" && echo; done
        fi
        return 0
    fi

    if ((all)); then
        given=$CONFIGS
    elif [[ -z $given ]]; then
        usage >&2
        die "nothing selected: name configs or pass --all (see ./install.sh --list)"
    fi
    if ((UNINSTALL)); then REMOVE=${given# }; else WANT=${given# }; fi

    [[ $EUID -ne 0 ]] || die "run as your normal user, not root (sudo is used where needed)"
    detect_platform
    prepare_pm

    # Installing brings what WANT requires.
    for k in $WANT; do order_add "$k"; done
    for k in $ORDER; do
        if ! has_word "$WANT" "$k"; then ADDED="$ADDED $k"; fi
    done

    show_plan
    for k in $CONFIGS; do
        has_word "$REMOVE" "$k" && continue
        link_state "$k"
        [[ $LINK_STATE == linked ]] || continue
        v="REQ_$k"
        for r in ${!v}; do
            if has_word "$REMOVE" "$r"; then warn "$k stays linked but requires $r"; fi
        done
    done
    if ((DRY_RUN)); then return 0; fi
    confirm "Proceed?" || {
        log "aborted"
        return 0
    }

    if [[ -n $REMOVE ]]; then run_all uninstall_config "$REMOVE"; fi
    if [[ -n $ORDER ]]; then
        # All packages in one call is fastest. If that fails (say, one package does not exist),
        # each config installs its own in install_config, so the failure stays with that config.
        # shellcheck disable=SC2046
        if ! pm_install $(all_pkgs); then
            warn "installing all packages at once failed; each config tries its own"
            v="BASE_PKGS_$PM"
            # shellcheck disable=SC2086
            pm_install ${!v} || die "the base packages could not be installed: ${!v}"
        fi
        run_all install_config "$ORDER"
    fi
    summary
    [[ -z $FAILED ]]
}

# Run main unless this file is being sourced (which lets the functions be tested one by one).
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
