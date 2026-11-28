# The steps of toggles' in-game run, for amml's runner (docs/ingame.md in amml). Auto-walk and sneak are set by the
# F3+W and F3+Shift chords and ended by the cancel key, the chord, the pause screen, a focus loss and the world leave.
# The logs are `loader`, `modmanager` and `toggles`.

F3=114
W=87
S=83
SHIFT=16
ESCAPE=27
walk_on='toggle on kind=walk key=0x57'
sneak_on='toggle on kind=sneak key=0x10'

# Posts chord $1 (virtual-key codes in press order, comma separated) and waits up to 10 s for one more toggles line
# that matches $2 than before. Up to three tries: a chord posted before the manager is ready is not seen
chord_for() {
  local keys="$1" pattern="$2" before_count try
  before_count=$(count_lines toggles "$pattern")
  for try in 1 2 3; do
    alive || return 1
    post_chord "$keys"
    wait_line toggles "$pattern" 10 "$before_count" && return 0
  done
  return 1
}

ingame_play() {
  wait_line modmanager "manager enabled" 180 || true
  wait_line toggles "toggles linked" 180 || true
  wait_line loader 'top screen name .*hud_screen' 120 || return 0
  sleep 5
  wait_line toggles "death check ready alive=true" 20 || true
  alive || return 0

  echo "--- auto-walk, then the S cancel key"
  if chord_for "$F3,$W" "$walk_on"; then
    sleep 1
    shot walk-1
    sleep 2
    shot walk-2
    post_key "$S"
    wait_line toggles 'toggle off kind=walk reason=cancel_key' 10 || true
  fi
  echo "--- sneak on and off by chord"
  if chord_for "$F3,$SHIFT" "$sneak_on"; then
    sleep 1
    chord_for "$F3,$SHIFT" 'toggle off kind=sneak reason=chord' || true
  fi
  echo "--- auto-walk, then the pause screen"
  if chord_for "$F3,$W" "$walk_on"; then
    sleep 1
    post_key "$ESCAPE"
    wait_line toggles 'toggle off kind=walk reason=menu' 10 || true
    sleep 1
    post_key "$ESCAPE"
    wait_line loader 'top screen name .*hud_screen' 10 || true
    sleep 2
  fi
  echo "--- auto-walk, then a focus loss"
  if chord_for "$F3,$W" "$walk_on"; then
    sleep 1
    post_focus loss
    wait_line toggles 'toggle off kind=walk reason=focus_lost' 10 || true
    sleep 2
  fi
  echo "--- sneak, then close the game"
  chord_for "$F3,$SHIFT" "$sneak_on" || true
  sleep 1
}

ingame_check() {
  local log bad name
  check toggles "toggles linked" "toggles linked"
  check toggles "death check ready alive=true" "death check ready alive=true (actor.read is_alive)"
  check toggles "$walk_on" "auto-walk on (three chords)" 3
  check toggles 'toggle off kind=walk reason=cancel_key' "auto-walk off reason=cancel_key"
  check toggles "$sneak_on" "sneak on (two chords)" 2
  check toggles 'toggle off kind=sneak reason=chord' "sneak off reason=chord"
  check toggles 'toggle off kind=walk reason=menu' "auto-walk off reason=menu"
  check toggles 'toggle off kind=walk reason=focus_lost' "auto-walk off reason=focus_lost"
  check toggles 'toggle off kind=sneak reason=(world_left|disabled)' "sneak off reason=world_left or disabled at close"
  check loader 'event offered .*"input\.key"' "event offered input.key"
  check loader 'event offered .*"client\.tick"' "event offered client.tick"
  check loader 'area adapter .*"input\.key_inject"' "area adapter input.key_inject"
  check loader 'area adapter .*"actor\.read"' "area adapter actor.read"
  # the runner checks the other bad lines in every log; these two are of this mod
  for log in loader modmanager toggles; do
    bad=$(count_lines "$log" "key injection not available|key refused")
    if [ "$bad" -eq 0 ]; then
      ok "no key injection not available or key refused line in the $log log"
    else
      fail "$log log key lines" "$bad key injection not available or key refused lines in the $log log"
    fi
  done
  for name in walk-1 walk-2; do
    [ -f "$out_dir/$name.png" ] && info "screenshot (the view moves between the two, checked by hand)" "$out_dir/$name.png"
  done
  return 0
}
