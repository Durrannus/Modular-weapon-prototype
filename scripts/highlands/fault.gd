extends "res://scripts/highlands/place.gd"
## The Fault (the Game Bible, Highlands doc, "The Fault"). Where everything lies on a land is fault_plan.gd's; this is
## what happens there.
##
## "Route: a rockfall stretch you dig through; then a sealed door opened by a blood altar (touching it starts waves: a
## few goblins, a bigger group, a final group with a Goblin Shaman and bats; each kill fills it); then the crystal
## cavern with a rich copper seam, a one-time haul likely enough for most of your bronze. No guardian at the end. Also
## crusted Emberite veins as a teaser."
##
## What the Bible does not say, and is Claude's (all of it in the README as Claude's choices):
##   - who comes: three goblins; three with two slingers and a war dog; then the shaman (it calls its own bats) with three
##     goblins and a slinger. They come running down the crack, from out of sight.
##   - what fell stays in the bowl. Leave or go down and whoever is left goes away; touch the altar again and only those
##     still missing come. So nobody has to do it twice, and nothing can be fought over and over for its loot.
##   - each has a quarter more health for every player after the first.
##   - the full bowl runs over along a cut in the floor to the door, and the door opens for good.
##   - the cavern's rock cannot be dug, but for the seam. Its crystals are only to look at. So is the Emberite, for now.
##   - the world's save keeps who fell. The open cavern is the land's own (a lifted veil: land_map.gd).
##
## THE RING (26 December, Darren: "the blood altar needs a ring around it on the floor and the enemies must die in there
## to count"). A channel cut in old black slabs round the altar, with seven basins: only what dies inside it feeds the
## altar, and the channel fills as it does, a basin and then the stretch on from it. Claude's choices:
##   - whoever is killed outside it does not count, and another of the same kind comes in their place: nobody gets stuck.
##     What was killed leaves its loot once: the one in its place leaves nothing (`spent`), so it cannot be done for loot.
##   - slingers and the shaman go into the ring and do not back off out of it (foe.gd `bound`).
##   - the channel is dark, wet blood and never bright: danger marks are the only bright red on the ground.
##
## EVERY PICTURE HERE IS A STAND-IN (art/fault/, tools/new_art/make_fault.py), the stone copied from approved rock.

