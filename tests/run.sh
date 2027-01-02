#!/bin/bash
# Runs the checks quietly: one line for each suite, and under it only what failed.
# The whole output of every suite is kept in a log folder, for when it is needed.
#
#   tests/run.sh [--full] [--jobs N] [area or suite ...]
#
# Areas (more than one may be named; nothing named means "all"):
#   highlands  the Highlands: land, map, snow, enemies, the goblins' backs, wildlife, crafting stations, loot, Rattlecrown, Pip, gear, tools, gathering, levels, events, saving, the Old Quarry
#   weapons    the weapons, how they are held, their runes and threads, the forge's numbers, the lab, combat rules
#   cave       the tutorial cave played through, the forge guardian, the title, the arena's switches
#   forest     Hollowoak Forest: twelve lands laid and looked through, a walk in one, what is found and dug there (seeds=40 by hand for more)
#   all        all of these
#   wide       the land helper against the script over hundreds of chunks (about 25 minutes; not in "all"): before a
#              version is pushed, and whenever the painter's sums or the helper change
# A suite can be named on its own too: tests/run.sh lab highlands_map
# and with a word for it after a colon, for what it does only when asked: tests/run.sh highlands_den_small:only=many
#
#   --full     print each suite's whole output after its line, not only the failures
#   --jobs N   how many suites run at once (3 by default)
#
# The suites that hold the game to a time (ALONE below: a fight's tick, a chunk painted) run one by one after all the
# others: with three at once on four cores they measured the machine's load, not the game.
#
# A suite that is stopped by its time limit says CUT OFF and counts as failed, whatever it had printed by then: the
# checks it never came to are not checks that passed. The limit is 15 minutes (an hour for a suite
# with a word, such as `wide`), or $CHECKS_LIMIT seconds.
#
# Godot: $GODOT, else `godot` on the PATH. The logs go to $CHECKS_LOG (default /tmp/checks):
# one file per suite, named after it. Exits 1 if any suite failed, or if a suite in tests/ is in none of the lists here.
# Not in here: the online checks (two copies of the game: tests/online.sh, tests/online_highlands.sh,
# tests/online_lobby.sh) and the version stamp
# check (tests/version_check.gd), which are run on their own before a version is pushed.

cd "$(dirname "$0")/.." || exit 1
GODOT="${GODOT:-$(command -v godot)}"
if [ -z "$GODOT" ] || [ ! -x "$GODOT" ]; then
  echo "No Godot: set GODOT=/path/to/godot" >&2
  exit 2
fi
LOG="${CHECKS_LOG:-/tmp/checks}"
FULL=0
JOBS=3

HIGHLANDS="highlands highlands_opening highlands_helper highlands_sides highlands_audio highlands_map highlands_snow highlands_foes warrior_stuns highlands_creatures highlands_wildlife highlands_stations highlands_steps highlands_steel goblin_backs highlands_loot highlands_crown highlands_folk highlands_gear highlands_tools highlands_gather highlands_levels highlands_events saving saving_lands looks highlands_quarry highlands_watchpost highlands_den highlands_den_maze highlands_den_hunt highlands_den_small highlands_smaller highlands_finds highlands_bronze highlands_gorge highlands_build highlands_rooms highlands_cairns highlands_fault highlands_uniques highlands_pages highlands_getabout highlands_potions highlands_sparks highlands_wyrm highlands_deep highlands_sites highlands_errands highlands_home highlands_crafting highlands_forge_room highlands_same highlands_ways highlands_reach threat role_trees highlands_delver highlands_trees_wait highlands_hints highlands_smoke highlands_chest fight_marks highlands_fill highlands_dark highlands_critters highlands_kept highlands_iron highlands_farm highlands_seed_bag highlands_split highlands_traces highlands_rival below_zero biomes"
WEAPONS="test_swing_build bar_weapon blade_shapes holds hand_parts bow bow_runes hammer hammer_runes staff staff_runes active_runes combat_rules feel_check spirit check_parts lab weapon_types split_thread weapon_feel uniques weapon_meters turning forge_words seats_late old_saves_172 rune_fx_new"
CAVE="cave_playthrough cave_words smoke_forge title_screen arena_switches cave_opening pad_buttons cave_prison join_code sounds everyday_sounds rumble packed code_shape menu_clicks crash_reports steam_link"
FOREST="forest forest_finds forest_dig forest_foes forest_yard forest_herbalist forest_woodcutter forest_life forest_farm forest_stuck forest_drops"
# Run on their own, never by an area: they need a window, or two copies of the game, or are the version's.
BY_HAND="light_cuts online_forest online_farm online_cave online_highlands online_scenes online_lobby online_saves version_check online_split online_rival below_zero_side online_biomes online_steel"
# Timed, so run with nothing beside them (and below_zero, which runs three copies of the game at once itself).
ALONE=" highlands_snow highlands_foes highlands_potions below_zero "

