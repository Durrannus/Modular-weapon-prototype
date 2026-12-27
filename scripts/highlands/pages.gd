extends "res://scripts/highlands/place.gd"
## The side quest "Who Put the Forge to Sleep?" (the Game Bible, Highlands doc): four keepers' writings, "the Watchpost
## journal, Echo Gorge, the Fault, a keeper's body, all pointing to the mural in Hollowoak Forest. A false trail under the smith
## twist." The World doc on them: finds that "seem to back him up", when "the keepers were protecting the forge and the
## island all along". Where the pages lie is pages_plan.gd's; the journal is watchpost.gd's, which tells `read`.
##
## What the Bible does not say, and is Claude's (all of it in the README as Claude's choices):
##   - THE WORDS on the pages. Nobody is named in them, and none is about the smith: they say what was done and leave
##     why it was done open, so they read one way now and the other way once the end is known.
##   - finding one shows its words, for everybody. They can be read again in the inventory, where each page is a quest
##     thing. With enemies about, nothing covers the screen: the page goes in the bag to be read later, and the journal's words wait for a quiet moment
##     (by day it is taken from under a goblin camp's nose).
##   - the Fault's page says which way from the cave its writer went to sit down, so the last one can be looked for.
##   - they can be found in any order, and one that nobody has any more is back where it lay.
##   - with all of them read, the smith takes the pages and feeds them to the forge: REWARD Memory for each player. He
##     says nothing, because the Bible has no words for him here. (His own journal has its approved line already.)
##   - Hollowoak Forest is not built, so that is where it ends for now: the quest's line keeps saying where to look.
##   - the world's save keeps which were found and handed over ("pages").
##
## EVERY PICTURE HERE IS A STAND-IN (art/pages/, tools/new_art/make_pages.py).

