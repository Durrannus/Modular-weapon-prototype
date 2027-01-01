extends RefCounted
## A BUILT WALL TILE'S PICTURE (version 143): the art thread's THIN WALL rule (base-building-v1,
## code/scene.py `bars` and `build`; Darren, 22 December 2026: "Walls are good and yes I want it like this"), worked out
## for one tile from the walls round it.
##
## A wall is a 12 px bar inside its tile, 56 px tall. A bar running left to right is the tile's bottom 12 rows: a 12 px
## strip of top 28 px above the tile, then the 56 px face ending on the tile's bottom edge. A bar running up the screen
## is the tile's columns 14 to 25: its top drawn 56 px up, and its 12 x 56 end face where the run stops. Corners and T
## joins hold both. 1 px ink round every top (tops of neighbouring tiles are one top), a lit row where a top meets the
## face under it, ink down each end of a run of faces, beside a door and along the foot. On grass a few 1 to 4 px
## notches are cut out of the face's foot so grass comes over it. A door's tile (a door in a left-to-right wall) keeps
## the wall's top as its lintel and no face: the door's own picture stands there.
##
## `tile_image` gives the tile's own pixels as a 40 x 96 picture (its top left corner 56 px above the tile's): tiles
## further down the screen own what they draw over it, as in the art thread's picture, and the game sorts the tiles'
## sprites by their bottom edges. The textures are read by world pixel, so runs join. STAND-IN art (art/build/).

const Pieces := preload("res://scripts/highlands/build_pieces.gd")
const Art := preload("res://scripts/art.gd")

const T := Pieces.T
const FH := Pieces.FH
const TH := Pieces.TH
const W := T * 3                  # the window worked in: the tile, and one each side ...
const H := 100                    # ... from 58 px above the tile to 2 px under it
const UP := 58
const INK := [11, 10, 9]
const LIT := {Pieces.WOOD: [129, 89, 58], Pieces.STONE: [90, 103, 109], Pieces.OAK: [158, 125, 78]}
const NAMES := {Pieces.WOOD: "wood", Pieces.STONE: "stone", Pieces.OAK: "oak"}

static var ready := false
static var tex := {}              # name -> [PackedByteArray RGBA, width, height]
static var _pics := {}            # a picture of art/build/ -> its texture (made once)


static func load_art() -> void:
	if ready:
		return
	for n in ["wood_wall_face", "stone_wall_face", "wood_wall_top", "wood_wall_top_upright", "stone_wall_top", "oak_wall_face", "oak_wall_top", "oak_wall_top_upright"]:
		var im := Art.image("res://art/build/%s.png" % n)
		if im == null:
			return
		im.convert(Image.FORMAT_RGBA8)
		tex[n] = [im.get_data(), im.get_width(), im.get_height()]
	ready = true


## A piece's own picture (art/build/<name>.png), or null. "door_open_front" has the dark of its doorway cut out (the
## art thread's rule: pixels darker than 60 in all, right of column 7), so what stands behind an open door shows; and
## "door_leaf" is the shut door mirrored, the leaf of an open side door.
static func pic(name: String) -> Texture2D:
	if _pics.has(name):
		return _pics[name]
	var im := Art.image("res://art/build/%s.png" % ("door_front" if name == "door_leaf" else ("oak_door_front" if name == "oak_door_leaf" else name)))
	var t: Texture2D = null
	if im != null:
		im = im.duplicate()
		im.convert(Image.FORMAT_RGBA8)
		if name.ends_with("door_open_front"):
			for y in im.get_height():
				for x in range(8, im.get_width()):
					var c := im.get_pixel(x, y)
					if c.a > 0.0 and c.r8 + c.g8 + c.b8 < 60:
						im.set_pixel(x, y, Color(0, 0, 0, 0))
		if name.ends_with("door_leaf"):
			im.flip_x()
		t = ImageTexture.create_from_image(im)
	_pics[name] = t
	return t


## Lays one wall tile into the window: its top, 56 px up, and its face under it where the wall does not go on below.
static func _stand(km: PackedByteArray, own: PackedByteArray, n: int, X: int, Y0: int, form: Array, on: Array, face: bool) -> void:
	var t1 := Y0 + T - FH
	for cx in T:
		var side := Pieces.part(cx)
		var a := int(form[side])
		if a >= T:
			continue
		var code := 5 if a < T - TH and side == 1 else 1
		for gy in range(maxi(Y0 + a - FH, 0), mini(t1, H)):
			km[gy * W + X + cx] = code
			own[gy * W + X + cx] = n
		if bool(on[side]):
			continue              # the run goes on south: no end to see
		for gy in range(maxi(t1, 0), mini(Y0 + T, H)):
			km[gy * W + X + cx] = 2 if face else 3
			own[gy * W + X + cx] = n if face else 0


static func _is_top(k: int) -> bool:
	return k == 1 or k == 5


