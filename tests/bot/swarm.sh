#!/usr/bin/env bash
# BATCH 14 OF THE TEST BOT, THOUSANDS OF PRETEND PLAY SESSIONS (Darren, 17 and 18 December 2026): a model built on the
# other bots' measured numbers plays thousands of sessions in seconds (tests/bot/swarm.py), then the rundown page.
#   tests/bot/swarm.sh [--sessions 5000] [--out /tmp/swarm] [--gather]
# --gather first takes fresh numbers from the newest runs of batches 3, 5, 8 and 10 (in /tmp/sim130b and /tmp/simham,
# /tmp/recipes130b, /tmp/duels, /tmp/seeds; see swarm.py gather --help); without it the numbers kept in
# tests/bot/swarm_numbers.json are used. Rerun those batches after a balance change, then this with --gather.
set -u
cd "$(dirname "$0")/../.."
SESSIONS=5000; OUT=/tmp/swarm; GATHER=0
while [ $# -gt 0 ]; do
  case "$1" in
    --sessions) SESSIONS="$2"; shift ;;
    --out) OUT="$2"; shift ;;
    --gather) GATHER=1 ;;
  esac
  shift
done
mkdir -p "$OUT"
[ "$GATHER" = 1 ] && python3 tests/bot/swarm.py gather
VERSION=$(grep -o 'NUMBER *:\?= *[0-9]*' scripts/version.gd | grep -o '[0-9]*$' | head -1)
python3 tests/bot/swarm.py run --sessions "$SESSIONS" --version "${VERSION:-?}" --out "$OUT"
python3 tests/bot/rundown.py "$OUT" --out "$OUT/rundown.html" --title "Test bot, batch 14: thousands of pretend play sessions"
