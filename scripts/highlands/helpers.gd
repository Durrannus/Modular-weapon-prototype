extends RefCounted
## THE HELPERS' ROOMS (the version after base building; Pip is the first helper).
##
## The Bible ("Pip and Nib"): "Every helper follows this pattern: a basic room to move in, then one special item for
## the room that unlocks their best stock. For Pip that item is the goat-hide rug." Pip's room is "a dug-out space
## about 6x6 tiles, fully enclosed by rock or walls, with a wooden door, a tin lantern, a hare-hide bedroll with
## heather" and, Darren, 22 December 2026: "Yes and make it need a table and chair". And of who makes it: "Ok why are we
## building pips room? The player does that". So nothing here ever builds anything: it looks at what the players built
## (build.gd's pieces and its `room_at`) and says whether a helper would live there, and what is still missing.
##
## The rules here, the helper himself in folk.gd (his moving in, his words, his shop). A new helper is one more row of
## HELPERS and their own words.
##
## Claude's choices, until Darren says otherwise:
##   - The room's light must be the tin lantern (a wall torch is a fine second light, but the Bible names the lantern).
##   - A helper takes the first finished room that has all their things in it, wherever it is; if there are several, one
##     without a player's own bed in it, then the one nearest the cave. Nobody is asked: they move in.
##   - The helper stands in front of the table, or on the free tile nearest to there, never in the doorway.

## A helper -> their name, the bed that makes a room theirs, everything it must have standing in it, and the one
## special piece that unlocks their best stock (never needed to move in).
const LandMap := preload("res://scripts/highlands/land_map.gd")
const HELPERS := {
	"pip": {"name": "Pip", "bed": "bedroll", "needs": ["tin_lantern", "bedroll", "table", "chair"], "special": "goat_rug"},
	"woodcutter": {"name": "The woodcutter", "bed": "bedroll", "needs": ["tin_lantern", "bedroll", "table", "chair"], "special": ""},      # (scripts/forest/woodcutter.gd; his rocking chair is still to come)
}
## What the list of a room's parts calls each of them, and how a sentence does.
const WORDS := {
	"closed": ["Rock or joined walls all round", "rock or joined walls all round"], "big": ["Six tiles by six inside", "to be six steps by six inside"],
	"door": ["Wooden door", "a wooden door"], "tin_lantern": ["Tin lantern", "a tin lantern"], "bedroll": ["Hare-hide bedroll", "a bedroll"],
	"table": ["Table", "a table"], "chair": ["Chair", "a chair"],
}


const NEAR := 7                    # a piece this many tiles away belongs to a room that is not shut in yet

## The parts of `who`'s room, in the order the list shows them.
static func parts(who: String) -> Array:
	return ["closed", "big", "door"] + (HELPERS[who]["needs"] as Array)


## The room the open tile `tile` is in, seen as `who`'s: {ok, done: {part: true}, bed (their bed's tile number, -1),
## own (a player's own bed is in it), tiles, special (their special piece's tile number, -1)}.
## `outside`: open ground already known not to be shut in; what is walked over here and is not joins it.
static func look(homes, who: String, tile: Vector2i, outside := {}) -> Dictionary:
	var out := {"ok": false, "done": {}, "bed": -1, "own": false, "tiles": {}, "special": -1}
	var room: Dictionary = {"tiles": {}} if outside.has(homes.key(tile)) else homes.room_at(tile)
	var done: Dictionary = out["done"]
	if (room["tiles"] as Dictionary).is_empty() or not bool(room["closed"]):
		outside.merge(room["tiles"])
		# Not shut in yet: what stands near is listed as there already, so that the list fills up as it is built.
		for one in _standing(homes):
			var k: int = one[0]
			var id: String = one[1]
			if (HELPERS[who]["needs"] as Array).has(id) and _near(homes.tile_at(int(k)), tile):
				done[id] = true
		for k in homes.doors:
			if _near(homes.tile_at(int(k)), tile):
				done["door"] = true
		return out
	out["tiles"] = room["tiles"]
	done["closed"] = true
	if bool(room["big"]):
		done["big"] = true
	if bool(room["door"]):
		done["door"] = true
	var info: Dictionary = HELPERS[who]
	for one in _standing(homes):
		var k: int = one[0]
		var id: String = one[1]
		if not (room["tiles"] as Dictionary).has(k):
			continue
		if (info["needs"] as Array).has(id):
			done[id] = true
		if id == str(info["bed"]) and (int(out["bed"]) < 0 or int(k) < int(out["bed"])):
			out["bed"] = int(k)
		if id == str(info["special"]):
			out["special"] = int(k)
		if id == "bed":
			out["own"] = true
	out["ok"] = done.size() == parts(who).size()
	return out


## All the furniture as [tile number, piece], the small things that stand on tables too (version 172).
static func _standing(homes) -> Array:
	var out: Array = homes.things.keys().map(func(k): return [int(k), str(homes.things[k]["id"])])
	return out + homes.tops.keys().map(func(k): return [int(k), str(homes.tops[k]["id"])])


