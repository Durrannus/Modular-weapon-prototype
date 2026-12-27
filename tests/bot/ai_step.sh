#!/bin/bash
# The AI player's side (tests/bot/ai_mind.gd). BASE is the run's AI_DIR; each fight of the run is BASE/fight_<n>.
#   ai_step.sh BASE            print the newest moment (waits for the first)
#   ai_step.sh BASE 'ORDERS'   give orders for the newest moment, then wait for and print the next one
# When a fight ends it prints "END: ..." and, if another fight follows, "NEXT FIGHT" and its first moment.
# When the whole run is over it prints "ALL DONE".
B="$1"
cur() { ls -d "$B"/fight_* 2>/dev/null | sed 's/.*fight_//' | sort -n | tail -1; }
latest() { ls "$1"/state_*.txt 2>/dev/null | sed 's/.*state_\([0-9]*\)\.txt/\1/' | sort -n | tail -1; }
f=$(cur)
if [ -n "$2" ] && [ -n "$f" ]; then
	D="$B/fight_$f"; n=$(latest "$D")
	if [ -n "$n" ] && [ ! -f "$D/end.txt" ]; then
		printf '%s' "$2" > "$D/orders_$n.json.tmp" && mv "$D/orders_$n.json.tmp" "$D/orders_$n.json"
	fi
fi
told=""
for i in $(seq 1 3000); do
	f=$(cur)
	if [ -n "$f" ]; then
		D="$B/fight_$f"
		if [ -f "$D/end.txt" ]; then
			if [ "$told" != "$f" ] && [ ! -f "$D/told" ]; then cat "$D/end.txt"; touch "$D/told"; told="$f"; fi
			if [ -f "$B/all_done" ]; then echo "ALL DONE"; exit 0; fi
		else
			m=$(latest "$D")
			if [ -n "$m" ] && [ ! -f "$D/orders_$m.json" ]; then
				[ -n "$told" ] && echo "NEXT FIGHT"
				cat "$D/state_$m.txt"; exit 0
			fi
		fi
	fi
	if [ -f "$B/all_done" ]; then echo "ALL DONE"; exit 0; fi
	sleep 0.2
done
echo "the game is not answering"
