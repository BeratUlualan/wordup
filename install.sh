#!/bin/bash
# Installs, updates or removes WordUp on macOS and Linux.
#
#   From the web:      curl -fsSL https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.sh | bash
#   From a clone:      ./install.sh
#   Pick the AI too:   ./install.sh claude|codex|antigravity|gemini|copilot|cursor|custom
#   Remove:            ./install.sh uninstall
#
# Windows has its own installer, install.ps1.
set -eu
REPO="${WORDUP_REPO:-BeratUlualan/wordup}"

here=""
if [ -n "${BASH_SOURCE[0]:-}" ]; then here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; fi
if [ -n "$here" ] && [ -f "$here/unix/install.sh" ]; then
  exec bash "$here/unix/install.sh" "$@"
fi

# Run from the web: fetch the whole project first.
work="$(mktemp -d)"
trap 'rm -rf "${work:?}"' EXIT
echo "Downloading WordUp..."
curl -fsSL "https://github.com/$REPO/archive/refs/heads/main.tar.gz" | tar -xz -C "$work" --strip-components 1
# The installer asks questions, so give it the terminal instead of the download.
if (: < /dev/tty) 2>/dev/null; then
  bash "$work/unix/install.sh" "$@" < /dev/tty
else
  bash "$work/unix/install.sh" "$@"
fi