const Sfx := preload("res://scripts/sfx.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const FaultPlan := preload("res://scripts/highlands/fault_plan.gd")

## Who comes, wave by wave.
const WAVES := [
	["goblin", "goblin", "goblin"],
	["goblin", "goblin", "goblin", "slinger", "slinger", "scrap_hound"],
	["shaman", "goblin", "goblin", "goblin", "slinger"],
]
const LEFT_FAR := 24.0               # tiles from the altar: everybody this far, and they have given up
const MOTE := 0.9                    # seconds a drop takes to the bowl
const RUN := 1.6                     # seconds the full bowl takes to the door
const GRACE := 1.1                   # and a little over the channel's own line still counts as inside
const FILLS := 0.7                   # seconds a stretch of the channel takes to fill
const BOUND := ["slinger", "shaman"]      # those who would keep out of it
const SEEN := Vector2(660, 400)      # half of what a player sees, and a little (world units)

static var WAVE_HP := 0.25           # more health for each player after the first
static var FIRST_AFTER := 1.6        # seconds from touching the altar to the first of them
static var WAVE_GAP := 2.6           # and from the last of one wave to the next
static var LATE := 2.5               # and from one killed outside the ring to the one in its place
static var GIVE_UP := 5.0            # seconds everybody is gone before the rest leave

const SAYS := {
	"fall": "The roof has come down here. The crack runs on behind it.",
	"first": "A dry channel is cut round a stone bowl. The same bowl is cut in the door behind it.",
	"touch": "Your hand comes away red. Something runs in the crack behind you. Kill it inside the ring.",
	"outside": "Its blood is lost in the dirt. Only what dies inside the ring feeds the altar. Another comes.",
	"again": "The bowl remembers. The rest of them come.",
	"wave": "More of them, and closer.",
	"last": "Chanting in the crack. The last of them.",
	"left": "The noise dies away. The bowl keeps what it has.",
	"open": "The bowl runs over, and the door drinks. It opens.",
	"door": "A stone door with a bowl cut in it. No pickaxe marks it.",
	"crust": "Something burns dull red under this crust. Nothing you have so much as scratches it.",
}

var plan := {}
var group := -1                      # their number in the enemies' plan
var fell := {}                       # who fell, by their place in the plan's members: idx -> true
var spent := {}                      # whose loot has been had, though they fell outside the ring: idx -> true
var due := {}                        # who comes in the place of one killed outside: idx -> seconds until then
var filled: Array = []               # the clock's time each stretch of the channel began to fill, in order
var wave := -1                       # the wave on the ground or on its way, or -1: nobody has touched the altar
var wait_t := -1.0                   # seconds until it comes, or -1: it is here
var gone_t := 0.0                    # seconds everybody has been away
var open_t := -1.0                   # seconds since the bowl was full, or -1
var motes: Array = []                # drops on their way: [from, seconds, how far to one side]
var clock := 0.0
var bowl: Piece                      # what is in the bowl
var air: Piece                       # the drops
var wet: Piece                       # the blood in the channel
var cut: Piece                       # the cut in the floor
var slab: Piece
var hoard: Array = []                # what stands in the cavern: hidden until it is open
var _lit := false
var _told := false
var _told_fall := false


func ok() -> bool:
	return not plan.is_empty() and bool(plan.get("ok", false))


func is_open() -> bool:
	return ok() and map.opened.has(int(plan["veil"]))


static func total() -> int:
	var n := 0
	for w in WAVES:
		n += (w as Array).size()
	return n


## The place in the members' list of wave w's first.
static func first_of(w: int) -> int:
	var n := 0
	for k in w:
		n += (WAVES[k] as Array).size()
	return n


func fighting() -> bool:
	return wave >= 0


## How full the bowl is: 0 dry, 4 brimming.
func level() -> int:
	var landed := fell.size() - motes.size()
	if landed <= 0:
		return 0
	return 4 if landed >= total() else 1 + landed * 3 / total()


func setup(plan_: Dictionary) -> void:
	plan = plan_
	if not ok():
		return
	_load("fault")
	for g: Dictionary in plan["glints"]:
		if ring_share((Vector2(g["tile"]) + Vector2(0.5, 0.6)) * TILE) < 1.3:
			continue
		var name := "ore_%d" % int(g["k"])
		_lay((Vector2(g["tile"]) + Vector2(0.5, 0.6)) * TILE, func(n: Piece) -> void: _put(n, name, Vector2.ZERO))
	for g: Dictionary in plan["spill"]:
		var name := "spill_%d" % int(g["k"])
		_lay((Vector2(g["tile"]) + Vector2(0.5, 0.5) + (g["off"] as Vector2)) * TILE, func(n: Piece) -> void: _put(n, name, Vector2.ZERO))
	_make_rite()
	cut = _lay(altar_at(), _draw_cut)
	_make_altar()
	slab = _stand(door_at(), func(n: Piece) -> void:
		_put(n, "slab_open" if is_open() else "slab", Vector2(0, SORT_BIAS))
		if not is_open() and open_t > RUN:
			_put(n, "slab_wet", Vector2(0, SORT_BIAS)))
	_use(door_at() + Vector2(0, 10), 44.0, 62.0, "Look at the stone", func(_i): return not is_open() and open_t < 0.0 and not fighting(), func(_i): _tell(SAYS["door"]))
	_make_cavern()
	_make_group()


func altar_at() -> Vector2:
	return (Vector2(plan["altar"]) + Vector2(0.5, 0.8)) * TILE


func door_at() -> Vector2:
	return (plan["mark"] as Vector2) * 2.0


func bowl_at() -> Vector2:
	return altar_at() + _in("altar", book["bowl"])


# --- The ring ---------------------------------------------------------------------------------------------------

func ring_mid() -> Vector2:
	return (plan["rite"]["mid"] as Vector2) * TILE


func ring_half() -> Vector2:
	return (FaultPlan.RING_HALF[int(plan["rite"]["size"])] as Vector2) * TILE


## How far out from the altar a place on the ground is: 1 on the channel's line.
func ring_share(at: Vector2) -> float:
	return ((at - ring_mid()) / ring_half()).length()


## Does whoever stands with their feet here die inside the ring?
func inside(at: Vector2) -> bool:
	return ring_share(at) <= GRACE


## Stretch n of the channel, in the order they fill: basin k, then the channel on from it with its runnel.
static func _stretch(n: int) -> Array:
	return ["b%d" % (n / 2)] if n % 2 == 0 else ["a%d" % (n / 2), "s%d" % (n / 2)]


func _make_rite() -> void:
	var rite: Dictionary = plan["rite"]
	var open := {}
	for t in rite["open"]:
		open[t] = true
	for row in [["dead", "dead"], ["burnt", "burnt"], ["slabs", "paver"], ["drags", "drag"], ["smears", "smear"], ["bones", "bones"]]:
		for o: Dictionary in rite[row[0]]:
			var name := "%s_%d" % [row[1], int(o["k"])] if not o.has("d") else "%s_%d_%d" % [row[1], int(o["d"]), int(o["k"])]
			# (the dead ground is only a dark breath, and it goes over the foot of the rock as well: cut off at a tile's edge it would show a straight line)
			_lay((o["at"] as Vector2) * TILE, (func(n: Piece) -> void: _put(n, name, Vector2.ZERO)) if row[0] == "dead" else (func(n: Piece) -> void: _put_on(n, name, open)))
	var size := int(rite["size"])
	_lay(ring_mid(), func(n: Piece) -> void: _put_on(n, "ring_%d" % size, open))
	wet = _lay(ring_mid(), func(n: Piece) -> void:
		for k in filled.size():
			var a := smoothstep(0.0, 1.0, (clock - float(filled[k])) / FILLS)
			# (the full ring brightens a little while the bowl runs over, and dries dark afterwards)
			var c := Color(1, 1, 1, a) if open_t < 0.0 else Color(1.25, 1.2, 1.2, a)
			if is_open() and open_t < 0.0:
				c = Color(0.62, 0.62, 0.68)
			for name: String in _stretch(k):
				_put(n, "wet%d_%s" % [size, name], Vector2.ZERO, c))
	for o: Dictionary in rite["stones"]:
		_stand_up("menhir_%d" % int(o["k"]), o, Vector2(9, 5), 18.0)
	for o: Dictionary in rite["stakes"]:
		_stand_up("stake_%d" % int(o["k"]), o, Vector2(4, 3), 5.0)


## Something of the rite standing on its tile: solid, grown into the ground, and its tile shut to whoever finds a way.
func _stand_up(name: String, o: Dictionary, half: Vector2, shade: float) -> void:
	var foot: Vector2 = (o["at"] as Vector2) * TILE
	var n := _stand(foot, func(p: Piece) -> void:
		_oval(p, Vector2(1, SORT_BIAS - 1.0), Vector2(shade, shade * 0.36))
		_put(p, name, Vector2(0, SORT_BIAS)))
	_grow_in(n, name, foot)
	_solid(foot + Vector2(-half.x, -half.y * 2.0 + 1.0), half * 2.0)
	_block(o["tile"])


## Piece `name` with its foot at the node, but only where it lies on open ground: nothing of it climbs the rock.
func _put_on(n: Piece, name: String, open: Dictionary) -> void:
	var e: Dictionary = book["pieces"][name]
	var b: Array = e["box"]
	var from := n.position - Vector2(e["foot"][0], e["foot"][1]) * PX
	var whole := Rect2(from, Vector2(b[2], b[3]) * PX)
	Art.saw(n, Rect2(from - n.position, whole.size))
	for y in range(floori(whole.position.y / TILE), ceili(whole.end.y / TILE)):
		for x in range(floori(whole.position.x / TILE), ceili(whole.end.x / TILE)):
			if not open.has(Vector2i(x, y)):
				continue
			var r := whole.intersection(Rect2(x * TILE, y * TILE, TILE, TILE))
			n.draw_texture_rect_region(sheet, Rect2(r.position - n.position, r.size), Rect2(Vector2(b[0], b[1]) + (r.position - from) / PX, r.size / PX))


## The candles' light after dark, fading out like every other light: the altar's, the stones' and the skull stakes'.
func _light_up() -> void:
	_lit = true
	LandLight.extra = LandLight.extra.filter(func(l): return not l.has("rite"))
	var all: Array = [[altar_at() + Vector2(0, -12), 74.0, 0.9]]
	for o: Dictionary in plan["rite"]["stones"]:
		all.append([(o["at"] as Vector2) * TILE, 40.0, 0.7])
	for o: Dictionary in plan["rite"]["stakes"]:
		if int(o["k"]) != 1:
			all.append([(o["at"] as Vector2) * TILE, 34.0, 0.6])
	for row in all:
		LandLight.extra.append({"x": row[0].x / 2.0, "y": row[0].y / 2.0 - 3.0, "r": row[1], "night": true, "fire": true, "strength": row[2], "rite": true})
	if game != null and "land" in game and game.land != null and game.land.has_method("lights_changed"):
		game.land.lights_changed()


func _make_altar() -> void:
	var foot := altar_at()
	_stand(foot, func(n: Piece) -> void:
		_oval(n, Vector2(0, SORT_BIAS - 3.0), Vector2(44, 9))
		_put(n, "altar", Vector2(0, SORT_BIAS)))
	bowl = _stand(foot + Vector2(0, 0.2), func(n: Piece) -> void:
		if level() > 0:
			_put(n, "blood_%d" % level(), _in("altar", book["bowl"]) + Vector2(0, SORT_BIAS - 0.2)))
	air = _lay(Vector2.ZERO, _draw_motes, 60, true)
	_solid(foot + Vector2(-37, -23), Vector2(74, 25))
	var t: Vector2i = plan["altar"]
	for d in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT]:
		_block(t + d)
	_use(foot + Vector2(0, 4), 52.0, 58.0, "Touch the altar", func(_i): return can_touch(), func(_i): touch())