## The picture of the wall (or the door's lintel) on tile (x, y), or null when nothing of it shows. `grass`: the ground
## at its foot is bare (no laid or dug floor), so grass comes over the foot.
static func tile_image(walled: Dictionary, x: int, y: int, grass: bool) -> Image:
	if not ready:
		load_art()
	if not ready:
		return null
	var km := PackedByteArray()       # 0 nothing, 1 a top (boards left to right), 5 a top (boards up the screen), 2 a face, 3 a doorway
	km.resize(W * H)
	var own := PackedByteArray()      # which of the window's wall tiles the pixel is of (0: none)
	own.resize(W * H)
	var ox := x * T - T
	var oy := y * T - UP
	var n := 0
	var mine := 0
	var mats: Array = [0]             # each wall tile's material, by its number in `own`
	for ty in range(y - 1, y + 3):
		for tx in range(x - 1, x + 2):
			var c := Pieces.piece(walled, tx, ty)
			if c == 0 or c == Pieces.SIDE_DOOR:
				continue
			n += 1
			mats.append(Pieces.mat_of(walled, tx, ty))
			if tx == x and ty == y:
				mine = n
			_stand(km, own, n, tx * T - ox, ty * T - oy, Pieces.shape(walled, tx, ty), Pieces.goes_on(walled, tx, ty), c != Pieces.DOOR)
	if mine == 0:
		return null
	var mat := Pieces.mat_of(walled, x, y)
	var lit: Array = LIT[mat]
	var of := str(NAMES[mat])
	var face_t: Array = tex[of + "_wall_face"]
	var top_t: Array = tex[of + "_wall_top"]
	var top_up: Array = tex.get(of + "_wall_top_upright", top_t)
	var out := PackedByteArray()
	out.resize(T * (T + FH) * 4)
	var seen := false
	for r in T + FH:
		var gy := r + 2
		var wy := oy + gy
		for cx in T:
			var gx := T + cx
			var i := gy * W + gx
			if own[i] != mine:
				continue
			seen = true
			var k := km[i]
			var wx := ox + gx
			var o := (r * T + cx) * 4
			var rgb: Array = INK
			if _seam(km, own, mats, i, mat):
				pass                      # (wood meets stone: a line between them)
			elif _is_top(k):
				if _is_top(km[i - 1]) and _is_top(km[i + 1]) and _is_top(km[i - W]) and _is_top(km[i + W]):
					var j := i + W
					var ink_under := not (_is_top(km[j - 1]) and _is_top(km[j + 1]) and _is_top(km[j + W]))
					if ink_under and (km[i + 2 * W] == 2 or km[i + 2 * W] == 3):
						rgb = lit
					else:
						var t: Array = top_up if k == 5 else top_t
						var si := (posmod(wy, int(t[2])) * int(t[1]) + posmod(wx, int(t[1]))) * 4
						rgb = [t[0][si], t[0][si + 1], t[0][si + 2]]
			else:
				var l := km[i - 1]
				var rr := km[i + 1]
				if not (l == 0 or l == 3 or rr == 0 or rr == 3 or km[i + W] == 0):
					var row := wy - ((y + 1) * T - FH)
					var si := (clampi(row, 0, FH - 1) * int(face_t[1]) + posmod(wx, int(face_t[1]))) * 4
					rgb = [face_t[0][si], face_t[0][si + 1], face_t[0][si + 2]]
			out[o] = rgb[0]
			out[o + 1] = rgb[1]
			out[o + 2] = rgb[2]
			out[o + 3] = 255
	if not seen:
		return null
	if grass:
		_notch(out, km, own, mine, Pieces.hash3(x, y, 91))
	return Image.create_from_data(T, T + FH, false, Image.FORMAT_RGBA8, out)


## Is the pixel left of this one, or over it, the same kind of thing in the other material?
static func _seam(km: PackedByteArray, own: PackedByteArray, mats: Array, i: int, mat: int) -> bool:
	for j in [i - 1, i - W]:
		if own[j] > 0 and int(mats[own[j]]) != mat and _is_top(km[j]) == _is_top(km[i]):
			return true
	return false


## Grass comes over the foot of a face that stands on bare ground: notches of 1 to 4 px, every 3 to 8.
static func _notch(out: PackedByteArray, km: PackedByteArray, own: PackedByteArray, mine: int, dice: int) -> void:
	var s := dice
	var foot := (T + FH - 1 + 2) * W + T
	var nxt := s % 5
	for cx in T:
		if own[foot + cx] != mine or km[foot + cx] != 2 or cx < nxt:
			continue
		s = (s * 1103515245 + 12345) & 0x7fffffff
		var hh := [1, 2, 2, 3, 4][(s >> 8) % 5] as int
		for up in hh:
			out[((T + FH - 1 - up) * T + cx) * 4 + 3] = 0
		if (s >> 14) % 2 == 0 and cx + 1 < T and own[foot + cx + 1] == mine:
			for up in maxi(1, hh - 1):
				out[((T + FH - 1 - up) * T + cx + 1) * 4 + 3] = 0
		nxt = cx + 3 + (s >> 18) % 6
