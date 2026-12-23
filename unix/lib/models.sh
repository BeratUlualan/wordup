#!/bin/bash
# shellcheck shell=bash
# Print the models an AI offers, one per line. Each maker's tool lists them in its own way.
list_models() {
  local first='s/^[^A-Za-z0-9]*([a-z][a-zA-Z0-9._-]*)([[:space:]].*)?$/\1/p'
  case "$1" in
    claude) printf '%s\n' haiku sonnet opus ;;
    codex) limit codex debug models | perl -MJSON::PP -0777 -ne \
      'for (@{decode_json($_)->{models}}) { print "$_->{slug}\n" if ($_->{visibility} // "list") eq "list" }' ;;
    antigravity) limit agy models | sed -nE "$first" | grep -E 'auto|[0-9]' ;;
    gemini) limit gemini --list-models | sed -nE '/^[a-z]/p' | sed -nE "$first" ;;
    copilot) echo auto; limit copilot help config | sed -n '/^ *`model`/,/^ *$/p' | sed -nE 's/^ *- "([^"]+)".*/\1/p' ;;
    cursor) limit cursor-agent --list-models | sed -nE "$first" | grep -E 'auto|[0-9]' ;;
    grok) limit grok models | sed -nE 's/^ *[*-] +([^ ]+).*/\1/p' ;;
    kimi) limit kimi provider list --json | perl -MJSON::PP -0777 -ne 'print "$_\n" for sort keys %{decode_json($_)->{models}}' ;;
    # Names with "cloud" run on Ollama's servers, not here.
    ollama) limit ollama list | sed 1d | cut -d' ' -f1 | cut -f1 | grep -vE 'cloud|embed' ;;
  esac </dev/null 2>/dev/null
}

refresh_models() {   # refresh_models <id>
  local cmd new="$DIR/model-lists/$1.$$"
  cmd="$(field "$1" 3)"
  [ -n "$cmd" ] && command -v "$cmd" >/dev/null 2>&1 || return 0
  mkdir -p "$DIR/model-lists"
  cd "$DIR/empty" || return 1
  SECONDS_ALLOWED=20
  list_models "$1" > "$new"
  if [ -s "$new" ]; then mv "$new" "$DIR/model-lists/$1.txt"; else rm -f "$new"; fi
}
refresh_all_models() {
  local id
  for id in $(providers | cut -f1); do (refresh_models "$id") & done
  wait
}
