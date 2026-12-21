# shellcheck shell=bash disable=SC2034,SC2088 # read through indirect expansion; ~ is expanded by install.sh
DESC_codex="Codex settings, command rules and global instructions (~/.codex); install Codex yourself"
GROUP_codex=ai
# rules is linked as a folder: Codex ignores a .rules file that is itself a link.
LINKS_codex="
    ai/.claude/CLAUDE.md:~/.codex/AGENTS.md
    codex/.codex/config.toml:~/.codex/config.toml
    codex/.codex/rules:~/.codex/rules
"
