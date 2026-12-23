#!/bin/bash
# Installs, updates or removes WordUp on macOS and Linux.
#
#   From the web:      curl -fsSL https://raw.githubusercontent.com/BeratUlualan/wordup/main/install.sh | bash
#   From a clone:      ./install.sh
#   Pick the AI too:   ./install.sh claude|codex|antigravity|gemini|copilot|cursor|custom
#   Go back:           ./install.sh rollback      to the version before the last update
#   Remove:            ./install.sh uninstall
#
# From the web, you get the latest release. WORDUP_VERSION=1.1.0 picks one, WORDUP_VERSION=main the newest code.
#
# Windows has its own installer, install.ps1.
set -euo pipefail
REPO="${WORDUP_REPO:-BeratUlualan/wordup}"

here=""
if [ -n "${BASH_SOURCE[0]:-}" ]; then here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; fi
if [ -n "$here" ] && [ -f "$here/unix/install.sh" ]; then
  exec bash "$here/unix/install.sh" "$@"
fi

# Run from the web: fetch the whole project first.
work="$(mktemp -d)"
trap 'rm -rf "${work:?}"' EXIT
version="${WORDUP_VERSION:-latest}"
case "$version" in
  latest) url="https://github.com/$REPO/releases/latest/download" ;;
  *) url="https://github.com/$REPO/releases/download/v$version" ;;
esac
echo "Downloading WordUp..."
if [ "$version" != main ] && curl -fsSL "$url/SHA256SUMS" -o "$work/SHA256SUMS" 2>/dev/null; then
  curl -fsSL "$url/wordup.tar.gz" -o "$work/wordup.tar.gz"
  if command -v sha256sum >/dev/null 2>&1; then sum="$(sha256sum "$work/wordup.tar.gz")"
  else sum="$(shasum -a 256 "$work/wordup.tar.gz")"; fi
  if ! grep "^${sum%% *}  wordup.tar.gz\$" "$work/SHA256SUMS" >/dev/null; then
    echo "The download doesn't match its checksum. Nothing was changed. Try again later."
    exit 1
  fi
elif [ "$version" = latest ] || [ "$version" = main ]; then
  curl -fsSL "https://github.com/$REPO/archive/refs/heads/main.tar.gz" -o "$work/wordup.tar.gz"   # no release yet
else
  echo "There is no version $version."
  exit 1
fi
mkdir "$work/wordup"
tar -xz -C "$work/wordup" --strip-components 1 -f "$work/wordup.tar.gz"
work_dir="$work/wordup"
export WORDUP_AGAIN="curl -fsSL https://raw.githubusercontent.com/$REPO/main/install.sh | bash"
# The installer asks questions, so give it the terminal instead of the download.
if (: < /dev/tty) 2>/dev/null; then
  bash "$work_dir/unix/install.sh" "$@" < /dev/tty
else
  bash "$work_dir/unix/install.sh" "$@"
fi