const PagesPlan := preload("res://scripts/highlands/pages_plan.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Net := preload("res://scripts/net/net.gd")
const Bag := preload("res://scripts/highlands/bag.gd")

const NAME := "Who Put the Forge to Sleep?"
const KINDS := ["gorge", "fault", "body"]      # the loose pages; the journal is the fourth
const REACH := 46.0
const TITLES := {"journal": "The Watchpost journal", "gorge": "A page from the gorge", "fault": "A page from the Fault", "body": "The page in his hands"}

static var REWARD := 60              # Memory for each player once the smith has them all

## What each says. The loose pages' words are the inventory's too (bag.gd TEXTS, with `%s` for the way).
const JOURNAL := "They voted again. Every hand but mine. They will put the forge out, so that nobody can have it. I told them we would want it one day. Nobody would look at me."
const SAYS := {
	"count": "%d of the keepers' %d writings read",
	"later": "You took a keeper's page. Read it in your inventory.",
	"all": "They all say the same. Look for a painted wall in Hollowoak Forest.",
	"more": "The smith holds out his hand for the rest of them.",
	"fire": "The smith reads them twice, then feeds them to the forge. It burns higher.",
}

var plan := {}
var state := {}                      # a page's name -> "" (lying there), "taken", "given"
var journal := false                 # has the Watchpost's journal been read?
var unread := -1                     # who took it with enemies about: its words wait for a quiet moment
var spots := {}                      # a page's name -> the node it lies in
var _look := 0.0


static func item(kind: String) -> String:
	return "page_" + kind


func setup(plan_: Dictionary) -> void:
	plan = plan_
	if plan.is_empty():
		return
	_load("pages")
	for kind: String in KINDS:
		if plan[kind] == PagesPlan.NONE:
			continue
		state[kind] = ""
		var foot := at(kind)
		if kind == "body":
			var n := _stand(foot, func(c: Piece) -> void:
				_oval(c, Vector2(0, SORT_BIAS - 1.0), Vector2(20, 4))
				_put(c, "keeper" if state["body"] == "" else "keeper_bare", Vector2(0, SORT_BIAS)))
			_grow_in(n, "keeper", foot)
			_solid(foot + Vector2(-13, -8), Vector2(26, 8))
			_block(plan[kind])
			spots[kind] = n
		else:
			spots[kind] = _lay(foot, func(c: Piece) -> void: _put(c, "page" if state[kind] == "" else "stone", Vector2.ZERO))
		_use(foot + Vector2(0, 2), REACH, 44.0 if kind == "body" else 34.0, "Take the page",
			func(_i): return state[kind] == "" and not shut_in(kind), func(i): take(i, kind))
	if game != null and "folk" in game and game.folk != null and game.folk.smith != null:
		_use(game.folk.smith_home() + Vector2(0, 6), REACH + 8.0, 74.0, "Show the smith the keepers' pages",
			func(i): return all_read() and KINDS.any(func(k): return _holds(i, k)), func(i): give(i))
	Bag.PAGE_WAY = "%s of the cave" % plan["way"] if str(plan["way"]) != "" else "above the sea"
	_show()


## Where a page lies (world units).
func at(kind: String) -> Vector2:
	return (Vector2(plan[kind]) + Vector2(0.5, 0.75)) * TILE


func shut_in(kind: String) -> bool:
	return map.veil_at(plan[kind].x, plan[kind].y) >= 0


func _show() -> void:
	for kind in spots:
		(spots[kind] as Node2D).visible = not shut_in(kind)
		(spots[kind] as Node2D).queue_redraw()


## How many there are to read on this land, and how many have been.
func total() -> int:
	return state.size() + (1 if _has_journal() else 0)


func read_so_far() -> int:
	return state.values().count("taken") + state.values().count("given") + (1 if journal else 0)


func all_read() -> bool:
	return not state.is_empty() and read_so_far() >= total()


func done() -> bool:
	return all_read() and not state.values().has("taken")


func _has_journal() -> bool:
	return game != null and "watchpost" in game and game.watchpost != null and game.watchpost.ok()


func _tools():
	return game.tools if game != null and "tools" in game else null


func _holds(i: int, kind: String) -> bool:
	return _tools() != null and i >= 0 and i < _tools().hands.size() and _tools().bag_of(i).count(item(kind)) > 0


## What a page says, with the way to the last of them put in.
func words(kind: String) -> String:
	return JOURNAL if kind == "journal" else Bag.text_of(item(kind))


func take(i: int, kind: String) -> bool:
	if state.get(kind, "-") != "" or shut_in(kind) or _tools() == null:
		return false
	_tools().bag_of(i).put_back(item(kind))
	state[kind] = "taken"
	Sfx.play(game, "pickup", -6.0, 0.9)
	_show()
	show_words(i, kind)
	_save()
	return true


## The Watchpost's journal was taken from its lectern (watchpost.gd).
func read_journal(i: int) -> void:
	if plan.is_empty() or journal:
		return
	journal = true
	show_words(i, "journal")


## The page's words on a card for everybody (online for player i, who found it); with a fight near, only a line. What it
## leaves to do is said after.
func show_words(i: int, kind: String) -> void:
	var after := func() -> void:
		if all_read():
			_tell(SAYS["all"], 6.0)
		elif kind == "journal":
			_tell(game.watchpost.SAYS["journal"])      # (whose hand it might be: that is the way on)
		else:
			_tell(SAYS["count"] % [read_so_far(), total()])
	if not _quiet(i):
		if kind == "journal":
			unread = i
		else:
			_tell(SAYS["later"])
		return
	game.ui.card(TITLES[kind], words(kind), 0.0, after, i)


## May a card cover the screen? Nothing else is up (nor a chest open), nobody is being hunted, and the caravan's camp is not close by.
func _quiet(i: int) -> bool:
	if game.ui == null or game.ui.busy():
		return false
	return not (range(players.size()) if not Net.online() else [i]).any(func(k): return players[k].is_down or players[k].input.menu or game.fight_near(k) or (game.watchpost != null and game.watchpost.camp_near(k)))


## Player i hands the smith what they carry of them. The last one handed over ends it.
func give(i: int) -> bool:
	if not all_read():
		return false
	var was := done()
	var some := false
	for kind: String in KINDS:           # (one brought from another world goes too)
		if _holds(i, kind):
			_tools().bag_of(i).take(item(kind), 1)
			some = true
			if state.has(kind):
				state[kind] = "given"
	if not some:
		return false
	Sfx.play(game, "pickup", -6.0, 1.1)
	if was:
		pass
	elif done():
		for k in players.size():
			game.loot.give(k, "memory", REWARD, game.folk.smith_home(), 0.3, true)
		_tell(SAYS["fire"], 6.0)
	else:
		_tell(SAYS["more"])
	_save()
	return true


## The quest's line for the list in the corner (folk.gd `quests`): {} until the first is read.
func quest() -> Dictionary:
	if plan.is_empty() or read_so_far() == 0:
		return {}
	var text := "Keepers' writings read: %d of %d." % [read_so_far(), total()]
	if done():
		text = "A wall in Hollowoak Forest shows what the keepers did."
	elif all_read():
		text = "Show the keepers' pages to the smith."
	return {"id": "pages", "name": NAME, "text": text}


## Is this ground a page's (build.gd: nothing is built on it)?
func holds(t: Vector2i) -> bool:
	return state.keys().any(func(k): return absi(plan[k].x - t.x) <= 1 and plan[k].y - t.y in [0, -1])


## Nothing here can be lost: a page nobody has is back where it lay.
func _look_after() -> void:
	for kind: String in state:
		if state[kind] == "taken" and not range(players.size()).any(func(i): return _holds(i, kind)) \
				and not (game.loot != null and game.loot.drops.has(item(kind))):
			state[kind] = ""


func tick(delta: float) -> void:
	if plan.is_empty():
		return
	_look -= delta
	if _look <= 0.0:
		_look = 1.0
		if unread >= 0 and _quiet(unread):
			show_words(unread, "journal")
			unread = -1
		_look_after()
		_show()


func world_data() -> Dictionary:
	return {"pages": {"journal": journal, "state": state.duplicate()}} if not plan.is_empty() else {}


func set_world_data(d) -> void:
	var w = (d as Dictionary).get("pages") if d is Dictionary else null
	journal = false
	for kind in state:
		state[kind] = ""
	if w is Dictionary:
		journal = w.get("journal") is bool and bool(w["journal"])
		if w.get("state") is Dictionary:
			for kind in state:
				if str(w["state"].get(kind, "")) in ["taken", "given"]:
					state[kind] = str(w["state"][kind])
	elif _has_journal() and game.watchpost.journal in ["taken", "given"]:
		journal = true               # (a world from before the pages: the journal was found already)
	_show()


## Online: what must be the same on both computers (README, "Playing online"; asked by the Highlands' own `net_state`).
func net_state() -> Array:
	var out: Array = [journal, unread]
	var kinds: Array = state.keys()
	kinds.sort()
	for kind in kinds:
		out.append(state[kind])
	return out
