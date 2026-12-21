# What `install.sh` does

`install.sh` links the configs of this repo into `$HOME`, and removes them again with
`--uninstall`. Every config is one bash file, `installer/config/<name>.sh`: what is linked where,
the system packages it needs, the configs it requires, and a `setup_<name>` function for downloads
and commands. If this document and those files disagree, the files win.

**Programs are not installed.** Neovim, Ghostty, zsh, git, Claude Code, Codex and opencode are
expected to be there (on Fedora, Ghostty comes from the COPR `scottames/ghostty`). A config only
brings what it needs beyond the program: ripgrep for the Neovim config, the font for the Ghostty config, and so on.

Platforms: **Fedora** (dnf) and **macOS** (Homebrew), chosen automatically. Runs on macOS's bash 3.2.

```
install.sh                    the installer
installer/config/<name>.sh    one config each (see "Config files")
installer/nvim-bootstrap.lua  run by setup_nvim, in headless neovim
nvim/ zsh/ starship/ ghostty/ git/ ssh/ ai/ claude/ codex/ opencode/ cpp/
                              the files that get linked; each folder mirrors $HOME
```

## Running it

```sh
./install.sh --list               # every config: linked or not, what it requires, what requires it
./install.sh --list nvim ssh      # details: packages, each link and its state, setup
./install.sh nvim zsh             # these configs, and the configs they require
./install.sh --uninstall nvim     # remove their links, put back what they replaced
./install.sh --all --yes          # everything, no questions
./install.sh --dry-run ...        # print the plan and stop
```

A run: pre-flight (not root, Fedora or macOS; on macOS Homebrew and the Xcode command line tools
must be there) → plan → confirmation (skipped with `--yes` or without a terminal) → all packages in
one `dnf`/`brew` call → per config, in dependency order: its links, then `setup_<name>` →
summary (failures, missing private ssh keys, where replaced files went).

* **Failures:** every config runs in its own subshell with `set -e`. A failing step fails that
  config only; configs that require it are skipped; the exit status is 1. If the shared package
  install fails, each config installs its own packages, so only the one with the bad package fails.
* **Safe to re-run:** links that are right are left alone; setup functions skip what is there.
* **Nothing is deleted:** a file in the way of a link goes to `~/.dotfiles-backup/<timestamp>/`;
  `--uninstall` removes the links and moves the newest backup back. Packages, downloads and what
  setup did stay.
* **`lazy-lock.json` stays as committed:** lazy.nvim rewrites it; `setup_nvim` calls `preserve`
  on it, so it is restored afterwards and on exit, also on failure or Ctrl-C.
* **Setup ignores the git config** (`GIT_CONFIG_GLOBAL=/dev/null`): its ssh settings cannot work
  before the private keys are on the machine.
* Links are absolute: if the repo moves, run `./install.sh --all` again. A changed pinned version
  (nvm, CommitMono) is not re-downloaded: remove the old copy first.

## The configs

`./install.sh --list` shows the same, live.

| Group     | Config     | Links                                                      | Requires              |
|-----------|------------|------------------------------------------------------------|-----------------------|
| Software  | `ghostty`  | `~/.config/ghostty` (folder)                               |                       |
| Software  | `git`      | `~/.config/git` (folder)                                   | `ssh`                 |
| Software  | `nvim`     | `~/.config/nvim` (folder)                                  | `rust`, `node`, `cpp` |
| Software  | `ssh`      | `~/.ssh/config` and the three `.pub` keys, each on its own |                       |
| Software  | `starship` | `~/.config/starship.toml`                                  |                       |
| Software  | `zsh`      | `~/.zshenv`, `~/.zshrc`                                    | `starship`            |
| AI        | `ai`       | `~/.claude/CLAUDE.md`                                      |                       |
| AI        | `claude`   | `~/.claude/settings.json`                                  | `ai`                  |
| AI        | `codex`    | `AGENTS.md`, `config.toml` and `rules` (folder) in `~/.codex` |                    |
| AI        | `opencode` | `opencode.jsonc` and `cli.json` in `~/.config/opencode`    | `ai`                  |
| Languages | `cpp`      | `~/.clang-format`, `~/.clang-tidy`, `~/.config/clangd`     |                       |
| Languages | `node`     | (nothing: nvm and Node, which the Neovim config needs)     |                       |
| Languages | `rust`     | (nothing: the Rust toolchain, which the Neovim config needs) |                     |

Why the requirements exist:

