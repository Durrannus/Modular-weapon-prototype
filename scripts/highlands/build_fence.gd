extends RefCounted
## OAK FENCES AND THEIR GATE (31 December 2026; the better workbench's: README, "Better stations"). A fence is a post with
## rails to whatever fence, gate, wall or door stands beside it; it joins by itself as walls do, stops everybody who walks,
## and shuts nobody's room (it is no wall: it keeps nothing out that flies or shoots). A gate opens and shuts as a door does.
##
## They are "things" of build.gd's (saved as [id, x, y, v]; v 1: the gate stands open), 1 tile each; build.gd asks here
## for their pictures and what stops you, and says when something beside one came or went. STAND-IN art (make_oak.py).

const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const BuildArt := preload("res://scripts/highlands/build_art.gd")

const E := 1                      # the sides, as the pictures are named; the rail to the south is the next post's own
const W := 2
const N := 4
const S := 8
const WAYS := {E: Vector2i(1, 0), W: Vector2i(-1, 0), N: Vector2i(0, -1), S: Vector2i(0, 1)}
const FOOT := Vector2(20, 30)     # where a post stands in its tile, in picture pixels
const AT := Vector2(20, 65)       # ... and in its picture
const THICK := 12.0


static func is_one(id: String) -> bool:
	return (Pieces.PIECES.get(id, {}) as Dictionary).has("fence")


static func is_gate(id: String) -> bool:
	return str((Pieces.PIECES.get(id, {}) as Dictionary).get("fence", "")) == "gate"


## The fence or gate on tile t ("" if none stands there).
static func on(homes, t: Vector2i) -> String:
	var id := str((homes.things.get(homes.key(t), {}) as Dictionary).get("id", ""))
	return id if is_one(id) else ""


## Which sides of tile t have something to join.
static func joins(homes, t: Vector2i) -> int:
	var out := 0
	for way: int in WAYS:
		var o: Vector2i = t + WAYS[way]
		if on(homes, o) != "" or homes.walls.has(homes.key(o)) or homes.doors.has(homes.key(o)):
			out |= way
	return out


## Does a gate with these joins stand in a fence that runs up the screen?
static func upright(sides: int) -> bool:
	return sides & (N | S) != 0 and sides & (E | W) == 0


static func pic(id: String, sides: int, is_open: bool) -> String:
	if is_gate(id):
		return "gate_oak" + ("_up" if upright(sides) else "") + ("_open" if is_open else "")
	return "fence_oak_%d" % (sides & 7)


## What of its tile stops you, as boxes in picture pixels.
static func boxes(id: String, sides: int, is_open: bool) -> Array:
	if is_gate(id):
		var up := upright(sides)
		if is_open:
			return [Rect2(14, 0, 12, 4), Rect2(14, 36, 12, 4)] if up else [Rect2(0, 22, 4, THICK), Rect2(36, 22, 4, THICK)]
		return [Rect2(14, 0, 12, 40)] if up else [Rect2(0, 22, 40, THICK)]
	var out: Array = [Rect2(14, 22, 12, THICK)]
	if sides & E:
		out.append(Rect2(20, 22, 20, THICK))
	if sides & W:
		out.append(Rect2(0, 22, 20, THICK))
	if sides & N:
		out.append(Rect2(14, 0, 12, 30))
	if sides & S:
		out.append(Rect2(14, 30, 12, 10))
	return out


## Stands the one on tile k as it is now (its node made if it has none).
static func stand(homes, k: int) -> void:
	var t: Vector2i = homes.tile_at(k)
	var rec: Dictionary = homes.things[k]
	var id := str(rec["id"])
	var sides := joins(homes, t)
	var is_open := int(rec["v"]) == 1
	var corner: Vector2 = Vector2(t) * homes.TILE
	if rec["node"] == null:
		rec["node"] = homes._sprite(pic(id, sides, is_open), corner + FOOT * homes.PXU - Vector2(0, homes.SORT_BIAS), Vector2(-AT.x, -AT.y + homes.SORT_BIAS / homes.PXU))
	else:
		(rec["node"] as Sprite2D).texture = BuildArt.pic(pic(id, sides, is_open))
	homes._free_nodes(rec["shapes"])
	rec["shapes"] = boxes(id, sides, is_open).map(func(r: Rect2): return homes._box(corner + r.get_center() * homes.PXU, r.size * homes.PXU))
	var nav = homes._nav()
	if nav != null and bool(rec.get("shut", false)) == is_open:      # (told only when it changes: it counts them)
		if is_open:
			nav.unblock(t)
		else:
			nav.block(t)
	rec["shut"] = not is_open


## Something beside tile t came or went: the fences round it stand again as they join now.
static func beside(homes, t: Vector2i) -> void:
	for way: int in WAYS:
		if on(homes, t + WAYS[way]) != "":
			stand(homes, homes.key(t + WAYS[way]))


## The gate on tile k is opened or shut. False if somebody stands in it.
static func use(homes, k: int) -> bool:
	var rec: Dictionary = homes.things[k]
	if int(rec["v"]) == 1 and homes._somebody_in(homes.tile_at(k)):
		return false
	rec["v"] = 0 if int(rec["v"]) == 1 else 1
	stand(homes, k)
	homes.shade.queue_redraw()
	return true
