#!/bin/bash
# Tests the parts that macOS and Linux share, with a stand-in AI and stand-in windows.
# Needs no account, no desktop and no network:  bash tests/unix.sh
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "${T:?}"' EXIT
export HOME="$T/home" WORDUP_DIR="$T/home/.wordup" WORDUP_PLATFORM="$T/platform.sh" T
mkdir -p "$HOME/.local/bin" "$WORDUP_DIR/empty" "$WORDUP_DIR/models"
cp "$ROOT/shared/styles/normal.txt" "$WORDUP_DIR/style.txt"
echo codex > "$WORDUP_DIR/provider.txt"

# The AI: says which version it was asked for, and keeps the prompt.
cat > "$HOME/.local/bin/codex" <<'AI'
#!/bin/bash
if [ "$1" = debug ]; then
  echo '{"models":[{"slug":"one","visibility":"list"},{"slug":"secret","visibility":"hide"},{"slug":"two","visibility":"list"}]}'
  exit
fi
[ "$1" = exec ] || exit 0
[ ! -f "$T/slow" ] || sleep 20
[ ! -f "$T/fail" ] || { echo "Not logged in" >&2; exit 1; }
cat > "$T/prompt"
echo "v$(($(grep -c '<version>' "$T/prompt") + 1)) of $(sed -n '/^<text>$/,/^<\/text>$/p' "$T/prompt" | sed '1d;$d')"
AI
chmod +x "$HOME/.local/bin/codex"

# The windows: take the next answer from $T/plan and keep what they were asked to show.
cat > "$T/platform.sh" <<'PLATFORM'
read_selection() { cat "$T/selection"; }
read_clipboard() { echo "copied text"; }
write_clipboard() { cat > "$T/clipboard"; }
plain_dialog() { return 1; }
open_connect() { echo connect >> "$T/log"; }
can_replace() { [ -f "$T/replace" ]; }
replace_selection() { printf 'replace [%s] with [%s] (%s)\n' "$1" "$2" "$WORDUP_REPLACE" >> "$T/log"; }
ui() {
  if [ "$1" = busy ]; then
    if [ -f "$T/slow" ]; then sleep 0.3; echo Close; return; fi
    "$T/busy-window"   # a program of its own, like the real window
    return
  fi
  { printf '%s' "$1"; shift; printf ' [%s]' "$@"; echo; } >> "$T/log"
  answer="$(head -n 1 "$T/plan")"
  sed 1d "$T/plan" > "$T/plan2"; mv "$T/plan2" "$T/plan"
  case "$answer" in "Typed "*) printf '  typed over\n' > "$WORDUP_TMP/text-1"; answer="${answer#Typed }" ;; esac
  case "$answer" in Edited*) echo "${answer#Edited }" > "$1"; echo Saved ;; *) echo "$answer" ;; esac
}
PLATFORM

printf '#!/bin/bash\nexec sleep 20.25\n' > "$T/busy-window"
chmod +x "$T/busy-window"

failed=0
is() {   # is <what> <got> <expected>
  if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "::error::$1. Got: $2. Expected: $3"; echo "WRONG $1"; echo "      got:      $2"; echo "      expected: $3"; failed=1; fi
}
wordup() { bash "$ROOT/unix/wordup.sh" "$@"; }
popup() {   # popup <mode> <answers, one per line>
  printf '%s\n' "$2" > "$T/plan"; : > "$T/log"; echo "nothing copied" > "$T/clipboard"
  wordup "$1"
  sleep 0.5
  local i=0
  while [ -s "$T/plan" ] && [ $i -lt 60 ]; do sleep 0.2; i=$((i + 1)); done
  sleep 0.8
}