suites=()
while [ $# -gt 0 ]; do
  case "$1" in
    --full) FULL=1;;
    --jobs) shift; JOBS="$1";;
    highlands) suites+=($HIGHLANDS);;
    weapons) suites+=($WEAPONS);;
    cave) suites+=($CAVE);;
    wide) suites+=("highlands_helper:wide");;
    all) suites+=($HIGHLANDS $FOREST $WEAPONS $CAVE);;
    *) if [ -f "tests/${1%%:*}.gd" ]; then suites+=("$1"); else echo "No area or suite called $1" >&2; exit 2; fi;;
  esac
  shift
done
[ ${#suites[@]} -eq 0 ] && suites=($HIGHLANDS $FOREST $WEAPONS $CAVE)

# Every suite in tests/ must be in a list above or in BY_HAND: one that was forgotten is never run, and nothing else says
# so (version 168: the Den's hunt was, for an hour). What is no suite is no SceneTree (cut_finder.gd, presses.gd).
unlisted=()
for f in tests/*.gd; do
  n=$(basename "$f" .gd)
  [[ " $HIGHLANDS $FOREST $WEAPONS $CAVE $BY_HAND " == *" $n "* ]] && continue
  grep -q '^extends RefCounted' "$f" || unlisted+=("$n")
done

mkdir -p "$LOG"
rm -f "$LOG"/*.txt "$LOG"/*.line

# The lines worth reading in a suite's output: its failures and script errors (not the engine's own chatter).
failures() {
  grep -E '^(FAIL|SCRIPT ERROR|ERROR: [^C]|Parse Error|   at: .*\.gd)' "$1" | grep -v 'ERROR: Condition "status < 0"' | head -n 25
}

# $1 is a suite, or suite:word where the word is handed to it (highlands_helper:wide). Its log is <suite>[_<word>].txt.
one() {
  local t=${1%%:*} name=${1/:/_} start=$(date +%s) limit=900 given=()
  [[ "$1" == *:* ]] && given=(-- "${1#*:}") && limit=3600
  limit=${CHECKS_LIMIT:-$limit}
  # (-k: a Godot that does not listen is stopped too, ten seconds later)
  timeout -k 10 "$limit" "$GODOT" --headless --path . --fixed-fps 60 -s "tests/$t.gd" "${given[@]}" > "$LOG/$name.txt" 2>&1
  local code=$? secs=$(( $(date +%s) - start ))
  local fails=$(grep -c '^FAIL' "$LOG/$name.txt")
  # A script error stops only the function it is in: the suite goes on, skips that function's remaining checks and
  # can still end "0 failed". So an error is a failure too (version 120).
  local errs=$(grep -c -E '^(SCRIPT ERROR|Parse Error)' "$LOG/$name.txt")
  if [ $code -eq 0 ] && [ "$fails" -eq 0 ] && [ "$errs" -eq 0 ]; then
    echo "PASS  $name  (${secs} s)" > "$LOG/$name.line"
    return
  fi
  {
    # 124: the time was up; 137: it was killed (by -k, or by a machine out of memory).
    if [ $code -eq 124 ] || [ $code -eq 137 ]; then
      echo "CUT OFF  $name  (stopped after ${secs} s, limit $limit s: it did NOT finish; $fails failed and $errs script errors until then; whole output: $LOG/$name.txt)"
    else
      echo "FAIL  $name  (exit $code, $fails failed, $errs script errors, ${secs} s; whole output: $LOG/$name.txt)"
    fi
    failures "$LOG/$name.txt" | sed 's/^/      /'
  } > "$LOG/$name.line"
}

for t in "${suites[@]}"; do
  [[ "$ALONE" == *" $t "* ]] && continue
  one "$t" &
  while [ "$(jobs -r | wc -l)" -ge "$JOBS" ]; do wait -n; done
done
wait
for t in "${suites[@]}"; do
  [[ "$ALONE" == *" $t "* ]] && one "$t"
done

bad=0
cut=()
for t in "${suites[@]}"; do
  name=${t/:/_}
  cat "$LOG/$name.line"
  # Only its own PASS line counts as passed.
  grep -q '^PASS' "$LOG/$name.line" || bad=$((bad + 1))
  grep -q '^CUT OFF' "$LOG/$name.line" && cut+=("$name")
  if [ $FULL -eq 1 ]; then
    sed 's/^/      | /' "$LOG/$name.txt"
  fi
done
echo "$(( ${#suites[@]} - bad )) of ${#suites[@]} suites passed"
[ ${#cut[@]} -gt 0 ] && echo "CUT OFF before they were finished: ${cut[*]}"
if [ ${#unlisted[@]} -gt 0 ]; then
  echo "FAIL  in none of this script's lists, so never run by an area: ${unlisted[*]} (add each to HIGHLANDS, WEAPONS, CAVE or BY_HAND)"
  exit 1
fi
[ $bad -eq 0 ]