* `nvim` → `rust`: blink.cmp is compiled with `cargo`; → `node`: Mason installs several language
  servers with `npm`; → `cpp`: the config uses `clangd` and `clang-format`, which Mason does not
  provide.
* `zsh` → `starship`: `.zshrc` runs `starship init` unconditionally.
* `git` → `ssh`: commits are signed with the ssh keys that config points to.
* `claude`, `opencode` → `ai`: both read `~/.claude/CLAUDE.md` (opencode only while
  `~/.config/opencode/AGENTS.md` does not exist). `codex` does not need `ai`: it links the same file
  itself, as `~/.codex/AGENTS.md`.

`~/.ssh`, `~/.claude`, `~/.codex` and `~/.config/opencode` hold private keys, the logins and history
of Claude Code and Codex, and opencode's password, so their files are linked one by one (of
`~/.codex`, also the `rules` folder: Codex ignores a rules file that is itself a link). The installer refuses to link
through a folder that is itself a link into the repo.

What the setup functions do:

* `nvim`: check for neovim 0.12+; clone lazy.nvim (`stable`); `Lazy! restore`;
  `nvim-bootstrap.lua` installs the treesitter parsers from `plugins/treesitter.lua`, the LSP servers
  from `plugins/mason.lua`, and `stylua shellcheck shfmt gersemi`.
* `rust`: rustup-init (checksum published next to it) with `--no-modify-path`, unless rustup is
  there; default toolchain; `rust-analyzer rust-src clippy rustfmt`.
* `node`: clone nvm `v0.42.0` to `~/.nvm` (its install script would edit `~/.zshrc`); LTS Node as
  default if there is none.
* `starship` (Fedora): release tarball (published checksum) into `~/.local/bin`, unless installed.
* `ghostty` (Fedora): CommitMono zip (pinned checksum) into `~/.local/share/fonts/CommitMono`,
  unless fontconfig knows it; `fc-cache`.
* `zsh`: make zsh the login shell (`sudo usermod -s` on Fedora, `chsh -s` on macOS).
* `ssh`: `chmod 700 ~/.ssh`; Fedora: enable the systemd user `ssh-agent.socket` if it exists.
* `codex`: install the ponytail plugin with `codex plugin`; only a warning if Codex is not installed.
* `cpp` (macOS): link `clangd clang-format clang-tidy` from keg-only `llvm` into `~/.local/bin`.

## Config files

`installer/config/<name>.sh`; the file name is the config's name (lowercase letters and digits).
Every variable ends in the config's name; only `GROUP_` is required.

```bash
DESC_zsh="one line for --list"
GROUP_zsh=software                 # software | ai | languages
REQ_zsh="starship"                 # configs it requires
PKGS_zsh_dnf="fzf"
PKGS_zsh_brew="fzf"                # cask:<name> for a Homebrew cask
LINKS_zsh="
    zsh/.zshenv:~/.zshenv
    zsh/.zshrc:~/.zshrc
"                                  # <path in repo>:<path under ~/>, no spaces

setup_zsh() {                      # optional; runs after the links
    ...
}
```

* A linked folder is one link: everything inside it comes along. List files one by one where the
  target folder must stay a real folder (`~/.ssh`).
* `setup_<name>` runs from the repo root under `set -e`, with `OS` (`linux`/`macos`), `ARCH`
  (`x86_64`/`aarch64`), `REPO`, and `~/.local/bin`, cargo and nvm's Node on `PATH`. Helpers:
  `fetch URL SHA256` (the checksum, or the URL of a published one; sets `FETCHED`),
  `git_clone URL REF DIR` (skips an existing DIR), `preserve REPO_FILE`, `nvm_run`, `have`,
  `log`, `warn`, `die`.

**Adding a config:** its folder, `installer/config/<name>.sh`, a row in the table above.
A new group also needs a title in `group_title` and a place in `CONFIG_GROUPS` in `install.sh`.

## What the installer does not do

* Install the programs themselves (Neovim, Ghostty, zsh, git, Claude Code, Codex, opencode, …).
* Copy your **private ssh keys**. Signed commits and pushes need them; the summary lists missing
  ones (`~/.ssh/{personal,work,uni}_ed25519`).
* Install **Homebrew** or the **Xcode command line tools** on macOS.
* **Log in** to Claude Code, Codex or opencode, or trust ponytail's hooks in Codex (`/hooks`).
* Remove packages or downloads on `--uninstall`.
