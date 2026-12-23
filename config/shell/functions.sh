# shellcheck shell=bash
# Shared interactive helper functions for Bash and Zsh.

# Create a directory and enter it immediately.
mkcd() {
  if [ -z "${1:-}" ]; then
    echo "Usage: mkcd <dir>" >&2
    return 1
  fi
  mkdir -p "$1" && cd "$1" || return
}

# Fuzzy-find a file (with bat preview via FZF_DEFAULT_COMMAND) and open in $EDITOR.
fe() {
  if ! command -v fzf >/dev/null 2>&1; then
    echo "fe: fzf is required" >&2
    return 1
  fi
  local file
  file="$(fzf --query="${1:-}" --select-1 --exit-0)" || return 0
  [ -n "$file" ] && "${EDITOR:-vim}" "$file"
}

# Fuzzy-find a subdirectory using fd (or find) and cd into it.
fcd() {
  if ! command -v fzf >/dev/null 2>&1; then
    echo "fcd: fzf is required" >&2
    return 1
  fi
  local preview_cmd="ls -la {}"
  if command -v tree >/dev/null 2>&1; then
    preview_cmd="tree -C -L 2 {} 2>/dev/null || ls -la {}"
  fi
  local dir
  if command -v fd >/dev/null 2>&1; then
    dir="$(fd --type d --hidden --follow --exclude .git . "${1:-.}" | fzf --preview "$preview_cmd")" || return 0
  elif command -v fdfind >/dev/null 2>&1; then
    dir="$(fdfind --type d --hidden --follow --exclude .git . "${1:-.}" | fzf --preview "$preview_cmd")" || return 0
  else
    dir="$(find "${1:-.}" -type d -not -path '*/.git*' 2>/dev/null | fzf --preview "$preview_cmd")" || return 0
  fi
  [ -n "$dir" ] || return 0
  cd "$dir" || return
}

# Search file contents with ripgrep + fzf + bat preview, opening the match in $EDITOR.
frg() {
  if ! command -v rg >/dev/null 2>&1 || ! command -v fzf >/dev/null 2>&1; then
    echo "frg: rg and fzf are required" >&2
    return 1
  fi
  local preview_cmd="sed -n '1,200p' {1}"
  if command -v bat >/dev/null 2>&1; then
    preview_cmd="bat --style=numbers --color=always --highlight-line {2} {1}"
  elif command -v batcat >/dev/null 2>&1; then
    preview_cmd="batcat --style=numbers --color=always --highlight-line {2} {1}"
  fi
  local selected file line
  selected="$(
    rg --color=always --line-number --no-heading --smart-case "${*:-}" |
      fzf --ansi \
          --delimiter : \
          --preview "$preview_cmd" \
          --preview-window 'up,60%,border-bottom,+{2}+3/3,~3'
  )" || return 0
  file="${selected%%:*}"
  line="${selected#*:}"
  line="${line%%:*}"
  [ -z "$file" ] && return 0
  case "${EDITOR:-vim}" in
    code*|cursor*) "${EDITOR}" --goto "${file}:${line}" ;;
    vim|nvim|vi|nano) "${EDITOR:-vim}" "+${line}" "${file}" ;;
    *) "${EDITOR}" "${file}" ;;
  esac
}

# Interactive jq filter explorer with live colorized preview via fzf.
fjq() {
  if [ -z "${1:-}" ] || [ ! -f "$1" ]; then
    echo "Usage: fjq <file.json>" >&2
    return 1
  fi
  if ! command -v jq >/dev/null 2>&1 || ! command -v fzf >/dev/null 2>&1; then
    echo "fjq: jq and fzf are required" >&2
    return 1
  fi
  local raw query
  # fzf expands $_FJQ_FILE inside its preview command, not this shell.
  # shellcheck disable=SC2016
  raw="$(
    printf '\n' | _FJQ_FILE="$1" fzf \
      --disabled \
      --print-query \
      --query '.' \
      --prompt 'jq> ' \
      --preview-window 'up,80%,border-bottom' \
      --preview 'jq --color-output {q} "$_FJQ_FILE"'
  )" || return 0
  query="${raw%%$'\n'*}"
  [ -n "$query" ] && jq "$query" "$1"
}
