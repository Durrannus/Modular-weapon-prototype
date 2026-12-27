#!/usr/bin/env bash
# BATCH 10 OF THE TEST BOT, MANY RANDOM WORLDS (Darren, 18 December 2026): makes many worlds from random numbers and
# checks each is fair from the cave mouth (tests/bot/seeds.gd), split over several Godot runs, then the rundown page.
# About 1 minute for 100 worlds with 4 at once.
#   tests/bot/seeds.sh [--count 100] [--first 20261218] [--jobs 4] [--out /tmp/seeds]
# Needs GODOT=/path unless godot is on the PATH.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
COUNT=100; FIRST=20261218; JOBS=4; OUT=/tmp/seeds
while [ $# -gt 0 ]; do
  case "$1" in
    --count) COUNT="$2"; shift ;;
    --first) FIRST="$2"; shift ;;
    --jobs) JOBS="$2"; shift ;;
    --out) OUT="$2"; shift ;;
  esac
  shift
done
mkdir -p "$OUT"
dirs=()
for k in $(seq 0 $((JOBS - 1))); do
  d="$OUT/part-$k"
  mkdir -p "$d"
  timeout 3600 "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- seeds count="$COUNT" first="$FIRST" \
    part="$k/$JOBS" out="$d" > "$d/out.log" 2>&1 &
  dirs+=("$d")
done
wait
for d in "${dirs[@]}"; do
  printf '%-10s %s\n' "$(basename "$d")" "$(grep -E '^BOT (PASSED|FAILED)' "$d/out.log" | tail -1 || echo 'no report (crashed?)')"
done
python3 tests/bot/rundown.py "${dirs[@]}" --out "$OUT/rundown.html" --title "Test bot, batch 10: many random worlds"
