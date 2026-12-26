#!/bin/bash
# api_month.sh [--jobs 5] [--budget 70] [--seeds "424242 777001"] [--bosses "rc wy"] [--metals "tin copper bronze"]
#              [--kinds "Sabre Maul Shortbow Crook"] [--dry]
# The monthly AI playtest on Darren's API credits (26 Dec 2026): every boss x metal x weapon x world, played by Sonnet
# (api_play.py, --window 30), several side by side. Each fight in full armour of the weapon's metal and 3 potions.
# One ledger (/tmp/ai/api_ledger.json) for all, so --budget is the whole run's limit: a fight not yet started when it
# is spent is skipped. A fight's game is stopped when its player stops. Results: /tmp/ai/<boss>_<metal>_<kind>_<seed>/.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
JOBS=5; BUDGET=70; SEEDS="424242 777001"; BOSSES="rc wy"; METALS="tin copper bronze"; KINDS="Sabre Maul Shortbow Crook"; DRY=""
while [ $# -gt 0 ]; do
	case "$1" in
		--jobs) JOBS="$2"; shift ;; --budget) BUDGET="$2"; shift ;; --seeds) SEEDS="$2"; shift ;;
		--bosses) BOSSES="$2"; shift ;; --metals) METALS="$2"; shift ;; --kinds) KINDS="$2"; shift ;; --dry) DRY="--dry" ;;
	esac
	shift
done
one() {   # one NAME BOSS "WEAPON" METAL SEED
	local N=$1 B=$2 W=$3 M=$4 S=$5 D=/tmp/ai/$1
	if [ -f "$D/api_summary.json" ] && grep -q '"ALL DONE"' "$D/api_summary.json"; then echo "skip $N (done)"; return; fi
	spent=$(python3 -c "import json;print(json.load(open('/tmp/ai/api_ledger.json'))['spent'])" 2>/dev/null || echo 0)
	if python3 -c "import sys;sys.exit(0 if float('$spent')>=float('$BUDGET') else 1)"; then echo "skip $N (budget spent)"; return; fi
	local SCRIPT=api_run.sh; [ "$B" = wy ] && SCRIPT=api_wyrm.sh
	SEED=$S timeout 3600 "$HERE/$SCRIPT" "$N" "$W" "$M" --budget "$BUDGET" --window 30 $DRY > /tmp/ai/$N.run.log 2>&1
	pkill -f -- "out=$D" 2>/dev/null
	echo "$N: $(python3 -c "import json;s=json.load(open('$D/api_summary.json'));f=s['fights'][0] if s['fights'] else {};print(s['stopped'],f.get('end',''),'\$%s'%f.get('usd',0),'%ss'%f.get('wall_s',0))" 2>/dev/null)"
}
export -f one; export HERE BUDGET DRY
mkdir -p /tmp/ai
for S in $SEEDS; do for B in $BOSSES; do for M in $METALS; do for K in $KINDS; do
	n=$(echo "${B}_${M}_${K}_${S}" | tr 'A-Z' 'a-z')
	w="$(echo ${M:0:1} | tr a-z A-Z)${M:1} $K"
	printf '%s\t%s\t%s\t%s\t%s\n' "$n" "$B" "$w" "$M" "$S"
done; done; done; done | xargs -P "$JOBS" -d '\n' -I{} bash -c 'IFS=$'"'"'\t'"'"' read -r a b c d e <<< "{}"; one "$a" "$b" "$c" "$d" "$e"'
