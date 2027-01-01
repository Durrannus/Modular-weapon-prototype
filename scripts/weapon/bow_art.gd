extends RefCounted
## Draws a bow from the art in art/swing/bow/ (numbers in art/swing/bow/bow.json).
##
## In the hand every picture has the bow standing upright with the string side on
## the left: the arrow leaves to the RIGHT (+x). Everything here is drawn in "bow
## space": art pixels, the origin on the grip where the hand holds it, +x along
## the arrow. The caller sets the transform (where the hand is, the aim's angle,
## Art.PIXEL), and flips y when aiming to the left so the grip's slots stay
## towards the ground.
##
## The limbs' picture is a strip of three frames: at rest, half drawn, fully
## drawn. It has no string: that is drawn here, in the string's colour, from the
## top tip through the hand that draws it to the bottom tip.

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Art := preload("res://scripts/art.gd")
const Joined := preload("res://scripts/weapon/joined.gd")
const FxNew := preload("res://scripts/fx/fx_new.gd")

const DIR := "swing/bow/"
## The new art (version 115, Darren 4 Dec: "Add these into game"): the Art
## builder's approved bows, grips and arrows, cut by tools/new_art/cut_weapons.py.
## A part in this book is drawn from it, at Art.NEW_PX; any other from the old.
const NEW_DIR := "swing/new/bow/"


static func data() -> Dictionary:
	return Art.json(DIR + "bow.json")


static func new_book() -> Dictionary:
	return Art.json("swing/new/parts.json").get("bow", {})


## The name a part's pictures go by (a found part's is its base and its look: SwordArt.art, version 121).
static func art(id: String) -> String:
	return SwingBuild.art_of(id)


static func is_new(kind: String, id: String) -> bool:
	return new_book().get(kind, {}).has(art(id))


static func _part(kind: String, id: String, scale: String) -> Dictionary:
	if is_new(kind, id):
		return new_book()[kind][art(id)].get(scale, {})
	return data().get(kind, {}).get(id, {}).get(scale, {})


## World units per picture pixel for these limbs in the hand, inside a player's
## SIZE-scaled transform: the new art is drawn at Art.NEW_PX on the screen.
static func hand_px(limbs: String, size := 1.0) -> float:
	if is_new("limbs", limbs):
		return Art.NEW_PX / maxf(size, 0.05)
	return Art.PIXEL


## World units per picture pixel for a flying or stuck arrow.
static func arrow_px(arrows: String) -> float:
	return Art.NEW_PX if is_new("arrows", arrows) else Art.PIXEL


## A part's picture: the new book's (a grip in the bow's own metal, "@copper",
## when it has one) or the old one.
static func _pic(kind: String, id: String, what: String, limbs := "") -> Texture2D:
	if is_new(kind, id):
		var stem := NEW_DIR + "%s/%s_%s" % [kind, art(id), what]
		if kind == "grips" and limbs != "":
			var metal := SwingBuild.metal_of(limbs)
			var have: Array = Art.json("swing/new/parts.json").get("metal_fittings", {}).get("bow/grips/" + art(id), [])
			if metal != "" and metal != "tin" and have.has(metal):
				var t := Art.texture(stem + "@" + metal + ".png")
				if t != null:
					return t
		return Art.texture(stem + ".png")
	return Art.texture(DIR + "%s/%s_%s.png" % [kind, id, what])


## An effect strip's numbers ({frames, frame, fps, origin}): the bow's own
## (bow.json "fx"), else the sword's (swing_path.json "fx"). The pictures are
## all in art/swing/fx/. Eight runes have new ones in art/fx_new/ (fx_new.gd).
static func fx(name: String) -> Dictionary:
	if FxNew.has(name):
		return FxNew.of(name)
	# (The hammer's and the staff's strips are found here too: each weapon keeps
	# its numbers in its own file.)
	for book in [DIR + "bow.json", "swing/hammer/hammer.json", "swing/staff/staff.json"]:
		var own: Dictionary = Art.json(book).get("fx", {}).get(name, {})
		if not own.is_empty():
			return own
	return Art.json("swing/swing_path.json").get("fx", {}).get(name, {})


