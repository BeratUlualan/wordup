#!/bin/bash
# shellcheck shell=bash
# What WordUp needs from macOS.
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8

# The Services menu gives the selected text on stdin. It may end it with a line break that wasn't selected.
read_selection() { perl -0777 -pe 's/\n\z//'; }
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

# ---- Replace: puts the rewrite in the place of the selected text. Off unless it is turned on in the settings.
# macos/replace.js explains the helper app and its answers.
REPLACER="$DIR/WordUp Replace.app"

# Build the app only when its code has changed, because macOS then asks for the permission again.
build_replacer() {
  local new="$DIR/replacer.new/WordUp Replace.app" info
  if [ -d "$REPLACER" ] && cmp -s "$APP/platform/replace.js" "$DIR/replacer.js"; then return 0; fi
  rm -rf "${DIR:?}/replacer.new"
  mkdir -p "$DIR/replacer.new"
  osacompile -l JavaScript -o "$new" "$APP/platform/replace.js" || return 1
  info="$new/Contents/Info.plist"
  plutil -replace CFBundleIdentifier -string io.github.beratulualan.wordup.replace "$info" &&
    plutil -replace CFBundleName -string "WordUp Replace" "$info" &&
    plutil -replace LSUIElement -bool true "$info" &&
    xattr -cr "$new" &&
    codesign --force --sign - "$new" || return 1
  rm -rf "${REPLACER:?}"
  # A permission for the old code would look turned on in System Settings, but wouldn't work.
  tccutil reset Accessibility io.github.beratulualan.wordup.replace || true
  mv "$new" "$REPLACER" && cp "$APP/platform/replace.js" "$DIR/replacer.js"
  rm -rf "${DIR:?}/replacer.new"
}

run_replacer() {   # run_replacer <folder>, prints the answer
  build_replacer >/dev/null 2>>"$DIR/last-error.txt" || { echo "error The helper app could not be built."; return; }
  # shellcheck disable=SC2034  # limit reads it
  (SECONDS_ALLOWED=20; limit open -W -n -g "$REPLACER" --args "$1") >/dev/null 2>>"$DIR/last-error.txt"
  cat "$1/result" 2>/dev/null || echo "error The helper app did not answer."
}

# After the settings: ask for the permission now, not in the middle of the first replacement.
after_settings() {
  local folder
  [ "$(cat "$DIR/replace.txt" 2>/dev/null)" = on ] || return 0
  folder="$(mktemp -d)" || return 0
  run_replacer "$folder" >/dev/null
  rm -rf "${folder:?}"
}

can_replace() { [ "$mode" = selection ] && [ "$(cat "$DIR/replace.txt" 2>/dev/null)" = on ] && [ -s "$TMP/target" ]; }

replace_selection() {   # replace_selection <selected text> <rewrite>
  local why
  mkdir -p "$TMP/replace"
  cp "$TMP/target" "$TMP/replace/target"
  printf '%s' "$1" > "$TMP/replace/selected"
  printf '%s' "$2" > "$TMP/replace/new"
  case "$(run_replacer "$TMP/replace")" in
    replaced) return 0 ;;
    permission) why="WordUp isn't allowed to replace text yet. Open System Settings > Privacy & Security > Accessibility, turn on WordUp Replace, and try again." ;;
    gone) why="The app that the text came from didn't come back to the front." ;;
    changed) why="The text is no longer selected there, or something else is, so WordUp didn't touch it." ;;
    *) why="Something went wrong while replacing the text." ;;
  esac
  printf '%s' "$2" | write_clipboard
  ui message "Copied instead" "$why

The new text is on the clipboard. Paste it with Cmd+V." >/dev/null 2>&1
}
