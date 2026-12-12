# ~/.zshrc: executed by zsh(1) for interactive shells.

_dotfiles_shell_dir="${XDG_CONFIG_HOME:-$HOME/.config}/shell"
if [[ ! -d "$_dotfiles_shell_dir" ]]; then
  _dotfiles_repo_dir="${${(%):-%x}:A:h}"
  if [[ -d "$_dotfiles_repo_dir/config/shell" ]]; then
    _dotfiles_shell_dir="$_dotfiles_repo_dir/config/shell"
  fi
  unset _dotfiles_repo_dir
fi

[[ -r "$_dotfiles_shell_dir/env.sh" ]] && source "$_dotfiles_shell_dir/env.sh"

# History settings.
HISTFILE="${HISTFILE:-$HOME/.zsh_history}"
HISTSIZE=50000
SAVEHIST=100000
setopt APPEND_HISTORY
setopt SHARE_HISTORY
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_REDUCE_BLANKS

# Oh My Zsh configuration.
export ZSH="${ZSH:-$HOME/.oh-my-zsh}"
ZSH_CUSTOM="${ZSH_CUSTOM:-$ZSH/custom}"
zstyle ':omz:update' mode reminder

# Use Starship when installed; fall back to Oh My Zsh "random" theme otherwise.
# Set USE_OMZ_THEME=1 in ~/.zshrc.local to use Oh My Zsh's random theme anytime.
if [[ "${USE_OMZ_THEME:-0}" == "1" ]] || ! command -v starship >/dev/null 2>&1; then
  ZSH_THEME="${ZSH_THEME:-random}"
else
  ZSH_THEME=""
fi

plugins=(git)
[[ -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ]] && plugins+=(zsh-autosuggestions)
[[ -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ]] && plugins+=(zsh-syntax-highlighting)

if [[ -r "$ZSH/oh-my-zsh.sh" ]]; then
  source "$ZSH/oh-my-zsh.sh"
else
  autoload -Uz compinit && compinit -C
fi

# Fallback loader if zsh-autosuggestions was installed via Homebrew or apt instead of OMZ custom plugins.
if [[ ! -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ]]; then
  for _za in \
    "${HOMEBREW_PREFIX:-/opt/homebrew}/share/zsh-autosuggestions/zsh-autosuggestions.zsh" \
    /usr/local/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
    /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh; do
    if [[ -r "$_za" ]]; then
      source "$_za"
      break
    fi
  done
  unset _za
fi

# Shared aliases and interactive functions (loaded after Oh My Zsh so user aliases win).
[[ -r "$_dotfiles_shell_dir/aliases.sh" ]] && source "$_dotfiles_shell_dir/aliases.sh"
[[ -r "$_dotfiles_shell_dir/functions.sh" ]] && source "$_dotfiles_shell_dir/functions.sh"
unset _dotfiles_shell_dir

# fzf keybindings (Ctrl-R, Ctrl-T, Alt-C) and fuzzy completion (requires an attached terminal).
if [[ -t 0 ]] && command -v fzf >/dev/null 2>&1; then
  if fzf --zsh >/dev/null 2>&1; then
    eval "$(fzf --zsh)"
  elif [[ -r "$HOME/.fzf.zsh" ]]; then
    source "$HOME/.fzf.zsh"
  else
    for _fzf_script in \
      "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/fzf/shell/completion.zsh" \
      "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/fzf/shell/key-bindings.zsh" \
      /usr/local/opt/fzf/shell/completion.zsh \
      /usr/local/opt/fzf/shell/key-bindings.zsh \
      /usr/share/doc/fzf/examples/completion.zsh \
      /usr/share/doc/fzf/examples/key-bindings.zsh \
      /usr/share/fzf/completion.zsh \
      /usr/share/fzf/key-bindings.zsh; do
      [[ -r "$_fzf_script" ]] && source "$_fzf_script"
    done
    unset _fzf_script
  fi
fi

# zoxide smart directory jumping (z and zi).
if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init zsh)"
fi

# Prompt: initialize Starship unless Oh My Zsh theme mode was requested.
if [[ "${USE_OMZ_THEME:-0}" != "1" ]] && command -v starship >/dev/null 2>&1; then
  eval "$(starship init zsh)"
fi

# Fallback loader if zsh-syntax-highlighting was installed via Homebrew or apt (load near end).
if [[ ! -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ]]; then
  for _zsh_hl in \
    "${HOMEBREW_PREFIX:-/opt/homebrew}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" \
    /usr/local/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
    /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
    if [[ -r "$_zsh_hl" ]]; then
      source "$_zsh_hl"
      break
    fi
  done
  unset _zsh_hl
fi

# Local machine-specific overrides (untracked).
[[ -r "$HOME/.shellrc.local" ]] && source "$HOME/.shellrc.local"
[[ -r "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"
