extends SceneTree
## A CAVE WALL'S SIDES (version 167). Where a wall steps a tile forward, its painted face ends sideways against rock.
## Until version 166 it ended there on the tile's own line: a dead straight upright line up to 57 pixels long against
## the lit top, plainest in the dark (the Overseer, just inside the Hound Den's mouth, world 424242). It must end as
## uneven rock (painted_land.gd `_uneven_sides`). Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_sides.gd

const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Painted := preload("res://scripts/highlands/painted_land.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const PX := Painted.PX
const MOST := 24          # the longest straight upright side that may stand (20 is the longest there is in three worlds)

## The chunks whose sides were the longest in version 166's pictures, and how long (pixels).
const WORST := {
	424242: {Vector2i(38, 27): 57, Vector2i(28, 32): 54, Vector2i(26, 33): 52, Vector2i(21, 24): 52, Vector2i(36, 28): 52, Vector2i(37, 16): 51},
	77: {Vector2i(17, 26): 54, Vector2i(20, 36): 50, Vector2i(31, 19): 50},
	31: {Vector2i(8, 19): 54, Vector2i(29, 20): 51, Vector2i(27, 21): 51},
}

var fails := 0
var checks := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print("PASS  " if ok else "FAIL  ", what)


func _init() -> void:
	await physics_frame
	Painter.load_kit()
	_rule()
	for s: int in WORST:
		_worst(s)
	print("%s  the walls' sides: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _worst(world: int) -> void:
	var m: LandMap = WorldGen.make(world, WorldGen.FIRST)       # (the lands and chunks it was found on)
	Snow.stamp(m, [])
	m.index()
	for c: Vector2i in WORST[world]:
		var img: Image = Painted.paint(m, c.x, c.y, Painter.art, Painter.sheets, null)["img"]
		var best := longest(img.get_data())
		_check(int(best[0]) <= MOST and int(best[3]) >= 50, "world %d, chunk %s: no wall's side is a straight upright line (the longest is %d rows, at %d, %d; %d in version 166; %d rows of sides)"
				% [world, c, best[0], best[1], best[2], WORST[world][c], best[3]])


## The longest run of rows in which a wall face ends at one and the same column against the rock's top: how long, the
## column, its first row, and how many such rows there are in all.
static func longest(d: PackedByteArray) -> Array:
	var best := [0, 0, 0, 0]
	for side: int in [1, -1]:
		for x in range(1, PX - 1):
			var n := 0
			for y in PX:
				var at := (y * PX + x) * 4 + 3
				if Painted.face_up(d[at]) > 0 and Painted.is_top(d[at + side * 4]):
					n += 1
					best[3] += 1
					if n > int(best[0]):
						best = [n, x, y - n + 1, best[3]]
				else:
					n = 0
	return best


## The rule by itself, on one row of face 60 wide: what a side loses becomes the rock's top one step deep, the new
## edge blends in, and nothing is lost where the face's top runs down or where only a sliver of rock is past it.
func _rule() -> void:
	var cuts: Array = []
	for one: Array in [[100, 60], [2, 60], [100, Painted.LIP], [100, 14]]:
		var room: int = one[0]
		var O := PackedByteArray()
		O.resize(Painted.RW)
		O.fill(1)
		var F := PackedByteArray()
		F.resize(Painted.RW)
		var D := F.duplicate()
		var S := F.duplicate()
		S.fill(255)
		var T := F.duplicate()
		var wide := 60
		var top := int(one[1])
		if top == 14:
			wide = 14
			top = 60
		T.fill(top)
		var from := 300
		for q in range(from - room, from + wide):
			O[q] = 0
		for q in wide:
			F[from + q] = 1
		Painted._uneven_sides(PackedInt32Array([from, 1, wide, 1]), O, F, D, S, T, Painted.noise[2], 4000, 9000)
		var cut := 0
		while cut < wide and F[from + cut] == 2 and D[from + cut] == 1:
			cut += 1
		var fine := F.count(1) == wide - cut and D.count(1) == cut
		for q in mini(Painted.LIP, wide - cut):
			fine = fine and S[from + cut + q] == q
		cuts.append(cut if fine else -1)
	_check(int(cuts[0]) >= 0 and int(cuts[0]) <= Painted.SIDE_MOST + 3 and int(cuts[1]) == 0 and int(cuts[2]) == 0 and int(cuts[3]) == 14,
			"a side loses up to %d pixels to the rock's top, none beside a sliver of rock or where the face's top runs down, and a face 14 wide is gone (%s)" % [Painted.SIDE_MOST + 3, str(cuts)])
