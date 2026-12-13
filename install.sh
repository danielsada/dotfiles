#!/bin/sh
# Bootstrap dotfiles across macOS, Linux, and GitHub Codespaces.

set -eu

DRY_RUN=0
LINKS_ONLY=0
SKIP_SKILLS=0
TIMESTAMP="$(date +%Y%m%d%H%M%S)"
DOTFILES_DIR="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P)"
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Options:
  --links-only, --no-packages  Only symlink config files into $HOME
  --skip-skills                Skip syncing Copilot skills and agents
  --dry-run                    Print actions without modifying the system
  -h, --help                   Show this help message
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --dry-run)
      DRY_RUN=1
      ;;
    --links-only|--no-packages)
      LINKS_ONLY=1
      ;;
    --skip-skills)
      SKIP_SKILLS=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'Unknown option: %s\n\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
  shift
done

info() {
  printf '[dotfiles] %s\n' "$*"
}

warn() {
  printf '[dotfiles] WARNING: %s\n' "$*" >&2
}

run() {
  if [ "$DRY_RUN" = "1" ]; then
    printf '[dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

run_privileged() {
  if [ "$(id -u)" -eq 0 ]; then
    run "$@"
  elif command -v sudo >/dev/null 2>&1; then
    if [ "$DRY_RUN" != "1" ] && [ ! -t 0 ] && ! sudo -n true >/dev/null 2>&1; then
      warn "Skipping privileged command (non-interactive shell requires passwordless sudo): $*"
      return 1
    fi
    run sudo "$@"
  else
    warn "Skipping privileged command (root or sudo required): $*"
    return 1
  fi
}

ensure_local_bin() {
  run mkdir -p "$HOME/.local/bin"
  case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) PATH="$HOME/.local/bin${PATH:+:$PATH}"; export PATH ;;
  esac
}

install_macos_packages() {
  if ! command -v brew >/dev/null 2>&1; then
    if [ -x /opt/homebrew/bin/brew ]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -x /usr/local/bin/brew ]; then
      eval "$(/usr/local/bin/brew shellenv)"
    fi
  fi

  if ! command -v brew >/dev/null 2>&1; then
    warn "Homebrew is missing. Install it from https://brew.sh and re-run ./install.sh."
    return 0
  fi

  info "Installing macOS packages from Brewfile..."
  if ! run brew bundle --file="$DOTFILES_DIR/Brewfile"; then
    warn "brew bundle reported an error (check if 'sudo xcodebuild -license accept' is needed). Continuing with dotfile symlinks."
  fi
}

install_linux_packages() {
  if command -v apt-get >/dev/null 2>&1; then
    info "Installing packages via apt-get..."
    if run_privileged env DEBIAN_FRONTEND=noninteractive apt-get update -y; then
      pkgs=""
      for candidate in zsh git curl unzip jq fzf ripgrep fd-find bat tree zoxide gh shellcheck; do
        if [ "$DRY_RUN" = "1" ] || apt-cache show "$candidate" >/dev/null 2>&1; then
          pkgs="$pkgs $candidate"
        fi
      done
      if [ -n "$pkgs" ]; then
        # shellcheck disable=SC2086
        run_privileged env DEBIAN_FRONTEND=noninteractive apt-get install -y $pkgs || \
          warn "apt-get install encountered an error; continuing with fallbacks."
      fi
    fi
  elif command -v dnf >/dev/null 2>&1; then
    info "Installing packages via dnf..."
    run_privileged dnf install -y zsh git curl unzip jq fzf ripgrep fd-find bat tree zoxide gh ShellCheck || \
      warn "dnf install encountered an error; continuing with fallbacks."
  elif command -v pacman >/dev/null 2>&1; then
    info "Installing packages via pacman..."
    run_privileged pacman -Sy --noconfirm --needed zsh git curl unzip jq fzf ripgrep fd bat tree zoxide starship github-cli shellcheck || \
      warn "pacman install encountered an error; continuing with fallbacks."
  elif command -v apk >/dev/null 2>&1; then
    info "Installing packages via apk..."
    run_privileged apk add --no-cache bash zsh git curl unzip jq fzf ripgrep fd bat tree zoxide starship github-cli shellcheck || \
      warn "apk add encountered an error; continuing with fallbacks."
  else
    warn "Supported Linux package manager (apt-get, dnf, pacman, apk) was unavailable."
  fi

  ensure_local_bin

  # Normalize Debian/Ubuntu binary names into ~/.local/bin so scripts and subshells find fd and bat.
  if ! command -v fd >/dev/null 2>&1 && command -v fdfind >/dev/null 2>&1; then
    run ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd"
  fi
  if ! command -v bat >/dev/null 2>&1 && command -v batcat >/dev/null 2>&1; then
    run ln -sf "$(command -v batcat)" "$HOME/.local/bin/bat"
  fi

  if ! command -v starship >/dev/null 2>&1 && command -v curl >/dev/null 2>&1; then
    info "Installing Starship into $HOME/.local/bin..."
    if [ "$DRY_RUN" = "1" ]; then
      printf '[dry-run] curl -fsSL https://starship.rs/install.sh | sh -s -- -y --bin-dir %s\n' "$HOME/.local/bin"
    else
      curl -fsSL https://starship.rs/install.sh | sh -s -- -y --bin-dir "$HOME/.local/bin" || \
        warn "Starship installation failed; shells will use built-in theme fallbacks."
    fi
  fi

  if ! command -v zoxide >/dev/null 2>&1 && command -v curl >/dev/null 2>&1; then
    info "Installing zoxide into $HOME/.local/bin..."
    if [ "$DRY_RUN" = "1" ]; then
      printf '[dry-run] curl -fsSL https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh | sh\n'
    else
      curl -fsSL https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh | sh || \
        warn "zoxide installation failed."
    fi
  fi
}

