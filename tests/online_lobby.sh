#!/bin/bash
# Two copies of the game on this computer play online the way two people would: from the title, through the lobby and the
# code, into the Highlands and out again (tests/online_lobby.gd).
#   tests/online_lobby.sh /path/to/godot [shots] [seconds=20]
# OUT (default /tmp/online_lobby) keeps what each said and the pictures; HOST_SAVES and JOIN_SAVES are folders of saved
# games to start from (they are copied, never written to). "shots" opens windows (under xvfb-run where there is no screen).
GODOT="$1"; shift
OUT="${OUT:-/tmp/online_lobby}"
PORT="${PORT:-24621}"
LIMIT="${LIMIT:-280}"
mkdir -p "$OUT/host_saves" "$OUT/join_saves" "$OUT/host_data" "$OUT/join_data"      # (each its own data folder: the last code typed is kept there)
if [ -f "$OUT/code.txt" ]; then : > "$OUT/code.old"; mv -f "$OUT/code.txt" "$OUT/code.old"; fi
if [ -n "$HOST_SAVES" ]; then cp -r "$HOST_SAVES/." "$OUT/host_saves/"; fi
if [ -n "$JOIN_SAVES" ]; then cp -r "$JOIN_SAVES/." "$OUT/join_saves/"; fi
cd "$(dirname "$0")/.."
HEAD=(--headless); RUN=()
for a in "$@"; do
  if [ "$a" = "shots" ]; then HEAD=(--rendering-driver opengl3); if [ -z "$DISPLAY" ]; then RUN=(xvfb-run -a -s "-screen 0 1280x720x24"); fi; fi
done
XDG_DATA_HOME="$OUT/host_data" "${RUN[@]}" timeout -k 3 $LIMIT "$GODOT" "${HEAD[@]}" --path . -s tests/online_lobby.gd -- net=host out="$OUT" saves="$OUT/host_saves" port=$PORT dump="$OUT/host.txt" "$@" > "$OUT/host.log" 2>&1 &
H=$!
XDG_DATA_HOME="$OUT/join_data" "${RUN[@]}" timeout -k 3 $LIMIT "$GODOT" "${HEAD[@]}" --path . -s tests/online_lobby.gd -- net=join out="$OUT" saves="$OUT/join_saves" port=$PORT dump="$OUT/join.txt" "$@" > "$OUT/join.log" 2>&1 &
J=$!
wait $H; HC=$?
wait $J; JC=$?
grep -h "^FAIL\|^\[\|SCRIPT ERROR\|Parse Error" -A2 "$OUT/host.log" "$OUT/join.log" | head -40
if grep -q "SCRIPT ERROR\|Parse Error" "$OUT/host.log" "$OUT/join.log"; then BAD=1; else BAD=0; fi
if [ $HC -eq 0 ] && [ $JC -eq 0 ] && [ $BAD -eq 0 ]; then echo "ONLINE LOBBY TEST PASSED"; else echo "ONLINE LOBBY TEST FAILED (host $HC, join $JC)"; exit 1; fi
