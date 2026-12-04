extends RefCounted
## Draws a swing path sword from the art in art/swing/ (see art/swing/swing_path.md).
## Everything is in art pixels of the chosen scale ("hand" 1x, "forge" 3x); the
## caller sets the transform. The sword frame is 9 wide in the hand and 45 on the
## forge screen, tip at the top: the blade centred on the frame's middle column,
## the grip below it at (0, blade height).

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Art := preload("res://scripts/art.gd")

const DIR := "swing/"


static func data() -> Dictionary:
	return Art.json("swing/swing_path.json")


## The new look's parts (version 115; Darren, 4 December 2026: "Add these into game"): their pictures are in
## art/swing/new/ and their numbers in its parts.json (tools/new_art/cut_weapons.py), in the same form as the old
## ones, with these differences: a box's "at" is where its picture's top left is (a guard can rise above a grip's join
## row), and the frame's width and a pommel's height are the book's own. In the hand they are drawn Art.NEW_PX world
## units to their pixel (hand_px). A fitting drawn in each metal (a grip, a pommel...) has a picture per metal, and a
## weapon shows the one of its head's metal.
const NEW := "swing/new/parts.json"
const NEW_DIR := "swing/new/"


static func new_book() -> Dictionary:
	return Art.json(NEW)


## Is this part drawn in the new look?
static func is_new(kind: String, id: String) -> bool:
	return (new_book().get(_weapon(kind, id), {}) as Dictionary).get(kind, {}).has(id)


## World units to one of an in-hand picture's pixels, for something drawn at `size` (the player's SIZE): the new
## look's pictures stay one window pixel to their pixel; the old ones were Art.PIXEL and shrank with the player.
static func hand_px(size := 1.0) -> float:
	if new_book().is_empty():
		return Art.PIXEL
	return Art.NEW_PX / maxf(size, 0.05)


static func _k(scale: String) -> float:
	return 1.0 if _base(scale) == "hand" else 3.0  # forge art is 3x (fits the long blade + long grip)


## A hammer's (or a staff's) head can be seen from more than one side in the hand
## (version 83): "hand" is its side, "hand_q" three quarters, "hand_end" end-on at
## a striking face, "hand_back" end-on from behind. A head view is a scale of its
## own for the head only; the haft, the weight and the frame's width go by "hand".
const HEAD_VIEWS := ["hand_q", "hand_end", "hand_back"]

static func _base(scale: String) -> String:
	return "hand" if scale.begins_with("hand") else scale


## The scale to draw a head with for a view ("q", "end", "back" or "" for the side):
## that view if the head has its numbers and its picture, else the nearest it has
## ("back" falls back to "end"), else the side.
static func head_scale(head: String, view: String) -> String:
	for v in (["back", "end"] if view == "back" else [view]):
		var s := "hand_" + str(v)
		if s in HEAD_VIEWS and _entry("blades", head).has(s) and part_texture("blades", head, s) != null:
			return s
	return "hand"


## Frame layout. Hand art has its own smaller layout (swing_path.json "hand_frame"):
## 9 px wide, blade at x 2, pommel 2 px tall. Forge art is 15*k wide, blade at x 4k.
static func frame_w(scale: String) -> float:
	var nb := new_book()
	if not nb.is_empty() and _base(scale) in ["hand", "forge"]:
		return float(nb.get(_base(scale) + "_frame", 13))
	if _base(scale) == "hand":
		return float(data().get("hand_frame", {}).get("frame_w", 9))
	return 15.0 * _k(scale)


## Blades are centred on the sword's centre line, whatever their width (a dagger
## is 3 wide in the hand, a greatsword 7), so widths are odd numbers.
static func blade_x(blade: String, scale: String) -> float:
	return roundf((frame_w(scale) - blade_size(blade, scale).x) * 0.5)


## A sabre or a falchion has one cutting edge, drawn on the left of its picture.
static func one_edged(blade: String) -> bool:
	# (A warhammer has a striking face on one side and a beak on the other.)
	return SwingBuild.BLADES.get(blade, {}).get("shape", "") in ["sabre", "falchion"] \
		or SwingBuild.HEADS.get(blade, {}).get("shape", "") == "warhammer"


static func _pommel_h(scale: String) -> float:
	var nb := new_book()
	if not nb.is_empty() and _base(scale) in ["hand", "forge"]:
		return float(nb.get(_base(scale) + "_pommel_h", 6))
	return 2.0 if _base(scale) == "hand" else 4.0 * _k(scale)


