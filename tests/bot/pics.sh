#!/usr/bin/env bash
# Batch 7 of the test bot (tests/bot/pics.gd, pics.py): the same pictures in two versions, compared.
#   tests/bot/pics.sh --old <commit> [--old <commit> ...] [--seed 424242] [--out /tmp/pics]
# Each older version is checked out beside this one (git worktree, with this copy's tests/bot), imported and
# pictured; this version is pictured twice (the second run finds what moves by itself). Then pics.py makes the page,
# comparing each older version with this one. About 8 minutes a run under xvfb.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
SEED=424242
OUT=/tmp/pics
OLD=()
while [ $# -gt 0 ]; do
  case "$1" in
    --old) OLD+=("$2"); shift ;;
    --seed) SEED="$2"; shift ;;
    --out) OUT="$2"; shift ;;
  esac
  shift
done
shoot() {   # shoot <project dir> <out dir>
  mkdir -p "$2"
  (cd "$1" && xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 60 \
    -s tests/bot/play.gd -- pics seed="$SEED" out="$2" > "$2/out.log" 2>&1)
  printf '%-40s %s\n' "$2" "$(grep -E '^BOT (PASSED|FAILED)' "$2/out.log" | tail -1)"
}
num() { grep -oE 'NUMBER := [0-9]+' "$1/scripts/version.gd" | grep -oE '[0-9]+'; }
NEW=$(num .)
shoot "$PWD" "$OUT/v$NEW"
shoot "$PWD" "$OUT/v${NEW}_again"
PAIRS=()
for c in "${OLD[@]}"; do
  W="$OUT/tree_$c"
  [ -d "$W" ] || git worktree add -f "$W" "$c" > /dev/null
  rm -rf "$W/tests/bot" && cp -r tests/bot "$W/tests/bot"
  "$GODOT" --headless --path "$W" --import > /dev/null 2>&1
  N=$(num "$W")
  shoot "$W" "$OUT/v$N"
  PAIRS+=(--pair "Version $N" "$OUT/v$N" "Version $NEW" "$OUT/v$NEW")
done
python3 tests/bot/pics.py "${PAIRS[@]}" --noise "$OUT/v$NEW" "$OUT/v${NEW}_again" --review "$OUT/review.json" --out "$OUT/pics.html"
# (Claude looks at every changed picture, writes review.json in $OUT, and runs pics.py again.)