func _make_cavern() -> void:
	for c: Dictionary in plan["crystals"]:
		var t: Vector2i = c["tile"]
		var name := "crystal_%d_%d" % [int(c["size"]), posmod(t.x + t.y, 2)]
		var foot := (Vector2(t) + Vector2(0.5, 0.75)) * TILE
		var lit: bool = (plan["lamps"] as Array).any(func(l): return int(l["x"]) == t.x * 16 + 8 and int(l["y"]) == t.y * 16 + 4)
		hoard.append(_stand(foot, func(n: Piece) -> void:
			_oval(n, Vector2(0, SORT_BIAS - 1.0), Vector2([8, 15, 25][int(c["size"])], [3, 5, 7][int(c["size"])]))
			_put(n, name, Vector2(0, SORT_BIAS)), lit))       # (one that gives no light has the dark on it)
		if int(c["size"]) > 0:
			var half := 20.0 if int(c["size"]) == 2 else 12.0
			_solid(foot + Vector2(-half, -9), Vector2(half * 2.0, 10))
	for k in (plan["crusts"] as Array).size():
		var t: Vector2i = plan["crusts"][k]
		var foot := Vector2((float(t.x) + 0.5) * TILE, float(t.y + 1) * TILE - 2.0)
		hoard.append(_stand(foot, func(n: Piece) -> void: _put(n, "crust_%d" % (k % 2), Vector2(0, SORT_BIAS - 1.0))))
		_use(foot + Vector2(0, 14), 36.0, 46.0, "Look at the crust", func(_i): return is_open(), func(_i): _tell(SAYS["crust"]))
	_show_cavern()


