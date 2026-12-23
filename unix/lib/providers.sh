#!/bin/bash
# shellcheck shell=bash
# Each AI is reached through its maker's own command-line tool, because that is where a
# normal web subscription can sign in. WordUp never sees a password or token.
# The list, with sign-in and install commands, is in shared/providers.tsv.

providers() { grep -v '^#' "$APP/shared/providers.tsv"; }

# field <id> <column>, empty for "-"
field() {
  local value
  value="$(providers | grep "^$1	" | cut -f"$2")"
  [ "$value" = - ] || printf '%s' "$value"
}

current_provider() { cat "$DIR/provider.txt" 2>/dev/null; }

installed() {   # installed <id>
  local cmd
  cmd="$(field "$1" 3)"
  [ -z "$cmd" ] || command -v "$cmd" >/dev/null 2>&1
}

# id|name|1 or 0, for the installer and the settings window
list_providers() {
  local id
  for id in $(providers | cut -f1); do
    if installed "$id"; then echo "$id|$(field "$id" 2)|1"; else echo "$id|$(field "$id" 2)|0"; fi
  done
}

# Stop a command that takes too long.
SECONDS_ALLOWED=90
limit() { perl -e 'alarm shift; exec @ARGV or exit 127' "$SECONDS_ALLOWED" "$@"; }

ask() {   # ask <provider> <instructions> <text>
  local model prompt
  model="$(cat "$DIR/models/$1.txt" 2>/dev/null)"
  prompt="$2

$3"
  case "$1" in
    claude)
      printf '%s\n' "$3" | limit claude -p --safe-mode --tools "" --no-session-persistence \
        ${model:+--model "$model"} --system-prompt "$2" ;;
    codex)
      printf '%s\n' "$prompt" | limit codex exec -s read-only --skip-git-repo-check --ephemeral \
        --ignore-user-config --color never ${model:+-m "$model"} - ;;
    antigravity)
      limit agy -p "$prompt" --mode plan --sandbox ${model:+--model "$model"} </dev/null ;;
    gemini)
      limit gemini -p "$prompt" --skip-trust -e none ${model:+-m "$model"} </dev/null ;;
    copilot)
      limit copilot -p "$prompt" -s --available-tools= --no-custom-instructions \
        --disable-builtin-mcps --no-color ${model:+--model "$model"} </dev/null ;;
    cursor)
      limit cursor-agent -p --mode ask --trust --output-format text ${model:+--model "$model"} "$prompt" </dev/null ;;
    custom)
      # The command gets the prompt on stdin and as "$1".
      printf '%s\n' "$prompt" | limit bash -c "$(cat "$DIR/custom.txt" 2>/dev/null)" rewrite "$prompt" ;;
    *) echo "Unknown AI: $1" >&2; return 1 ;;
  esac
}
