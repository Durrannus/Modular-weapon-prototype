#!/usr/bin/env bash
# Batch 4 of the test bot (tests/bot/look.gd): the menus on the controller, the frame rate in each named place,
# loading times, then the same again in a window for the pictures, contact sheets and picture checks.
#   tests/bot/look.sh [--seed 424242] [--out /tmp/look]
# About 10 minutes without a window, then about 40 with one (drawing in software is slow). Needs xvfb-run.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
SEED=424242
OUT=/tmp/look
while [ $# -gt 0 ]; do
  case "$1" in
    --seed) SEED="$2"; shift ;;
    --out) OUT="$2"; shift ;;
  esac
  shift
done
mkdir -p "$OUT/timed" "$OUT/pictures"
"$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- look seed="$SEED" out="$OUT/timed" > "$OUT/timed/out.log" 2>&1
printf '%-10s %s\n' "timed" "$(grep -E '^BOT (PASSED|FAILED)' "$OUT/timed/out.log" | tail -1)"
xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 60 \
  -s tests/bot/play.gd -- look seed="$SEED" out="$OUT/pictures" > "$OUT/pictures/out.log" 2>&1
printf '%-10s %s\n' "pictures" "$(grep -E '^BOT (PASSED|FAILED)' "$OUT/pictures/out.log" | tail -1)"
python3 tests/bot/look_check.py "$OUT/pictures"
# (Claude adds review.json beside rundown.html after looking at the contact sheets, then runs the rundown again.)
python3 tests/bot/rundown.py "$OUT/timed" "$OUT/pictures" --out "$OUT/rundown.html" \
  --title "Test bot, batch 4: menus, speed and how it looks"
