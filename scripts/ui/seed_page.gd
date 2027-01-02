extends RefCounted
## PIP'S SEED BAG ON THE INVENTORY'S SCREEN (version 182; the bag itself: scripts/highlands/seed_bag.gd and bag.gd). Static: every
## function gets the screen (pack_screen.gd, `s`) and the player (`i`).
##
## Shut it hangs beside the inventory, outside the slots, with how many seeds are in it. Opened (the cursor goes up to it and A; R3
## or F from anywhere; a click) its own pockets take the inventory's place, one for each kind there is: so the cursor, the mouse, the
## chest, dropping and the bar all work in it as they do in the inventory. What is picked in it goes into the hand, in the bar's one
## seed slot. The pictures are STAND-INS (tools/new_art/make_seed_bag.py).

const Art := preload("res://scripts/art.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Sounds := preload("res://scripts/sounds.gd")
const FarmPlants := preload("res://scripts/highlands/farm_plants.gd")

const ID := "seed_bag"
const SIDE := 3                    # the cursor is on it (pack_screen.gd View `side`)
const ROWS := 4                    # of pockets in it (more if there are ever more kinds than fit)
const AT := Vector2(418, 51)       # where it hangs, in the 640 x 360 view: on a cord from the inventory, over the satchel ...
const SIZE := Vector2(36, 37)
const ON_LID := Vector2(400, -29)  # ... beside an open chest it stands on the near end of its lid (from the lid's top) ...
const CORD := [Vector2(398, 78), Vector2(408, 79), Vector2(424, 64)]      # from the inventory's edge, sagging, to its neck
const ROPE := [Color8(112, 84, 48), Color8(200, 164, 102)]
const OPEN_AT := Vector2(168, 2)   # ... and where the open one lies, over the inventory's own place
const INK := Color8(52, 42, 24)
const HEAD := "SEEDS"


## Has player i one on the screen now?
static func here(s, i: int) -> bool:
	return s.is_open(i) and s._bag(i).seed_bag and (s.views[i].chest >= 0 or s.views[i].page == 0)


## Is it open?
static func opened(s, i: int) -> bool:
	return here(s, i) and s.views[i].seeds


static func rect(s, i: int) -> Rect2:
	if s.plain():
		return Rect2(AT if s.views[i].chest < 0 else Vector2(ON_LID.x, ON_LID.y + float(s._sat_chest(i).get("lid_top", 78))), SIZE)
	var r: Rect2 = s.plate(i)      # (two at one screen: small, between the bag's name and how full it is)
	return Rect2(Vector2(r.position.x + 102.0, r.position.y + 4.0), (SIZE * 0.5).ceil())


static func rows() -> int:
	return maxi(ROWS, ceili(FarmPlants.SEEDS.size() / float(Bag.COLS)))


## What lies in its pocket n: [what, how many], [] for none.
static func in_slot(s, i: int, n: int) -> Array:
	var kinds: Array = s._bag(i).seeds_listed()
	return [kinds[n], int(s._bag(i).seeds[kinds[n]])] if n >= 0 and n < kinds.size() else []


## It is opened or shut. Nothing but this screen changes, so the other computer need not be told.
static func turn(s, i: int) -> void:
	var v = s.views[i]
	if not here(s, i) or not v.held.is_empty():
		return
	v.seeds = not v.seeds
	v.note_until = -9.0
	if v.seeds:
		v.pack_slot = v.slot
		v.slot = 0
	else:
		v.slot = v.pack_slot
	v.side = 0
	Sounds.play(s, "ui_open" if v.seeds else "ui_back", "click", -12.0, 1.1 if v.seeds else 0.8)


## The cursor goes up to it from the top row of whatever is beside it, and back. True if this step was that.
static func moves(s, i: int, d: Vector2i) -> bool:
	var v = s.views[i]
	if not here(s, i) or not v.held.is_empty():
		return false
	if v.side == SIDE:
		if d.y > 0:
			v.side = v.came
		elif d.x < 0:
			v.side = 0
			v.slot = Bag.COLS - 1
		elif d.x > 0:
			v.side = 1
			v.cell = Vector2i.ZERO
			v.cslot = 0
	elif d.y < 0 and (v.side == 0 and v.slot < Bag.COLS or v.side == 1 and (v.cslot < s._grid(i).x if v.chest >= 0 else v.cell.y == 0)):
		v.came = v.side
		v.side = SIDE
	else:
		return false
	v.note_until = -9.0
	Sounds.play(s, "ui_move", "click", -18.0)
	return true


## The mouse is on it.
static func points(s, i: int, m: Vector2) -> bool:
	var v = s.views[i]
	if not here(s, i) or not v.held.is_empty() or not rect(s, i).has_point(m):
		return false
	if v.side != SIDE:
		v.came = v.side if v.side < 2 else 0
	v.side = SIDE
	return true


## The kind the cursor is on goes into the hand, in the bar's seed slot.
static func picks(s, i: int, id: String) -> void:
	if s.tools.seed_in_hand(i, id) >= 0:
		Sounds.play(s, "ui_wear", "pickup", -9.0, 1.1)
	else:
		s.say(i, "The bar is full. Take something off first.")
		Sounds.play(s, "ui_no", "click", -14.0, 0.7)


## What the buttons do while the cursor is on it ("": nothing of its own).
static func hint(s, i: int, pad: bool) -> String:
	return "%s: %s" % ["A" if pad else "E", "shut" if s.views[i].seeds else "open"]


## The button that opens it from anywhere, for a line of them.
static func way_in(s, i: int, pad: bool) -> String:
	return "%s: seeds     " % ("R3" if pad else "F") if here(s, i) and not s.views[i].seeds and s.views[i].side != SIDE and s.views[i].held.is_empty() else ""


static func told(s, i: int) -> Dictionary:
	var n: int = s._bag(i).seeds_held()
	return {"name": Bag.name_of(ID), "state": "%d seed%s in it" % [n, "" if n == 1 else "s"], "text": Bag.text_of(ID)}


# --- Drawing -------------------------------------------------------------------------------------------------------------

## The open one, in the inventory's place.
static func draw_open(s) -> void:
	s.root.draw_texture(Art.texture("ui/satchel/seed_bag_open.png"), OPEN_AT)


static func draw_label(s, mid: Vector2) -> void:
	Plain.text(s.root, mid - Vector2(40.0, 1.0), "Seeds", "text", INK, HORIZONTAL_ALIGNMENT_CENTER, 80.0, false)


## The one that hangs there, and how many are in it.
static func draw(s, i: int) -> void:
	if not here(s, i):
		return
	var r := rect(s, i)
	var on: bool = s.views[i].side == SIDE
	if s.plain() and s.views[i].chest < 0:
		_draw_cord(s.root)
		Plain.text(s.root, Vector2(r.get_center().x - 40.0, r.position.y - 12.0), HEAD, "caps", Plain.HEAD, HORIZONTAL_ALIGNMENT_CENTER, 80.0)
	s.root.draw_texture_rect(Art.texture("ui/satchel/seed_bag_%s.png" % ("slack" if s.views[i].seeds else "shut")), r, false)
	if s.plain():
		Plain.text(s.root, Vector2(r.position.x, r.end.y - 10.0), str(s._bag(i).seeds_held()), "small", Plain.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 3.0)
		if on:
			s._sat_cursor(r)
	elif on:
		s._draw_brackets(i, r)


static func _draw_cord(ci: CanvasItem) -> void:
	for k in 25:
		var at := (CORD[0] as Vector2).lerp(CORD[1], k / 24.0).lerp((CORD[1] as Vector2).lerp(CORD[2], k / 24.0), k / 24.0).round()
		ci.draw_rect(Rect2(at, Vector2(2, 2)), ROPE[0])
		ci.draw_rect(Rect2(at, Vector2(1, 1)), ROPE[1])
