#!/usr/bin/env bash
# BATCH 12 OF THE TEST BOT, BUTTON MASHING AND AWKWARD SAVES (Darren, 17 and 18 December 2026): random presses in a few
# places, then saving and loading at awkward moments (tests/bot/mash.gd), then the rundown page. About 10 minutes.
#   tests/bot/mash.sh [--seed 424242] [--out /tmp/mash]
# Needs GODOT=/path unless godot is on the PATH.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
SEED=424242; OUT=/tmp/mash
while [ $# -gt 0 ]; do
  case "$1" in
    --seed) SEED="$2"; shift ;;
    --out) OUT="$2"; shift ;;
  esac
  shift
done
mkdir -p "$OUT"
timeout 2400 "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- mash seed="$SEED" out="$OUT" > "$OUT/out.log" 2>&1
printf '%s\n' "$(grep -E '^BOT (PASSED|FAILED)' "$OUT/out.log" | tail -1 || echo 'no report (crashed?)')"
python3 tests/bot/rundown.py "$OUT" --out "$OUT/rundown.html" --title "Test bot, batch 12: button mashing and saving at awkward moments"
