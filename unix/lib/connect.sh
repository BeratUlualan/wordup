#!/bin/bash
# shellcheck shell=bash
# Installs the chosen AI's tool, after asking, and signs in. Runs in a terminal.

connect() {
  local id name cmd login install answer
  id="$(current_provider)"
  name="$(field "$id" 2)"; cmd="$(field "$id" 3)"; login="$(field "$id" 4)"
  install="$(field "$id" 5)"
  [ -n "$cmd" ] || { echo "Your own command has no sign-in here. Set it up yourself."; return 1; }
  if ! installed "$id"; then
    echo "To use your $name subscription, this computer needs the maker's own free tool, \"$cmd\"."
    echo "It installs with the maker's command:  $install"
    printf "Install it now? [y/N] "
    read -r answer || answer=""
    case "$answer" in y|Y|yes|Yes) ;; *) echo "Not installed."; return 1 ;; esac
    bash -o pipefail -c "$install" || { echo "The install failed."; return 1; }
    hash -r
    installed "$id" || { echo "Installed, but \"$cmd\" wasn't found. Open a new Terminal window and run the WordUp installer again."; return 1; }
  fi
  echo "Your browser will open. Sign in with your normal $name account."
  field "$id" 7; echo
  cd "$DIR/empty" || return 1
  $login || return 1
  (refresh_models "$id")
}