install_oh_my_zsh() {
  zsh_dir="${ZSH:-$HOME/.oh-my-zsh}"
  zsh_custom="${ZSH_CUSTOM:-$zsh_dir/custom}"

  if ! command -v git >/dev/null 2>&1 || ! git --version >/dev/null 2>&1; then
    warn "Working git binary unavailable; skipping Oh My Zsh setup."
    return 0
  fi

  if [ ! -d "$zsh_dir" ]; then
    if command -v curl >/dev/null 2>&1; then
      info "Installing Oh My Zsh..."
      if [ "$DRY_RUN" = "1" ]; then
        printf '[dry-run] install Oh My Zsh into %s\n' "$zsh_dir"
      else
        RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c \
          "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" || \
          warn "Oh My Zsh installation failed."
      fi
    fi
  else
    info "Oh My Zsh already installed at $zsh_dir"
  fi

  if [ "$DRY_RUN" = "1" ] || [ -d "$zsh_dir" ]; then
    run mkdir -p "$zsh_custom/plugins"

    if [ ! -d "$zsh_custom/plugins/zsh-autosuggestions" ]; then
      info "Cloning zsh-autosuggestions..."
      run git clone --depth=1 https://github.com/zsh-users/zsh-autosuggestions.git \
        "$zsh_custom/plugins/zsh-autosuggestions"
    fi

    if [ ! -d "$zsh_custom/plugins/zsh-syntax-highlighting" ]; then
      info "Cloning zsh-syntax-highlighting..."
      run git clone --depth=1 https://github.com/zsh-users/zsh-syntax-highlighting.git \
        "$zsh_custom/plugins/zsh-syntax-highlighting"
    fi
  fi
}

link_file() {
  src="$1"
  dst="$2"
  dst_dir="$(dirname -- "$dst")"

  run mkdir -p "$dst_dir"

  if [ -L "$dst" ]; then
    current_target="$(readlink "$dst")"
    if [ "$current_target" = "$src" ]; then
      info "Already linked: $dst"
      return 0
    fi
    backup="${dst}.bak.${TIMESTAMP}"
    info "Backing up existing symlink $dst -> $backup"
    run mv "$dst" "$backup"
  elif [ -e "$dst" ]; then
    backup="${dst}.bak.${TIMESTAMP}"
    info "Backing up existing file $dst -> $backup"
    run mv "$dst" "$backup"
  fi

  info "Linking $dst -> $src"
  run ln -s "$src" "$dst"
}

if [ "$LINKS_ONLY" != "1" ]; then
  os_name="$(uname -s)"
  case "$os_name" in
    Darwin)
      install_macos_packages
      ;;
    Linux)
      install_linux_packages
      ;;
    *)
      warn "Unrecognized OS '$os_name'; skipping package installation."
      ;;
  esac
  install_oh_my_zsh
fi

link_file "$DOTFILES_DIR/.bashrc" "$HOME/.bashrc"
link_file "$DOTFILES_DIR/.bash_profile" "$HOME/.bash_profile"
link_file "$DOTFILES_DIR/.zshrc" "$HOME/.zshrc"
link_file "$DOTFILES_DIR/.ripgreprc" "$HOME/.ripgreprc"
link_file "$DOTFILES_DIR/config/starship.toml" "$XDG_CONFIG_HOME/starship.toml"
link_file "$DOTFILES_DIR/config/shell/env.sh" "$XDG_CONFIG_HOME/shell/env.sh"
link_file "$DOTFILES_DIR/config/shell/aliases.sh" "$XDG_CONFIG_HOME/shell/aliases.sh"
link_file "$DOTFILES_DIR/config/shell/functions.sh" "$XDG_CONFIG_HOME/shell/functions.sh"
link_file "$DOTFILES_DIR/config/git/config" "$XDG_CONFIG_HOME/git/config"
link_file "$DOTFILES_DIR/config/git/ignore" "$XDG_CONFIG_HOME/git/ignore"

# Keep ~/.gitconfig as a private local file. `git config --global` writes there
# instead of following the symlink above into this public repo.
if [ ! -e "$HOME/.gitconfig" ]; then
  info "Creating empty ~/.gitconfig for local Git settings"
  run touch "$HOME/.gitconfig"
fi
if command -v git >/dev/null 2>&1 && git --version >/dev/null 2>&1 && [ -z "$(git config --global user.email 2>/dev/null || true)" ]; then
  warn "Git identity is not set. Run: git config --global user.name \"Your Name\" && git config --global user.email you@example.com"
fi

if [ "$LINKS_ONLY" != "1" ] && [ "$SKIP_SKILLS" != "1" ] && [ -x "$DOTFILES_DIR/scripts/sync-skills.sh" ]; then
  if [ "$DRY_RUN" = "1" ]; then
    "$DOTFILES_DIR/scripts/sync-skills.sh" --dry-run || warn "Skill manifest dry-run failed."
  else
    "$DOTFILES_DIR/scripts/sync-skills.sh" || warn "Skill sync failed; re-run ./scripts/sync-skills.sh later."
  fi
fi

info "Dotfiles setup complete. Open a new terminal or source ~/.zshrc / ~/.bashrc."
