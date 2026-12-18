#!/usr/bin/env bash
# BATCH 6 OF THE TEST BOT: the overnight long run (Darren, 17-18 December 2026). One character in one world for hours,
# round after round (tests/bot/long.gd), watching memory, the game's objects and the frame's own work for growth, then
# the rundown page (tests/bot/long.py's section).
#   tests/bot/long.sh [--hours 6] [--seed 424242] [--out /tmp/long]
# Needs GODOT=/path unless godot is on the PATH.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
HOURS=6; SEED=424242; OUT=/tmp/long
while [ $# -gt 0 ]; do
  case "$1" in
    --hours) HOURS="$2"; shift ;;
    --seed) SEED="$2"; shift ;;
    --out) OUT="$2"; shift ;;
  esac
  shift
done
mkdir -p "$OUT"
LIMIT=$(python3 -c "print(int(float('$HOURS') * 3600 + 1800))")
timeout "$LIMIT" "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- long hours="$HOURS" seed="$SEED" out="$OUT" > "$OUT/out.log" 2>&1
printf '%s\n' "$(grep -E '^BOT (PASSED|FAILED)' "$OUT/out.log" | tail -1 || echo 'no report (crashed?)')"
python3 tests/bot/rundown.py "$OUT" --out "$OUT/rundown.html" --title "Test bot, batch 6: the overnight long run"
