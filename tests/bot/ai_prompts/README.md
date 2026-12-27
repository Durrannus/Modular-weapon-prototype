# The AI player's prompts (24 Dec 2026 overnight test)

`BOT_STYLE=ai AI_DIR=<dir>` makes the bot pause at each moment of a fight and wait for orders (`ai_mind.gd`, `ai_step.sh`).
A small model plays it: `mkp.sh NAME rc|wy|du DODGE POTWAIT` writes `<dir>/prompt.md` from `head.md` and the fight's body
(Rattlecrown, the Wyrm, a duel); `run.sh NAME -- <env and godot args>` starts the game for it. Both expect `/tmp/ai` and a
copy of the game at `/tmp/d155b`: change those two paths to run elsewhere. `G.txt` (the gear spread) and `WF.txt` (gear and
the Wyrm) are the lab sets agreed for version 158.
