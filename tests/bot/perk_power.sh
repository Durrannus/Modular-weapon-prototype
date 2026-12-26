#!/usr/bin/env bash
# THE ROLE TREES' STRENGTH (overnight 24 December 2026; Darren's rule, 23 December: perks are small bonuses, never one-blow
# kills late on; a whole tree about 10% stronger in an ordinary fight, whichever tree; all damage perks together never
# over 20%, Execution apart). Each line of PLANS is a set of perks fought with in tests/bot/duels.gd (every weapon kind,
# packs of three of each enemy kind), against the same with none; then tests/bot/perk_power.py puts them side by side.
#   tests/bot/perk_power.sh [--plans early|whole|crit|mix|all] [--seed 424242] [--out /tmp/perk_power] [--jobs 3]
# ONLY="none|crit_none" runs just those plans. A plan is name|perks|metal|crit (crit 1.0 = every blow crits, BOT_CRIT). Perks as BOT_PERKS takes them
# (tests/bot/perk_watch.gd). Ids the game does not know yet are said in the log and left out.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
SEED=424242
OUT=/tmp/perk_power
WHICH=all
JOBS=3
while [ $# -gt 0 ]; do
  case "$1" in
    --plans) WHICH="$2"; shift ;;
    --seed) SEED="$2"; shift ;;
    --out) OUT="$2"; shift ;;
    --jobs) JOBS="$2"; shift ;;
  esac
  shift
done
EARLY=(
  "none||copper|"
  "striker_early|tree:striker:3|copper|"
  "warden_early|tree:warden:3|copper|"
  "mender_early|tree:mender:3|copper|"
  "delver_early|tree:delver:3|copper|"
)
WHOLE=(
  "none_bronze||bronze|"
  "striker_whole|tree:striker|bronze|"
  "warden_whole|tree:warden|bronze|"
  "mender_whole|tree:mender|bronze|"
  "delver_whole|tree:delver|bronze|"
)
CRIT=(
  "crit_none||bronze|1.0"
  "crit_striker|tree:striker|bronze|1.0"
)
MIX=(                       # level 15: one whole tree and seven of another (BOT_ORE and BOT_MEMORY from outside for the Delver)
  "delver_whole|tree:delver|bronze|"
  "striker_warden|tree:striker,tree:warden:7|bronze|"
  "striker_mender|tree:striker,tree:mender:7|bronze|"
  "warden_mender|tree:warden,tree:mender:7|bronze|"
  "delver_striker|tree:delver,tree:striker:7|bronze|"
)
case "$WHICH" in
  mix) PLANS=("${MIX[@]}") ;;
  early) PLANS=("${EARLY[@]}") ;;
  whole) PLANS=("${WHOLE[@]}") ;;
  crit) PLANS=("${CRIT[@]}") ;;
  *) PLANS=("${EARLY[@]}" "${WHOLE[@]}" "${CRIT[@]}") ;;
esac
mkdir -p "$OUT"
run_one() {
  IFS='|' read -r name perks metal crit <<< "$1"
  mkdir -p "$OUT/$name"
  env ${perks:+BOT_PERKS=$perks} ${crit:+BOT_CRIT=$crit} DUEL_METALS="$metal" DUEL_PACK="${DUEL_PACK:-3}" \
    DUEL_RUNS="${DUEL_RUNS:-2}" BOT_ARMOUR="${BOT_ARMOUR:-$metal}" \
    timeout 7200 "$GODOT" --headless --path . --fixed-fps 60 -s tests/bot/play.gd -- duels seed="$SEED" \
    out="$OUT/$name" ${FOES:+foes=$FOES} > "$OUT/$name/out.log" 2>&1
  printf '%-16s %s\n' "$name" "$(grep -E '^BOT (PASSED|FAILED)' "$OUT/$name/out.log" | tail -1)"
}
running=0
for plan in "${PLANS[@]}"; do
  if [ -n "${ONLY:-}" ] && ! [[ "${plan%%|*}" =~ ^(${ONLY})$ ]]; then continue; fi
  run_one "$plan" &
  running=$((running + 1))
  if [ "$running" -ge "$JOBS" ]; then wait -n; running=$((running - 1)); fi
done
wait
python3 tests/bot/perk_power.py "$OUT"
