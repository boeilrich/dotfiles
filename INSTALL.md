# What `install.sh` installs, and in which order

This document describes everything `./install.sh` puts on a machine, in the order it happens.
The script is the source of truth: the component registry at the top of `install.sh` holds the
descriptions, requirements and package lists, and `install_<component>` holds the steps. If the two
disagree, the script wins (section 9 shows how to print the package tables from it).

Supported platforms: **Fedora** (dnf) and **macOS** (Homebrew). Anything else stops with an error.
Only Fedora is tested; macOS support has not been tried on a real Mac. The platform check accepts any Linux whose `/etc/os-release`
mentions `fedora` (so RHEL-like distributions pass it), but package names such as `ghostty` may not
exist there.

## Repository layout

```
install.sh              the installer
INSTALL.md              this document
install/nvim-bootstrap.lua   run by the nvim component inside headless neovim (section 5)
nvim/ zsh/ starship/ ghostty/ git/ ssh/ cpp/
                        one stow package per component; each mirrors $HOME
```

---

## 1. Components

A *component* is one thing you can choose to install. The picker and `--list` show them in two
groups. Each component with configuration has a directory of the same name at the top of this
repo; that directory is a [GNU stow](https://www.gnu.org/software/stow/) package that mirrors `$HOME`
(`zsh/.zshrc` becomes `~/.zshrc`).

| Group     | Component  | Needs (installed along) | Repo directory | What you get                                                  |
|-----------|------------|-------------------------|----------------|---------------------------------------------------------------|
| Software  | `nvim`     | `rust`, `node`, `cpp`   | `nvim/`        | Neovim, its plugins, treesitter parsers, LSP servers, formatters |
| Software  | `zsh`      | `starship`              | `zsh/`         | zsh config, fzf; zsh becomes the login shell                  |
| Software  | `starship` |                         | `starship/`    | The shell prompt                                              |
| Software  | `ghostty`  |                         | `ghostty/`     | Terminal, its themes and cursor shader, the CommitMono font   |
| Software  | `git`      | `ssh`                   | `git/`         | git config, per-folder identities, ssh signing, git-lfs       |
| Software  | `ssh`      |                         | `ssh/`         | ssh client config, public keys, ssh-agent                     |
| Languages | `cpp`      |                         | `cpp/`         | clang, clangd, clang-format, clang-tidy and their configs     |
| Languages | `rust`     |                         |                | rustup, stable toolchain, rust-analyzer, clippy, rustfmt      |
| Languages | `node`     |                         |                | nvm and the current Node LTS                                  |

Why the requirements exist:

* `nvim` → `rust`: the completion plugin blink.cmp is compiled with `cargo`.
* `nvim` → `node`: Mason installs several language servers with `npm`.
* `nvim` → `cpp`: the config uses `clangd` and `clang-format`, which do not come from Mason.
* `zsh` → `starship`: `.zshrc` runs `starship init` unconditionally.
* `git` → `ssh`: commits are signed with ssh keys, which the `ssh` component sets up.

Requirements are followed transitively. Components you did not pick but that are needed are
installed anyway; the picker shows them as `[+]` in cyan and the plan lists them separately.

`rust` and `node` have no directory because they have no configuration: they only install tools.

---

## 2. The run, start to finish

1. **Pre-flight.** Parse options, refuse to run as root, detect the platform (OS, package manager,
   CPU architecture). On macOS, find Homebrew and check for the Xcode command line tools; neither
   is installed for you.
2. **Selection.** Components named on the command line, `--all`, or the interactive picker
   (Esc quits and clears it). Unknown names are an error.
3. **Dependency resolution.** Add everything the selection needs (section 1).
4. **Plan.** Print what will happen: component order, which were added as requirements, the
   system packages that are actually missing, and which configs will be linked.
   `--dry-run` stops here.
5. **Confirmation.** Skipped with `--yes`, or when there is no terminal.
6. **System packages.** The missing packages of *all* selected components are installed together,
   before any component runs (section 3): one `sudo dnf install` on Fedora; on macOS one
   `brew install` for formulae and one `brew install --cask` for casks.
7. **Components**, one after another, in the fixed order of section 2.1. Only the selected ones run.
8. **Summary.** Which private ssh keys are missing, where replaced files were backed up, and a
   reminder to open a new shell.

The exit status is non-zero if a non-fatal step failed (for example some Mason package); the
script says which step and how to re-run it.

### 2.1 Component order

| # | Component  | Why it sits here                                                          |
|---|------------|---------------------------------------------------------------------------|
| 1 | `rust`     | Before `nvim`: its toolchain compiles blink.cmp.                          |
| 2 | `node`     | Before `nvim`: Mason installs several servers with npm.                   |
| 3 | `starship` | Before `zsh`: `.zshrc` calls `starship init`.                             |
| 4 | `cpp`      | Before `nvim`: provides clangd and clang-format.                          |
| 5 | `zsh`      |                                                                           |
| 6 | `ssh`      | Before `git`: commit signing uses the ssh setup.                          |
| 7 | `git`      |                                                                           |
| 8 | `ghostty`  | No dependency on the others.                                              |
| 9 | `nvim`     | Last: needs the toolchains above.                                         |

---

## 3. System packages (step 6)

Anything already installed is skipped. `base` is always installed.

| For         | Fedora (dnf)                                                                   | macOS (Homebrew)                                    |
|-------------|--------------------------------------------------------------------------------|-----------------------------------------------------|
| `base`      | `stow git curl unzip tar gzip xz`                                              | `stow git`                                          |
| `nvim`      | `neovim ripgrep fd-find tree-sitter-cli gcc gcc-c++ make cmake python3 python3-pip glslang` | `neovim ripgrep fd tree-sitter-cli cmake glslang` |
| `zsh`       | `zsh fzf`                                                                      | `fzf`                                               |
| `starship`  | none (release tarball, section 4)                                              | `starship`                                          |
| `ghostty`   | `ghostty fontconfig`                                                           | casks `ghostty`, `font-commit-mono`                 |
| `git`       | `git-lfs openssh-clients`                                                      | `git-lfs`                                           |
| `ssh`       | `openssh-clients`                                                              | none (macOS ships ssh)                              |
| `cpp`       | `clang clang-tools-extra`                                                      | `llvm`                                              |
| `rust`      | `gcc` (rustc needs a C linker)                                                 | none (Xcode tools provide one)                      |
| `node`      | none                                                                           | none                                                |

`glslang` checks shaders for errors (`nvim/.config/nvim/ftplugin/glsl.lua`).

Neovim must be 0.12 or newer, because the nvim-treesitter `main` branch used by the config
requires it. Fedora and Homebrew currently provide that; the `nvim` component stops with an error
if the installed version is older.

---

## 4. Tools installed outside the package manager

These have no suitable package, or their official installer would edit files that are symlinks into
this repo (`~/.zshrc`, `~/.zshenv`). Each is skipped if already present.

| Tool            | Component  | Where it goes            | How                                                                              |
|-----------------|------------|--------------------------|----------------------------------------------------------------------------------|
| rustup          | `rust`     | `~/.cargo`, `~/.rustup`  | `rustup-init` downloaded from static.rust-lang.org, **sha256 verified**, run with `--no-modify-path` |
| nvm `v0.42.0`   | `node`     | `~/.nvm`                 | `git clone` at that tag (not nvm's install script, which appends to `~/.zshrc`) |
| Node LTS        | `node`     | `~/.nvm/versions`        | `nvm install --lts`, set as the nvm default                                      |
| starship (Linux)| `starship` | `~/.local/bin`           | Latest release tarball for the CPU, **sha256 verified**                          |
| CommitMono 1.143| `ghostty`  | `~/.local/share/fonts/CommitMono` | Release zip, OTF files only, then `fc-cache` (Linux; macOS uses the cask) |
| lazy.nvim       | `nvim`     | `~/.local/share/nvim/lazy/lazy.nvim` | `git clone`, branch `stable` (see section 6)                        |

---

## 5. What each component does, in order

### `rust`
1. Put `~/.cargo/bin` on the script's `PATH`.
2. If `rustup` is missing: download, verify and run `rustup-init` (stable toolchain, no shell edits).
3. Make sure a default toolchain is set.
4. `rustup component add rust-analyzer rust-src clippy rustfmt`.

### `node`
1. Clone nvm into `~/.nvm` if it is not there.
2. If nvm has no default Node: `nvm install --lts`, then `nvm alias default 'lts/*'`.
3. Put that Node on the script's `PATH` (so Mason can use `npm` later in the same run).

### `starship`
1. Link `starship/` → `~/.config/starship.toml`.
2. If `starship` is not on `PATH` (Fedora): download and verify the tarball, extract to `~/.local/bin`.

### `cpp`
1. macOS only: `llvm` is keg-only, so symlink just `clangd`, `clang-format` and `clang-tidy` from it
   into `~/.local/bin`. Apple's clang stays the compiler.
2. Link `cpp/` → `~/.clang-format`, `~/.clang-tidy`, `~/.config/clangd/config.yaml`.

### `zsh`
1. Link `zsh/` → `~/.zshenv`, `~/.zshrc`.
2. If the login shell is not zsh, ask and change it (`sudo usermod -s` on Linux, `chsh -s` on
   macOS). Takes effect at the next login.

### `ssh`
1. Link `ssh/` → `~/.ssh/config` and the public keys `~/.ssh/{personal,work,uni}_ed25519.pub`. `~/.ssh` is
   created with mode 700 first and stow runs with `--no-folding`, so the directory itself is never
   a symlink into the repo (otherwise your private keys would be written into git).
2. Linux: `systemctl --user enable --now ssh-agent.socket` if the unit exists, otherwise a warning.

### `git`
1. Link `git/` → `~/.config/git/` (`config`, `ignore`, `allowed_signers`, `identity/{personal,work,uni}`).

### `ghostty`
1. Link `ghostty/` → `~/.config/ghostty/` (config, themes `cusp` `monokai-pro` `muted-mocha`,
   `shaders/cursor_sweep.glsl`).
2. Linux: install the CommitMono font (section 4).

### `nvim`
1. Check neovim is 0.12 or newer.
2. Link `nvim/` → `~/.config/nvim`.
3. Take a copy of `lazy-lock.json` (restored at the end, see section 6).
4. Clone lazy.nvim.
5. `Lazy! restore`: install the 19 plugins at exactly the commits in `lazy-lock.json`.
   blink.cmp is compiled here with cargo.
6. Run `install/nvim-bootstrap.lua` in headless neovim:
   * install the **23 treesitter parsers** and verify they are all installed;
   * refresh the Mason registry, then install the **14 Mason packages** below.
7. Restore `lazy-lock.json` if it changed.

**Treesitter parsers (23)**, from `plugins/treesitter.lua`:
`rust c cpp lua python javascript typescript tsx sql json xml yaml toml glsl hlsl markdown markdown_inline bash zsh vim vimdoc cmake make`

**Mason packages (14)**:

| Source                              | Packages                                                                                     |
|-------------------------------------|----------------------------------------------------------------------------------------------|
| LSP servers, from `plugins/mason.lua` | `lua-language-server` `glsl_analyzer` `slang` `basedpyright` `ruff` `typescript-language-server` `biome` `bash-language-server` `taplo` `neocmakelsp` |
| Tools, from `EXTRA_MASON_PACKAGES`  | `stylua` `shellcheck` `shfmt` `gersemi`                                                      |

The server list is read from the neovim config, not duplicated in the installer, so adding a
server to `mason.lua` is enough. The installer needs `npm` and `python` for some of them, which
`node` and the `nvim` system packages provide.

---

## 6. Guarantees and why some steps look odd

* **Safe to re-run.** Downloads and installs are skipped when the tool is already there. Linking
  (`stow --restow`), `rustup component add`, `Lazy! restore` and the parser/Mason install do run
  again; they find nothing to change, but they are not skipped.
* **Nothing is deleted.** Before linking, stow runs as a simulation. Any real file that is in the
  way is *moved* to `~/.dotfiles-backup/<timestamp>/`, keeping its path under `$HOME`.
* **Third-party installers never edit tracked files.** See rustup and nvm in section 4.
* **The git config is ignored while downloading.** Network `git` and headless neovim run with
  `GIT_CONFIG_GLOBAL=/dev/null`, so a download can never depend on ssh keys that are not on a fresh
  machine yet. The current config rewrites only pushes to ssh, so this is a safeguard.
* **`lazy-lock.json` stays as committed.** lazy.nvim rewrites it when it bootstraps itself; the
  script restores it on exit, including when it fails or is interrupted.
* **Nothing waits for a keypress unattended.** lazy.nvim is cloned by the script because its own
  bootstrap would stop at "Press any key" on failure.
* **Portable.** Written for bash 3.2 (macOS's `/bin/bash`).

## 7. What the installer does not do

* Copy your **private ssh keys**. Without them signed commits and pushes fail; the summary lists
  the missing files (`~/.ssh/{personal,work,uni}_ed25519`).
* Install **Homebrew** or the **Xcode command line tools** on macOS.

## 8. Everything that ends up in `$HOME`

| Path                                  | Created by                    |
|---------------------------------------|-------------------------------|
| Symlinks listed in section 5          | stow, per component           |
| `~/.config`, `~/.local/bin`, `~/.ssh` | the first stow (directories only) |
| `~/.cargo`, `~/.rustup`               | `rust`                        |
| `~/.nvm`                              | `node`                        |
| `~/.local/share/fonts/CommitMono`     | `ghostty` (Linux)             |
| `~/.local/share/nvim`                 | `nvim` (plugins, Mason tools, parsers); neovim adds its own cache and state directories |
| `~/.dotfiles-backup/<timestamp>/`     | only if something was in the way |

## 9. Keeping this document honest

Print the package tables from the script and compare:

```sh
bash -c 'source ./install.sh; for PM in dnf brew; do echo "== $PM"; for c in base $RUN_ORDER; do echo "$c: $(comp $c PKGS_$PM)"; done; done'
```

When adding a component: a registry block and an `install_<name>` function in `install.sh`, the
name in `COMPONENTS` and `RUN_ORDER`, a directory named like it if it has dotfiles, and a row in
sections 1, 3 and 5 here.
