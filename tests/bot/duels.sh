#!/usr/bin/env bash
# BATCH 8 OF THE TEST BOT, THE BALANCE NUMBERS (Darren, 18 December 2026: "Go"): every enemy alone against every
# starting weapon in tin, copper and bronze (tests/bot/duels.gd), split over several Godot runs side by side, then the
# rundown page (tests/bot/duels.py's section). About 10 minutes with 4 at once.
#   tests/bot/duels.sh [--jobs 4] [--seed 424242] [--out /tmp/duels] [--kinds sword,bow] [--foes goblin,boar]
# Needs GODOT=/path unless godot is on the PATH.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
JOBS=4; SEED=424242; OUT=/tmp/duels; KINDS=""; FOES=""
while [ $# -gt 0 ]; do
  case "$1" in
    --jobs) JOBS="$2"; shift ;;
    --seed) SEED="$2"; shift ;;
    --out) OUT="$2"; shift ;;
    --kinds) KINDS="$2"; shift ;;
    --foes) FOES="$2"; shift ;;
  esac
  shift
done
mkdir -p "$OUT"
dirs=()
for k in $(seq 0 $((JOBS - 1))); do
  d="$OUT/part-$k"
  mkdir -p "$d"
  timeout 3600 "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- duels seed="$SEED" out="$d" \
    part="$k/$JOBS" ${KINDS:+kinds=$KINDS} ${FOES:+foes=$FOES} > "$d/out.log" 2>&1 &
  dirs+=("$d")
done
wait
for d in "${dirs[@]}"; do
  printf '%-10s %s\n' "$(basename "$d")" "$(grep -E '^BOT (PASSED|FAILED)' "$d/out.log" | tail -1 || echo 'no report (crashed?)')"
done
python3 tests/bot/rundown.py "${dirs[@]}" --out "$OUT/rundown.html" --title "Test bot, batch 8: the balance numbers"
