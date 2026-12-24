#!/bin/bash
# What an online game saves, whatever happens: two games that stop matching, a friend's game killed, the host's game
# killed, somebody leaving (tests/online_saves.gd has the four rounds). Both computers begin with no saves at all.
#   tests/online_saves.sh /path/to/godot [shots]
GODOT="$1"; shift
OUT="${OUT:-/tmp/online_saves}"
PORT="${PORT:-24651}"
LIMIT="${LIMIT:-420}"
if [ -e "$OUT/host_saves" ] || [ -e "$OUT/join_saves" ]; then echo "$OUT has saves in it from an earlier run: give a new folder in OUT"; exit 1; fi
mkdir -p "$OUT/host_saves" "$OUT/join_saves" "$OUT/host_data" "$OUT/join_data"
cd "$(dirname "$0")/.."
HEAD=(--headless); RUN=()
for a in "$@"; do
  if [ "$a" = "shots" ]; then HEAD=(--rendering-driver opengl3); if [ -z "$DISPLAY" ]; then RUN=(xvfb-run -a -s "-screen 0 1280x720x24"); fi; fi
done
copy() {   # role, the round it begins at
  # (A data folder of its own for each of the two: the game remembers the last code there, and two checks at once would
  # otherwise join each other's games.)
  XDG_DATA_HOME="$OUT/$1_data" "${RUN[@]}" timeout -k 3 $LIMIT "$GODOT" "${HEAD[@]}" --path . -s tests/online_saves.gd -- net=$1 from=$2 out="$OUT" saves="$OUT/$1_saves" port=$PORT dump="$OUT/$1.txt" "${ARGS[@]}" > "$OUT/$1.$2.log" 2>&1
}
ARGS=("$@")
( copy host 1; echo "host ended ($?)"; mv -f "$OUT/code.txt" "$OUT/code.old"; copy host 4; echo $? > "$OUT/host.exit" ) > "$OUT/host.runs" 2>&1 &
H=$!
( copy join 1; echo "join ended ($?)"; copy join 3; echo $? > "$OUT/join.exit" ) > "$OUT/join.runs" 2>&1 &
J=$!
wait $H; wait $J
grep -h "^FAIL\|^\[\|SCRIPT ERROR\|Parse Error" -A2 "$OUT"/*.log | head -60
grep -h "^SAVES" "$OUT"/host.*.log > "$OUT/folders_host.txt"; grep -h "^SAVES" "$OUT"/join.*.log > "$OUT/folders_join.txt"      # (what the two saves folders held, each time)
if grep -q "^FAIL\|SCRIPT ERROR\|Parse Error" "$OUT"/*.log; then BAD=1; else BAD=0; fi
grep -q "killed in round 2" "$OUT/join.1.log" && grep -q "killed in round 3" "$OUT/host.1.log" || { BAD=1; echo "FAIL: the kills did not happen"; }
for n in 1 2 3 4; do      # (who has hurt the enemy how much, when the game was broken off)
  cmp -s "$OUT/fight_${n}_host.txt" "$OUT/fight_${n}_join.txt" || { BAD=1; echo "FAIL: the fight of round $n is not the same on both: $(cat "$OUT/fight_${n}_host.txt") / $(cat "$OUT/fight_${n}_join.txt")"; }
done
if [ "$(cat "$OUT/host.exit" 2>/dev/null)" = "0" ] && [ "$(cat "$OUT/join.exit" 2>/dev/null)" = "0" ] && [ $BAD -eq 0 ]; then echo "ONLINE SAVES TEST PASSED"; else echo "ONLINE SAVES TEST FAILED"; exit 1; fi
