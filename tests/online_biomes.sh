#!/bin/bash
# A biome laid while two play, one computer much slower than the other; then the same world again from its save half way and at
# the end (tests/online_biomes.gd).
#   tests/online_biomes.sh /path/to/godot
GODOT="$1"
OUT="${OUT:-/tmp/online_biomes}"
mkdir -p "$OUT"
cd "$(dirname "$0")/.."
export TEST=online_biomes
BAD=0
ground() { grep "forest's ground as $1" "$OUT/$2.txt" | sed 's/.*: //' | sort -u; }
one() {
  local name="$1"; shift
  OUT="$OUT/$name" tests/online_highlands.sh "$GODOT" minutes=30 "$@" > "$OUT/$name.txt" || BAD=1
  grep "FAIL\|ready\|ground\|checksums\|did:\|PASSED\|ERROR\|FIRST" "$OUT/$name.txt" | sed "s/^/$name: /"
  for when in laid left; do
    [ "$(ground "$when" "$name" | wc -l)" = 1 ] || { echo "$name: FAIL: not the same ground on both as $when"; BAD=1; }
  done
}
one fresh join:dawdle=10 join:slow=6 mid="$OUT/mid.json" end="$OUT/end.json"
PORT=24612 one half world="$OUT/mid.json" host:dawdle=6
PORT=24613 one after world="$OUT/end.json" there join:slow=6
[ "$(ground laid fresh)" = "$(ground laid half)" ] || { echo "FAIL: not the same ground every time"; BAD=1; }
[ "$(ground left fresh)" = "$(ground laid after)" ] || { echo "FAIL: the ground as it was left did not come back"; BAD=1; }
[ $BAD = 0 ] && echo "ONLINE BIOMES TEST PASSED" || { echo "ONLINE BIOMES TEST FAILED"; exit 1; }
