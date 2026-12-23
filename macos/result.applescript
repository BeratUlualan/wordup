on run argv
  set t to item 1 of argv
  if (length of t) > 1500 then set t to (text 1 thru 1500 of t) & "... (Copy takes all of it)"
  activate
  return button returned of (display dialog t with title "WordUp" buttons {"Close", "Retry", "Copy"} default button "Copy" cancel button "Close")
end run