## A hammer and a staff (15 November) are put together exactly like a sword, so
## this file draws them too: a head stands where a blade does, a haft or a shaft
## where a grip does, a counterweight or a cap where a pommel does. Their pictures
## and numbers are in their own folders, under their own names.
const BOOKS := {
	"hammer": {"file": "swing/hammer/hammer.json", "dir": "swing/hammer/", "blades": "heads", "grips": "hafts", "pommels": "weights"},
	"staff": {"file": "swing/staff/staff.json", "dir": "swing/staff/", "blades": "heads", "grips": "shafts", "pommels": "caps"},
}


## Whose part this is: "sword", "hammer" or "staff". `kind` is the sword's word
## for its place ("blades", "grips" or "pommels").
static func _weapon(kind: String, id: String) -> String:
	for w in ["hammer", "staff"]:
		var parts: Dictionary
		match kind:
			"blades": parts = SwingBuild.heads_of(w)
			"grips": parts = SwingBuild.grips_of(w)
			_: parts = SwingBuild.butts_of(w)
		if parts.has(id):
			return w
	return "sword"


static var _merged := {}

static func _entry(kind: String, id: String) -> Dictionary:
	var w := _weapon(kind, id)
	var old: Dictionary
	if w == "sword":
		old = data().get(kind, {}).get(id, {})
	else:
		old = Art.json(BOOKS[w]["file"]).get(BOOKS[w][kind], {}).get(id, {})
	var fresh: Dictionary = (new_book().get(w, {}) as Dictionary).get(kind, {}).get(id, {})
	if fresh.is_empty():
		return old
	# The new look's numbers over the old entry (its name and the rest kept); a head has no other views yet.
	var key := "%s/%s/%s" % [w, kind, id]
	if not _merged.has(key):
		var e := old.duplicate(true)
		for v in HEAD_VIEWS:
			e.erase(v)
		for s in fresh:
			e[s] = fresh[s]
		if kind == "pommels":
			for s in ["hand", "forge", "icon"]:
				if fresh.has(s):
					e[s + "_size"] = fresh[s]["size"]
		_merged[key] = e
	return _merged[key]


static func _part(kind: String, id: String, scale: String) -> Dictionary:
	var e := _entry(kind, id)
	if kind == "blades" and e.has(scale):
		return e[scale]
	return e.get(_base(scale), {})


## A part's picture: "hand", "forge" or "icon". `metal`: the head's metal, for a fitting drawn in each metal (the
## new look).
static func part_texture(kind: String, id: String, what: String, metal := "") -> Texture2D:
	if kind != "blades" or not what in HEAD_VIEWS or not _entry(kind, id).has(what):
		what = _base(what)
	var w := _weapon(kind, id)
	if is_new(kind, id):
		var sub := "%s/%s/%s" % [w, kind, id]
		if metal != "" and metal != "tin" and metal in (new_book().get("metal_fittings", {}) as Dictionary).get(sub, []):
			return Art.texture(NEW_DIR + "%s_%s@%s.png" % [sub, what, metal])
		return Art.texture(NEW_DIR + "%s_%s.png" % [sub, what])
	if w == "sword":
		return Art.texture(DIR + "%s/%s_%s.png" % [kind, id, what])
	return Art.texture(BOOKS[w]["dir"] + "%s/%s_%s.png" % [BOOKS[w][kind], id, what])


## A staff's crystal: its picture, and where it sits on the head (in the head's
## own picture). The bolts leave from there.
static func crystal_texture(crystal: String, scale: String) -> Texture2D:
	if (new_book().get("crystals", {}) as Dictionary).has(crystal):
		return Art.texture(NEW_DIR + "staff/crystals/%s_%s.png" % [crystal, _base(scale)])
	return Art.texture(BOOKS["staff"]["dir"] + "crystals/%s_%s.png" % [crystal, _base(scale)])


static func crystal_at(head: String, scale: String) -> Vector2:
	var size := blade_size(head, scale)
	var c: Array = _part("blades", head, scale).get("crystal_at", [size.x * 0.5, size.x * 0.5])
	return Vector2(c[0], c[1])


## What a crystal's bolts are tinted with (staff.json, else the game's own colour).
static func crystal_color(crystal: String) -> Color:
	var c = Art.json(BOOKS["staff"]["file"]).get("crystals", {}).get(crystal, {}).get("colour", null)
	if c is String:
		return Color(c)
	return SwingBuild.CRYSTALS.get(crystal, {}).get("color", Color.WHITE)


static func blade_size(blade: String, scale: String) -> Vector2:
	var s: Array = _part("blades", blade, scale).get("size", [7.0 * _k(scale), 19.0 * _k(scale)])
	return Vector2(s[0], s[1])


static func grip_origin(blade: String, scale: String) -> Vector2:
	return Vector2(0, blade_size(blade, scale).y)


