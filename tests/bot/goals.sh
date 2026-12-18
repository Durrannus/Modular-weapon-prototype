#!/usr/bin/env bash
# BATCH 11 OF THE TEST BOT, GOAL TIMINGS (Darren, 17 and 18 December 2026): a new character plays the goals in order with
# the hammer (tests/bot/goals.gd), each timed, then the rundown page. About 20 to 40 minutes.
#   tests/bot/goals.sh [--seed 424242] [--out /tmp/goals]
# Needs GODOT=/path unless godot is on the PATH.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
SEED=424242; OUT=/tmp/goals
while [ $# -gt 0 ]; do
  case "$1" in
    --seed) SEED="$2"; shift ;;
    --out) OUT="$2"; shift ;;
  esac
  shift
done
mkdir -p "$OUT"
timeout 5400 "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- goals seed="$SEED" out="$OUT" > "$OUT/out.log" 2>&1
printf '%s\n' "$(grep -E '^BOT (PASSED|FAILED)' "$OUT/out.log" | tail -1 || echo 'no report (crashed?)')"
python3 tests/bot/rundown.py "$OUT" --out "$OUT/rundown.html" --title "Test bot, batch 11: goal timings"
