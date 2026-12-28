extends RefCounted
## THE SMITH TELLS OF THE SMOKE (for the version after 169). Darren, 28 December 2026: "Day one map is blank and it marks
## locations as you find them or if a npc marks it, and pips smoke is there at beginning so that's marked after being told
## about it".
##
## In a new world, once everybody has put the arrival card away, the smith speaks by himself, in the speech box: see that
## smoke? From then on the Roost's smoke is on both maps, and it is the goal. The smoke that stands over the land itself
## was there all along. Somebody who finds the Roost first has found it, and he says nothing.
##
## Once a world: `told` is saved with it. A world that has been played before this counts as told, so nobody loses the
## mark; so does a land with no Roost or no smith, and a game begun without its arrival (`welcome` off: the checks, the bot).
## The rules here are worked out from the game alone, the same on two computers, and he speaks to both.
##
## His words are Claude's, approved by Darren (28 December: "Yeh that's good voice it"): scripts/voice.gd "smith_smoke".
## Claude's: that he speaks by himself rather than waits to be asked, the pause before, that there is no goal until then,
## and the line that says the map has it.

const Net := preload("res://scripts/net/net.gd")
const Voice := preload("res://scripts/voice.gd")

const LINE := "smith_smoke"          # what he says (voice.gd)
const MARKED := "The smoke is marked on your map"
const PAUSE := 0.8                   # seconds with nothing in the way before he speaks

var folk                             # folk.gd
var told := true
var quiet := 0.0                     # seconds he has waited with nothing in the way


func _init(folk_) -> void:
	folk = folk_


## A world nobody has played: he has it still to say.
func begin() -> void:
	var game = folk.game
	told = not (game != null and "welcome" in game and game.welcome)


## Is he still to speak of it? Until then the smoke is on no map and is nobody's goal.
func waits() -> bool:
	return not told and int(folk.pip) == 0 and folk.has_roost() and folk.smith != null and not folk.found.has("roost")


## Once a tick.
func tick(delta: float) -> void:
	if not waits() or not _free():
		quiet = 0.0
		return
	quiet += delta
	if quiet < PAUSE:
		return
	quiet = 0.0
	var game = folk.game
	game.ui.say(folk.SMITH_NAME, folk.SMITH_FACE, [Voice.text(LINE)], func():
		told = true                  # (at the end of it: whoever leaves in the middle hears him again)
		game._swallow_presses()
		folk.loot.say(MARKED)
		game.save_now(), [LINE])


## Can everybody hear him now: nothing else being said, no screen open, nobody down, held or in a fight?
func _free() -> bool:
	var game = folk.game
	if game == null or game.ui == null or game.ui.busy() or (not Net.online() and Net.screen_up(game.get_tree())):
		return false
	for i in folk.players.size():
		var p = folk.players[i]
		if not is_instance_valid(p) or p.input.menu or p.is_down or p.frozen or game.fight_near(i) or game.is_forging(i) or game.room.holds(i):
			return false
	return true


func data() -> bool:
	return told or not waits()


## `d`: what a played world has saved of folk.gd's, or null.
func set_data(d) -> void:
	told = bool(d["smoke_told"]) if d is Dictionary and d.get("smoke_told") is bool else true
