# shellcheck shell=bash
# ~/.bashrc: executed by bash(1) for interactive shells.

_dotfiles_shell_dir="${XDG_CONFIG_HOME:-$HOME/.config}/shell"
if [ ! -d "$_dotfiles_shell_dir" ] && [ -n "${BASH_SOURCE[0]:-}" ]; then
  _dotfiles_repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [ -d "$_dotfiles_repo_dir/config/shell" ]; then
    _dotfiles_shell_dir="$_dotfiles_repo_dir/config/shell"
  fi
  unset _dotfiles_repo_dir
fi

[ -r "$_dotfiles_shell_dir/env.sh" ] && . "$_dotfiles_shell_dir/env.sh"

# Stop here for non-interactive shells.
case $- in
  *i*) ;;
  *) unset _dotfiles_shell_dir; return ;;
esac

# History configuration.
HISTCONTROL=ignoreboth:erasedups
HISTSIZE=50000
HISTFILESIZE=100000
shopt -s histappend
shopt -s checkwinsize

# Enable Bash 4+ options when supported (macOS /bin/bash is 3.2).
if [ "${BASH_VERSINFO[0]:-0}" -ge 4 ]; then
  shopt -s autocd 2>/dev/null || true
  shopt -s dirspell 2>/dev/null || true
  shopt -s globstar 2>/dev/null || true
fi

# Programmable completion.
if ! shopt -oq posix; then
  for _bc in \
    "${HOMEBREW_PREFIX:-/opt/homebrew}/etc/profile.d/bash_completion.sh" \
    /usr/local/etc/profile.d/bash_completion.sh \
    /usr/share/bash-completion/bash_completion \
    /etc/bash_completion; do
    if [ -r "$_bc" ]; then
      . "$_bc"
      break
    fi
  done
  unset _bc
fi

# Shared aliases and interactive functions.
[ -r "$_dotfiles_shell_dir/aliases.sh" ] && . "$_dotfiles_shell_dir/aliases.sh"
[ -r "$_dotfiles_shell_dir/functions.sh" ] && . "$_dotfiles_shell_dir/functions.sh"
unset _dotfiles_shell_dir

# fzf keybindings (Ctrl-R, Ctrl-T, Alt-C) and fuzzy completion.
if command -v fzf >/dev/null 2>&1; then
  if fzf --bash >/dev/null 2>&1; then
    eval "$(fzf --bash)"
  elif [ -r "$HOME/.fzf.bash" ]; then
    . "$HOME/.fzf.bash"
  else
    for _fzf_script in \
      "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/fzf/shell/completion.bash" \
      "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/fzf/shell/key-bindings.bash" \
      /usr/local/opt/fzf/shell/completion.bash \
      /usr/local/opt/fzf/shell/key-bindings.bash \
      /usr/share/doc/fzf/examples/completion.bash \
      /usr/share/doc/fzf/examples/key-bindings.bash \
      /usr/share/fzf/completion.bash \
      /usr/share/fzf/key-bindings.bash; do
      [ -r "$_fzf_script" ] && . "$_fzf_script"
    done
    unset _fzf_script
  fi
fi

# zoxide smart directory jumping (z and zi).
if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init bash)"
fi

# Prompt: Starship when installed, with a Git-aware PS1 fallback.
if [ "${USE_OMZ_THEME:-0}" != "1" ] && command -v starship >/dev/null 2>&1; then
  eval "$(starship init bash)"
else
  _dotfiles_ps1_git() {
    local branch
    branch="$(git symbolic-ref --short HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null)"
    [ -n "$branch" ] && printf ' (%s)' "$branch"
  }
  PS1='\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[33m\]$(_dotfiles_ps1_git)\[\033[00m\]\$ '
fi

# Local machine-specific overrides (untracked).
[ -r "$HOME/.shellrc.local" ] && . "$HOME/.shellrc.local"
[ -r "$HOME/.bashrc.local" ] && . "$HOME/.bashrc.local"
