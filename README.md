# dotfiles

Cross-platform shell configuration for macOS, Linux, and GitHub Codespaces, supporting both Zsh and Bash.

## Included Tools

- **Shells & Frameworks**: Zsh with [Oh My Zsh](https://ohmyzsh.sh/), `zsh-autosuggestions`, `zsh-syntax-highlighting`, and Bash (`bash` + `bash-completion@2`)
- **Prompt**: [Starship](https://starship.rs/) across both Zsh and Bash, with automatic fallback to Oh My Zsh `random` theme in Zsh and a Git-aware `PS1` in Bash
- **Search & Navigation**: `fzf` (fuzzy finder), `rg` (ripgrep), `fd` (fast file finder), `tree` (directory tree viewer), and `zoxide` (`z` smart directory jumper)
- **Inspection & Data**: `bat` (syntax-highlighted file viewer) and `jq` (JSON processor)
- **Copilot Skills & Reviewers**: `scripts/sync-skills.sh` fetches raw `.md` files on the fly into `~/.copilot/skills` and `~/.copilot/agents` without cloning repositories or downloading scripts

## Quick Start

Clone this repository and run the installer:

```sh
git clone https://github.com/danielsada/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

Useful installer flags:

- `./install.sh --dry-run` prints every planned action without changing files or packages.
- `./install.sh --links-only` symlinks the configuration files and skips package installation.
- `./install.sh --skip-skills` skips syncing Copilot skills and agents.
- `./scripts/sync-skills.sh` refreshes Copilot skills and reviewer agents on demand (`--latest` pulls `HEAD` for pinned third-party skill repos while still enforcing `.md`-only downloads).
- Each sync copies every reviewer agent and skill from the default branch of `danielsada/awesome-reviewers`. It finds skills by their `SKILL.md` in `.github/skills/<name>/` and `plugins/copilot/awesome-reviewers/skills/<name>/`, and agents in `plugins/copilot/awesome-reviewers/agents/*.agent.md`. Skills land in `~/.copilot/skills/<name>/` with their supporting `.md` files. Agents land in `~/.copilot/agents/`. New reviewers and skills sync automatically, so this script needs no edits when the repo grows.

Existing files in `$HOME` are backed up with a `.bak.<timestamp>` suffix before symlinking. Re-running `./install.sh` is safe and idempotent.

### GitHub Codespaces

Enable **Automatically install dotfiles** in your GitHub Codespaces settings and select `danielsada/dotfiles`. Codespaces runs `./install.sh` automatically on container creation.

## Keybindings & Shell Helpers

| Shortcut / Command | Description |
| --- | --- |
| `Ctrl-R` | Fuzzy-search command history (`fzf`) |
| `Ctrl-T` | Fuzzy-insert file path using `fd` with `bat` syntax preview |
| `Alt-C` | Fuzzy-jump into a subdirectory using `fd` with `tree` preview |
| `z <query>` / `zi` | Jump to frequent directories via `zoxide` |
| `fe [query]` | Fuzzy-pick a file and open it in `$EDITOR` |
| `fcd [dir]` | Fuzzy-pick a subdirectory (with `tree` preview) and `cd` into it |
| `frg [pattern]` | Live content search with `rg` + `fzf` + `bat`, opening the match in `$EDITOR` |
| `fjq <file.json>` | Live `jq` filter explorer with colorized `fzf` preview |
| `lt [dir]` | Print a 2-level colorized `tree` skipping `.git`, `node_modules`, and `__pycache__` |
| `mkcd <dir>` | Create a directory and enter it |
| `batp <file>` | Print syntax-highlighted file contents without line numbers or paging |
| `jqc` / `jqs` | Run `jq` with colorized output (`-C`) or sorted keys (`-S`) |
| `pm` | Run `python3 manage.py` |

## Customization

### Switching Between Starship and Oh My Zsh Random Theme

Starship runs by default when installed (`config/starship.toml`). To use Oh My Zsh's `random` theme instead, add this line to `~/.zshrc.local`:

```sh
USE_OMZ_THEME=1
```

### Machine-Local Overrides

Keep machine-specific paths, work settings, or tokens in untracked local files:

- `~/.shellrc.local` loads in both Bash and Zsh.
- `~/.bashrc.local` loads in Bash.
- `~/.zshrc.local` loads in Zsh.

## License

MIT.

