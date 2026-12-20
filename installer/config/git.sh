# shellcheck shell=bash disable=SC2034,SC2088 # read through indirect expansion; ~ is expanded by install.sh
DESC_git="git config: per-folder identities, ssh commit signing, git-lfs"
GROUP_git=software
REQ_git="ssh"
PKGS_git_dnf="git-lfs"
PKGS_git_brew="git-lfs"
LINKS_git="git/.config/git:~/.config/git"
