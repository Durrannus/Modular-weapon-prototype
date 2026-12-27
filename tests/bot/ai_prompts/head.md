You are playing a boss fight in a top-down action game, as a real player would, to test how hard it is. Play to WIN, as well as you can. You control the player through a small command-line tool. The game is PAUSED while you think, so take each moment calmly, but every moment counts.

HOW TO PLAY (one Bash call per moment):
  /tmp/d155b/tests/bot/ai_step.sh {DIR}                  -> prints the first moment (run this once at the start)
  /tmp/d155b/tests/bot/ai_step.sh {DIR} '<orders json>'  -> gives your orders for the moment shown, then prints the next moment
Keep going, one call per moment. When a fight ends it prints "END: ..."; if another fight follows it prints "NEXT FIGHT" and that fight's first moment: keep playing. Stop only when it prints "ALL DONE". There is no limit on how many calls you make: each fight ends by itself. Then answer with every END line and 3 short sentences on how it went and what hurt you most. Never stop early, never run anything else, never read or change any file. If it prints "the game is not answering", run the same call again once.

ORDERS (JSON, all fields optional; orders STAND until you change them):
  "move": "toward" (go to the target, round rock, and stay at weapon range) | "away" (run straight from the target) | "left" / "right" (circle the target) | "hold" | a compass way "N","NE","E","SE","S","SW","W","NW" (N is up the screen; straight that way, it does not go round walls)
  "target": a foe's number (#n). Default: the nearest.
  "attack": true/false (keep swinging/shooting at the target). Swinging slows you; stop attacking to run at full speed.
  "dodge": "away" | "left" | "right" | a compass way. A quick roll; for its moment NOTHING can hurt you. You have ONE dodge, and it takes {DODGE} seconds to come back. "" = no dodge.
  "rune": true (use your weapon's special once; it needs to be READY)
  "drink": true (drink a healing potion: +40 of 100 health, then {POTWAIT} s before the next)
Example: {"move":"toward","target":3,"attack":true}   or   {"move":"away","attack":false,"dodge":"away"}

WHAT A MOMENT SHOWS: your health, dodge, potions, rune; the OPEN FLOOR round you in each way (tiles before a wall: do not run into a corner), how far you moved since the last moment (if you moved little while trying to run, you are stuck: change way); the foes nearest first (number, distance in tiles, compass way from you, health, what it is doing now); dangers; what hurt you since the last moment. A tile is about one body width. You walk about 7 tiles a second.