func _show_cavern() -> void:
	for n in hoard:
		n.visible = is_open()
	if is_open():
		for c: Dictionary in plan["crystals"]:
			if int(c["size"]) > 0:
				_block(c["tile"])


# --- The altar --------------------------------------------------------------------------------------------------

func can_touch() -> bool:
	return not is_open() and open_t < 0.0 and not fighting() and fell.size() < total()


func touch() -> void:
	if not can_touch():
		return
	due.clear()
	for w in WAVES.size():
		if not _missing(w).is_empty():
			wave = w
			break
	wait_t = float(FIRST_AFTER)
	gone_t = 0.0
	_tell(SAYS["touch" if fell.is_empty() else "again"])
	Sfx.play(game, "squish", -6.0, 0.6)
	Sfx.play(game, "rumble", -10.0, 0.9)


## Those of wave w who have not fallen, by their place in the members' list.
func _missing(w: int) -> Array:
	var out: Array = []
	for k in (WAVES[w] as Array).size():
		if not fell.has(first_of(w) + k):
			out.append(first_of(w) + k)
	return out


## They have a group of their own, at the end of the enemies' plan (what every other group is numbered stays as it was).
## Nobody lives here: only the altar brings them.
func _make_group() -> void:
	var foes = _foes()
	if foes == null:
		return
	var members: Array = []
	for w in WAVES:
		for kind in w:
			members.append([kind, false])
	group = foes.plan.size()
	foes.plan.append({"id": group, "pocket": -1, "home": plan["arena"], "r": 6.0, "members": members, "what": "goblins", "site": "fault_altar", "left": true})
	foes.quiet[group] = true


