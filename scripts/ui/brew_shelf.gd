extends RefCounted
## THE HEATHER ON THE BREWING STAND (31 December 2026; scripts/highlands/traces.gd has what each does): a potion takes two, and
## whoever has some that a plant has touched sees under the potions the two that go in, and all they have to choose from. A press
## puts the pointed one in, and the one that has been in longest comes out. The bottles above are at once in the colour that
## would come of it, and the card says what it does. With plain heather alone there is nothing to choose and none of this is there.
##
## It is a part of the station's screen (station_screen.gd): down from the potions with the stick, the d-pad or the keys, or the
## mouse. Claude's: the touched ones are in it as the stand is opened (the first thing seen is a bottle in another colour), but
## once those are used up plain heather takes their place, never another kind that nobody chose.

const Traces := preload("res://scripts/highlands/traces.gd")
const Crafted := preload("res://scripts/ui/crafted.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")

const COLS := 8
const ONE := Vector2(34, 34)            # a heather's slip ...
const PITCH := Vector2(37, 38)
const PLACE := Vector2(30, 30)          # ... and one of the two places
const CHOICES := 82.0                   # the slips begin this far right of the places
const WORDS := 30.0                     # room under them for what the pointed one does
const GLINT := Color("#fff3cf")

var screen                              # scripts/ui/station_screen.gd
var mix: Array = [Traces.HEATHER, Traces.HEATHER]      # the two that go in, the one longer in first
var all: Array = []                     # [[which, how many]]: what there is to choose from
var at := -1                            # the one the cursor is on (-1: it is on the potions)
var rects: Array = []                   # for the mouse: [[Rect2, which of `all`]]


## The stand is opened: what there is to put in.
func open() -> void:
	at = -1
	all = screen.stations.heathers(screen.who) if screen.kind == "brew" else []
	mix = []
	var touched := all.filter(func(h): return h[0] != Traces.HEATHER)
	touched.sort_custom(func(a, b): return a[1] > b[1])
	_fill(touched + all.filter(func(h): return h[0] == Traces.HEATHER))


## Something was brewed: whatever is no longer there comes out, and plain heather goes in.
func again() -> void:
	all = screen.stations.heathers(screen.who) if screen.kind == "brew" else []
	at = mini(at, all.size() - 1) if on() else -1
	var had := mix
	mix = []
	for h in had:
		if _left(h) > 0:
			mix.append(h)
	_fill(all.filter(func(h): return h[0] == Traces.HEATHER) + all.filter(func(h): return h[0] != Traces.HEATHER))


func _fill(from: Array) -> void:
	for h in from:
		while mix.size() < Traces.PLACES and _left(h[0]) > 0:
			mix.append(h[0])
	while mix.size() < Traces.PLACES:
		mix.append(Traces.HEATHER)      # (short of heather: the card says how many it takes)


## How many of this one there are besides those that are in.
func _left(id: String) -> int:
	for h in all:
		if h[0] == id:
			return int(h[1]) - mix.count(id)
	return 0


## Is there anything to choose?
func on() -> bool:
	return screen.kind == "brew" and all.any(func(h): return h[0] != Traces.HEATHER) and not screen.keys().is_empty()


## A potion's whole name with what is in it.
func whole(id: String) -> String:
	return screen.stations.brewed(id, mix) if screen.kind == "brew" and id in Traces.POTIONS else id


## The heather that goes into a recipe: none into what is no potion of the moor's (the better stand's poison cure), nor into a better stand.
func into(key: String) -> Array:
	return mix if screen.kind == "brew" and key in Traces.POTIONS else []


## What it does besides, in lines ([] plain). What a good pair does more is not told: the bottle glints.
func says() -> Array:
	return Traces.lines(Traces.plants(whole(Traces.POTIONS[0])), false)


func glints() -> bool:
	return screen.kind == "brew" and not Traces.pair_of(Traces.plants(whole(Traces.POTIONS[0]))).is_empty()


