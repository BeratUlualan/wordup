#!/bin/bash
# Installs WordUp in a temporary home folder with a stand-in AI and rewrites a selection. Needs an X display:
#   xvfb-run -a dbus-run-session -- bash tests/linux.sh
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export HOME="$(mktemp -d)" XDG_CURRENT_DESKTOP=GNOME GSETTINGS_BACKEND=memory NO_AT_BRIDGE=1
unset WAYLAND_DISPLAY
trap 'rm -rf "${HOME:?}"' EXIT
mkdir -p "$HOME/.local/bin"
cat > "$HOME/.local/bin/codex" <<'AI'
#!/bin/bash
if [ "$1" = features ]; then exit; elif [ "$1" = debug ]; then echo '{"models":[{"slug":"one","visibility":"list"}]}'; else echo "answer to $(tail -n 2 | head -n 1)"; fi
AI
chmod +x "$HOME/.local/bin/codex"
"$ROOT/install.sh" codex < /dev/null

printf 'selected words' | xclip -i -selection primary
printf 'old' | xclip -i -selection clipboard
"$HOME/.wordup/app/unix/wordup.sh" selection
for _ in $(seq 40); do
  sleep 0.5
  window="$(xdotool search --name '^WordUp$' 2>/dev/null | tail -n 1 || true)"
  [ -z "$window" ] || xdotool windowfocus "$window" key Return 2>/dev/null || true
  [ "$(xclip -o -selection clipboard)" = old ] || break
done
got="$(xclip -o -selection clipboard)"
[ "$got" = "answer to selected words" ] || { echo "::error::The clipboard holds: $got"; exit 1; }
echo "ok    rewrites the selection and copies the answer"
# An AI that never got connected must not be chosen again without asking.
echo cursor > "$HOME/.wordup/provider.txt"
echo 2 | "$ROOT/install.sh" > "$HOME/log"
grep "Which AI" "$HOME/log" >/dev/null && [ "$(cat "$HOME/.wordup/provider.txt")" = codex ] || { echo "::error::It doesn't ask for another AI"; exit 1; }
echo "ok    asks again when the AI isn't connected"
"$ROOT/install.sh" codex < /dev/null > /dev/null
"$ROOT/install.sh" rollback
[ -d "$HOME/.wordup/app.old" ] || { echo "::error::The version before is gone"; exit 1; }
"$ROOT/install.sh" uninstall
[ ! -e "$HOME/.wordup" ]
echo "All passed."
