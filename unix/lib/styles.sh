#!/bin/bash
# shellcheck shell=bash
# The instructions for each style are text files in shared/styles.

# Your own styles have ids that start with "my-". Their names are in styles.tsv and their instructions
# in styles/<id>.txt, both next to the other settings.

is_style() {   # is_style <id>
  case "$1" in
    my-*) [ -s "$DIR/styles/$1.txt" ] && grep "^$1	" "$DIR/styles.tsv" >/dev/null 2>&1 ;;
    *) grep "^$1	" "$APP/shared/styles.tsv" >/dev/null ;;
  esac
}

# The language to write in, or nothing to keep the language of the text.
language() { head -n 1 "$DIR/language.txt" 2>/dev/null; }

instructions() {
  local file="$APP/shared/styles/$style.txt"
  case "$style" in
    grammar|prompt) cat "$file" ;;
    my-*) if is_style "$style"; then cat "$DIR/styles/$style.txt"; else cat "$DIR/style.txt"; fi ;;
    shorter|formal|friendly|natural) cat "$DIR/style.txt" "$file" ;;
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