## Whoever is on the ground of the wave.
func living() -> Array:
	var foes = _foes()
	if foes == null or not foes.packs.has(group):
		return []
	return foes.packs[group].living()


## Those of the wave who have not fallen come, or only `who` of them.
func _send(who: Array = []) -> void:
	var foes = _foes()
	if foes == null:
		return
	var pack = foes.packs.get(group)
	if pack == null:
		pack = foes._wake(group)          # (its members, all of them, are taken off again: a wave comes by itself)
		for e in pack.members:
			e.queue_free()
		pack.members.clear()
		pack.home = (plan["arena"] as Vector2) * TILE
	if who.is_empty():
		who = _missing(wave)
	var spots := _ways_in(who.size())
	var n := 0
	for idx: int in who:
		if foes.fallen.has(group):
			foes.fallen[group].erase(idx)
		foes._put(pack, group, idx, spots[n % spots.size()])
		n += 1
		var e = pack.members.back()
		e.home = pack.home
		var more := float(_up() - 1) * float(WAVE_HP)
		if more > 0.0:
			e.max_hp *= 1.0 + more
			e.hp = e.max_hp
		if e.kind in BOUND:
			e.bound = {"at": ring_mid(), "half": ring_half()}
		if spent.has(idx):
			e.set_meta("no_loot", true)
		e.died.connect(_on_fell.bind(idx))
	pack.wake()


func _up() -> int:
	return players.filter(func(p): return is_instance_valid(p)).size()


## Where n of them come from: along the crack, the nearest ground nobody can see.
func _ways_in(n: int) -> Array:
	var nav = _foes().nav
	var out: Array = []
	var last: Array = []
	for t: Vector2i in plan["from"]:
		if not nav.is_free(t) or out.any(func(o): return Nav.tile_of(o) == t):
			continue
		var at: Vector2 = Nav.middle_of(t)
		if nav.steps(at, (plan["arena"] as Vector2) * TILE + Vector2(0, 48)) < 0:
			continue
		last.push_front(at)
		if players.any(func(p): return is_instance_valid(p) and absf(p.global_position.x - at.x) < SEEN.x and absf(p.global_position.y - at.y) < SEEN.y):
			continue
		if out.is_empty() or (out.back() as Vector2).distance_to(at) >= TILE * 1.4:
			out.append(at)
		if out.size() >= n:
			return out
	if out.is_empty():
		# (somebody stands in the way: from as far along as there is)
		out = last.slice(0, n)
	return out if not out.is_empty() else [Nav.middle_of(plan["entrance"])]


func _on_fell(e, idx: int) -> void:
	if fell.has(idx) or wave < 0:
		return
	if not inside(e.global_position + e._feet()):
		spent[idx] = true
		due[idx] = float(LATE)
		_tell(SAYS["outside"], 4.0)
		Sfx.play(game, "squish", -18.0, 0.5)
		return
	motes.append([e.global_position, 0.0, -1.0 if fell.size() % 2 == 0 else 1.0, _basin(fell.size() / 2)])
	fell[idx] = true


