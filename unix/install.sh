#!/bin/bash
# The installer for macOS and Linux. Run ../install.sh, not this file.
# What differs between systems is in macos/install.sh and linux/install.sh.
set -eu
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIR="${WORDUP_DIR:-${HOME:?}/.wordup}"
APP="$DIR/app"

case "$(uname)" in
  Darwin) PLATFORM=macos ;;
  Linux) PLATFORM=linux ;;
  *) echo "WordUp's install.sh is for macOS and Linux. On Windows, use install.ps1."; exit 1 ;;
esac
# shellcheck source=/dev/null
. "$SRC/$PLATFORM/install.sh"

if [ "${1:-}" = uninstall ]; then
  platform_uninstall
  rm -rf "${DIR:?}"
  echo "Removed."
  exit 0
fi

PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
export PATH
platform_check

# ---- Files. Everything in app/ is replaced, and the settings next to it stay.
platform_migrate
mkdir -p "$DIR/empty" "$DIR/models"
rm -rf "${APP:?}"
mkdir -p "$APP"
cp -R "$SRC/shared" "$SRC/unix" "$APP/"
cp -R "$SRC/$PLATFORM" "$APP/platform"
chmod +x "$APP/unix/wordup.sh"
printf '%s\n' "$PATH" > "$DIR/path.txt"   # menus and shortcuts start with a very short PATH
[ -f "$DIR/style.txt" ] || cp "$APP/shared/styles/normal.txt" "$DIR/style.txt"
[ -f "$DIR/models/claude.txt" ] || echo haiku > "$DIR/models/claude.txt"
platform_install

wordup() { "$APP/unix/wordup.sh" "$@"; }

# ---- Pick the AI: from the command line, else keep the current one, else ask.
choice="${1:-}"
[ -n "$choice" ] || choice="$(cat "$DIR/provider.txt" 2>/dev/null || true)"
if [ -z "$choice" ]; then
  echo "Which AI subscription do you want to use?"
  n=0
  while IFS='|' read -r _ label installed; do
    n=$((n + 1))
    note=""; [ "$installed" = 1 ] || note="  (not connected yet)"
    echo "  $n) $label$note"
  done < <(wordup providers)
  printf "Type a number: "
  read -r pick || pick=""
  case "$pick" in ''|*[!0-9]*) pick=0 ;; esac
  choice="$(wordup providers | awk -F'|' -v n="$pick" 'NR == n { print $1 }')"
fi
if [ -z "$choice" ] || ! wordup providers | grep "^$choice|" >/dev/null; then
  echo "That isn't one of the choices. Run this again."
  exit 1
fi
echo "$choice" > "$DIR/provider.txt"

if [ "$choice" = custom ] && [ ! -s "$DIR/custom.txt" ]; then
  echo "Type the command to run. It gets the prompt on stdin and as \"\$1\"."
  echo "Example for a model on your own computer: ollama run llama3.2"
  printf "Command: "
  read -r command || command=""
  printf '%s\n' "$command" > "$DIR/custom.txt"
fi

# ---- Test it, and sign in if that is what is missing.
SAMPLE="do we have any jira stories that we need to work on them?"
result=""
try_it() {
  echo "Testing a rewrite..."
  result="$(printf '%s' "$SAMPLE" | wordup print)"
}
connected() { wordup providers | grep "^$choice|.*|1\$" >/dev/null; }
ok=""
if connected && try_it; then
  ok=1
elif [ "$choice" != custom ]; then
  answer=y   # "connect" asks before it installs anything
  if connected; then
    echo "  $result" | head -3
    printf "Sign in now? [y/N] "
    read -r answer || answer=""
  fi
  case "$answer" in
    y|Y|yes|Yes) if wordup connect && try_it; then ok=1; fi ;;
  esac
fi
if [ -z "$ok" ]; then
  echo "Installed, but not working yet:"
  echo "${result:-  Not connected.}"
  echo "Fix that and run this again, or pick another AI, for example: ./install.sh codex"
  exit 1
fi
wordup models >/dev/null 2>&1 || true   # lists for the settings window
echo "  Before: $SAMPLE"
echo "  After:  $result"
platform_done
