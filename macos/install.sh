# shellcheck shell=bash
# The macOS part of the installer: two Quick Actions in the Services menu, with shortcuts.
SERVICES="${HOME:?}/Library/Services"
PBS=/System/Library/CoreServices/pbs

# Menu items of this and earlier versions
remove_services() {
  local name
  for name in "WordUp" "WordUp Copied Text" "Rewrite with AI" "Rewrite Copied Text with AI" \
    "Rewrite with Claude" "Rewrite Copied Text with Claude"; do
    rm -rf "${SERVICES:?}/${name:?}.workflow"
  done
}

platform_check() { :; }

# platform_test <folder>: does the new version run? It draws nothing.
platform_test() { WORDUP_APP="$1" osascript -l JavaScript "$1/platform/window.js" test >/dev/null 2>&1; }

platform_uninstall() {
  remove_services
  tccutil reset Accessibility io.github.beratulualan.wordup.replace >/dev/null 2>&1 || true
  rm -rf "${HOME:?}/.ai-rewrite" "${HOME:?}/.claude-rewrite"
  "$PBS" -flush >/dev/null 2>&1 || true
}

# Keep the settings of versions that had another name or kept their files elsewhere.
platform_migrate() {
  local old
  for old in .ai-rewrite .claude-rewrite; do
    if [ -d "$HOME/$old" ] && [ ! -d "$DIR" ]; then mv "$HOME/$old" "$DIR"; fi
    rm -rf "${HOME:?}/${old:?}"
  done
  if [ -f "$DIR/model.txt" ]; then mkdir -p "$DIR/models"; mv "$DIR/model.txt" "$DIR/models/claude.txt"; fi
  rm -f "$DIR/rewrite.sh" "$DIR/window.js" "$DIR/result.applescript" "$DIR/error.applescript" "$DIR/claude-path"
}

# add_service <name> <mode> <text or nothing> <shortcut: ^ Control, ~ Option, @ Command, $ Shift>
add_service() {
  local contents="$SERVICES/$1.workflow/Contents"
  mkdir -p "$contents"
  # A menu item that takes no selection must not ask for text.
  if [ "$3" = text ]; then
    sed "s/@NAME@/$1/" "$SRC/macos/service/Info.plist" > "$contents/Info.plist"
  else
    sed -e "s/@NAME@/$1/" -e /NSSendTypes/d "$SRC/macos/service/Info.plist" > "$contents/Info.plist"
  fi
  sed -e "s/@MODE@/$2/" -e "s/@INPUT@/$3/" "$SRC/macos/service/document.wflow" > "$contents/document.wflow"
  # The shortcut needs the item in the Services menu. The right-click menu stays without it,
  # because many apps leave services out there.
  defaults write pbs NSServicesStatus -dict-add "\"(null) - $1 - runWorkflowAsService\"" \
    "{ key_equivalent = \"$4\"; enabled_context_menu = 0; enabled_services_menu = 1; presentation_modes = { ContextMenu = 0; ServicesMenu = 1; }; }" ||
    echo "Couldn't set a shortcut. Set it in System Settings > Keyboard > Keyboard Shortcuts > Services."
}

platform_install() {
  remove_services
  add_service "WordUp" selection text '^~@r'
  add_service "WordUp Copied Text" clipboard nothing '^~@c'
  "$PBS" -flush >/dev/null 2>&1 || true
  "$PBS" -update >/dev/null 2>&1 || true
}

platform_done() {
  echo "Done. Quit and reopen your apps. Then:"
  echo "  Select text and press Ctrl+Option+Cmd+R."
  echo "  If an app ignores that, copy the text and press Ctrl+Option+Cmd+C."
  echo "  To change the AI, the language or the style, press the gear in the popup."
}
