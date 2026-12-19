# Dotfiles

Personal dotfiles for Fedora and macOS, managed with GNU stow and set up by `install.sh`.
`INSTALL.md` documents exactly what the installer installs and in which order.

## Never

- **Never read, copy or print private keys in `~/.ssh`.** The repo holds only `.pub` files and `allowed_signers`.
- **Never commit or push.** I edit files; the owner commits.
- **Never run a real install against the real home.** Use a scratch home (`HOME="$(mktemp -d)"`) or a podman container, with `sudo` and `systemctl` stubbed. `--dry-run` is safe anywhere.
- **Never edit live files in `$HOME`.** They are symlinks into this repo; change the repo copy.

## Ask first

- Identity and signing settings in `git/`.
- `nvim/.config/nvim/lazy-lock.json`: only a deliberate plugin update changes it, never a side effect of testing.
- Colour changes: write them to a separate test config, tell the owner how to open a Ghostty window with it, and apply them to the real theme only after the owner agrees.

## How I work

- **Smallest change that works.** No extra options, abstractions or dependencies nobody asked for. Say what was left out.
- **Keep the installer and docs in line with the repo.** After any change that affects what gets installed or linked (a new or renamed config file or folder, a new LSP server, parser or plugin, a changed package or tool), update `install.sh` and `INSTALL.md` in the same change, before calling it done.
- **Replies: short, plain, with the why** for any non-obvious decision. End with what was verified and what was not.
- **Commit messages**, if asked: lowercase, short, no prefix ("status sign fix").

## Layout

One top-level folder per component, named like it, mirroring `$HOME` so stow can link it
(`zsh/.zshrc` becomes `~/.zshrc`): `nvim zsh starship ghostty git ssh cpp`.
`rust` and `node` are installer components with no dotfiles. `install/nvim-bootstrap.lua` is not a
stow package; the installer runs it in headless neovim.

- Stow hazard: if a target directory is missing, stow links the whole directory into the repo. For `~/.ssh` that would put private keys in git, so the installer creates it first (mode 700) and stows `ssh` with `--no-folding`.
- Never put a `CLAUDE.md` directly inside a package folder: stow would link it to `~/CLAUDE.md`, where it loads in every project under the home folder.
- A tool's own installer must not edit `~/.zshrc` or `~/.zshenv` (symlinks into the repo); rustup runs with `--no-modify-path` and nvm is cloned, not installed with its script.

## Neovim (`nvim/.config/nvim`)

- `init.lua` loads `core/` (options, autocommands, keymap, lazy) and then `lsp/`.
- `lua/plugins/*.lua`: one lazy.nvim spec per plugin; `lazy-lock.json` pins versions.
- `lua/lsp/init.lua` enables the servers with `vim.lsp.enable`; per-server settings are in `lua/lsp/<server>.lua`.
- Three lists must agree when adding a language: the server in `lsp/init.lua`, its Mason package in `plugins/mason.lua` (`ensure_installed`), and the parser in `plugins/treesitter.lua`. Exceptions: `clangd` (from the `cpp` component) and `rust_analyzer` (from rustup) are deliberately not in Mason. The installer reads the Mason and treesitter lists from the config; it does not duplicate them.
- Lua is formatted with stylua (`nvim/.config/nvim/stylua.toml`: tabs, width 4, 120 columns). Run it on every Lua file you change.
- `stylua` and `shellcheck` are not on `PATH`; use `~/.local/share/nvim/mason/bin/`.

## The installer (`install.sh`)

- Targets Fedora (dnf) and macOS (Homebrew) only. Components live in a registry of variables at the top (`COMP_<name>_DESC`, `_CATEGORY`, `_REQUIRES`, `_PKGS_dnf`, `_PKGS_brew`), read with `comp NAME FIELD`. `RUN_ORDER` sets the install order.
- To add a component: a registry block, an `install_<name>` function, the name in `COMPONENTS` and `RUN_ORDER`, a same-named folder if it has dotfiles, then update `INSTALL.md` (sections 1, 3, 5).
- **Must run on macOS bash 3.2:** no associative arrays, `mapfile`, namerefs or fractional `read -t` without a fallback; guard empty arrays under `set -u`.
- **Every function has a comment** saying what it does, its arguments and what it sets or needs.
- Pitfalls already hit, do not reintroduce:
  - nvm's `nvm.sh` assigns to `NVM_*` variables and breaks under `set -eu`: never name a read-only constant `NVM_*`; run nvm in a subshell (`nvm_run`).
  - A `readonly` variable cannot be assigned in a command prefix (`VAR=x cmd`).
  - Downloads must not depend on ssh keys that do not exist yet: network git and headless nvim run with `GIT_CONFIG_GLOBAL=/dev/null`. The git config (`git/.config/git/config`) rewrites only pushes to ssh, so this is a safeguard.
  - lazy.nvim rewrites `lazy-lock.json` when it bootstraps; `restore_lockfile` runs from the EXIT trap.
  - `lazy.nvim`'s own bootstrap waits for a keypress on failure; the installer clones it itself and gives nvim `</dev/null`.

## Verifying changes

- **Neovim:** `nvim --headless "+qa"` must print no errors. Then `git diff --exit-code -- nvim/.config/nvim/lazy-lock.json` must be clean; if it isn't, restore the file and report it. Format changed Lua files with stylua.
- **`install.sh`:** `bash -n` and `shellcheck -x` must both be clean.
- **`install.sh` on bash 3.2:** run `--dry-run --all` in `podman run bash:3.2` with stub `uname` (printing `Darwin`), `brew` and `xcode-select` on `PATH`. macOS cannot be tested for real here, so say so when it matters.
