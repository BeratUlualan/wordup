#!/bin/bash
# Takes the pictures for the README on macOS, with example text and settings instead of your own.
#   bash docs/screenshots.sh
# The windows are see-through, so put a plain background behind them. Click each window when it appears. The first time, macOS may ask you to allow screen recording for Terminal.
set -eu
[ "$(uname)" = Darwin ] || { echo "Run this on a Mac."; exit 1; }
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export WORDUP_APP="$ROOT" WORDUP_DIR
WORDUP_DIR="$(mktemp -d)"
trap 'rm -rf "${WORDUP_DIR:?}"' EXIT
mkdir -p "$WORDUP_DIR/models" "$WORDUP_DIR/model-lists"
mkdir -p "$WORDUP_DIR/styles"
printf 'my-1\tBritish\n' > "$WORDUP_DIR/styles.tsv"
echo "Rewrite the text in British English, as you would to a colleague. Keep it short." > "$WORDUP_DIR/styles/my-1.txt"
echo codex > "$WORDUP_DIR/provider.txt"
printf 'claude|Claude|1\ncodex|ChatGPT|1\n' > "$WORDUP_DIR/connected.txt"
echo English > "$WORDUP_DIR/language.txt"
cp "$ROOT/shared/styles/normal.txt" "$WORDUP_DIR/style.txt"

picture() {   # picture <file> <window arguments>
  local file="$1" pid
  shift
  osascript -l JavaScript "$ROOT/macos/window.js" "$@" >/dev/null 2>&1 &
  pid=$!
  sleep 2
  echo "Click the WordUp window ($file)."
  screencapture -o -w "$WORDUP_DIR/$file" || true
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  if [ -s "$WORDUP_DIR/$file" ]; then mv "$WORDUP_DIR/$file" "$ROOT/docs/$file"; echo "  Saved docs/$file"
  else echo "  Skipped, the old picture stays."; fi
}

before="do we have any jira stories that we need to work on them?"
picture popup.png result "ChatGPT  -  English" 2 \
  normal "$before" "Do we have any Jira stories to work on?" \
  normal "$before" "Are there any Jira stories we should be working on?"
echo open > "$WORDUP_DIR/original.txt"
picture changes.png result "ChatGPT  -  English" 1 grammar "$before" "Do we have any Jira stories that we need to work on?"
picture settings.png settings "$WORDUP_DIR" "claude|Claude|1" "codex|ChatGPT|1" "antigravity|Google AI (Gemini)|0" \
  "gemini|Gemini Code Assist (company license)|0" "copilot|GitHub Copilot|0" "cursor|Cursor|0" "grok|Grok|0" "kimi|Kimi|0" "mistral|Mistral (Vibe, Le Chat)|0" "ollama|Local model (Ollama)|1" "custom|Other (your own command)|1"
picture edit.png edit "$WORDUP_DIR/edited" "$before"
