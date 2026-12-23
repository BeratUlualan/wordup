#!/bin/bash
# shellcheck shell=bash
# What WordUp needs from macOS.
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8

read_selection() { cat; }   # the Services menu gives the selected text on stdin
read_clipboard() { pbpaste; }
write_clipboard() { pbcopy; }

ui() { osascript -l JavaScript "$APP/platform/window.js" "$@"; }
plain_dialog() { osascript "$APP/platform/$1.applescript" "$2"; }

# Show the sign-in in a Terminal window, since it may ask questions.
open_connect() {
  cp "$APP/platform/sign-in.command" "$DIR/Sign in.command"
  chmod +x "$DIR/Sign in.command"
  open "$DIR/Sign in.command"
}
