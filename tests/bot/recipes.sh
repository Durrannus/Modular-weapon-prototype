#!/usr/bin/env bash
# BATCH 5 OF THE TEST BOT: every recipe (Darren, 17 December 2026). The first world: where every material is, the bot
# getting each one for real (timed), and every recipe made at its station; the other worlds: where everything is and
# every recipe again. Then the rundown with the difficulty table (tests/bot/recipes.py).
#   tests/bot/recipes.sh [--seeds "424242 1 7 123456 987654"] [--out /tmp/recipes]
# Needs GODOT=/path unless godot is on the PATH. About 5 minutes.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
SEEDS="424242 1 7 123456 987654"; OUT=/tmp/recipes
while [ $# -gt 0 ]; do
  case "$1" in
    --seeds) SEEDS="$2"; shift ;;
    --out) OUT="$2"; shift ;;
  esac
  shift
done
mkdir -p "$OUT"
dirs=()
first=1
for s in $SEEDS; do
  d="$OUT/world-$s"
  mkdir -p "$d"
  extra=""
  [ $first = 1 ] && extra="gather"
  first=0
  timeout 900 "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- seed="$s" out="$d" recipes $extra > "$d/out.log" 2>&1
  printf '%-14s %s\n' "world $s" "$(grep -E '^BOT (PASSED|FAILED)' "$d/out.log" | tail -1 || echo 'no report (crashed?)')"
  dirs+=("$d")
done
python3 tests/bot/rundown.py "${dirs[@]}" --out "$OUT/rundown.html" --title "Test bot, batch 5: every recipe"
