#!/usr/bin/env bash
# THE BOSS SIMULATOR (batch 3): every weapon a player can make or find (tests/bot/debug.gd test_weapons, 64 of them)
# against Rattlecrown, once fair and once with health topped up, split over several Godot runs side by side.
#   tests/bot/sim.sh [--jobs 4] [--seed 424242] [--out /tmp/sim] [--fair 1] [--topped 1] [--kinds hammer,bow]
# Then the rundown (tests/bot/rundown.py) shows the table. Needs GODOT=/path unless godot is on the PATH.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
JOBS=4; SEED=424242; OUT=/tmp/sim; FAIR=1; TOPPED=1; KINDS=""
while [ $# -gt 0 ]; do
  case "$1" in
    --jobs) JOBS="$2"; shift ;;
    --seed) SEED="$2"; shift ;;
    --out) OUT="$2"; shift ;;
    --fair) FAIR="$2"; shift ;;
    --topped) TOPPED="$2"; shift ;;
    --kinds) KINDS="$2"; shift ;;
  esac
  shift
done
mkdir -p "$OUT"
dirs=()
for k in $(seq 0 $((JOBS - 1))); do
  d="$OUT/part-$k"
  mkdir -p "$d"
  "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- seed="$SEED" out="$d" sim all_weapons \
    part="$k/$JOBS" fair="$FAIR" topped="$TOPPED" ${KINDS:+kinds=$KINDS} > "$d/out.log" 2>&1 &
  dirs+=("$d")
done
wait
for d in "${dirs[@]}"; do
  printf '%-10s %s\n' "$(basename "$d")" "$(grep -E '^BOT (PASSED|FAILED)' "$d/out.log" | tail -1 || echo 'no report (crashed?)')"
done
python3 tests/bot/rundown.py "${dirs[@]}" --out "$OUT/rundown.html" --title "Boss simulator: every weapon against Rattlecrown"
