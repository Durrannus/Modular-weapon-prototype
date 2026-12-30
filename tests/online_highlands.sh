#!/bin/bash
# Two copies of the game play in the same Highlands world against each other on this computer, and must stay the same.
#   tests/online_highlands.sh /path/to/godot [host:argument | join:argument | argument ...]
# (Arguments: see tests/online_highlands.gd.) The two run at different frame rates on purpose, HOST_FPS and JOIN_FPS
# (60 and 37): what happens in the game may never hang on how often a picture is drawn.
# TEST (default online_highlands) is which script plays: online_scenes is the beacons, grottos and little scenes.
# OUT (default /tmp/online_highlands) keeps what each said, and with STATE=1 everything they held (tests/online_diff.py).
GODOT="$1"; shift
OUT="${OUT:-/tmp/online_highlands}"
PORT="${PORT:-24611}"
mkdir -p "$OUT"
HOST_ARGS=(); JOIN_ARGS=()
for a in "$@"; do
  case "$a" in
    host:*) HOST_ARGS+=("${a#host:}");;
    join:*) JOIN_ARGS+=("${a#join:}");;
    *) HOST_ARGS+=("$a"); JOIN_ARGS+=("$a");;
  esac
done
if [ -n "$STATE" ]; then
  HOST_ARGS+=("state=$OUT/host.state"); JOIN_ARGS+=("state=$OUT/join.state")
fi
cd "$(dirname "$0")/.."
LIMIT="${LIMIT:-1700}"
timeout -k 3 $LIMIT "$GODOT" --headless --path . --fixed-fps ${HOST_FPS:-60} -s tests/${TEST:-online_highlands}.gd -- net=host port=$PORT dump="$OUT/host.txt" "${HOST_ARGS[@]}" > "$OUT/host.log" 2>&1 &
H=$!
timeout -k 3 $LIMIT "$GODOT" --headless --path . --fixed-fps ${JOIN_FPS:-37} -s tests/${TEST:-online_highlands}.gd -- net=join port=$PORT dump="$OUT/join.txt" "${JOIN_ARGS[@]}" > "$OUT/join.log" 2>&1 &
J=$!
wait $H; HC=$?
wait $J; JC=$?
echo "--- host (exit $HC)"; grep "^\[\|FAIL\|ERROR\|at: " "$OUT/host.log" | head -30
echo "--- join (exit $JC)"; grep "^\[\|FAIL\|ERROR\|at: " "$OUT/join.log" | head -30
if grep -q "SCRIPT ERROR\|Parse Error" "$OUT/host.log" "$OUT/join.log"; then BAD=1; else BAD=0; fi
if python3 - "$OUT/host.txt" "$OUT/join.txt" <<'PY'
import sys
a = [l.split(" ", 2) for l in open(sys.argv[1])]
b = [l.split(" ", 2) for l in open(sys.argv[2])]
n = min(len(a), len(b))
bad = [i for i in range(n) if a[i][:2] != b[i][:2]]
saves = [sum(l[2].startswith("SAVE") for l in x) for x in (a, b)]
print("--- saves put together: %d on the host, %d on the joiner (on the same ticks, or it is a difference)" % tuple(saves))
print("--- %d checksums on the host, %d on the joiner" % (len(a), len(b)))
if bad:
    print("FIRST DIFFERENCE at tick", a[bad[0]][0], "in a save" if "SAVE" in (a[bad[0]][2][:4], b[bad[0]][2][:4]) else ""); sys.exit(1)
if n < 10:
    print("too few checksums to mean anything"); sys.exit(1)
print("all %d checksums match" % n)
PY
then SAME=0; else SAME=1; fi
[ $HC -eq 0 ] && [ $JC -eq 0 ] && [ $SAME -eq 0 ] && [ $BAD -eq 0 ] && echo "ONLINE HIGHLANDS TEST PASSED" || { echo "ONLINE HIGHLANDS TEST FAILED"; exit 1; }
