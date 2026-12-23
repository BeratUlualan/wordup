#!/bin/bash
# shellcheck shell=bash
# What WordUp needs from a Linux desktop, on X11 or Wayland.
case "${LC_ALL:-${LANG:-}}" in *UTF-8*|*utf8*|*UTF8*) ;; *) export LC_ALL=C.UTF-8 ;; esac

on_wayland() { [ -n "${WAYLAND_DISPLAY:-}" ] && command -v wl-paste >/dev/null 2>&1; }

# On Linux, selected text can be read without copying it.
read_selection() {
  if on_wayland; then wl-paste --primary --no-newline 2>/dev/null; else xclip -o -selection primary 2>/dev/null; fi
}
read_clipboard() {
  if on_wayland; then wl-paste --no-newline 2>/dev/null; else xclip -o -selection clipboard 2>/dev/null; fi
}
write_clipboard() {
  if on_wayland; then wl-copy; else xclip -i -selection clipboard; fi
}

ui() { "$(cat "$DIR/python.txt")" "$APP/platform/window.py" "$@"; }
plain_dialog() {   # plain_dialog result|error <text>
  local yes=Copy
  command -v zenity >/dev/null 2>&1 || return 1
  [ "$1" != error ] || yes=Retry
  zenity --question --title WordUp --no-markup --text "$2" --ok-label "$yes" --cancel-label Close && echo "$yes"
}

# Show the sign-in in a terminal, since it may ask questions.
open_connect() {
  local run="$APP/platform/sign-in.sh" term
  for term in x-terminal-emulator gnome-terminal kgx ptyxis konsole xfce4-terminal mate-terminal xterm; do
    command -v "$term" >/dev/null 2>&1 || continue
    case "$term" in
      gnome-terminal|kgx|ptyxis) "$term" -- bash "$run" & ;;
      xfce4-terminal|mate-terminal) "$term" -x bash "$run" & ;;
      *) "$term" -e bash "$run" & ;;
    esac
    return
  done
}
