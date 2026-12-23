# shellcheck shell=bash
# The Linux part of the installer: a menu entry and two keyboard shortcuts.
# Made for Debian-based desktops such as Ubuntu and Pardus. Others need the same packages.
ENTRY="${HOME:?}/.local/share/applications/wordup.desktop"

# The first Python that can draw GTK windows
find_python() {
  local p
  for p in /usr/bin/python3 python3 /usr/bin/python3.[0-9]*; do
    if "$p" -c 'import gi; gi.require_version("Gtk", "3.0"); from gi.repository import Gtk' >/dev/null 2>&1; then
      command -v "$p"
      return
    fi
  done
}

platform_check() {
  local missing="" answer
  [ -n "$(find_python)" ] || missing="$missing python3-gi gir1.2-gtk-3.0"
  command -v xclip >/dev/null 2>&1 || missing="$missing xclip"
  command -v wl-paste >/dev/null 2>&1 || missing="$missing wl-clipboard"
  command -v curl >/dev/null 2>&1 || missing="$missing curl"
  command -v pgrep >/dev/null 2>&1 || missing="$missing procps"
  perl -MJSON::PP -e 1 2>/dev/null || missing="$missing perl"
  if [ -n "$missing" ]; then
    echo "WordUp needs these packages:$missing"
    if command -v apt-get >/dev/null 2>&1; then
      printf "Install them now with sudo apt-get? [y/N] "
      read -r answer || answer=""
      # shellcheck disable=SC2086
      case "$answer" in y|Y|yes|Yes) sudo apt-get install -y $missing ;; esac
    else
      echo "Those are the Debian and Ubuntu names. Install the same ones for your system."
    fi
  fi
  if [ -z "$(find_python)" ]; then
    echo "WordUp can't draw its windows without python3-gi and gir1.2-gtk-3.0. Install them and run this again."
    exit 1
  fi
}

# platform_test <folder>: does the new version run? It draws nothing.
platform_test() { WORDUP_APP="$1" "$(find_python)" "$1/platform/window.py" test >/dev/null 2>&1; }

platform_migrate() { :; }

platform_uninstall() {
  local python
  python="$(find_python)"
  [ -z "$python" ] || "$python" "$SRC/linux/shortcuts.py" remove || true
  rm -f "$ENTRY"
}

platform_install() {
  find_python > "$DIR/python.txt"
  chmod +x "$APP/platform/sign-in.sh"
  mkdir -p "$(dirname "$ENTRY")"
  cat > "$ENTRY" <<DESKTOP
[Desktop Entry]
Type=Application
Name=WordUp
Comment=Rewrite the text you last copied
Exec="$APP/unix/wordup.sh" clipboard
Icon=accessories-text-editor
Categories=Utility;
Actions=settings;

[Desktop Action settings]
Name=Settings
Exec="$APP/unix/wordup.sh" settings
DESKTOP
  "$(cat "$DIR/python.txt")" "$APP/platform/shortcuts.py" add "$APP/unix/wordup.sh" || true
}

platform_done() {
  echo "Done."
  echo "  Select text and press Ctrl+Alt+R."
  echo "  If an app ignores that, copy the text and press Ctrl+Alt+C."
  echo "  To change the AI, the language or the style, press the gear in the popup."
}