static func _near(a: Vector2i, b: Vector2i) -> bool:
	return maxi(absi(a.x - b.x), absi(a.y - b.y)) <= NEAR


## Every room that has one of `who`'s things in it, once each, nearest the cave first (and every place where one
## stands that is not shut in yet: no tiles).
static func rooms(homes, who: String) -> Array:
	var out: Array = []
	var seen := {}
	var outside := {}
	var info: Dictionary = HELPERS[who]
	for k in homes.things:
		if seen.has(k) or not (info["needs"] as Array).has(str(homes.things[k]["id"])):
			continue
		var r := look(homes, who, homes.tile_at(int(k)), outside)
		seen.merge(r["tiles"])
		r["far"] = Vector2(homes.tile_at(int(k)) - homes.map.mouth).length()
		out.append(r)
	out.sort_custom(func(a, b): return float(a["far"]) < float(b["far"]))
	return out


## The beds other helpers than this one sleep on: a room with one of these is never a second one's (31 December 2026).
static func taken(homes, name: String, game = null) -> Array:
	var out: Array = homes.lived_in.keys().filter(func(k): return homes.lived_in[k] != name)
	if name != "Pip" and game != null and "folk" in game and game.folk != null and game.folk.room_bed >= 0:
		out.append(game.folk.room_bed)       # (a world just opened: he may not have looked round yet)
	return out


## This helper sleeps on that bed now, and on no other (-1: on none).
static func lives(homes, name: String, bed: int) -> void:
	homes.lived_in = _but(homes.lived_in, name)
	if bed >= 0:
		homes.lived_in[bed] = name


## This helper stands on that tile now: nothing is built there (LandMap.NOWHERE: on none).
static func stands_on(homes, name: String, tile: Vector2i) -> void:
	homes.standers = _but(homes.standers, name)
	if tile != LandMap.NOWHERE:
		homes.standers[homes.key(tile)] = name


static func _but(all: Dictionary, name: String) -> Dictionary:
	var out := {}
	for k in all:
		if all[k] != name:
			out[k] = all[k]
	return out


## The finished room `who` lives in, or would move into: the one their bed `had` is in while that is finished, else the
## first finished one without a player's bed in it, else any finished one ({}: none). Never one with a bed of `others`.
static func home(among: Array, had := -1, others: Array = []) -> Dictionary:
	var best := {}
	for r in among:
		if not bool(r["ok"]):
			continue
		if had >= 0 and (r["tiles"] as Dictionary).has(had):
			return r
		if others.any(func(k): return (r["tiles"] as Dictionary).has(k)):
			continue
		if best.is_empty() or bool(best["own"]) and not bool(r["own"]):
			best = r
	return best


## The room to list what is missing for: the one that is furthest along ({}: nothing has been started).
static func started(among: Array) -> Dictionary:
	var best := {}
	for r in among:
		if best.is_empty() or (r["done"] as Dictionary).size() > (best["done"] as Dictionary).size():
			best = r
	return best


## What a room still lacks, in `parts`' order. (For {}, everything.)
static func missing(who: String, room: Dictionary) -> Array:
	var done: Dictionary = room.get("done", {})
	return parts(who).filter(func(p): return not done.has(p))


## The same in words: "a table and a chair".
static func missing_words(who: String, room: Dictionary) -> String:
	var left := missing(who, room)
	if left.has("closed") and not (room.get("done", {}) as Dictionary).is_empty():
		left.erase("big")              # (nobody can say how big it is before it is shut in)
	var said: Array = left.map(func(p): return str(WORDS[p][1]))
	if said.size() < 2:
		return "" if said.is_empty() else str(said[0])
	return ", ".join(said.slice(0, -1)) + " and " + str(said[-1])


## The tile `who` stands on in their room: in front of the table, or the free tile nearest to there; not beside a door
## (nobody is stood in a doorway) if any other will do. LandMap.NOWHERE if the room is full.
static func stand(homes, room: Dictionary) -> Vector2i:
	var at := Vector2.INF
	for k in homes.things:
		if (room["tiles"] as Dictionary).has(k) and str(homes.things[k]["id"]) == "table":
			at = Vector2(homes.tile_at(int(k))) + Vector2(0.4, 1.0)
	var best := LandMap.NOWHERE
	var best_d := INF
	for k in room["tiles"]:
		var t: Vector2i = homes.tile_at(int(k))
		if homes.stands(t) or homes._stands_on(t):
			continue
		var d := Vector2(t).distance_to(at) if at != Vector2.INF else 0.0
		for s in homes.SIDES:
			if homes.doors.has(homes.key(t + s)):
				d += 100.0
		if d < best_d or d == best_d and (t.y < best.y or t.y == best.y and t.x < best.x):
			best = t
			best_d = d
	return best
