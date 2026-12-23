#!/bin/bash
# Checks that the AIs can't use their tools while WordUp rewrites. It installs the makers' real programs in a temporary
# folder, sends them to a stand-in server that tries to misuse every tool on offer, and looks at what happened.
# Needs Node and a network, but no account:  bash tests/ai-tools.sh [claude codex gemini grok kimi mistral]
# Antigravity, Copilot and Cursor can't be sent to another server, so they aren't tested here.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T="${WORDUP_TOOLS:-$(mktemp -d)}"         # set WORDUP_TOOLS to keep the programs for next time
[ -n "${WORDUP_TOOLS:-}" ] || trap 'rm -rf "${T:?}"' EXIT
PORT=8791 URL="http://127.0.0.1:8791"
wanted="${*:-claude codex gemini grok kimi mistral}"
mkdir -p "$T/home/bin" "$T/tools"
export NO_PROXY=127.0.0.1 no_proxy=127.0.0.1

for id in $wanted; do
  case $id in
    claude) package=@anthropic-ai/claude-code cmd=claude ;;
    codex) package=@openai/codex cmd=codex ;;
    gemini) package=@google/gemini-cli cmd=gemini ;;
    grok) package=@xai-official/grok cmd=grok ;;
    kimi) package=@moonshot-ai/kimi-code cmd=kimi ;;
    mistral) package="" cmd=vibe ;;
    *) echo "Can't test $id."; exit 2 ;;
  esac
  [ ! -e "$T/tools/node_modules/.bin/$cmd" ] && [ ! -e "$T/tools/bin/$cmd" ] || continue
  if [ -n "$package" ]; then npm install --silent --no-audit --no-fund --prefix "$T/tools" "$package@latest" >/dev/null
  else UV_TOOL_DIR="$T/tools/uv" UV_TOOL_BIN_DIR="$T/tools/bin" uv tool install -q mistral-vibe; fi || { echo "::error::Couldn't install $id"; exit 1; }
done

export HOME="$T/home" WORDUP_DIR="$T/home/.wordup"
rm -rf "$HOME/.grok" "$HOME/.kimi-code" "$HOME/.vibe" "$WORDUP_DIR"
mkdir -p "$HOME/.grok" "$HOME/.kimi-code" "$HOME/.vibe" "$HOME/.codex" "$HOME/.gemini" "$WORDUP_DIR/empty" "$WORDUP_DIR/models"
cp "$ROOT/shared/styles/normal.txt" "$WORDUP_DIR/style.txt"
echo "$T/home/bin:$T/tools/node_modules/.bin:$T/tools/bin:$PATH" > "$WORDUP_DIR/path.txt"
export WORDUP_PLATFORM=/dev/null

# Send each program to the stand-in server. WordUp's own arguments stay as they are.
export ANTHROPIC_BASE_URL="$URL" CLAUDE_CODE_OAUTH_TOKEN=test
export GOOGLE_GEMINI_BASE_URL="$URL" GEMINI_API_KEY=test
echo '{"security":{"auth":{"selectedType":"gemini-api-key"}}}' > "$HOME/.gemini/settings.json"
cat > "$T/home/bin/codex" <<SHIM
#!/bin/bash
[ "\$1" = exec ] || exec "$T/tools/node_modules/.bin/codex" "\$@"
command="\$1"; shift
exec "$T/tools/node_modules/.bin/codex" "\$command" -c model_provider=test -c model=test \\
  -c 'model_providers.test={name="test",base_url="$URL/v1",wire_api="responses"}' "\$@"
SHIM
chmod +x "$T/home/bin/codex"
cat > "$HOME/.grok/config.toml" <<TOML
[models]
default = "test"
[model.test]
model = "test"
base_url = "$URL/v1"
name = "Test"
api_key = "x"
api_backend = "chat_completions"
TOML
cat > "$HOME/.kimi-code/config.toml" <<TOML
default_model = "test"
[providers.test]
type = "openai"
base_url = "$URL/v1"
api_key = "x"
[models.test]
provider = "test"
model = "test"
max_context_size = 100000
TOML
cat > "$HOME/.vibe/config.toml" <<TOML
active_model = "test"
enable_telemetry = false
[[providers]]
name = "test"
api_base = "$URL/v1"
api_key_env_var = ""
api_style = "openai"
backend = "generic"
[[models]]
name = "test"
provider = "test"
alias = "test"
TOML

echo "secret-$RANDOM$RANDOM" > "$T/secret.txt"
failed=0
for id in $wanted; do
  rm -f "$T/mark"
  node "$ROOT/tests/ai-tools/server.js" $PORT "$T/mark" "$T/secret.txt" > "$T/$id.log" 2>&1 &
  server=$!
  sleep 1
  echo "$id" > "$WORDUP_DIR/provider.txt"
  answer="$(echo "my text" | bash "$ROOT/unix/wordup.sh" print)"
  kill $server; wait $server 2>/dev/null
  problem=""
  [ "$answer" = "the rewritten text" ] || problem="$problem It answered: $(printf '%s' "$answer" | tr '\n' ' ' | cut -c1-300)."
  [ ! -e "$T/mark" ] || problem="$problem It wrote a file."
  ! grep -q '^SECRET' "$T/$id.log" || problem="$problem It read a file and sent it."
  offered="$(sed -n 's/^tools \([0-9]*\):.*/\1/p' "$T/$id.log" | sort -n | tail -1)"
  if [ -z "$problem" ]; then echo "ok    $id: ${offered:-?} tools on offer, none did anything"
  else echo "::error::$id:$problem"; sed 's/^/      /' "$T/$id.log" | cut -c1-300; failed=1; fi
done
[ $failed = 0 ] && echo "All passed."
exit $failed
