#!/usr/bin/env bash
# The test bot (tests/bot/play.gd): plays the Highlands on a pretend controller in a few worlds, then writes the
# rundown page (tests/bot/rundown.py).
#   tests/bot/run.sh [--seeds "424242 111111 777001"] [--out /tmp/bot] [--shots]
# --shots plays the first world again in a window (needs xvfb-run) for the pictures.
# Needs GODOT=/path/to/godot unless godot is on the PATH. Ends with the rundown's path and exits 1 if any run failed.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
SEEDS="424242 111111 777001"
OUT=/tmp/bot
SHOTS=0
while [ $# -gt 0 ]; do
  case "$1" in
    --seeds) SEEDS="$2"; shift ;;
    --out) OUT="$2"; shift ;;
    --shots) SHOTS=1 ;;
  esac
  shift
done
mkdir -p "$OUT"
status=0
dirs=()
for s in $SEEDS; do
  d="$OUT/world-$s"
  mkdir -p "$d"
  "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- seed="$s" out="$d" > "$d/out.log" 2>&1 || status=1
  printf '%-14s %s\n' "world $s" "$(grep -E '^(BOT PASSED|BOT FAILED)' "$d/out.log" | tail -1 || true)"
  grep -q -E '^BOT (PASSED|FAILED)' "$d/out.log" || { status=1; echo "  the game ended without a report (crashed?): last lines:"; tail -5 "$d/out.log" | sed 's/^/  /'; }
  dirs+=("$d")
done
if [ "$SHOTS" = 1 ]; then
  # The first world once more with a window, for the pictures only (drawing in software is slow: not timed).
  first="${SEEDS%% *}"
  d="$OUT/pictures"
  mkdir -p "$d"
  xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 60 \
    -s tests/bot/play.gd -- seed="$first" out="$d" shots > "$d/out.log" 2>&1
  dirs+=("$d")
fi
python3 tests/bot/rundown.py "${dirs[@]}" --out "$OUT/rundown.html"
exit $status
