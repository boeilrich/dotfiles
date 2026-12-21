# shellcheck shell=bash disable=SC2034,SC2088 # read through indirect expansion; ~ is expanded by install.sh
DESC_opencode="opencode settings (opencode.jsonc and cli.json in ~/.config/opencode); install opencode yourself"
GROUP_opencode=ai
REQ_opencode="ai"
LINKS_opencode="
    opencode/.config/opencode/opencode.jsonc:~/.config/opencode/opencode.jsonc
    opencode/.config/opencode/cli.json:~/.config/opencode/cli.json
"
