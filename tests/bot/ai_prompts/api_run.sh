#!/bin/bash
# api_run.sh NAME "WEAPON NAME" ARMOUR [api_play.py args...]
#   e.g.  tests/bot/ai_prompts/api_run.sh rc_bronze_maul "Bronze Maul" bronze --budget 5
# Rattlecrown, played by the Claude API (api_play.py) instead of a subagent. Writes /tmp/ai/NAME/prompt.md
# (api_head.md + rc_body.md), starts the game in the background (BOT_STYLE=ai), then plays it in the foreground.
# Env: SEED (424242), FIGHTS (fair fights in a row, 1), POTIONS (3), GODOT (godot), DODGE (8), POTWAIT (30).
# Weapon names are debug.gd test_weapons' (e.g. "Bronze Sabre", "Bronze Maul", "Bronze Shortbow", "Copper Maul").
set -u
N=$1; W=$2; A=$3; shift 3
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
D=/tmp/ai/$N
mkdir -p "$D"; rm -f "$D/all_done"
sed "s#{DODGE}#${DODGE:-8}#g; s#{POTWAIT}#${POTWAIT:-30}#g" "$HERE/api_head.md" > "$D/prompt.md"
sed "s#{P3}#75%#; s#{P4}#50%#; s#{RED}#, where everything he does hurts half as much again#" "$HERE/rc_body.md" >> "$D/prompt.md"
cd "$ROOT"
setsid nohup bash -c "env BOT_STYLE=ai AI_DIR=$D BOT_ARMOUR=$A BOT_POTIONS=${POTIONS:-3} ${GODOT:-godot} --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- seed=${SEED:-424242} out=$D sim all_weapons 'names=$W' fair=${FIGHTS:-1} topped=0 > $D/out.log 2>&1; touch $D/all_done" >/dev/null 2>&1 &
python3 "$HERE/api_play.py" --dir "$D" --prompt "$D/prompt.md" "$@"
grep -E '^BOT ' "$D/out.log" | grep -E 'fell|won|beat|phase .* at|armour|weapon:' | tail -12
