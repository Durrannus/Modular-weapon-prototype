#!/usr/bin/env bash
# BATCH 16 OF THE TEST BOT, THE NAMED PLACES (Darren, 22 December 2026: "test everything new"): each place built since
# version 140 walked in and finished on the controller, a save halfway, every pickup with a full bag, falling inside
# the shut Scrapyard and in the Wyrm's round (tests/bot/places.gd), then the rundown page. About an hour a world.
#   tests/bot/places.sh [--seeds "424242"] [--only quarry,den] [--out /tmp/places]
# Needs GODOT=/path unless godot is on the PATH.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
SEEDS="424242"; OUT=/tmp/places; ONLY=""
while [ $# -gt 0 ]; do
  case "$1" in
    --seeds) SEEDS="$2"; shift ;;
    --only) ONLY="only=$2"; shift ;;
    --out) OUT="$2"; shift ;;
  esac
  shift
done
dirs=()
for s in $SEEDS; do
  D="$OUT/world-$s"
  mkdir -p "$D"
  timeout 9000 "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- places $ONLY seed="$s" out="$D" > "$D/out.log" 2>&1
  printf 'world %-8s %s\n' "$s" "$(grep -E '^BOT (PASSED|FAILED)' "$D/out.log" | tail -1 || echo 'no report (crashed?)')"
  dirs+=("$D")
done
python3 tests/bot/rundown.py "${dirs[@]}" --out "$OUT/rundown.html" --title "Test bot, batch 16: the named places, walked in and finished"