## An effect strip's picture. Most are in art/swing/fx/; the bow runes' are in
## art/fx/ and say so ("folder").
static func fx_texture(name: String) -> Texture2D:
	return Art.texture("%s/%s.png" % [str(fx(name).get("folder", "swing/fx")), name])


## The same strip with twice the pixels, its slopes smoothed the pixel-art way (each corner takes a neighbour's colour
## only where two neighbours agree), for a bolt drawn much bigger than its picture. Made once.
static var _fine := {}
static func fx_fine(name: String) -> Texture2D:
	if _fine.has(name):
		return _fine[name]
	var tex := fx_texture(name)
	var out: Texture2D = null
	if tex != null:
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var w := img.get_width()
		var h := img.get_height()
		var big := Image.create(w * 2, h * 2, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var c := img.get_pixel(x, y)
				var u := img.get_pixel(x, maxi(y - 1, 0))
				var d := img.get_pixel(x, mini(y + 1, h - 1))
				var l := img.get_pixel(maxi(x - 1, 0), y)
				var r := img.get_pixel(mini(x + 1, w - 1), y)
				big.set_pixel(x * 2, y * 2, u if u == l and u != r and l != d else c)
				big.set_pixel(x * 2 + 1, y * 2, u if u == r and u != l and r != d else c)
				big.set_pixel(x * 2, y * 2 + 1, d if d == l and d != r and l != u else c)
				big.set_pixel(x * 2 + 1, y * 2 + 1, d if d == r and d != l and r != u else c)
		out = ImageTexture.create_from_image(big)
	_fine[name] = out
	return out


## Which of the limbs' three frames shows a string drawn this far (0..1).
static func frame_for(draw: float) -> int:
	return 0 if draw < 0.3 else (1 if draw < 0.75 else 2)


static func _grip_at(limbs: String) -> Vector2:
	var g: Array = _part("limbs", limbs, "hand").get("grip_at", [8, 11])
	return Vector2(g[0], g[1])


## Where the string ties on, in bow space: [top, bottom] for this much draw.
static func tips(limbs: String, draw: float) -> Array:
	var all: Array = _part("limbs", limbs, "hand").get("tips", [])
	var f := frame_for(draw)
	if f >= all.size():
		return [Vector2(-5, -11), Vector2(-5, 11)]
	# The new book's tips are already measured from the grip.
	var g := Vector2.ZERO if is_new("limbs", limbs) else _grip_at(limbs)
	return [Vector2(all[f][0][0], all[f][0][1]) - g, Vector2(all[f][1][0], all[f][1][1]) - g]


## Where the arrow's tail sits on the string (and the hand that draws it), in
## bow space, for this much draw.
static func nock(limbs: String, draw: float) -> Vector2:
	var t := tips(limbs, 0.0)
	var pull := float(_part("limbs", limbs, "hand").get("pull", 6))
	return Vector2((t[0] as Vector2).x - pull * clampf(draw, 0.0, 1.0), 0.0)


## Slot i's place in bow space (0 = the lowest slot on the grip). Grip slots sit
## under the hand, the limb's above it.
static func slot_at(limbs: String, grip: String, i: int) -> Vector2:
	var gs: Array = _part("grips", grip, "hand").get("slots", [])
	if i < gs.size():
		return Vector2(gs[i][0], gs[i][1])
	var ls: Array = _part("limbs", limbs, "hand").get("slots", [])
	var j := i - gs.size()
	if j < ls.size():
		return Vector2(ls[j][0], ls[j][1]) - _grip_at(limbs)
	# No place written down: a column going up the limb.
	return Vector2(-1.0 - float(j), -5.0 - 2.0 * float(j))


static func string_color(string: String) -> Color:
	var c: String = data().get("strings", {}).get(string, {}).get("colour", "")
	if c != "":
		return Color(c)
	return SwingBuild.STRINGS.get(string, {}).get("color", Color("#dcd6b0"))


static func arrow_texture(arrows: String, what := "fly") -> Texture2D:
	var tex := _pic("arrows", arrows, what)
	if tex == null:
		tex = Art.texture(DIR + "arrows/wooden_arrows_%s.png" % what)
	return tex


## The bow in the hand. draw: how far the string is drawn, 0..1. nocked: an
## arrow is on the string. lit: slot index -> 0..1, as for the sword.
static func draw_hand(ci: CanvasItem, limbs: String, grip: String, string: String, arrows: String, line: Array,
		lit: Dictionary, draw := 0.0, nocked := false, tint := Color.WHITE, with_string := true) -> void:
	var info := _part("limbs", limbs, "hand")
	var g := _grip_at(limbs)
	var limb_tex := _pic("limbs", limbs, "hand")
	var t := tips(limbs, draw)
	var n := nock(limbs, draw)
	var cord := string_color(string)
	cord = Color(cord.r * tint.r, cord.g * tint.g, cord.b * tint.b, cord.a * tint.a)
	# The string first, so the stave and the arrow lie over it.
	var top: Vector2 = t[0] + Vector2(0.5, 0.5)
	var bottom: Vector2 = t[1] + Vector2(0.5, 0.5)
	var held := n + Vector2(0.5, 0.5)
	# (A new body's flat bow at rest has its string drawn behind the body instead: with_string false, version 116.)
	if not with_string:
		pass
	elif draw > 0.02:
		ci.draw_line(top, held, cord, 1.0)
		ci.draw_line(held, bottom, cord, 1.0)
	else:
		ci.draw_line(top, bottom, cord, 1.0)
	if limb_tex != null:
		var frames := maxi(int(info.get("frames", 3)), 1)
		var fw := float(limb_tex.get_width()) / frames
		var f := mini(frame_for(draw), frames - 1)
		# Since version 80 each frame has a 1 px outline round it, so it is drawn
		# that much up and left (the same rule as SwordArt.pad).
		var fr: Array = info.get("frame", [fw, limb_tex.get_height()])
		var pad := ((Vector2(fw, limb_tex.get_height()) - Vector2(fr[0], fr[1])) * 0.5).floor().max(Vector2.ZERO)
		ci.draw_texture_rect_region(limb_tex, Rect2(-g - pad, Vector2(fw, limb_tex.get_height())), Rect2(f * fw, 0, fw, limb_tex.get_height()), tint)
	else:
		# No picture: a plain curved stave.
		var pts := PackedVector2Array()
		for k in 9:
			var y := lerpf((t[0] as Vector2).y, (t[1] as Vector2).y, k / 8.0)
			var bend := 1.0 - pow(absf(y) / maxf(absf((t[0] as Vector2).y), 1.0), 1.7)
			pts.append(Vector2((t[0] as Vector2).x + ((0.0 - (t[0] as Vector2).x)) * bend, y))
		ci.draw_polyline(pts, Color("#dca25c") * tint, 1.5)
	var grip_tex := _pic("grips", grip, "hand", limbs)
	if grip_tex != null:
		# Centred on the hold (grips with more slots are longer, above and below it).
		ci.draw_texture(grip_tex, -Vector2(floorf(grip_tex.get_width() * 0.5), floorf(grip_tex.get_height() * 0.5)), tint)
	# What is in the slots: a dot for a rune, a short bar across the stave for a band.
	for i in line.size():
		var id: String = line[i]
		if id == "" or not SwingBuild.FITTINGS.has(id):
			continue
		var at := slot_at(limbs, grip, i)
		var on := float(lit.get(i, 0.0)) > 0.4
		var f: Dictionary = SwingBuild.FITTINGS[id]
		var col: Color = f["color"]
		if f["kind"] == "band":
			# A band is a short bar across the stave: the sword's grip picture on the
			# grip, the bow's own narrower one on the limb.
			var on_grip: bool = i < (_part("grips", grip, "hand").get("slots", []) as Array).size()
			var bar := Art.texture("swing/bands/%s_%s_hand%s.png" % [id, "grip" if on_grip else "limb", "_lit" if on else ""])
			if bar != null:
				ci.draw_texture(bar, at - Vector2(floorf(bar.get_width() * 0.5), 0), tint)
			else:
				ci.draw_rect(Rect2(at + Vector2(-1, 0), Vector2(3, 1)), (Color.WHITE if on else col) * tint)
		else:
			var tex := Art.texture("swing/%s/%s_hand%s.png" % ["runes" if f["kind"] == "rune" else "rare", id, "_lit" if on else ""])
			if tex != null:
				ci.draw_texture(tex, at, tint)
			else:
				ci.draw_rect(Rect2(at, Vector2(1, 1)), (Color.WHITE if on else col) * tint)
	if nocked:
		var arrow_tex := arrow_texture(arrows)
		if arrow_tex != null:
			var nk: Array = _part("arrows", arrows, "fly").get("nock", [0, 1])
			ci.draw_texture(arrow_tex, n - Vector2(nk[0], nk[1]), tint)


# --- At the forge ---------------------------------------------------------------
# The bow stands upright on the anvil, three times the size it is in the hand:
# the upper limb, the grip under it, the lower limb under that, each picture
# hung on the bow's axis (a limb's "foot", a grip's "top"). The string is a line
# between the limbs' tips, and the arrows lie across the hold, pointing right.
# Everything is in forge pixels inside a frame FORGE_W wide; the caller sets the
# transform, as for SwordArt.

const FORGE_W := 48.0
const FORGE_AXIS := 24.0     # the frame's column the grip is centred on


static func _xy(part: Dictionary, key: String, otherwise: Vector2) -> Vector2:
	var a: Array = part.get(key, [])
	return Vector2(a[0], a[1]) if a.size() >= 2 else otherwise


static func _upper(limbs: String) -> Dictionary:
	return _part("limbs", limbs, "forge_upper")


static func _lower(limbs: String) -> Dictionary:
	return _part("limbs", limbs, "forge_lower")


static func _forge_grip(grip: String) -> Dictionary:
	return _part("grips", grip, "forge")


static func _upper_size(limbs: String) -> Vector2:
	return _xy(_upper(limbs), "size", Vector2(25, 47))


static func _grip_size(grip: String) -> Vector2:
	return _xy(_forge_grip(grip), "size", Vector2(17, 33))


static func _lower_size(limbs: String) -> Vector2:
	return _xy(_lower(limbs), "size", Vector2(25, 34))


# The new art (version 115) has the whole bow in one picture at the forge (the
# Art builder's rest frame, twice the size), the grip hung on its middle: the
# frame is the bow's own picture, the axis its grip_at.

static func _new_forge(limbs: String) -> Dictionary:
	return _part("limbs", limbs, "forge") if is_new("limbs", limbs) else {}


## Where the grip's middle is in the new frame.
static func _new_hold(limbs: String) -> Vector2:
	return _xy(_new_forge(limbs), "grip_at", Vector2(21, 66))


## Where each of the three pictures goes in the frame: [upper limb, grip, lower limb].
static func forge_places(limbs: String, grip: String) -> Array:
	if is_new("limbs", limbs):
		var c := _xy(_part("grips", grip, "forge"), "centre", Vector2(4, 8))
		return [Vector2.ZERO, _new_hold(limbs) - c, Vector2.ZERO]
	var up := _upper_size(limbs)
	var g := _grip_size(grip)
	return [
		Vector2(FORGE_AXIS - _xy(_upper(limbs), "foot", Vector2(18, up.y - 1)).x, 0),
		Vector2(FORGE_AXIS - _xy(_forge_grip(grip), "top", Vector2(8, 0)).x, up.y),
		Vector2(FORGE_AXIS - _xy(_lower(limbs), "foot", Vector2(18, 0)).x, up.y + g.y),
	]


static func forge_size(limbs: String, grip: String) -> Vector2:
	if is_new("limbs", limbs):
		return _xy(_new_forge(limbs), "size", Vector2(42, 134))
	return Vector2(FORGE_W, _upper_size(limbs).y + _grip_size(grip).y + _lower_size(limbs).y)


## Slot i's rect in the frame (0 = the lowest slot on the grip; the limb's come
## after the grip's, going up the upper limb).
static func forge_slot_rect(limbs: String, grip: String, i: int) -> Rect2:
	if is_new("limbs", limbs):
		# (Nothing is drawn in a bow's slots since the forge spirit holds the runes.)
		return Rect2(_new_hold(limbs) - Vector2(4, 4 + 10 * i), Vector2(9, 9))
	var places := forge_places(limbs, grip)
	var grects: Array = _forge_grip(grip).get("slot_rects", [])
	var lrects: Array = _upper(limbs).get("slot_rects", [])
	var r: Array
	var off: Vector2
	if i < grects.size():
		r = grects[i]
		off = places[1]
	elif i - grects.size() < lrects.size():
		r = lrects[i - grects.size()]
		off = places[0]
	else:
		return Rect2(Vector2(FORGE_AXIS - 4.0, 0), Vector2(9, 9))
	return Rect2(off + Vector2(r[0], r[1]), Vector2(r[2], r[3]))


## The two ends of the string in the frame: [top, bottom].
static func forge_string(limbs: String, grip: String) -> Array:
	if is_new("limbs", limbs):
		var t: Array = _new_forge(limbs).get("tips", [[2, 2], [2, 130]])
		return [Vector2(t[0][0], t[0][1]), Vector2(t[1][0], t[1][1])]
	var places := forge_places(limbs, grip)
	var top: Vector2 = places[0] + _xy(_upper(limbs), "tip", Vector2(3, 2)) - Vector2(1, 0)
	var bottom: Vector2 = places[2] + _xy(_lower(limbs), "tip", Vector2(3, _lower_size(limbs).y - 3)) - Vector2(1, 0)
	return [top, bottom]


## The whole bow on the anvil. lit: slot index -> 0..1, as for the sword.
static func draw_forge(ci: CanvasItem, limbs: String, grip: String, string: String, arrows: String, line: Array,
		lit: Dictionary = {}, origin := Vector2.ZERO, tint := Color.WHITE) -> void:
	if is_new("limbs", limbs):
		_draw_new_forge(ci, limbs, grip, string, arrows, origin, tint)
		return
	var places := forge_places(limbs, grip)
	var ends := forge_string(limbs, grip)
	var cord := string_color(string)
	cord = Color(cord.r * tint.r, cord.g * tint.g, cord.b * tint.b, cord.a * tint.a)
	# The string first: the limbs' tips and the arrow lie over it.
	ci.draw_rect(Rect2(origin + ends[0], Vector2(1, (ends[1] as Vector2).y - (ends[0] as Vector2).y + 1.0)), cord)
	var pictures := [DIR + "limbs/%s_forge_upper.png" % limbs, DIR + "grips/%s_forge.png" % grip, DIR + "limbs/%s_forge_lower.png" % limbs]
	var sizes := [_upper_size(limbs), _grip_size(grip), _lower_size(limbs)]
	for k in 3:
		var tex := Art.texture(pictures[k])
		if tex != null:
			ci.draw_texture(tex, origin + places[k], tint)
		else:
			# No picture: a plain stave on the axis.
			ci.draw_rect(Rect2(origin + Vector2(FORGE_AXIS - 2.0, (places[k] as Vector2).y), Vector2(5, (sizes[k] as Vector2).y)), Color("#8a6a48") * tint)
	var grip_slots: int = (_forge_grip(grip).get("slot_rects", []) as Array).size()
	for i in line.size():
		var id: String = line[i]
		if id == "" or not SwingBuild.FITTINGS.has(id):
			continue
		var r := forge_slot_rect(limbs, grip, i)
		var suffix := "_lit" if float(lit.get(i, 0.0)) > 0.4 else ""
		var f: Dictionary = SwingBuild.FITTINGS[id]
		if f["kind"] == "band":
			var tex := Art.texture("swing/bands/%s_%s_forge%s.png" % [id, "grip" if i < grip_slots else "limb", suffix])
			if tex != null:
				ci.draw_texture(tex, origin + Vector2(roundf(r.get_center().x - tex.get_width() * 0.5), r.position.y), tint)
			else:
				ci.draw_rect(Rect2(origin + r.position - Vector2(2, 0), r.size + Vector2(4, 0)), f["color"])
		else:
			var tex := Art.texture("swing/%s/%s_forge%s.png" % ["runes" if f["kind"] == "rune" else "rare", id, suffix])
			if tex != null:
				ci.draw_texture(tex, origin + r.position, tint)
			else:
				ci.draw_rect(Rect2(origin + r.position, r.size), f["color"])
	# The arrows: one of them across the hold, its tail on the string.
	var arrow := Art.texture(DIR + "arrows/%s_forge.png" % arrows)
	if arrow != null:
		var hold: Vector2 = places[1] + _xy(_forge_grip(grip), "hold", Vector2(8, 9))
		ci.draw_texture(arrow, origin + Vector2((ends[0] as Vector2).x, hold.y - floorf(arrow.get_height() * 0.5)), tint)


## A new bow's limbs and grip put together by the join rule (Joined, version 121), at the forge's size: {"tex", "at",
## "solid", "used"}, measured from the frame's corner, or {} when either is not drawn in the new look.
static func joined(limbs: String, grip: String) -> Dictionary:
	if not is_new("limbs", limbs) or not is_new("grips", grip):
		return {}
	var key := "bow|%s|%s|%s" % [art(limbs), art(grip), SwingBuild.metal_of(limbs)]
	if Joined.has(key):
		return Joined.made(key)
	var its := pieces(limbs, grip)
	return Joined.of(key, its) if not its.is_empty() else {}


## The two forge pictures it is put together from, as Joined wants them ([] when one is not drawn in the new look).
static func pieces(limbs: String, grip: String) -> Array:
	var bow := _pic("limbs", limbs, "forge") if is_new("limbs", limbs) and is_new("grips", grip) else null
	var g := _pic("grips", grip, "forge", limbs) if bow != null else null
	if g == null:
		return []
	return [{"tex": bow, "at": Vector2.ZERO, "rarity": SwingBuild.rarity(limbs)},
		{"tex": g, "at": forge_places(limbs, grip)[1], "rarity": SwingBuild.rarity(grip)}]


## The new art's bow on the anvil: the string, the whole bow, its grip, an arrow
## across the hold with its tail on the string.
static func _draw_new_forge(ci: CanvasItem, limbs: String, grip: String, string: String, arrows: String,
		origin: Vector2, tint: Color) -> void:
	var ends := forge_string(limbs, grip)
	var cord := string_color(string)
	cord = Color(cord.r * tint.r, cord.g * tint.g, cord.b * tint.b, cord.a * tint.a)
	var top: Vector2 = ends[0]
	var bottom: Vector2 = ends[1]
	# The limbs and the grip are one picture, put together by the join rule (version 121); the forge's new look
	# (version 135) lays its aura under the string.
	var whole := joined(limbs, grip)
	if whole.has("aura"):
		ci.draw_texture_rect(whole["aura"], Rect2(origin + (whole["aura_at"] as Vector2), whole["aura_size"]), false, tint)
	ci.draw_rect(Rect2(origin + top, Vector2(2, bottom.y - top.y + 1.0)), cord)
	var bow := _pic("limbs", limbs, "forge")
	var g := _pic("grips", grip, "forge", limbs)
	if not whole.is_empty():
		ci.draw_texture(whole["tex"], origin + (whole["at"] as Vector2), tint)
	else:
		if bow != null:
			ci.draw_texture(bow, origin, tint)
		if g != null:
			ci.draw_texture(g, origin + (forge_places(limbs, grip)[1] as Vector2), tint)
	var arrow := _pic("arrows", arrows, "forge")
	if arrow != null:
		var nk := _xy(_part("arrows", arrows, "forge"), "nock", Vector2(0, arrow.get_height() * 0.5))
		ci.draw_texture(arrow, origin + Vector2(top.x, _new_hold(limbs).y) - nk, tint)
