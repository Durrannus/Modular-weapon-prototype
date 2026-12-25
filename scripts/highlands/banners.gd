extends RefCounted
## THE ROLE TREES OPEN WHEN THE SMITH HAS HIS JOURNAL (Darren, 25 December 2026: "only unlock when you retrieve the
## smiths journal from the watchtower table, giving it a purpose. The banners could hand in the forge room"). The
## keeper's journal lies on the desk of the ruined Watchpost once his ghost has shown it (watchpost.gd); with it in his
## hands the smith hangs the trees' banners in the forge room, for the whole squad and for good in that world.
##
## WAITING BEHIND THE LAB'S SWITCH (`ON`, 0 for now: the trees are open from the start, as ever) until the banners are
## drawn and Darren has seen them.
##
## Until he has it: points are earned and kept, perks a character already has go on working, and nothing is learnt or
## forgotten (levels.gd learn(), forget()). Nobody may ever be locked out: a land without the Watchpost or the smith, and
## the old door (forge_room.gd ON 0: nowhere to hang them), have the trees open.
##
## It is read from the world alone, the journal's own state, so it is the same on two computers and nothing new is saved.
##
## The Overseer's (Claude's): everything but Darren's words above. Claude's too: the words; that the goal names it only
## where it would say no more than "Find a way into the Scrapyard".

const ForgeRoom := preload("res://scripts/highlands/forge_room.gd")

static var ON := 0.0                 # the lab's switch

const HUNG := "The smith has hung his banners in the forge room: the role trees are open"

var levels                           # levels.gd
var was_shut := false                # looks only: the smith had no journal yet on the last tick ...
var news := false                    # ... and now he has: the line about it, once he has said his


func _init(levels_) -> void:
	levels = levels_


func _post():
	var game = levels.game
	return game.watchpost if game != null and "watchpost" in game else null


func _smith() -> bool:
	var game = levels.game
	return game != null and "folk" in game and game.folk != null and game.folk.smith != null


## Does this world wait for the journal at all?
func asked() -> bool:
	return ON > 0.0 and ForgeRoom.wanted() and _post() != null and _post().ok() and _smith()


## Are the trees still shut here?
func shut() -> bool:
	return asked() and str(_post().journal) != "given"


## Do the banners hang in the forge room?
func hang() -> bool:
	return asked() and not shut()


## Why nothing can be learnt yet, for the forge's screen. "" when it can.
func why() -> String:
	if not shut():
		return ""
	match str(_post().journal):
		"taken":
			return "Bring the smith the journal you found. He will open the role trees."
		"desk":
			return "The smith needs his journal first. It lies on the desk in the old watchtower."
	return "The smith needs his journal first. Look in the old watchtower, after dark."


## The goal's words, while somebody has a point they cannot spend. "" when there is nothing to say.
func aim() -> String:
	if not shut() or not range(levels.players.size()).any(func(i): return levels.points(i) > 0):
		return ""
	match str(_post().journal):
		"taken":
			return "Bring the smith his journal."
		"desk":
			return "Take the journal from the watchtower's desk."
	return "Search the old watchtower after dark."


## The same for the list of quests.
func quest() -> Dictionary:
	return {"id": "banners", "name": "The Smith's Journal", "text": aim() + " He can open the role trees."} if aim() != "" else {}


func tick() -> void:
	if was_shut and hang():
		news = true
	was_shut = shut()
	if not news:
		return
	var game = levels.game
	if game.ui != null and game.ui.busy() or game.folk.smith_queue.has("smith_journal"):
		return                           # (his own words first)
	news = false
	if levels.loot != null:
		levels.loot.say(HUNG, 6.0)
