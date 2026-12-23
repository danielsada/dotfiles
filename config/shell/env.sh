# shellcheck shell=bash
# Shared environment variables for Bash and Zsh.

export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"

# Load Homebrew environment on macOS (Apple Silicon / Intel) or Linuxbrew.
if [ -z "${HOMEBREW_PREFIX:-}" ]; then
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [ -x /usr/local/bin/brew ]; then
    eval "$(/usr/local/bin/brew shellenv)"
  elif [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
    eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
  fi
fi

_dotfiles_path_prepend() {
  if [ -d "$1" ]; then
    case ":$PATH:" in
      *":$1:"*) ;;
      *) PATH="$1${PATH:+:$PATH}" ;;
    esac
  fi
}

_dotfiles_path_prepend "$HOME/bin"
_dotfiles_path_prepend "$HOME/.local/bin"
export PATH
unset -f _dotfiles_path_prepend

export EDITOR="${EDITOR:-vim}"
export VISUAL="${VISUAL:-$EDITOR}"
export LESS="-R -F -X"
export BAT_STYLE="${BAT_STYLE:-numbers,changes,header}"

if [ -f "$HOME/.ripgreprc" ]; then
  export RIPGREP_CONFIG_PATH="$HOME/.ripgreprc"
fi

# Detect fd and bat across macOS and Debian/Ubuntu naming conventions.
_dotfiles_fd=""
if command -v fd >/dev/null 2>&1; then
  _dotfiles_fd="fd"
elif command -v fdfind >/dev/null 2>&1; then
  _dotfiles_fd="fdfind"
fi

_dotfiles_bat=""
if command -v bat >/dev/null 2>&1; then
  _dotfiles_bat="bat"
elif command -v batcat >/dev/null 2>&1; then
  _dotfiles_bat="batcat"
fi

# Configure fzf defaults, file/directory discovery (fd/rg), and previews (bat).
export FZF_DEFAULT_OPTS="--height=45% --layout=reverse --border=rounded --info=inline"

if [ -n "$_dotfiles_fd" ]; then
  export FZF_DEFAULT_COMMAND="$_dotfiles_fd --type f --strip-cwd-prefix --hidden --follow --exclude .git"
  export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
  export FZF_ALT_C_COMMAND="$_dotfiles_fd --type d --strip-cwd-prefix --hidden --follow --exclude .git"
elif command -v rg >/dev/null 2>&1; then
  export FZF_DEFAULT_COMMAND="rg --files --hidden --glob '!.git'"
  export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
fi

if [ -n "$_dotfiles_bat" ]; then
  export FZF_CTRL_T_OPTS="--preview '$_dotfiles_bat --style=numbers --color=always --line-range :300 {} 2>/dev/null || ls -la {}'"
else
  export FZF_CTRL_T_OPTS="--preview 'sed -n \"1,200p\" {} 2>/dev/null || ls -la {}'"
fi
if command -v tree >/dev/null 2>&1; then
  export FZF_ALT_C_OPTS="--preview 'tree -C -L 2 {} 2>/dev/null || ls -la {}'"
else
  export FZF_ALT_C_OPTS="--preview 'ls -la {}'"
fi

unset _dotfiles_fd _dotfiles_bat
