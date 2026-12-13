# shellcheck shell=bash
# Shared aliases for interactive Bash and Zsh shells.

# Django shortcut carried forward from initial .bashrc.
alias pm="python3 manage.py"

# Normalize Debian/Ubuntu binary names when symlinks are absent.
if ! command -v fd >/dev/null 2>&1 && command -v fdfind >/dev/null 2>&1; then
  alias fd="fdfind"
fi
if ! command -v bat >/dev/null 2>&1 && command -v batcat >/dev/null 2>&1; then
  alias bat="batcat"
fi

# Colorized directory listings across GNU ls and macOS BSD ls.
if command ls --color=auto -d . >/dev/null 2>&1; then
  alias ls="ls --color=auto"
elif command ls -G -d . >/dev/null 2>&1; then
  alias ls="ls -G"
fi
alias ll="ls -lah"
alias la="ls -A"
alias l="ls -CF"
alias lt="tree -C -L 2 -I '.git|node_modules|__pycache__'"

# Navigation and grep defaults.
alias ..="cd .."
alias ...="cd ../.."
alias grep="grep --color=auto"

# bat and jq helpers.
if command -v bat >/dev/null 2>&1; then
  alias batp="bat --plain --paging=never"
elif command -v batcat >/dev/null 2>&1; then
  alias batp="batcat --plain --paging=never"
fi
alias jqc="jq -C"
alias jqs="jq -S"

# Git shortcuts shared between Bash and Zsh.
alias gst="git status"
alias gd="git diff"
alias gds="git diff --staged"
alias gco="git checkout"
alias gb="git branch"
alias glg="git --no-pager log --oneline --graph --decorate -n 20"
