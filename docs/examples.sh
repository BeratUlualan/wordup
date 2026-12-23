# shellcheck shell=bash
# Example texts for the pictures in the README. Used by screenshots.sh. The rewrites are written by hand.
# Calls: example <file> <style> <on for Changes, off for Clean> <original> <rewrite>
examples() {
  local mail="hi team, i wanted to let you know that the report are not ready yet because we are still waiting on the numbers from finance. can you please tell them to send it asap?"
  local normal="Hi team, the report isn't ready yet because we are still waiting on the numbers from finance. Can you please ask them to send them as soon as possible?"
  local shorter="Hi team, the report isn't ready yet. We are still waiting on finance. Can you ask them to send the numbers ASAP?"
  local formal="Hello team, I would like to let you know that the report is not ready yet, as we are still waiting for the figures from Finance. Could you please ask them to send these as soon as possible?"
  local friendly="Hi team! Just wanted to let you know that the report isn't ready yet, because we are still waiting on the numbers from finance. Can you please give them a little nudge? Thank you!"
  local grammar="Hi team, I wanted to let you know that the report is not ready yet because we are still waiting on the numbers from finance. Can you please tell them to send them ASAP?"
  local ask="make a table of our sales last year and compare it with this year, also tell me what should we do"
  local prompt="Create a table of our sales last year and compare it with this year. Then tell me what we should do next, based on the comparison."
  local ai="I hope this message finds you well! I wanted to reach out regarding the Q3 report. It is not just late — it is blocking the budget review. Rest assured, we are actively working to deliver it by Friday."
  local natural="The Q3 report is late, and it's holding up the budget review. We're working on it and will get it to you by Friday."
  local view
  for view in off on; do
    example "normal-$view" normal $view "$mail" "$normal"
    example "shorter-$view" shorter $view "$mail" "$shorter"
    example "formal-$view" formal $view "$mail" "$formal"
    example "friendly-$view" friendly $view "$mail" "$friendly"
    example "grammar-$view" grammar $view "$mail" "$grammar"
    example "prompt-$view" prompt $view "$ask" "$prompt"
    example "natural-$view" natural $view "$ai" "$natural"
  done
  example translate normal off "Merhaba, rapor henüz hazır değil. Finanstan rakamları bekliyoruz." "Hi, the report isn't ready yet. We are waiting for the numbers from finance."
}
