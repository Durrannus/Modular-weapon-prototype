#!/usr/bin/env bash
# Batch 15 of the test bot: OLDER SAVED WORLDS. Each older version is checked out beside this one (git worktree), and
# ITS OWN bot makes a character and a world there, mines, fells and saves (play.gd walk_only). Then this version's bot
# opens those saves (play.gd oldsave=), plays on, saves and opens them again. Then the rundown.
#   tests/bot/oldworlds.sh --old <commit> [--old <commit> ...] [--seed 424242] [--out /tmp/oldworlds]
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
SEED=424242
OUT=/tmp/oldworlds
OLD=()
while [ $# -gt 0 ]; do
  case "$1" in
    --old) OLD+=("$2"); shift ;;
    --seed) SEED="$2"; shift ;;
    --out) OUT="$2"; shift ;;
  esac
  shift
done
mkdir -p "$OUT"
num() { grep -oE 'NUMBER := [0-9]+' "$1/scripts/version.gd" | grep -oE '[0-9]+'; }
NEW=$(num .)
dirs=()
status=0
for c in "${OLD[@]}"; do
  W="$OUT/tree_$c"
  [ -d "$W" ] || git worktree add -f "$W" "$c" > /dev/null 2>&1
  "$GODOT" --headless --path "$W" --import > /dev/null 2>&1
  N=$(num "$W")
  M="$OUT/made_v$N"
  mkdir -p "$M"
  # MAKE_PERKS="punish,sharp,..." (perks of that version's trees): the older character learns them, with this copy's bot
  # (which can give perks); then the new version is asked whether they all came back (OLD_PERKS, play.gd _old_perks).
  if [ -n "${MAKE_PERKS:-}" ]; then cp -r tests/bot/. "$W/tests/bot/"; fi
  (cd "$W" && env ${MAKE_PERKS:+BOT_PERKS=$MAKE_PERKS} "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- walk_only seed="$SEED" out="$M" > "$M/out.log" 2>&1)
  printf '%-34s %s\n' "made in version $N" "$(grep -E '^BOT (PASSED|FAILED)' "$M/out.log" | tail -1)"
  D="$OUT/opened_v$N"
  mkdir -p "$D"
  env -u BOT_PERKS ${MAKE_PERKS:+OLD_PERKS=$(echo "$MAKE_PERKS" | tr ',' '\n' | grep -c .)} "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- oldsave="$M/saves" oldname="$N" seed="$SEED" out="$D" > "$D/out.log" 2>&1 || status=1
  printf '%-34s %s\n' "version $N's world opened in $NEW" "$(grep -E '^BOT (PASSED|FAILED)' "$D/out.log" | tail -1)"
  dirs+=("$D")
done
python3 tests/bot/rundown.py "${dirs[@]}" --out "$OUT/rundown.html" --title "Test bot: worlds saved by older versions, opened in version $NEW"
exit $status