static func frame_size(blade: String, grip: String, scale: String) -> Vector2:
	var g: Array = _part("grips", grip, scale).get("size", [frame_w(scale), 19.0 * _k(scale)])
	# The pommel hangs a little below the grip (more on the Ringed grip).
	var pa: Array = _part("grips", grip, scale).get("pommel_at", [0, g[1]])
	var ph := _pommel_h(scale)
	var below := maxf(float(pa[1]) + ph - float(g[1]), 0.0)
	return Vector2(frame_w(scale), blade_size(blade, scale).y + float(g[1]) + below)


## Where the hand holds the sword, in frame pixels: the middle of the grip's hold,
## which sits right under the guard (grip art runs guard, hold, socket collar, pommel).
static func pivot(blade: String, grip: String, scale: String) -> Vector2:
	var p: Array = _part("grips", grip, scale).get("pivot", [frame_w(scale) * 0.5, 3.5])
	return grip_origin(blade, scale) + Vector2(p[0], p[1])


## Slot i's rect (0 = bottom of the grip), in frame pixels.
static func slot_rect(blade: String, grip: String, scale: String, i: int) -> Rect2:
	var grects: Array = _part("grips", grip, scale).get("slot_rects", [])
	var brects: Array = _part("blades", blade, scale).get("slot_rects", [])
	var r: Array
	var off: Vector2
	if i < grects.size():
		r = grects[i]
		off = grip_origin(blade, scale)
	elif i - grects.size() < brects.size():
		r = brects[i - grects.size()]
		off = Vector2(blade_x(blade, scale), 0)
	else:
		return Rect2(Vector2(frame_w(scale) * 0.5 - 1.0, 0), Vector2(1, 1) * (1.0 if _base(scale) == "hand" else 3.0 * _k(scale)))
	return Rect2(off + Vector2(r[0], r[1]), Vector2(r[2], r[3]))


static func slot_center(blade: String, grip: String, scale: String, i: int) -> Vector2:
	return slot_rect(blade, grip, scale, i).get_center()


## The hand pictures since version 80 carry a 1 px dark outline round the part,
## so each picture is 2 px bigger than the size its numbers give, and the part
## inside still sits where the numbers put it. The picture is drawn `pad` up and
## left: half of what it has over its numbers (0 for a picture without one).
static func pad(tex: Texture2D, size: Vector2) -> Vector2:
	return ((tex.get_size() - size) * 0.5).floor().max(Vector2.ZERO)


## How far up and left of its box a part's picture is drawn: the new look's own "at" (negative of it), else `pad`.
static func pic_off(kind: String, id: String, scale: String, tex: Texture2D, size: Vector2) -> Vector2:
	var at = _part(kind, id, scale).get("at", null) if kind != "pommels" else _entry(kind, id).get(_base(scale), {}).get("at", null)
	if at is Array and (at as Array).size() >= 2:
		return -Vector2(float(at[0]), float(at[1]))
	return pad(tex, size)


## The metal a weapon's fittings are drawn in: its head's ("" when the head has none).
static func metal_for(blade: String) -> String:
	return SwingBuild.metal_of(blade)


## What of its frame a weapon's pictures really fill (a pommel's picture has empty rows under it, a head empty columns
## beside it): the Character page stands the weapon in the middle of its well by this (version 92). Worked out once
## for each weapon.
static var _drawn := {}

static func drawn_rect(blade: String, grip: String, pommel: String, scale: String) -> Rect2:
	var key := "%s|%s|%s|%s" % [blade, grip, pommel, scale]
	if _drawn.has(key):
		return _drawn[key]
	var m := metal_for(blade)
	var pieces: Array = [[part_texture("blades", blade, scale), Vector2(blade_x(blade, scale), 0), blade_size(blade, scale), "blades", blade],
		[part_texture("grips", grip, scale, m), grip_origin(blade, scale), grip_size(grip, scale), "grips", grip]]
	var pa: Array = _part("grips", grip, scale).get("pommel_at", [])
	if not pa.is_empty():
		pieces.append([part_texture("pommels", pommel, scale, m), grip_origin(blade, scale) + Vector2(pa[0], pa[1]), pommel_size(pommel, scale), "pommels", pommel])
	var out := Rect2()
	var any := false
	for piece in pieces:
		var tex: Texture2D = piece[0]
		if tex == null or tex.get_image() == null:
			continue
		var used := Rect2(tex.get_image().get_used_rect())
		if used.size == Vector2.ZERO:
			continue
		used.position += (piece[1] as Vector2) - pic_off(piece[3], piece[4], scale, tex, piece[2])
		out = out.merge(used) if any else used
		any = true
	if not any:
		out = Rect2(Vector2.ZERO, frame_size(blade, grip, scale))
	_drawn[key] = out
	return out


