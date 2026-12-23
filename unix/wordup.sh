#!/bin/bash
# wordup.sh selection   rewrite the selected text, in a popup
# wordup.sh clipboard   rewrite the text you last copied, in a popup
# wordup.sh settings    open the settings window
# wordup.sh connect     install the chosen AI's tool if needed and sign in (in a terminal)
# wordup.sh models      refresh the lists of models that settings offers
# wordup.sh providers   list the AIs, for the installer
# wordup.sh version     which version this is
# wordup.sh print       rewrite stdin to stdout
# A second word picks the style: normal, shorter, formal, friendly, grammar, prompt or natural.
APP="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIR="${WORDUP_DIR:-$HOME/.wordup}"
export WORDUP_APP="$APP" WORDUP_DIR="$DIR"
PATH="$(cat "$DIR/path.txt" 2>/dev/null):$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$HOME/.grok/bin:$HOME/.kimi-code/bin"
export PATH
# Use the subscription sign-in, not an API key that would be billed separately.
unset ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN OPENAI_API_KEY CODEX_API_KEY CURSOR_API_KEY XAI_API_KEY MISTRAL_API_KEY KIMI_API_KEY MOONSHOT_API_KEY

for part in providers models styles rewrite connect popup; do
  # shellcheck source=/dev/null
  . "$APP/unix/lib/$part.sh"
done
# shellcheck source=/dev/null
. "${WORDUP_PLATFORM:-$APP/platform/platform.sh}"

mode="${1:-selection}"
input=""
tried=""   # versions already shown in this style, so that Retry gives a new one
style="${2:-$(cat "$DIR/first-style.txt" 2>/dev/null)}"
style="${style:-normal}"
is_style "$style" || style=normal   # it was removed

case "$mode" in
  version) cat "$APP/VERSION" ;;
  providers) list_providers ;;
  models) refresh_all_models ;;
  connect) connect ;;
  print) input="$(cat)"; rewrite; status=$?; echo; exit $status ;;
  settings) [ "$(settings)" != Connect ] || open_connect ;;
  selection|clipboard)
    # $(...) drops line breaks at the end. The x keeps them.
    if [ "$mode" = clipboard ]; then input="$(read_clipboard; echo x)"; else input="$(read_selection; echo x)"; fi
    input="${input%x}"
    # Work in the background, so that the app you are in never waits.
    popup </dev/null >/dev/null 2>&1 & ;;
  *) echo "Unknown command: $mode" >&2; exit 2 ;;
esac
