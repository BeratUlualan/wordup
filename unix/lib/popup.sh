#!/bin/bash
# shellcheck shell=bash
# The popup and everything its buttons do.
# "ui" and "plain_dialog" come from the platform. docs/ARCHITECTURE.md lists what "ui" answers.

settings() {
  local args=() line id
  # Get a missing list now, and bring the others up to date for next time.
  id="$(current_provider)"
  [ -s "$DIR/model-lists/$id.txt" ] || (refresh_models "$id")
  refresh_all_models </dev/null >/dev/null 2>&1 &
  while IFS= read -r line; do args[${#args[@]}]="$line"; done < <(list_providers)
  mkdir -p "$DIR/styles"
  ui settings "$DIR" "${args[@]}" 2>>"$DIR/last-error.txt"
  for line in "$DIR"/styles/my-*.txt; do      # removed styles
    id="$(basename "$line" .txt)"
    is_style "$id" || rm -f "$line"
  done
  # Only some platforms have something to do here.
  if type after_settings >/dev/null 2>&1; then after_settings </dev/null >/dev/null 2>&1 & fi
}

kill_tree() {
  local child
  for child in $(pgrep -P "$1"); do kill_tree "$child"; done
  kill "$1" 2>/dev/null
}

# Run rewrite while a small "Rewriting..." window shows.
# Sets text. Returns 0 when it worked, 1 when it failed and 2 when the user pressed Cancel.
rewrite_with_progress() {
  local work busy status=0
  : > "$TMP/busy"
  rewrite > "$TMP/out" &
  work=$!
  ui busy "Rewriting with $(field "$(current_provider)" 2)..." \
    > "$TMP/busy" 2>>"$DIR/last-error.txt" &
  busy=$!
  while kill -0 $work 2>/dev/null; do
    if [ "$(cat "$TMP/busy")" = Close ]; then
      kill_tree $work
      wait $work $busy 2>/dev/null
      return 2
    fi
    sleep 0.1
  done
  wait $work || status=1
  # The window is a child of $busy, so ending $busy alone would leave it on screen.
  kill_tree $busy
  wait $busy 2>/dev/null
  text="$(cat "$TMP/out"; echo x)"; text="${text%x}"   # keeps line breaks at the end
  return $status
}

popup() {
  local text kind answer button at name model i selected="$input"
  local texts=() styles=() originals=() args
  TMP="$(mktemp -d)" || return 1
  trap 'rm -rf "$TMP"' EXIT
  export WORDUP_TMP="$TMP"
  # For the menu in the popup. It is ready long before the AI has answered.
  (list_providers > "$TMP/connected"; mv "$TMP/connected" "$DIR/connected.txt") &
  while :; do
    # Retry must differ from earlier versions in the same style. Correcting grammar has one right answer.
    tried=""
    i=0
    while [ $i -lt ${#texts[@]} ]; do
      if [ "${styles[$i]}" = "${style:-normal}" ] && [ "$style" != grammar ] && [ "${originals[$i]}" = "$input" ]; then
        tried="$tried
<version>${texts[$i]}</version>"
      fi
      i=$((i + 1))
    done
    rewrite_with_progress
    case $? in
      0) kind=result
        texts[${#texts[@]}]="$text"
        originals[${#originals[@]}]="$input"
        styles[${#styles[@]}]="${style:-normal}" ;;
      1) kind=error ;;
      # Cancel goes back to the versions so far, or closes if there are none.
      2) [ ${#texts[@]} -gt 0 ] || return 0; kind=result ;;
    esac
    at=${#texts[@]}
    while :; do
      name="$(current_provider)"
      model="$(cat "$DIR/models/$name.txt" 2>/dev/null)"
      name="$(field "$name" 2)${model:+ ($model)}"
      [ -z "$(language)" ] || name="$name  -  $(language)"
      if [ $kind = error ]; then
        args=(error "$name" "$text")
      else
        args=(result "$name" "$at")
        i=0
        while [ $i -lt ${#texts[@]} ]; do
          args[${#args[@]}]="${styles[$i]}"
          args[${#args[@]}]="${originals[$i]}"
          args[${#args[@]}]="${texts[$i]}"
          i=$((i + 1))
        done
        text="${texts[$((at - 1))]}"
      fi
      # The window with all the buttons. If it can't be drawn, use a plain dialog.
      # It answers with a word and, for a result, the number of the version on screen.
      WORDUP_REPLACE=""
      if type can_replace >/dev/null 2>&1 && can_replace; then WORDUP_REPLACE=on; fi
      export WORDUP_REPLACE
      answer="$(ui "${args[@]}" 2>>"$DIR/last-error.txt")" ||
        answer="$(plain_dialog "$kind" "$text" 2>/dev/null)"
      button="${answer%% *}"
      case "$answer" in *" "*) at="${answer##* }" ;; esac
      # Versions that the person changed in the window
      i=0
      while [ $i -lt ${#texts[@]} ]; do
        i=$((i + 1))
        if [ -f "$TMP/text-$i" ]; then
          text="$(cat "$TMP/text-$i"; echo x)"; texts[$((i - 1))]="${text%x}"
          rm -f "$TMP/text-$i"
        fi
      done
      case "$button" in
        Connect) open_connect ;;
        Edit)
          # The pencil: change the original text, then rewrite the new text in the same style.
          if [ "$(ui edit "$TMP/edited" "${originals[$((at - 1))]}" 2>>"$DIR/last-error.txt")" = Saved ]; then
            break
          fi ;;
        Settings)
          case "$(settings)" in
            Connect) open_connect ;;
            # After a failed rewrite, saved settings lead straight to a new try.
            Saved) if [ $kind = error ]; then button=Retry; break; fi ;;
          esac ;;
        *)
          # Closing an error goes back to the versions so far.
          if [ $kind = error ] && [ "$button" != Retry ] && [ ${#texts[@]} -gt 0 ]; then
            kind=result; at=${#texts[@]}
          else
            break
          fi ;;
      esac
    done
    # Every version remembers the text it came from, so work on from the one on screen.
    if [ $kind = result ]; then input="${originals[$((at - 1))]}"; fi
    case "$button" in
      Edit) input="$(cat "$TMP/edited"; echo x)"; input="${input%x}"; style="${styles[$((at - 1))]}" ;;
      Copy) printf '%s' "${texts[$((at - 1))]}" | write_clipboard; return 0 ;;
      Replace) replace_selection "$selected" "${texts[$((at - 1))]}"; return 0 ;;
      Retry) if [ $kind = result ]; then style="${styles[$((at - 1))]}"; fi ;;
      *) is_style "$button" || return 0; style="$button" ;;
    esac
  done
}
