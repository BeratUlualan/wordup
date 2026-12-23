#!/bin/bash
# shellcheck shell=bash
# The instructions for each style are text files in shared/styles.

# The language to write in, or nothing to keep the language of the text.
language() { head -n 1 "$DIR/language.txt" 2>/dev/null; }

instructions() {
  local file="$APP/shared/styles/$style.txt"
  case "$style" in
    grammar|prompt) cat "$file" ;;
    shorter|formal|friendly) cat "$DIR/style.txt" "$file" ;;
    *) cat "$DIR/style.txt" ;;
  esac
  # Grammar only corrects, so it stays in the language of the text.
  if [ -n "$(language)" ] && [ "$style" != grammar ]; then
    echo
    sed "s/{language}/$(language | sed 's/[&/\\]/\\&/g')/g" "$APP/shared/translate.txt"
  fi
  echo
  cat "$APP/shared/rules.txt"
  if [ -n "$tried" ]; then
    echo
    cat "$APP/shared/retry.txt"
    printf '%s\n' "$tried"
  fi
}
