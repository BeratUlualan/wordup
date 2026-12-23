#!/bin/bash
# If the sign-in fails, the window stays open so that the message can be read.
"$HOME/.wordup/app/unix/wordup.sh" connect || exit 1
echo
echo "Done. This window closes by itself. Then press Retry or your shortcut."
[ "$TERM_PROGRAM" = Apple_Terminal ] || exit 0
# Find this window, but only if it holds no other tabs.
id="$(osascript - "$(tty)" 2>/dev/null <<'FIND'
on run argv
  tell application "Terminal"
    repeat with w in windows
      try
        if (count of tabs of w) is 1 and tty of tab 1 of w is (item 1 of argv) then return id of w
      end try
    end repeat
  end tell
  return ""
end run
FIND
)"
case "$id" in ''|*[!0-9]*) exit 0 ;; esac
# Close it from outside, once this script has ended, so that Terminal has nothing to ask about.
perl -MPOSIX -e 'exit if fork; POSIX::setsid(); sleep 3; exec @ARGV' \
  osascript -e "tell application \"Terminal\" to close (every window whose id is $id) saving no" </dev/null >/dev/null 2>&1
