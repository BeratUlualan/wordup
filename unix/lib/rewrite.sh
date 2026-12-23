#!/bin/bash
# shellcheck shell=bash
# Rewrites $input in $style and prints the result, or a message and a failure.

# Spaces and line breaks around the text belong to the document it came from, so the result gets the same ones.
with_edges_of() {   # with_edges_of <original> <result>
  local start end text="$2"
  start="${1%%[![:space:]]*}"
  end="${1##*[![:space:]]}"
  text="${text#"${text%%[![:space:]]*}"}"
  text="${text%"${text##*[![:space:]]}"}"
  printf '%s%s%s' "$start" "$text" "$end"
}

rewrite() {
  local id cmd system out status
  [ -n "${input//[[:space:]]/}" ] || { echo "There was no text to rewrite."; return 1; }
  id="$(current_provider)"
  cmd="$(field "$id" 3)"
  if ! installed "$id"; then
    echo "$(field "$id" 2) isn't connected yet. Press Sign in to connect it."
    return 1
  fi
  if [ "$id" = custom ] && [ ! -s "$DIR/custom.txt" ]; then
    echo "Type your own command in Settings first."
    return 1
  fi
  system="$(instructions)"
  cd "$DIR/empty" || return 1
  out="$(ask "$id" "$system" "<text>
$input
</text>" 2>"$DIR/last-error.txt")"
  status=$?
  if [ $status -ne 0 ] || [ -z "$out" ]; then
    [ $status -ne 142 ] || out="It took too long, so WordUp stopped waiting."
    printf '%s\n' "${out:-$(tail -c 400 "$DIR/last-error.txt")}"
    [ -z "$cmd" ] || [ "$id" = ollama ] || echo "If you aren't signed in to $(field "$id" 2), press Sign in."
    return 1
  fi
  with_edges_of "$input" "$out"
}
