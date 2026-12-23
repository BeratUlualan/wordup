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

# Stop a command that takes too long, and everything it started.
SECONDS_ALLOWED=90
limit() { perl "$APP/unix/limit.pl" "$SECONDS_ALLOWED" "$@"; }

# Codex ends with an error for a setting it doesn't know, so name only the ones that this version has.
codex_without_tools() {
  SECONDS_ALLOWED=10
  limit codex features list 2>/dev/null </dev/null | awk '$1 ~ /^(shell_tool|unified_exec|view_image)$/ { print "--disable\n" $1 }'
}

ask() {   # ask <provider> <instructions> <text>
  local model prompt answer line off=()
  model="$(cat "$DIR/models/$1.txt" 2>/dev/null)"
  prompt="$2

$3"
  case "$1" in
    claude)
      printf '%s\n' "$3" | limit claude -p --safe-mode --tools "" --no-session-persistence \
        ${model:+--model "$model"} --system-prompt "$2" ;;
    codex)
      # The sandbox stops it from changing files. Without these tools it can't read them either.
      while IFS= read -r line; do off[${#off[@]}]="$line"; done < <(codex_without_tools)
      printf '%s\n' "$prompt" | limit codex exec -s read-only --skip-git-repo-check --ephemeral \
        -c web_search=disabled ${off[@]+"${off[@]}"} \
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
    grok)
      # --tools must name a real tool, or all stay available. So allow one and remove it again.
      printf '%s\n' "$prompt" | limit grok -p --verbatim --system-prompt-override "$(cat "$APP/shared/system.txt")" \
        --tools todo_write --disallowed-tools todo_write,search_tool,use_tool --deny '*' \
        --no-memory --no-subagents --no-plan --disable-web-search ${model:+--model "$model"} ;;
    kimi)
      # The agent file has no tools. Kimi puts a bullet before its answer and indents the rest.
      answer="$(printf '%s\n' "$prompt" | limit kimi -p --stdin --agent-file "$APP/shared/kimi-agent.md" \
        ${model:+--model "$model"})" || return $?
      printf '%s\n' "$answer" | sed -E 's/^(• |  )//' ;;
    mistral)
      # Nobody is there to approve a tool, so with "ask" every command is refused.
      printf '%s\n' "$prompt" | VIBE_SESSION_LOGGING='{"enabled":false}' limit vibe -p --approval-policy ask \
        --enabled-tools none --system-prompt-file "$APP/shared/system.txt" ${model:+--model "$model"} ;;
    ollama)
      [ -n "$model" ] || model="$(SECONDS_ALLOWED=20; list_models ollama | head -n 1)"
      [ -n "$model" ] || { echo "Ollama isn't running, or has no model yet. Open Ollama, then press Sign in to download one."; return 1; }
      # Loading a model takes time, so keep it ready for a while.
      SECONDS_ALLOWED=300
      printf '%s\n' "$prompt" |
        limit ollama run "$model" --think=false --hidethinking --nowordwrap --keepalive 30m ;;
    custom)
      # The command gets the prompt on stdin and as "$1".
      printf '%s\n' "$prompt" | limit bash -c "$(cat "$DIR/custom.txt" 2>/dev/null)" rewrite "$prompt" ;;
    *) echo "Unknown AI: $1" >&2; return 1 ;;
  esac
}