for file in unix/wordup.sh unix/install.sh unix/lib/*.sh macos/*.sh linux/*.sh install.sh; do
  bash -n "$ROOT/$file" 2>/dev/null || (cd "$ROOT" && for f in $file; do bash -n "$f"; done) || failed=1
done

is "rewrites stdin" "$(echo hello | wordup print)" "v1 of hello"
is "keeps special characters" "$(printf 'şu "iş" $HOME `x`\nline 2' | wordup print)" "$(printf 'v1 of şu "iş" $HOME `x`\nline 2')"
is "refuses empty text" "$(echo ' ' | wordup print)" "There was no text to rewrite."
echo hi | wordup print grammar >/dev/null
is "grammar leaves out the style" "$(grep -c 'concise and natural' "$T/prompt")" 0
echo "Turkish / Türkçe & co" > "$WORDUP_DIR/language.txt"
echo hi | wordup print >/dev/null
is "translates" "$(grep -c 'Write the result in Turkish / Türkçe & co,' "$T/prompt")" 1
echo hi | wordup print grammar >/dev/null
is "grammar never translates" "$(grep -c 'Write the result in' "$T/prompt")" 0
echo > "$WORDUP_DIR/language.txt"
wordup models
is "lists the models" "$(tr '\n' ' ' < "$WORDUP_DIR/model-lists/codex.txt")" "one two "
is "keeps the original language by default" "$(head -n 1 "$ROOT/shared/languages.txt")" "Same as the original"
is "lists the AIs" "$(wordup providers | sed -n 2p)" "codex|ChatGPT|1"

# The other AIs: each gets the prompt, and none may get a tool. The stand-ins fail without the arguments that turn tools off.
stand_in() {   # stand_in <command> <argument it needs> <what it does>
  printf '#!/bin/bash\ncase " $* " in *" %s "*) ;; *) echo "tools are on"; exit; esac\n%s\n' "$2" "$3" > "$HOME/.local/bin/$1"
  chmod +x "$HOME/.local/bin/$1"
}
line='$(tail -n 2 | head -n 1)'
stand_in grok "--disallowed-tools todo_write,search_tool,use_tool --deny" "echo \"grok $line\""
stand_in kimi "--agent-file $ROOT/shared/kimi-agent.md" "echo \"• kimi $line\"; echo; echo '  second line'"
stand_in vibe "--approval-policy ask --enabled-tools none" "echo \"mistral $line\""
cat > "$HOME/.local/bin/ollama" <<'OLLAMA'
#!/bin/bash
if [ "$1" = list ]; then printf 'NAME  ID  SIZE\nbig:cloud  a  -\nsmall:4b  b  3 GB\n'; else echo "$2 $(tail -n 2 | head -n 1)"; fi
OLLAMA
chmod +x "$HOME/.local/bin/ollama"
for id in grok kimi mistral ollama; do
  echo $id > "$WORDUP_DIR/provider.txt"
  case $id in kimi) expected="$(printf 'kimi hi\n\nsecond line')" ;; ollama) expected="small:4b hi" ;; *) expected="$id hi" ;; esac
  is "$id rewrites without tools" "$(echo hi | wordup print)" "$expected"
done
echo codex > "$WORDUP_DIR/provider.txt"

printf 'my text' > "$T/selection"
popup selection "Copy 1"
is "copies" "$(cat "$T/clipboard")" "v1 of my text"
is "the Rewriting window goes away" "$(pgrep -f "sleep 20.25" | wc -l | tr -d ' ')" 0
popup selection "$(printf 'shorter 1\nnormal 2\nCopy 3')"
is "Normal rewrites too, after another style" "$(cat "$T/clipboard")" "v2 of my text"
printf '  my text\n\n' > "$T/selection"
popup selection "Copy 1"
is "keeps spaces and line breaks around the text" "$(cat "$T/clipboard"; echo x)" "$(printf '  v1 of   my text\n\nx')"
printf 'my text' > "$T/selection"
popup selection "$(printf 'Typed Retry 1\nCopy 1')"
is "keeps what you type into a version" "$(cat "$T/clipboard"; echo x)" "$(printf '  typed over\nx')"
is "tells the popup which AIs are connected" "$(grep -c '^codex|ChatGPT|1$' "$WORDUP_DIR/connected.txt")" 1
touch "$T/replace"
popup selection "$(printf 'Edit 1\nEdited new words\nReplace 2')"
is "replaces what was selected, not the edited original" "$(grep -A 1 '^replace' "$T/log" | tr -d '\n')" "replace [my text] with [v1 of new words] (on)"
rm -f "$T/replace"
popup selection "$(printf 'natural 1\nCopy 2')"
is "Natural adds to your own instructions" "$(grep -c 'not an AI' "$T/prompt") $(grep -c 'concise and natural' "$T/prompt")" "1 1"
mkdir -p "$WORDUP_DIR/styles"
printf 'my-1\tPirate\n' > "$WORDUP_DIR/styles.tsv"
echo "Write like a pirate." > "$WORDUP_DIR/styles/my-1.txt"
popup selection "$(printf 'my-1 1\nCopy 2')"
is "your own style is used alone" "$(grep -c 'like a pirate' "$T/prompt") $(grep -c 'concise and natural' "$T/prompt")" "1 0"
is "a style that was removed becomes Normal" "$(echo hi | wordup print my-9) $(grep -c 'concise and natural' "$T/prompt")" "v1 of hi 1"
popup clipboard "Copy 1"
is "rewrites the clipboard" "$(cat "$T/clipboard")" "v1 of copied text"
popup selection "$(printf 'Retry 1\nRetry 2\nCopy 2')"
is "retry gives new versions, copy takes the one on screen" "$(cat "$T/clipboard")" "v2 of my text"
popup selection "$(printf 'shorter 1\nCopy 2')"
is "another style starts afresh" "$(cat "$T/clipboard")" "v1 of my text"
popup selection "$(printf 'Edit 1\nEdited new words\nRetry 1\nCopy 2')"
is "the pencil changes the text" "$(cat "$T/clipboard")" "v1 of new words"
is "an older version keeps its own text" "$(tail -n 1 "$T/log" | grep -c '\[my text\] \[v2 of my text\]$')" 1
touch "$T/fail"
popup selection "$(printf 'Connect\nClose')"
is "an error offers to sign in" "$(grep -c '^connect$' "$T/log") $(grep -c 'Not logged in' "$T/log")" "1 2"
rm -f "$T/fail"
touch "$T/slow"
popup selection ""
is "cancel stops the AI" "$(cat "$T/clipboard") $(pgrep -f "$HOME/.local/bin/codex" | wc -l | tr -d ' ')" "nothing copied 0"

rm -f "$T/slow"
# Gemini's tool comes through npm, so Node.js has to be there first
echo gemini > "$WORDUP_DIR/provider.txt"
printf '#!/bin/bash\necho v18.1.0\n' > "$HOME/.local/bin/node"
printf '#!/bin/bash\necho "$*" >> "%s/npm"\n' "$T" > "$HOME/.local/bin/npm"
chmod +x "$HOME/.local/bin/node" "$HOME/.local/bin/npm"
is "explains that Node.js is missing or too old" "$(echo y | wordup connect | grep -c 'https://nodejs.org\|instead. It') $(ls "$T/npm" 2>/dev/null)" "2 "
printf '#!/bin/bash\necho v22.1.0\n' > "$HOME/.local/bin/node"
echo y | wordup connect >/dev/null
is "installs into your own folder" "$(cat "$T/npm")" "install -g --prefix $HOME/.local @google/gemini-cli"
rm -f "$HOME/.local/bin/node" "$HOME/.local/bin/npm"
echo codex > "$WORDUP_DIR/provider.txt"
# When the time is up, nothing that the AI started may stay.
printf '#!/bin/bash\nsleep 31.25 & sleep 31.25\n' > "$T/hangs"
chmod +x "$T/hangs"
perl "$ROOT/unix/limit.pl" 1 "$T/hangs"
is "a timeout stops everything" "$? $(pgrep -f 'sleep 31.25' | wc -l | tr -d ' ')" "142 0"
is "exit codes pass through" "$(perl "$ROOT/unix/limit.pl" 5 sh -c 'exit 7'; echo $?)" 7

[ $failed = 0 ] && echo "All passed."
exit $failed
