#!/bin/bash
# Runs in a terminal window. After a sign-in that worked, the window closes by itself.
if "$(dirname "$0")/../unix/wordup.sh" connect; then
  echo
  echo "Done. Press Retry or your shortcut."
  sleep 3
else
  echo
  read -r -p "Press Return to close this window. " _
fi
