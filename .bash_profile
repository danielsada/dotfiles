# shellcheck shell=bash
# ~/.bash_profile: executed by bash(1) for login shells.

if [ -r "${XDG_CONFIG_HOME:-$HOME/.config}/shell/env.sh" ]; then
  . "${XDG_CONFIG_HOME:-$HOME/.config}/shell/env.sh"
fi

case $- in
  *i*)
    if [ -r "$HOME/.bashrc" ]; then
      . "$HOME/.bashrc"
    fi
    ;;
esac
