# The AI player's prompts (24 Dec 2026 overnight test)

`BOT_STYLE=ai AI_DIR=<dir>` makes the bot pause at each moment of a fight and wait for orders (`ai_mind.gd`, `ai_step.sh`).
A small model plays it: `mkp.sh NAME rc|wy|du DODGE POTWAIT` writes `<dir>/prompt.md` from `head.md` and the fight's body
(Rattlecrown, the Wyrm, a duel); `run.sh NAME -- <env and godot args>` starts the game for it. Both expect `/tmp/ai` and a
copy of the game at `/tmp/d155b`: change those two paths to run elsewhere. `G.txt` (the gear spread) and `WF.txt` (gear and
the Wyrm) are the lab sets agreed for version 158.

## On the Claude API (26 December 2026, Darren's monthly API credits)
`api_run.sh NAME "WEAPON" ARMOUR [--budget 5] [--effort medium] [--dry]` plays Rattlecrown with the Claude API answering
each moment (`api_play.py`, Sonnet 5.6 by default) instead of a subagent; `api_head.md` is `head.md` without the shell tool.
The key is read from `GAME_TEST_API_KEY` only (never `ANTHROPIC_API_KEY`, never printed). Every reply's cost is worked out
from its usage figures; the total is kept in `/tmp/ai/api_ledger.json` and the run stops once it reaches `--budget`.
Per fight: `/tmp/ai/NAME/api_summary.json` (calls, dollars, seconds, tokens) and `api_log.jsonl` (each reply).
`--dry` answers "toward, attack" without the API, to check the plumbing for nothing.

## Cost (trial, 26 Dec 2026, v164, Rattlecrown, Bronze Maul, bronze armour, Sonnet 5.6 at effort medium)
Keeping the whole fight in the conversation re-reads it every moment, so the cost grows with the square of the
fight's length: $2.75 for 268 moments. `--window 30` (a fresh conversation every 30 moments, the last 3 carried over
as text) plays the same and costs $1.23 for 266 moments, about $0.0045 a moment. Use `--window 30` for long runs.
Haiku 5.5 needs `--no-fallback` (no server-side refusal fallback for it).

## The monthly run (26 December 2026, version 166)
`api_month.sh [--jobs 5] [--budget 70] [--seeds ...] [--bosses "rc wy"] [--metals ...] [--kinds ...] [--dry]` plays every
boss x metal x weapon x world (Sonnet, `--window 30`, full armour of the weapon's metal, 3 potions), several side by side
on one ledger; a fight already ALL DONE is skipped, so it can be run again to fill gaps. `api_wyrm.sh` is the Shale Wyrm
(`wyrm_duel.gd`, fair); `api_duels.sh` the small fights (`duels.gd`: `DUEL_NAMES`, `FOES`, `PACK`, `ARMOUR` none/tin/...).
Costs measured: Rattlecrown about $1.36 a fight, the Wyrm about $0.40, Haiku small fights about $0.003. About 7 GB for
five games at once, 1.7 GB each.