## A pommel's (or a weight's, or a cap's) size by its numbers.
static func pommel_size(pommel: String, scale: String) -> Vector2:
	var s: Array = _entry("pommels", pommel).get(_base(scale) + "_size", [])
	return Vector2(s[0], s[1]) if s.size() >= 2 else Vector2.ZERO


static func grip_size(grip: String, scale: String) -> Vector2:
	var s: Array = _part("grips", grip, scale).get("size", [])
	return Vector2(s[0], s[1]) if s.size() >= 2 else Vector2.ZERO


## A picture mirrored left to right (made once per picture).
static var _mirrors := {}

static func mirrored(tex: Texture2D) -> Texture2D:
	if not _mirrors.has(tex):
		var img := tex.get_image()
		img.flip_x()
		_mirrors[tex] = ImageTexture.create_from_image(img)
	return _mirrors[tex]


## lit: slot index -> 0..1. A slot above 0.4 swaps to its _lit image.
## flip_blade: the blade's picture mirrored left to right, so a one-edged blade
## can cut the other way (its sockets sit on the centre line and stay put).
static func draw(ci: CanvasItem, blade: String, grip: String, line: Array, scale: String,
		lit: Dictionary, origin := Vector2.ZERO, tint := Color.WHITE, pommel := "plain_pommel", flip_blade := false, crystal := "") -> void:
	var gs := int(SwingBuild.grip_part(grip)["slots"])
	var metal := metal_for(blade)
	var blade_tex := part_texture("blades", blade, scale)
	var grip_tex := part_texture("grips", grip, scale, metal)
	# On a hammer's or a staff's neck a band is the narrow one drawn for a bow's limb.
	var head_host := "blade" if _weapon("blades", blade) == "sword" else "limb"
	if blade_tex != null:
		var at := origin + Vector2(blade_x(blade, scale), 0) - pic_off("blades", blade, scale, blade_tex, blade_size(blade, scale))
		# (A mirrored picture of its own, not a rect drawn backwards: inside the weapon's CanvasGroup a backwards
		# rect came out displaced, which put a warhammer facing left off to the side of the hands. Version 83.)
		ci.draw_texture(mirrored(blade_tex) if flip_blade else blade_tex, at, tint)
	if crystal != "":
		var crystal_tex := crystal_texture(crystal, scale)
		if crystal_tex != null:
			var c := crystal_at(blade, scale)
			if flip_blade:
				c.x = blade_size(blade, scale).x - c.x   # (the head mirrored: its seat too)
			var seat := origin + Vector2(blade_x(blade, scale), 0) + c
			ci.draw_texture(crystal_tex, (seat - crystal_tex.get_size() * 0.5).round(), tint)
	if grip_tex != null:
		ci.draw_texture(grip_tex, origin + grip_origin(blade, scale) - pic_off("grips", grip, scale, grip_tex, grip_size(grip, scale)), tint)
	var pommel_tex := part_texture("pommels", pommel, scale, metal)
	var pa: Array = _part("grips", grip, scale).get("pommel_at", [])
	if pommel_tex != null and not pa.is_empty():
		ci.draw_texture(pommel_tex, origin + grip_origin(blade, scale) + Vector2(pa[0], pa[1]) - pic_off("pommels", pommel, scale, pommel_tex, pommel_size(pommel, scale)), tint)
	for i in line.size():
		var id: String = line[i]
		if id == "":
			continue
		var r := slot_rect(blade, grip, scale, i)
		var on := float(lit.get(i, 0.0)) > 0.4
		var suffix := "_lit" if on else ""
		var f: Dictionary = SwingBuild.FITTINGS[id]
		if f["kind"] == "rune" or f["kind"] == "bender":
			var tex := Art.texture(DIR + ("runes/" if f["kind"] == "rune" else "rare/") + "%s_%s%s.png" % [id, _base(scale), suffix])
			if tex != null:
				ci.draw_texture(tex, origin + r.position, tint)
			else:
				ci.draw_rect(Rect2(origin + r.position, r.size), f["color"])
		else:
			var host := "grip" if i < gs else head_host
			var tex := Art.texture(DIR + "bands/%s_%s_%s%s.png" % [id, host, _base(scale), suffix])
			if tex != null:
				var pos := Vector2(r.get_center().x - tex.get_width() * 0.5, r.position.y)
				ci.draw_texture(tex, origin + pos.round(), tint)
			else:
				ci.draw_rect(Rect2(origin + r.position - Vector2(2, 0) * _k(scale) / 1.0, r.size + Vector2(4, 0)), f["color"])
