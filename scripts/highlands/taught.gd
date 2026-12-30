extends RefCounted
## TIPS ARE TAUGHT ONCE (Darren, 30 December 2026: "too much help text ... of basic stuff that's just common sense";
## the Overseer: "a thing taught once isn't taught again: tips show the first time only, per character").
##
## A tip is a line that teaches how something works and is no use once read: which button opens the inventory when an
## accessory comes, that accessories work only in the satchel, what the slip of unseen recipes means, that a found
## part goes to the forge. Each has an id. Whatever draws one asks `Taught.shows(i, id)` every frame it would draw it.
## It shows until it has been up for LONG seconds in all (over as many showings as that takes), and once it has, the
## next time it would come up it does not: a tip already showing stays up until it goes out of sight, so it never
## blinks out while it is being read.
##
## Per character: what each character has been shown is kept in its own save, "taught" ({id: seconds}), through
## hints.gd `data`/`set_data`. Outside the Highlands (the cave, the arena, the forest) there is no store and every tip
## shows. It is only ever asked by what draws, on the computer whose screen it is, and is never part of `net_state()`:
## two computers online may differ here and that is right (each shows its own player's tips). So the online saves'
## fingerprint (net/online_save.gd `_dump`) leaves "taught" out, as it does the clock: each computer writes only its own
## character, with what that computer showed it.

const LONG := 4.0          # seconds a tip has to have been up, in all, to count as taught
const AWAY := 0.5          # seconds without being asked after which a tip is out of sight (its screen shut, the cursor moved)

## The Highlands' store, set by hints.gd when a world opens (null elsewhere: every tip shows).
static var now = null

var seen: Array = []       # per player: {tip id: seconds it has been up}
var asked: Array = []      # per player: {tip id: when it was last asked, msec} while it is up


## Whether player i's tip `id` shows now (and counts the time it has been up). Without a store, always.
static func shows(i: int, id: String) -> bool:
	if now == null or i < 0:
		return true
	return now._shows(i, id)


func _shows(i: int, id: String) -> bool:
	_room_for(i)
	var at := Time.get_ticks_msec()
	var last := int(asked[i].get(id, -1))
	var up := last >= 0 and float(at - last) / 1000.0 <= AWAY
	var had := float(seen[i].get(id, 0.0))
	if not up and had >= LONG:
		asked[i].erase(id)
		return false
	if up:
		seen[i][id] = had + float(at - last) / 1000.0
	asked[i][id] = at
	return true


## For a line that is said once and gone (a note, a line on the screen): whether player i's character has still to be
## told `id`. Asking counts it as taught at once.
static func once(i: int, id: String) -> bool:
	if now == null or i < 0:
		return true
	now._room_for(i)
	if float(now.seen[i].get(id, 0.0)) >= LONG:
		return false
	now.seen[i][id] = LONG
	return true


## Whether player i's character has been taught `id` already (for checks and the lab).
func taught(i: int, id: String) -> bool:
	_room_for(i)
	return float(seen[i].get(id, 0.0)) >= LONG


func _room_for(i: int) -> void:
	while seen.size() <= i:
		seen.append({})
	while asked.size() <= i:
		asked.append({})


## What player i's character has been shown, for its save.
func data(i: int) -> Dictionary:
	_room_for(i)
	var out := {}
	for id in seen[i]:
		out[str(id)] = snappedf(float(seen[i][id]), 0.1)
	return out


## Player i's character as its save has it (anything but a dictionary of numbers is read as nothing shown yet).
func set_data(i: int, d) -> void:
	_room_for(i)
	seen[i] = {}
	asked[i] = {}
	if d is Dictionary:
		for id in d:
			if d[id] is float or d[id] is int:
				seen[i][str(id)] = float(d[id])
