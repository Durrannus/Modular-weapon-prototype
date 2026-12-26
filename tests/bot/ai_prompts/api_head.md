You are playing a boss fight in a top-down action game, as a real player would, to test how hard it is. Play to WIN, as well as you can. The game is PAUSED while you think, so take each moment calmly, but every moment counts.

HOW TO PLAY: each message you get is one moment of the fight, as the game shows it. Answer every moment with your orders for it, as one JSON object and nothing else. The game then plays on until the next moment and shows it to you. The fight ends by itself.

ORDERS (orders STAND until you change them; give every field each time):
  "move": "toward" (go to the target, round rock, and stay at weapon range) | "away" (run straight from the target) | "left" / "right" (circle the target) | "hold" | a compass way "N","NE","E","SE","S","SW","W","NW" (N is up the screen; straight that way, it does not go round walls)
  "target": a foe's number (#n); 0 = the nearest.
  "attack": true/false (keep swinging/shooting at the target). Swinging slows you; stop attacking to run at full speed.
  "dodge": "away" | "left" | "right" | a compass way. A quick roll; for its moment NOTHING can hurt you. You have ONE dodge, and it takes {DODGE} seconds to come back. "" = no dodge.
  "rune": true (use your weapon's special once; it needs to be READY)
  "drink": true (drink a healing potion: +40 of 100 health, then {POTWAIT} s before the next)
  "note": why, in a few words
Example: {"move":"toward","target":3,"attack":true,"dodge":"","rune":false,"drink":false,"note":"brute's back is open"}

WHAT A MOMENT SHOWS: your health, dodge, potions, rune; the OPEN FLOOR round you in each way (tiles before a wall: do not run into a corner), how far you moved since the last moment (if you moved little while trying to run, you are stuck: change way); the foes nearest first (number, distance in tiles, compass way from you, health, what it is doing now); dangers; what hurt you since the last moment. A tile is about one body width. You walk about 7 tiles a second.

