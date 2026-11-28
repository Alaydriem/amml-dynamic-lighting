# The steps of dynamic-lighting's in-game run, for amml's runner (docs/ingame.md in amml). The run holds a torch, a
# lava bucket and nothing in each hand through chat commands, then toggles the light with F3+D. The logs are `loader`,
# `modmanager` and `dynamic-lighting`.

set_line="light source set level=14 falloff=round block=yes"
# the cleared counts seen at each step, for the check
offhand_cleared=""
toggle_cleared_before=""

# Types one chat command: `/` opens the chat with the slash, then the text and Enter
chat_command() {
  local text="$1" i
  post_key 191
  sleep 1
  for (( i = 0; i < ${#text}; i++ )); do
    post_char "${text:$i:1}" > /dev/null
  done
  post_key 13
  sleep 1
}

hand() { chat_command "replaceitem entity @s slot.weapon.$1 0 $2"; }

# The toggle chord: F3 (VK 0x72) then D (VK 0x44)
toggle() { post_chord 114,68; }

# The settings of the run: the defaults, written out, and the toggle on F3+D
ingame_setup() {
  mkdir -p "$(mod_dir @alaydriem/dynamic-lighting)/config"
  printf 'lighting {\n  enabled = true\n  round = true\n  level_override = 0\n}\nkeys {\n  toggle = "F3+D"\n}\n' \
    > "$(mod_dir @alaydriem/dynamic-lighting)/config/config.hcl"
}

ingame_play() {
  local try
  wait_line modmanager "manager enabled" 180 || true
  wait_line dynamic-lighting "enabled" 60 || true
  wait_line dynamic-lighting "manager attached" 120 || true
  wait_line loader 'top screen name .*hud_screen' 120 || return 0
  sleep 5
  alive || return 0

  echo "--- torch in the main hand"
  hand mainhand air
  hand offhand air
  # at night the held light shows on the terrain; the test world is in daylight
  chat_command "gamerule dodaylightcycle false"
  chat_command "time set midnight"
  sleep 2
  shot before
  hand mainhand torch
  wait_line dynamic-lighting "$set_line" 20 || true
  wait_line loader "lighting rebuild" 20 || true
  sleep 2
  shot torch
  echo "--- torch in the off hand"
  hand offhand torch
  hand mainhand air
  sleep 3
  offhand_cleared=$(count_lines dynamic-lighting "light source cleared")
  hand offhand air
  wait_line dynamic-lighting "light source cleared" 20 "$offhand_cleared" || true
  echo "--- lava bucket (item name)"
  hand mainhand lava_bucket
  wait_line dynamic-lighting "light source set level=15 falloff=round block=no" 20 || true
  echo "--- toggle"
  hand mainhand torch
  wait_line dynamic-lighting "$set_line" 20 1 || true
  toggle_cleared_before=$(count_lines dynamic-lighting "light source cleared")
  for try in 1 2 3; do
    alive || break
    toggle
    wait_line dynamic-lighting "toggled off" 5 && break
  done
  wait_line dynamic-lighting "light source cleared" 10 "$toggle_cleared_before" || true
  toggle
  wait_line dynamic-lighting "toggled on" 10 || true
  wait_line dynamic-lighting "$set_line" 20 2 || true
}

ingame_check() {
  local grid_fill cleared_after_off name log bad
  # the loader picks the grid fill hook from the build data
  if entry_resolved LightPropagation.fillSubChunkGridNoMode; then grid_fill="fillSubChunkGridNoMode"; else grid_fill="fillSubChunkGrid"; fi
  check dynamic-lighting "enabled" "load"
  check dynamic-lighting "manager attached" "manager link"
  check loader 'lighting adapter .*"terrain":"on"' "lighting adapter terrain=on"
  check loader 'lighting adapter .*"entity":"on"' "lighting adapter entity=on"
  check loader "lighting adapter .*\"vibrant\":\"$grid_fill\"" "lighting adapter vibrant=$grid_fill"
  check loader 'lighting render thread .*"game":true' "renderLevel runs on the game thread"
  check loader 'area adapter .*"inventory\.read"' "area adapter inventory.read"
  check dynamic-lighting "entity light: on" "entity light: on"
  check dynamic-lighting "vibrant colour: on" "vibrant colour: on"
  check dynamic-lighting "item names: on" "item names: on"
  check dynamic-lighting "$set_line" "light source set (torch, main hand), then twice more" 3
  check loader 'lighting rebuild .*"boxes":[1-9]' "lighting rebuild boxes > 0"
  cleared_after_off=$(count_lines dynamic-lighting "light source cleared")
  if [ -n "$offhand_cleared" ] && [ "$offhand_cleared" -eq 0 ] && [ "$cleared_after_off" -ge 1 ]; then
    ok "off hand: the light stayed with the torch in the off hand only and cleared when it went"
  else
    fail "off hand" "cleared ${offhand_cleared:-not run} with the off-hand torch, $cleared_after_off at the end"
  fi
  check dynamic-lighting "light source set level=15 falloff=round block=no" "lava bucket by name: level 15, no block"
  check dynamic-lighting "toggled off" "toggle off (F3+D)"
  check dynamic-lighting "toggled on" "toggle on (F3+D)"
  if [ -n "$toggle_cleared_before" ] && [ "$(count_lines dynamic-lighting "light source cleared")" -gt "$toggle_cleared_before" ]; then
    ok "light source cleared after the toggle"
  else
    fail "toggle cleared" "light source cleared after the toggle"
  fi
  # The run disables the mod only at shutdown, after the world leave has put every light out, so the loader's
  # `lighting cleared` line cannot show here. The loader tests `disabling_a_mod_that_holds_a_light_clears_it` and
  # `leaving_the_world_puts_the_lights_out_before_a_disable` cover both clears; a disable in a world is also an
  # attended check in the manager.
  info "note" "no light clear is checked in game: loader tests, and attended (disable in the manager while holding a torch)"
  # the runner checks the unavailable and panic lines in every log; these three are of this mod
  for log in loader modmanager dynamic-lighting; do
    bad=$(count_lines "$log" "area withdrawn|lighting rebuild refused|light source refused")
    if [ "$bad" -eq 0 ]; then
      ok "no withdrawn or refused line in the $log log"
    else
      fail "$log log lines" "$bad area withdrawn, lighting rebuild refused or light source refused lines in the $log log"
    fi
  done
  for name in before torch; do
    [ -f "$out_dir/$name.png" ] && info "screenshot" "$out_dir/$name.png"
  done
  return 0
}
