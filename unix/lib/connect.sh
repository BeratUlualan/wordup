#!/bin/bash
# shellcheck shell=bash
# Installs the chosen AI's tool, after asking, and signs in. Runs in a terminal.

# A model on this computer needs no sign-in, but it has to be downloaded once.
STARTER_MODEL=gemma4
get_local_model() {
  local answer
  if ! ollama list >/dev/null 2>&1; then
    # Installed but not running. On Linux it is a service, on a Mac it is an app.
    if [ "$(uname)" = Darwin ]; then open -a Ollama; else (ollama serve >/dev/null 2>&1 &); fi
    for _ in 1 2 3 4 5 6 7 8 9 10; do sleep 2; ollama list >/dev/null 2>&1 && break; done
  fi
  if [ -z "$(list_models ollama)" ]; then
    echo "Ollama needs a model. \"$STARTER_MODEL\" is a good start for a computer with 16 GB of memory (download: 7 to 10 GB)."
    printf "Download it now? [y/N] "
    read -r answer || answer=""
    case "$answer" in y|Y|yes|Yes) ;; *) echo "To get another one:  ollama pull <name>   (see ollama.com/library)"; return 1 ;; esac
    ollama pull "$STARTER_MODEL" || return 1
  fi
  (refresh_models ollama)
}

# Some tools are installed with npm, which comes with Node.js.
has_node() {
  local version
  version="$(node --version 2>/dev/null)"; version="${version#v}"; version="${version%%.*}"
  command -v npm >/dev/null 2>&1 && [ "${version:-0}" -ge 20 ] 2>/dev/null
}
explain_node() {   # explain_node <id> <name>
  echo "$2 first needs Node.js 20 or newer, a free program that isn't on this computer yet, or is too old."
  echo "  1. Download the LTS version from https://nodejs.org and install it."
  echo "  2. Then connect $2 again."
  if [ "$1" = gemini ]; then
    echo "This choice is only for a Gemini license from your company. With a Google account of your own, choose"
    echo "\"$(field antigravity 2)\" instead. It doesn't need Node.js."
  fi
}

connect() {
  local id name cmd login install answer
  id="$(current_provider)"
  name="$(field "$id" 2)"; cmd="$(field "$id" 3)"; login="$(field "$id" 4)"
  install="$(field "$id" 5)"
  [ -n "$cmd" ] || { echo "Your own command has no sign-in here. Set it up yourself."; return 1; }
  if ! installed "$id"; then
    case "$install" in "npm "*) if ! has_node; then explain_node "$id" "$name"; return 1; fi ;; esac
    echo "To use $name, this computer needs the maker's own free tool, \"$cmd\"."
    echo "It installs with the maker's command:  $install"
    printf "Install it now? [y/N] "
    read -r answer || answer=""
    case "$answer" in y|Y|yes|Yes) ;; *) echo "Not installed."; return 1 ;; esac
    bash -o pipefail -c "$install" || { echo "The install failed."; return 1; }
    hash -r
    installed "$id" || { echo "Installed, but \"$cmd\" wasn't found. Open a new Terminal window and run the WordUp installer again."; return 1; }
  fi
  if [ "$id" = ollama ]; then get_local_model; return; fi
  echo "Your browser will open. Sign in with your normal $name account."
  field "$id" 7; echo
  cd "$DIR/empty" || return 1
  $login || return 1
  (refresh_models "$id")
}
