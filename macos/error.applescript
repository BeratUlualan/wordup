on run argv
  activate
  set b to button returned of (display dialog "Couldn't rewrite: " & (item 1 of argv) with title "WordUp" buttons {"Close", "Sign in", "Retry"} default button "Retry" cancel button "Close")
  if b is "Sign in" then return "Connect"
  return b
end run