## Where basin k of the channel is.
func _basin(k: int) -> Vector2:
	var n := int(book.get("basins", 7))
	return ring_mid() + Vector2.from_angle(-PI * 0.5 + (float(posmod(k, n)) + 0.5) * TAU / float(n)) * ring_half()


func _tick_waves(delta: float) -> void:
	if wave < 0:
		return
	if wait_t >= 0.0:
		wait_t -= delta
		if wait_t < 0.0:
			_send()
	elif not due.is_empty():
		var now: Array = []
		for idx in due.keys():
			due[idx] -= delta
			if due[idx] <= 0.0:
				now.append(idx)
				due.erase(idx)
		if not now.is_empty():
			_send(now)
	elif _missing(wave).is_empty():
		if wave + 1 < WAVES.size():
			wave += 1
			wait_t = float(WAVE_GAP)
			_tell(SAYS["last" if wave == WAVES.size() - 1 else "wave"], 3.0)
			Sfx.play(game, "rumble", -14.0, 1.1)
			_save()
		else:
			wave = -1
			_save()
		return
	# Everybody gone, or down: the rest of them leave.
	gone_t = gone_t + delta if _nearest_up() > LEFT_FAR * TILE else 0.0
	if gone_t >= float(GIVE_UP):
		_leave()


func _nearest_up() -> float:
	var best := INF
	for p in players:
		if is_instance_valid(p) and not p.is_down:
			best = minf(best, p.global_position.distance_to(altar_at()))
	return best


func _leave() -> void:
	wave = -1
	wait_t = -1.0
	gone_t = 0.0
	due.clear()
	var foes = _foes()
	if foes != null and foes.packs.has(group):
		foes._sleep(group)
	_tell(SAYS["left"])
	_save()


## The bowl is full: it runs over, along the cut, up the door, and the door gives.
func _tick_open(delta: float) -> void:
	if open_t < 0.0:
		if fell.size() >= total() and motes.is_empty() and wave < 0 and not is_open():
			open_t = 0.0
			Sfx.play(game, "squish", -8.0, 0.5)
		return
	var was := open_t
	open_t += delta
	cut.queue_redraw()
	wet.queue_redraw()
	if was <= RUN and open_t > RUN:
		slab.queue_redraw()
		Sfx.play(game, "thud", -8.0, 0.6)
	if was < RUN + 0.7 and open_t >= RUN + 0.7:
		game.find_room(int(plan["veil"]))
		Sfx.play(game, "gate", -6.0, 0.7)
		_tell(SAYS["open"])
		_show_cavern()
		slab.queue_redraw()
		_save()
	if open_t >= RUN + 1.5:
		open_t = -1.0
		cut.queue_redraw()
		wet.queue_redraw()


func tick(delta: float) -> void:
	if not ok():
		return
	clock += delta
	if not _lit:
		_light_up()
	_tick_waves(delta)
	if not motes.is_empty():
		for m in motes:
			m[1] += delta
		var before := motes.size()
		motes = motes.filter(func(m): return m[1] < MOTE)
		if motes.size() != before:
			Sfx.play(game, "squish", -14.0, 1.2)
			bowl.queue_redraw()
			while filled.size() < fell.size() - motes.size():
				filled.append(clock)
		air.queue_redraw()
	if not filled.is_empty() and clock - float(filled.back()) < FILLS + 0.1:
		wet.queue_redraw()
	_tick_open(delta)
	if not _told_fall and not is_open() and plan["spill"].any(func(o): return int(o["k"]) < 2 and _nearest((Vector2(o["tile"]) + Vector2(0.5, 0.5)) * TILE) < 2.5 * TILE):
		_told_fall = true
		if plan["fall"].all(func(t): return LandMap.rocky(map.kind(t.x, t.y))):
			_tell(SAYS["fall"])
	if not _told and not is_open() and _nearest(altar_at()) < 6.0 * TILE:
		_told = true
		if fell.is_empty():
			_tell(SAYS["first"])


