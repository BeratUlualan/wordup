#!/bin/bash
# Installs WordUp in a temporary home folder with a stand-in AI, opens its windows and removes it again.
#   bash tests/macos.sh
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export HOME="$(mktemp -d)"
trap 'rm -rf "${HOME:?}"' EXIT
trap 'echo "::error::macOS test stopped at line $LINENO"' ERR
mkdir -p "$HOME/.local/bin"
cat > "$HOME/.local/bin/codex" <<'AI'
#!/bin/bash
if [ "$1" = features ]; then exit; elif [ "$1" = debug ]; then echo '{"models":[{"slug":"one","visibility":"list"}]}'; else echo "answer to $(tail -n 2 | head -n 1)"; fi
AI
chmod +x "$HOME/.local/bin/codex"

/bin/bash "$ROOT/install.sh" codex
plutil -lint "$HOME"/Library/Services/WordUp*.workflow/Contents/*
[ "$(cat "$HOME/.wordup/model-lists/codex.txt")" = one ]

export WORDUP_APP="$HOME/.wordup/app" WORDUP_DIR="$HOME/.wordup"
opens() {   # opens <what> <arguments>: the window is drawn without an error and waits
  local what="$1" pid
  shift
  osascript -l JavaScript "$WORDUP_APP/platform/window.js" "$@" 2> "$HOME/error" &
  pid=$!
  sleep 5
  if ! kill "$pid" 2>/dev/null; then
    echo "::error::The $what window closed by itself: $(tr '\n' ' ' < "$HOME/error")"
    exit 1
  fi
  echo "ok    $what opens"
}
opens busy busy "Rewriting..."
opens result result ChatGPT 2 normal original one shorter original two
opens error error ChatGPT "Not logged in"
# The helper app for Replace is built, signed and answers. Without the permission it must not touch anything.
(
  APP="$WORDUP_APP" DIR="$WORDUP_DIR"
  . "$APP/unix/lib/providers.sh"
  . "$APP/platform/platform.sh"
  build_replacer
  codesign --verify "$REPLACER"
  folder="$(mktemp -d)"
  answer="$(run_replacer "$folder")"
  case "$answer" in allowed|permission) echo "ok    the Replace helper answers: $answer" ;; *) echo "::error::The Replace helper answers: $answer"; exit 1 ;; esac
  printf '1\nnot.an.app\n' > "$folder/target"
  echo "some text" > "$folder/selected"
  printf 'new text' > "$folder/new"
  rm -f "$folder/result"
  answer="$(run_replacer "$folder")"
  case "$answer" in gone|permission) echo "ok    it leaves a closed app alone: $answer" ;; *) echo "::error::With a closed app, Replace answers: $answer"; exit 1 ;; esac
  [ "$(pbpaste)" = "new text" ] || { echo "::error::The rewrite is not on the clipboard"; exit 1; }
)
opens message message "Copied instead" "Why it was copied"
mkdir -p "$HOME/.wordup/styles"
printf 'my-1\tPirate\n' > "$HOME/.wordup/styles.tsv"
echo "Write like a pirate." > "$HOME/.wordup/styles/my-1.txt"
echo on > "$HOME/.wordup/changes.txt"
opens "result with changes and an own style" result ChatGPT 1 my-1 "do we have any stories" "Do we have any stories?"
opens edit edit "$HOME/edited" "some text"
opens settings settings "$HOME/.wordup" "claude|Claude|0" "codex|ChatGPT|1"

/bin/bash "$ROOT/install.sh" codex > /dev/null
/bin/bash "$ROOT/install.sh" rollback
[ -d "$HOME/.wordup/app.old" ]
/bin/bash "$ROOT/install.sh" uninstall
[ ! -e "$HOME/.wordup" ]
echo "All passed."
