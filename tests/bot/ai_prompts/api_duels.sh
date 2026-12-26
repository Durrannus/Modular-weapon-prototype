#!/bin/bash
# api_duels.sh NAME "WEAPON NAME[,WEAPON NAME...]" [api_play.py args...]
#   e.g.  tests/bot/ai_prompts/api_duels.sh du_tin_sabre "Tin Broadsword" --model claude-haiku-5-5 --no-fallback --budget 5
# The small fights (tests/bot/duels.gd: every Highlands enemy alone, no armour, a new character), played by the
# Claude API (api_play.py) instead of the bot. Writes /tmp/ai/NAME/prompt.md (api_head.md + du_body.md).
# Env: SEED (424242), FOES (all of duels.gd's FOES; e.g. hound,slinger_elite), RUNS (1 a pairing), PACK (1; 3 = a pack
# of three), POTIONS (3), ARMOUR (none; tin, copper, bronze), GODOT (godot), DODGE (8), POTWAIT (30).
set -u
N=$1; W=$2; shift 2
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
D=/tmp/ai/$N
mkdir -p "$D"; rm -f "$D/all_done"
sed "s#{DODGE}#${DODGE:-8}#g; s#{POTWAIT}#${POTWAIT:-30}#g; s#You are playing a boss fight#You are playing fights#" "$HERE/api_head.md" > "$D/prompt.md"
cat "$HERE/du_body.md" >> "$D/prompt.md"
cd "$ROOT"
ARM=""; [ -n "${ARMOUR:-}" ] && ARM="BOT_ARMOUR=$ARMOUR"
setsid nohup bash -c "env BOT_STYLE=ai AI_DIR=$D DUEL_NAMES='$W' DUEL_RUNS=${RUNS:-1} DUEL_PACK=${PACK:-1} BOT_POTIONS=${POTIONS:-3} $ARM ${GODOT:-godot} --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- duels seed=${SEED:-424242} out=$D ${FOES:+foes=$FOES} > $D/out.log 2>&1; touch $D/all_done" >/dev/null 2>&1 &
python3 "$HERE/api_play.py" --dir "$D" --prompt "$D/prompt.md" "$@"
grep -E '^BOT ' "$D/out.log" | grep -iE 'duel|won|fell|PASSED|FAILED' | tail -20