# --- What is drawn by code --------------------------------------------------------------------------------------

const WET := [Color8(58, 8, 14), Color8(98, 14, 20), Color8(142, 24, 28), Color8(186, 48, 42)]


## Each drop is a few pixels with a tail, in a low bow from where one fell to the basin that is next to fill.
func _draw_motes(n: Piece) -> void:
	for m in motes:
		for k in 5:
			var t := (float(m[1]) - 0.05 * k) / MOTE
			if t <= 0.0:
				continue
			t = t * t * (3.0 - 2.0 * t)
			var a: Vector2 = m[0]
			var b: Vector2 = m[3]
			var at := a.lerp(b, t) + Vector2(float(m[2]) * 22.0, -46.0) * sin(t * PI)
			var s := PX * float([4, 3, 3, 2, 1][k])
			n.draw_rect(Rect2((at - Vector2(s, s) * 0.5).snapped(Vector2(PX, PX)), Vector2(s, s)), WET[[3, 2, 2, 1, 1][k]])


## The cut in the floor from the altar's back to the door: two pixels of dark with a light lip, and what runs in it.
func _draw_cut(n: Piece) -> void:
	var to := door_at() - altar_at()
	var from := Vector2(0, -26)
	var steps := int((from.y - to.y) / PX)
	var wet := 1.0 if is_open() else clampf(open_t / RUN, 0.0, 1.0)
	for k in steps:
		var t := float(k) / float(steps)
		var x := lerpf(from.x, to.x, smoothstep(0.15, 0.85, t)) + sin(float(k) * 0.16) * 1.6
		var at := Vector2(x, from.y - float(k) * PX).snapped(Vector2(PX, PX))
		n.draw_rect(Rect2(at + Vector2(-PX, 0), Vector2(PX, PX)), Color(0.07, 0.07, 0.09, 0.9))
		n.draw_rect(Rect2(at + Vector2(PX * 2.0, 0), Vector2(PX, PX)), Color(0.55, 0.58, 0.6, 0.45))
		var c := Color(0.11, 0.11, 0.14, 0.95)
		if t < wet:
			c = WET[1 if is_open() and open_t < 0.0 else (3 if (k + int(clock * 20.0)) % 9 == 0 else 2)]
		n.draw_rect(Rect2(at, Vector2(PX * 2.0, PX)), c)


# --- The save ---------------------------------------------------------------------------------------------------

func world_data() -> Dictionary:
	if not ok():
		return {}
	var out: Array = fell.keys()
	out.sort()
	var had: Array = spent.keys()
	had.sort()
	return {"fault": {"fell": out, "spent": had}}


func set_world_data(d) -> void:
	if not ok():
		return
	if d is Dictionary and (d as Dictionary).get("fault") is Dictionary and d["fault"].get("fell") is Array:
		for v in d["fault"]["fell"]:
			if (v is float or v is int) and int(v) >= 0 and int(v) < total():
				fell[int(v)] = true
		if d["fault"].get("spent") is Array:
			for v in d["fault"]["spent"]:
				if (v is float or v is int) and int(v) >= 0 and int(v) < total():
					spent[int(v)] = true
	if is_open():
		for k in total():
			fell[k] = true
	filled.clear()
	for k in fell.size():
		filled.append(-FILLS)
	wet.queue_redraw()
	_show_cavern()
	bowl.queue_redraw()
	cut.queue_redraw()
	slab.queue_redraw()


## Is this ground the Fault's (build.gd: nothing is built on it)? The way up from the rockfall and the altar ground: a
## wall there would shut the waves out.
func holds(t: Vector2i) -> bool:
	return ok() and FaultPlan.ways(plan).has(t)


## Online: what must be the same on both computers (README, "Playing online"; asked by the Highlands' own `net_state`).
func net_state() -> Array:
	var out: Array = fell.keys()
	out.sort()
	var had: Array = spent.keys()
	had.sort()
	var next: Array = due.keys()
	next.sort()
	return [out, wave, wait_t, gone_t, open_t, had, next.map(func(idx): return [idx, due[idx]])]
