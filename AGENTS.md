# Dotfiles

Personal dotfiles for Fedora and macOS, linked into `$HOME` by `install.sh` as the bash files in `installer/config/` describe.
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

General rules (answer and coding style) are in `ai/AGENTS.md`, linked to `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md` and `~/.config/opencode/AGENTS.md`.

- **Keep the installer and docs in line with the repo.** After any change that affects what gets installed or linked (a new or renamed config file or folder, a new LSP server, parser or plugin, a changed package or tool), update the config's file in `installer/config/` and `INSTALL.md` in the same change, before calling it done.
- **Commit messages**, if asked: lowercase, short, no prefix ("status sign fix").

## Layout

One top-level folder per config, named like it, mirroring `$HOME` (`zsh/.zshrc` is linked to `~/.zshrc`):
`nvim zsh starship ghostty git ssh cpp`. The AI configs are grouped in `ai/`: `ai/claude`, `ai/codex`
and `ai/opencode` each mirror `$HOME` the same way, and `ai/AGENTS.md` (the shared global
instructions) is linked by all three. `installer/config/<name>.sh` says what of it is linked where;
`rust` and `node` have a config file but no folder. `installer/nvim-bootstrap.lua`
is run by `setup_nvim` in headless neovim.

- Never link `~/.ssh`, `~/.claude`, `~/.codex` or `~/.config/opencode` as a whole folder: they hold private keys, the logins and history of Claude Code and Codex, and a password (`service.json`), which would then land in the repo. Their config files link them file by file, and the installer refuses to link through a folder that is a link into the repo.
- Never link a `CLAUDE.md` or `AGENTS.md` to `~/`: it would load in every project under the home folder (and a `~/CLAUDE.md` makes Claude Code skip their `AGENTS.md`).
- Project rules go in this `AGENTS.md`; do not add a `CLAUDE.md` next to it, Claude Code would read that instead. It reads `AGENTS.md` only while `cc-plugin-agents-md@builtin` is `true` in `ai/claude/.claude/settings.json`. `~/.config/opencode/AGENTS.md` must stay a link to `ai/AGENTS.md`, like `~/.claude/CLAUDE.md`: opencode reads only the first of the two that exists.
- `ai/claude/.claude/settings.json` also changes when Claude Code saves a setting (`/config`, plugins). `opencode.jsonc` holds shared opencode settings; machine-specific ones stay in the unmanaged `~/.config/opencode/opencode.json`.
- `ai/codex/.codex/config.toml` also changes when Codex saves something (trusted project paths, `/model`, plugins, trusted hooks): check its diff before committing. `~/.codex/rules` is linked as a folder because Codex ignores a `.rules` file that is a link; the `default.rules` Codex writes there is in `.gitignore`. An `allow` rule runs the command outside the sandbox, past the read denies.
- A tool's own installer must not edit `~/.zshrc` or `~/.zshenv` (symlinks into the repo); rustup runs with `--no-modify-path` and nvm is cloned, not installed with its script. Claude Code, Codex and opencode are installed by hand, not by the installer.

## Neovim (`nvim/.config/nvim`)

- `init.lua` loads `core/` (options, autocommands, keymap, lazy) and then `lsp/`.
- `lua/plugins/*.lua`: one lazy.nvim spec per plugin; `lazy-lock.json` pins versions.
- `lua/lsp/init.lua` enables the servers with `vim.lsp.enable`; per-server settings are in `lua/lsp/<server>.lua`.
- Three lists must agree when adding a language: the server in `lsp/init.lua`, its Mason package in `plugins/mason.lua` (`ensure_installed`), and the parser in `plugins/treesitter.lua`. Exceptions: `clangd` (from the `cpp` config) and `rust_analyzer` (from rustup) are deliberately not in Mason. The installer reads the Mason and treesitter lists from the config; it does not duplicate them.
- Lua is formatted with stylua (`nvim/.config/nvim/stylua.toml`: tabs, width 4, 120 columns). Run it on every Lua file you change.
- `stylua` and `shellcheck` are not on `PATH`; use `~/.local/share/nvim/mason/bin/`.

## The installer (`install.sh`)

- Targets Fedora (dnf) and macOS (Homebrew), both in use. It installs configs, not programs: links, the packages a config needs, and its `setup_<name>` function, all from one bash file per config, sourced at start (format in `INSTALL.md`, "Config files"). Every variable in it ends in the config's name (`LINKS_nvim`). Install order follows from `REQ_<name>`; there is no order list.
- No interactive picker: the CLI (`--list`, `--list NAME`, `--dry-run`, names, `--all`) is the interface; `--list` must keep showing requirements both ways.
- Config-specific steps go in that config's `setup_<name>`, not into `install.sh`; shared helpers (`fetch`, `git_clone`, `preserve`, `nvm_run`) go into `install.sh`. Downloads always have a checksum (`fetch` dies without one), unless they are git clones at a pinned tag or branch. To add a config: its folder, its `.sh` file, a row in `INSTALL.md`'s config table.
- Failure rule: pre-flight `die`s; every config runs in a subshell with `set -e`, so inside it a failing step (or `die`) fails only that config. Do not wrap that subshell in `if`/`||`: bash then ignores `set -e` inside it.
- **Must run on macOS bash 3.2:** no associative arrays, `mapfile`, namerefs or fractional `read -t` without a fallback; guard empty arrays under `set -u`.
- **Every function has a comment** saying what it does, its arguments and what it sets or needs.
- Pitfalls already hit, do not reintroduce:
  - nvm's `nvm.sh` assigns to `NVM_*` variables and breaks under `set -eu`: never name a read-only constant `NVM_*`; run nvm in a subshell (`nvm_run`).
  - A `readonly` variable cannot be assigned in a command prefix (`VAR=x cmd`).
  - Downloads must not depend on ssh keys that do not exist yet: network git and headless nvim run with `GIT_CONFIG_GLOBAL=/dev/null`. The git config (`git/.config/git/config`) rewrites only pushes to ssh, so this is a safeguard.
  - lazy.nvim rewrites `lazy-lock.json` when it bootstraps; `setup_nvim` calls `preserve` on it first, before any nvim start, and `restore_preserved` runs after the setup and from the EXIT trap.
  - `GROUPS` is a bash variable: assigning to it is silently ignored (hence `CONFIG_GROUPS`).
  - `rustup-init` acts on its own file name: `fetch` keeps every download's name, in a folder of its own.
  - `lazy.nvim`'s own bootstrap waits for a keypress on failure; the installer clones it itself and gives nvim `</dev/null`.
  - Config files are sourced into the installer's shell: a variable without the config's suffix can clobber the installer's globals, and inside `setup_<name>` (under `set -e`) a last statement like `[[ $OS == linux ]] && cmd` fails the config on the other OS; use `if`.

## Verifying changes

- **Neovim:** `nvim --headless "+qa"` must print no errors. Then `git diff --exit-code -- nvim/.config/nvim/lazy-lock.json` must be clean; if it isn't, restore the file and report it. Format changed Lua files with stylua.
- **`install.sh`:** `bash -n` and `shellcheck -x install.sh installer/config/*.sh` must both be clean.
- **Containers:** mount a copy of the repo (`tar --exclude=.git`), never the repo itself: `:Z` relabels it for SELinux, and two containers at once lock each other out.
- **`install.sh` on bash 3.2:** run `--dry-run --all` and `--list` in `podman run bash:3.2` with stub `uname` (printing `Darwin`), `brew` and `xcode-select` on `PATH`. macOS cannot be tested for real here, so say so when it matters.
