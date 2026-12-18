#!/usr/bin/env bash
# BATCH 9 OF THE TEST BOT, CO-OP (Darren, 18 December 2026): two pretend controllers play the Highlands together on one
# screen (tests/bot/coop.gd), then the rundown page. About 2 minutes.
#   tests/bot/coop.sh [--seed 424242] [--out /tmp/coop]
# Needs GODOT=/path unless godot is on the PATH.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
SEED=424242; OUT=/tmp/coop
while [ $# -gt 0 ]; do
  case "$1" in
    --seed) SEED="$2"; shift ;;
    --out) OUT="$2"; shift ;;
  esac
  shift
done
mkdir -p "$OUT"
timeout 1200 "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- coop seed="$SEED" out="$OUT" > "$OUT/out.log" 2>&1
printf '%s\n' "$(grep -E '^BOT (PASSED|FAILED)' "$OUT/out.log" | tail -1 || echo 'no report (crashed?)')"
python3 tests/bot/rundown.py "$OUT" --out "$OUT/rundown.html" --title "Test bot, batch 9: co-op, two bots together"
