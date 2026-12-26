#!/usr/bin/env bash
# BATCH 13 OF THE TEST BOT, EVERY CONTROLLER BUTTON AND AFTER REBINDING (Darren, 17 and 18 December 2026): each button
# of the pretend controller checked in the Highlands, then buttons changed in Godot's binding list and checked again
# (tests/bot/rebind.gd), then the rundown page. About 2 minutes.
#   tests/bot/rebind.sh [--seed 424242] [--out /tmp/rebind]
# Needs GODOT=/path unless godot is on the PATH.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
SEED=424242; OUT=/tmp/rebind
while [ $# -gt 0 ]; do
  case "$1" in
    --seed) SEED="$2"; shift ;;
    --out) OUT="$2"; shift ;;
  esac
  shift
done
mkdir -p "$OUT"
timeout 1200 "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- rebind seed="$SEED" out="$OUT" > "$OUT/out.log" 2>&1
printf '%s\n' "$(grep -E '^BOT (PASSED|FAILED)' "$OUT/out.log" | tail -1 || echo 'no report (crashed?)')"
python3 tests/bot/rundown.py "$OUT" --out "$OUT/rundown.html" --title "Test bot, batch 13: every controller button, and after rebinding"
