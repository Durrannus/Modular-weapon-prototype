#!/bin/bash
# api_wyrm.sh NAME "WEAPON NAME" ARMOUR [api_play.py args...]
#   e.g.  tests/bot/ai_prompts/api_wyrm.sh wy_bronze_maul "Bronze Maul" bronze --budget 5 --window 30
# The Shale Wyrm (tests/bot/wyrm_duel.gd, fair: no health topped up), played by the Claude API (api_play.py).
# Writes /tmp/ai/NAME/prompt.md (api_head.md + wy_body.md), starts the fight in the background (BOT_STYLE=ai), then
# plays it in the foreground. The fight's numbers land in /tmp/ai/NAME/wyrm.json.
# Env: SEED (424242), FIGHTS (fights in a row, 1), POTIONS (3), GODOT (godot), DODGE (8), POTWAIT (30).
set -u
N=$1; W=$2; A=$3; shift 3
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
D=/tmp/ai/$N
mkdir -p "$D"; rm -f "$D/all_done"
sed "s#{DODGE}#${DODGE:-8}#g; s#{POTWAIT}#${POTWAIT:-30}#g" "$HERE/api_head.md" > "$D/prompt.md"
cat "$HERE/wy_body.md" >> "$D/prompt.md"
cd "$ROOT"
setsid nohup bash -c "env BOT_STYLE=ai AI_DIR=$D ${GODOT:-godot} --headless --path . --fixed-fps 60 -s tests/bot/wyrm_duel.gd -- seed=${SEED:-424242} 'names=$W' armour=$A each=${FIGHTS:-1} potions=${POTIONS:-3} fair out=$D/wyrm.json > $D/out.log 2>&1; touch $D/all_done" >/dev/null 2>&1 &
python3 "$HERE/api_play.py" --dir "$D" --prompt "$D/prompt.md" "$@"
grep -E '^(in |MIDDLE|[A-Z][a-z]+ [A-Z])' "$D/out.log" | tail -6
