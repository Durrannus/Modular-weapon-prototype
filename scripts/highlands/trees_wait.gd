extends RefCounted
## THE ROLE TREES WAIT FOR THE SMITH'S JOURNAL (Darren, 25 December 2026: "only unlock when you retrieve the smiths journal
## from the watchtower table, giving it a purpose"; 26 December: "Yes still need journal", "Just have the trees in the
## menu at forge door"). The keeper's journal lies in the ruined Watchpost (watchpost.gd); with it in his hands the smith
## opens the trees on the forge's menu, for the whole squad and for good in that world.
##
## THE BANNERS he first asked for with it wait for proper art ("Don't want banners in until proper art is made for them"):
## nothing here or in the forge room speaks of them.
##
## Until the smith has it: points are earned and kept, perks a character already has go on working, and nothing is learnt
## or forgotten (levels.gd learn(), forget()). Nobody may ever be locked out: a land without the Watchpost or the smith has
## the trees open. `ON` is the lab's switch; at 0 they are open from the start.
##
## It is read from the world alone, the journal's own state, so it is the same on two computers. What is saved is one mark
## on a character: that it has been told once why its first point waits (version 166). Online each computer finds the quiet
## moment for its own player, and the mark is made on both (`mark_told`), so both would save the same.
##
## The Overseer's (Claude's): everything but Darren's words above. Claude's too: the words; that the goal names it only
## where it would say no more than "Find a way into the Scrapyard".

const Net := preload("res://scripts/net/net.gd")
const Hud := preload("res://scripts/ui/hud.gd")

static var ON := 1.0                 # the lab's switch

const OPENED := "The smith has his journal: the role trees are open at the forge"
const WAITS := "A point to spend. The smith needs his journal first: it lies in the old watchtower"
const WAITS_TAKEN := "A point to spend. Bring the smith his journal first"
const PAUSE := 1.0                   # seconds with nothing in the way before a character is told of its first point

const NET_NAME := "trees_wait"       # what may be asked of both computers (scripts/net/net.gd `act`)
const NET_ACTS := ["mark_told"]

var levels                           # levels.gd
var was_shut := false                # looks only: the smith had no journal yet on the last tick ...
var news := false                    # ... and now he has: the line about it, once he has said his
var told := {}                       # players whose character has been told that its points wait (saved with the character)
var quiet := 0.0                     # seconds the first line has waited with nothing in its way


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
	return ON > 0.0 and _post() != null and _post().ok() and _smith()


## Are the trees still shut here?
func shut() -> bool:
	return asked() and str(_post().journal) != "given"


## Why nothing can be learnt yet, for the forge's screen. "" when it can.
func why() -> String:
	if not shut():
		return ""
	if str(_post().journal) == "taken":
		return "Bring the smith his journal first. He will open the role trees."
	return "The smith needs his journal first. It lies on a lectern in the old watchtower."


## What stands beside "Role trees" on the forge's menu while they are shut (version 166: with the journal in the bag it
## asks for it, as the press does).
func row_words() -> String:
	return "Bring the smith his journal" if str(_post().journal) == "taken" else "The smith needs his journal"


## The goal's words, while somebody has a point they cannot spend. "" when there is nothing to say.
func aim() -> String:
	if not shut() or not range(levels.players.size()).any(func(i): return levels.points(i) > 0):
		return ""
	return "Bring the smith his journal." if str(_post().journal) == "taken" else "Find the smith's journal in the old watchtower."


## The same for the list of quests.
func quest() -> Dictionary:
	return {"id": "smiths_journal", "name": "The Smith's Journal", "text": aim() + " He can open the role trees."} if aim() != "" else {}


func tick(delta := 0.0) -> void:
	if was_shut and asked() and not shut():
		news = true
	was_shut = shut()
	_first_point(delta)
	if not news:
		return
	var game = levels.game
	if game.ui != null and game.ui.busy() or game.folk.smith_queue.has("smith_journal"):
		return                           # (his own words first)
	news = false
	if levels.loot != null:
		levels.loot.say(OPENED, 6.0)


## A character's first point, and nowhere but on the forge's menu does anything say why it cannot be spent: said once, in
## the line at the top. Never over a fight, a screen, somebody's words or another line: it waits for a quiet moment.
func _first_point(delta: float) -> void:
	var here: Array = [Net.me()] if Net.online() else range(levels.players.size())
	if not shut() or not levels.back.is_empty() or not here.any(func(i): return levels.points(i) > 0 and not told.has(i)):
		quiet = 0.0
		return
	var game = levels.game
	var loot = levels.loot
	if loot == null or loot.clock < loot.said_until or Hud.covered or not game._hidden_layers.is_empty() or (game.ui != null and game.ui.busy()) \
			or range(levels.players.size()).any(func(i): return game.fight_near(i)):
		quiet = 0.0
		return
	quiet += delta
	if quiet < PAUSE:
		return
	loot.tell(WAITS_TAKEN if str(_post().journal) == "taken" else WAITS, 6.0)
	quiet = 0.0                          # (online the mark is a few ticks coming: the line itself keeps a second one away)
	for i in here:
		if levels.points(i) > 0 and not told.has(i):
			Net.act(self, "mark_told", i)


## Player i has been told, on both computers.
func mark_told(i: int) -> void:
	told[i] = true