## The cursor goes along (dx) or up or down (dy). False: it stays among the potions, which see to it themselves.
func step(dx: int, dy: int) -> bool:
	if not on() or at < 0 and dy == 0:
		return false
	var lines := (all.size() - 1) / COLS + 1
	if at < 0:
		at = mini((lines - 1 if dy < 0 else 0) * COLS + mini(screen.row * 2, COLS - 1), all.size() - 1)
	elif dx != 0:
		var from := at / COLS * COLS
		at = from + posmod(at - from + dx, mini(COLS, all.size() - from))
	else:
		var to := at / COLS + dy
		at = -1 if to < 0 or to >= lines else mini(to * COLS + at % COLS, all.size() - 1)
	Sounds.play(screen, "ui_move", "click", -16.0)
	return true


## A press on the pointed one puts it in, and the one longest in comes out. False: the cursor is on a potion.
func press() -> bool:
	if not on() or at < 0:
		return false
	var id: String = all[at][0]
	var stays: String = mix[1]
	if _left(id) + (1 if mix[0] == id else 0) > 0:
		mix = [stays, id]
		Sounds.play(screen, "ui_put", "pickup", -13.0, 1.25)
	else:
		Sounds.play(screen, "ui_no", "click", -14.0, 0.7)
	return true


## The mouse is here: the cursor goes on the heather under it. False: there is none.
func point(m: Vector2) -> bool:
	for r in rects if on() else []:
		if (r[0] as Rect2).has_point(m):
			at = r[1]
			return true
	return false


# --- Drawing ---------------------------------------------------------------------------------------------------------------------

## How much taller it makes the board.
func height() -> float:
	return PITCH.y * float((all.size() - 1) / COLS + 1) + WORDS if on() else 0.0


## `from`: the corner of the strip under the potions.
func draw(ci: CanvasItem, from: Vector2) -> void:
	rects = []
	if not on():
		return
	for k in Traces.PLACES:
		var r := Rect2(from + Vector2(float(k) * 34.0, 3.0), PLACE)
		Crafted.slip(ci, r, false, false, false)
		ItemArt.draw_small(ci, "" if _short(k) else mix[k], r)
	ci.draw_rect(Rect2(from + Vector2(CHOICES - 9.0, 5.0), Vector2(1, 26)), Color(Crafted.PALE, 0.35))
	for n in all.size():
		var r := Rect2(from + Vector2(CHOICES + float(n % COLS) * PITCH.x, float(n / COLS) * PITCH.y), ONE)
		rects.append([r, n])
		var left := _left(all[n][0])
		r = Crafted.slip(ci, r, n == at, left <= 0, false)
		ItemArt.draw_small(ci, all[n][0], r, Color(1, 1, 1, 1.0 if left > 0 else 0.45))
		if left > 1:
			Crafted.ink(ci, r.end - Vector2(20, 13), str(left), "small", Crafted.INK, HORIZONTAL_ALIGNMENT_RIGHT, 17.0)
		if n == at:
			Crafted.cursor(ci, r)
	if at >= 0:
		var id: String = all[at][0]
		var said: String = Bag.name_of(id) + ("" if id == Traces.HEATHER else ": " + str(Traces.PLANTS[Traces.key(id)][0]))
		var y := from.y + height() - WORDS + 4.0
		for line in Plain.lines(said, "text", 372.0).slice(0, 2):
			Plain.text(ci, Vector2(from.x, y), line, "text", Crafted.PALE)
			y += 12.0


## Is this place empty, for want of heather?
func _short(k: int) -> bool:
	return mix.slice(0, k + 1).count(mix[k]) > _left(mix[k]) + mix.count(mix[k])


## Two that go well together: a small light comes and goes on the bottle at `mid`.
func glint(ci: CanvasItem, mid: Vector2) -> void:
	if not glints():
		return
	var k := fmod(screen.t, 1.5)
	var spot: Vector2 = mid + [Vector2(-7, -3), Vector2(6, 9), Vector2(3, -12)][int(screen.t / 1.5) % 3]
	var big := 1.0 + roundf(4.0 * maxf(0.0, 1.0 - absf(k - 0.35) / 0.35))
	if k < 0.7:
		ci.draw_rect(Rect2(spot - Vector2(big, 0), Vector2(big * 2.0 + 1.0, 1)), Color(GLINT, 0.9))
		ci.draw_rect(Rect2(spot - Vector2(0, big), Vector2(1, big * 2.0 + 1.0)), Color(GLINT, 0.9))
