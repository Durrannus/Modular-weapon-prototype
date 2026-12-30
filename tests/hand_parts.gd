extends SceneTree
## Checks for THE HAND TRACK (version 121). Darren, 11 December 2026: "make it so that the player holds whatever they
## forge". A new body (the man, the woman) holding a weapon is drawn empty-handed with the weapon's own parts laid in
## its fist (HandArt; art/body/hand/ and the parts' turned cells in art/swing/new/, baked by tools/new_art/cut_hand.py
## from Darren's approved animations). Checked here:
##  - the book and its sheets, for both bodies and all four weapons;
##  - every part the Highlands makes, finds or gives has its cells, so nothing forged is without a picture in the hand;
##  - a weapon made of an approved example's own parts comes out as the approved frame (the baker's own check,
##    `cut_hand.py --check`, proves the bodies and the track pixel for pixel; this one proves the game's side);
##  - every frame of every weapon lays its layers inside its pictures and by the body, in the right order;
##  - different parts show as themselves (a dagger is not a greatsword; a grip, a pommel, a string, the arrows);
##  - in the arena: the player draws them standing, walking and striking; a staff's bolt leaves from the forged staff's own crystal.
##   godot --headless --path . --fixed-fps 60 -s tests/hand_parts.gd

const Player := preload("res://scripts/player.gd")
const Art := preload("res://scripts/art.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const HeldArt := preload("res://scripts/weapon/held_art.gd")
const HandArt := preload("res://scripts/weapon/hand_art.gd")
const Look := preload("res://scripts/look.gd")

const KINDS := ["sword", "hammer", "staff", "bow"]
const BODIES := ["man", "woman"]
const FACINGS := {"down": Vector2(0, 1), "right": Vector2(1, 0), "up": Vector2(0, -1), "left": Vector2(-1, 0)}
## The approved examples that can still be forged (the copper orb staff and the copper recurve were drawn with heads
## that are found parts now, each with one look of its own): [kind, head, grip, pommel-type part, shot].
const EXAMPLES := {
	"copper_sabre": ["sword", "copper_sabre", "wrapped_grip", "plain_pommel", ""],
	"bronze_broadsword": ["sword", "bronze_broadsword", "ringed_grip", "heavy_pommel", ""],
	"tin_maul": ["hammer", "tin_maul", "wooden_haft", "plain_weight", ""],
	"copper_warhammer": ["hammer", "copper_warhammer", "bound_haft", "heavy_weight", ""],
	"tin_crook": ["staff", "tin_apprentice", "wooden_shaft", "plain_cap", "tin_crystal"],
	"tin_shortbow": ["bow", "tin_shortbow", "tin_bow_grip", "plain_string", "tin_arrows"],
}
## How near a forged example is to its approved frames. The bodies, the fists and where the weapon is held are the
## approved frames' own to the pixel (the baker's check); the weapon itself is not, quite: the approved examples were
## turned in one piece and here each part is turned on its own, so along a part's edge a pixel can fall the other way
## (never the whole weapon a pixel over: that would be several times these). What was measured when this was written,
## and a tenth: [pixels of another shape in any one frame, of another colour in any one frame, and both over all 78
## frames of a body].
const NEAR := {"sword": [62, 164, 2040, 6390], "hammer": [99, 297, 2970, 10680], "staff": [60, 134, 1910, 5740], "bow": [31, 124, 990, 2650]}

## THE TURNED SWINGS (version 140, the sprite thread's hand-offs of 22 December 2026, each approved by Darren): the
## hammer's lift with a solid head turned round its haft, the sword's blow with its edge turned into the swing, the
## bow rolled as it comes up to the shot, all seen facing you (row 0) and facing away (row 2). These frames are newer
## than the approved example frames in tests/pictures/held/, so they are not held against those: kind -> {row: [columns]}.
## (The game's own frames of them were compared once, pixel for pixel, with the frames the sprite thread checked and
## the Overseer passed: 9 hammers, 10 swords and 9 bows, both bodies; only the string's colour, which is the game's,
## and a level of rounding in a wind blade's wisps differed.)
const TURNED := {
	"sword": {0: [8, 9, 10, 11, 12, 13, 14], 2: [9, 10, 11, 12, 13]},
	"hammer": {0: [9, 10, 11, 12], 2: [9, 10, 11, 12]},
	"bow": {0: [8, 9, 16, 17], 2: [8, 9]},
}
const TURNED_HERS := {"hammer": {0: [13]}}       # (her frame before the hit is the hit frame itself now)
## What the turned frames of each forged example are, as they went in: how far they are from the OLDER frames beside
## them, over all of a body's turned frames: [pixels of another shape, of another colour]. A changed sheet, a changed
## number of the track or a change in how HandArt lays the parts moves these; renew them only for newly approved art.
const TURNED_NOW := {
	"man/copper_sabre": [716, 843], "woman/copper_sabre": [700, 741],
	"man/bronze_broadsword": [345, 946], "woman/bronze_broadsword": [291, 879],
	"man/tin_maul": [2591, 2956], "woman/tin_maul": [2425, 3213],
	"man/copper_warhammer": [2523, 2716], "woman/copper_warhammer": [2332, 3046],
	"man/tin_shortbow": [335, 771], "woman/tin_shortbow": [341, 820],
}

## THE BOW KEPT IN ONE HAND (version 172, Darren, 29 December 2026: it changed hands between standing, walking and the
## shot; the art thread's stand-in): these of its frames seen from the side are new, and are held against the older ones
## the same way: {row: [columns]}, and how far each body's are from them.
const ONE_HAND := {1: [0, 1, 2, 3, 4, 5, 6, 7, 8, 15, 16, 17], 4: [0, 1, 2, 3, 4, 5, 6, 7]}
const ONE_HAND_NOW := {"man": [3519, 1200], "woman": [3384, 1228]}

var m
var p
var fails := 0
var _imgs := {}


func _init() -> void:
	m = load("res://scripts/main.gd").new()
	root.add_child(m)
	_run()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


func _face(d: String) -> void:
	p._reset_combo()
	p.input.attack_held = false
	p.input.move = Vector2.ZERO
	p.input.stick_aim = (FACINGS[d] as Vector2).normalized()
	await _frames(25)


## A weapon as the player carries it (what HandArt reads of it): the kind's tin kit with the parts named put in.
func _weapon(kind: String, parts := {}) -> Dictionary:
	var kit: Array = SwingBuild.TIN_KIT[kind]
	var w := {"weapon": kind, "blade": str(kit[0]), "grip": str(kit[1]), "pommel": str(kit[2]), "arrows": str(kit[4]) if kit.size() > 4 else ""}
	for k in parts:
		w[k] = str(parts[k])
	for k in ["blade", "grip", "pommel", "arrows"]:
		if str(w[k]) != "":
			SwingBuild.know(str(w[k]))
	return w


func _example(item: String) -> Dictionary:
	var e: Array = EXAMPLES[item]
	return _weapon(e[0], {"blade": e[1], "grip": e[2], "pommel": e[3], "arrows": e[4]})


## Where a part goes in a weapon and which weapon's it is: ["blade" | "grip" | "pommel" | "arrows", kind], or [].
func _place(id: String) -> Array:
	SwingBuild.know(id)
	for pair in [[SwingBuild.BLADES, "blade", "sword"], [SwingBuild.LIMBS, "blade", "bow"], [SwingBuild.HEADS, "blade", "hammer"],
			[SwingBuild.STAFF_HEADS, "blade", "staff"], [SwingBuild.GRIPS, "grip", "sword"], [SwingBuild.BOW_GRIPS, "grip", "bow"],
			[SwingBuild.HAFTS, "grip", "hammer"], [SwingBuild.SHAFTS, "grip", "staff"], [SwingBuild.POMMELS, "pommel", "sword"],
			[SwingBuild.STRINGS, "pommel", "bow"], [SwingBuild.WEIGHTS, "pommel", "hammer"], [SwingBuild.CAPS, "pommel", "staff"],
			[SwingBuild.ARROWS, "arrows", "bow"], [SwingBuild.CRYSTALS, "arrows", "staff"]]:
		if (pair[0] as Dictionary).has(id):
			return [pair[1], pair[2]]
	return []


## Every part a Highlands character can come to hold: what the anvil and the workbench make, every found part in each
## rarity, hidden metal and epic effect, the uniques, and what a new character or one from the cave starts with (as
## the lab's Drop parts page lists them).
func _highlands_parts() -> Array:
	var out: Array = []
	for id in SwingBuild.UNIQUE_PARTS:
		out.append(str(id))
	for kind in KINDS:
		for metal in SwingBuild.CRAFT_METALS:
			for id in SwingBuild.made_parts(kind, str(metal)):
				out.append(str(id))
	out.append("gut_string")
	for base in SwingBuild.BASE_ORDER:
		for metal in SwingBuild.CRAFT_METALS:
			out.append(SwingBuild.found_id(str(base), "common", str(metal), 0, ""))
			out.append(SwingBuild.found_id(str(base), "rare", str(metal), 0, ""))
			for effect in SwingBuild.effects_for(str(base)):
				out.append(SwingBuild.found_id(str(base), "epic", str(metal), 0, str(effect)))
	for kit in [SwingBuild.TIN_KIT, SwingBuild.STARTERS]:
		for kind in kit:
			var data: Array = kit[kind]
			for id in [data[0], data[1], data[2]] + data.slice(4):
				if not (str(id) in out):
					out.append(str(id))
	return out


func _img(tex: Texture2D) -> Image:
	var id := tex.get_instance_id()
	if not _imgs.has(id):
		var im := tex.get_image()
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		_imgs[id] = im
	return _imgs[id]


## One frame put together from its layers, as the player draws them.
func _frame(l: Dictionary, row: int, col: int, only := []) -> Image:
	var cell: Vector2 = l["cell"]
	var out := Image.create(int(cell.x), int(cell.y), false, Image.FORMAT_RGBA8)
	for lay in HandArt.layers(l, row, col):
		if only.is_empty() or lay[0] in only:
			out.blend_rect(_img(lay[0]), Rect2i(lay[1]), Vector2i(lay[2]))
	return out


## How two pictures of one size differ: [pixels drawn in one and clear in the other, pixels drawn in both in another
## colour].
func _differ(a: Image, b: Image) -> Array:
	var da := a.get_data()
	var db := b.get_data()
	if da == db:
		return [0, 0]
	var shape := 0
	var colour := 0
	for i in range(0, mini(da.size(), db.size()), 4):
		if da.decode_u32(i) != db.decode_u32(i):
			var on_a := da[i + 3] > 0
			var on_b := db[i + 3] > 0
			if on_a != on_b:
				shape += 1
			elif on_a:
				colour += 1
	return [shape, colour]


## The body's own pictures of a look (what is not the weapon).
func _body_sheets(l: Dictionary) -> Array:
	var out: Array = [l["under"], l["over"]]
	for k in ["fx", "top"]:
		if l.get(k) != null:
			out.append(l[k])
	return out


func _run() -> void:
	await process_frame
	await _frames(5)
	p = m.player
	p.input.kind = "script"
	m.spawning = false
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	p.global_position = Vector2(900, 560)
	p.reset_physics_interpolation()
	await _frames(2)
	_book()
	_clean_walks()
	_every_part()
	_examples()
	_every_frame()
	_as_themselves()
	await _in_the_arena()
	print("RESULT: %s (%d failed)" % ["all passed" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)


# --- The book and its sheets ----------------------------------------------------------------------------------------
func _book() -> void:
	var book := HandArt.book()
	var held := HeldArt.book()
	var whole := true
	var sized := true
	var same_canvas := true
	for body in BODIES:
		for kind in KINDS:
			var rig: Dictionary = book.get("bodies", {}).get(body, {}).get(kind, {})
			var k: Dictionary = book.get("kinds", {}).get(kind, {})
			whole = whole and HandArt.rigged(body, kind) and not (k.get("turns", []) as Array).is_empty() and (rig.get("track", []) as Array).size() == 6
			if rig.is_empty():
				continue
			for r in (rig["track"] as Array).size():
				var line: Array = rig["track"][r]
				# (Three rows of the whole flow, then three of the walk's eight frames.)
				whole = whole and line.size() == (int(held["cols"]) if r < 3 else HeldArt.FLOW_STAND)
				for t in line:
					whole = whole and (t as Array).size() >= 5 and int(t[2]) >= 0 and int(t[2]) < (k["turns"] as Array).size()
			var cell: Array = rig["cell"]
			for layer in ["under", "over"] + (["fx"] if rig.get("fx", false) else []) + (["top"] if rig.get("top", false) else []):
				var tex := Art.texture(HandArt.DIR + "%s_%s_%s.png" % [body, kind, layer])
				sized = sized and tex != null and tex.get_width() == int(cell[0]) * int(held["cols"]) and tex.get_height() == int(cell[1]) * 6
			# (The hand track's frames stand where the approved frames do: the same canvas, so the same feet.)
			for item in held["bodies"][body]:
				if str(held["items"][item]["kind"]) == kind:
					same_canvas = same_canvas and held["bodies"][body][item]["cell"] == cell
	_check(whole, "the hand book has a track for the man and the woman with each of the four weapons: three rows of %d frames and three of the walk's %d, every frame at a turn its kind has" % [int(held["cols"]), HeldArt.FLOW_STAND])
	_check(sized, "every body sheet of the hand track (under, over, the slash or dust, the bow's fists on top) is six rows of %d of its canvas" % int(held["cols"]))
	_check(same_canvas, "each kind's canvas is the approved frames' own, so the feet stand where they stood")
	var fx_ok: bool = book["bodies"]["man"]["sword"].get("fx", false) and book["bodies"]["man"]["hammer"].get("fx", false) and book["bodies"]["man"]["bow"].get("top", false)
	_check(fx_ok, "the sword has its slash and the hammer its dust on a layer of their own, the bow its fists over the arrow")


## Walking down with a sword or a bow the far arm is behind the body on these steps: the game draws a copy of the approved
## sheet without the scrap of its hand by the hip (tools/new_art/clean_carry.py), whatever the hair. Nothing else differs.
func _clean_walks() -> void:
	var steps := {"man": [2, 3, 6], "woman": [2, 6]}
	var gone := {}
	var wrong := 0
	var drawn: Array = []
	for name in HandArt.CLEANED:
		var who: String = name.get_slice("_", 0)
		var was := _img(Art.texture(HandArt.DIR + name + "_under.png"))
		var now := _img(Art.texture(HandArt.DIR + name + "_under_clean.png"))
		gone[name] = 0
		for y in was.get_height():
			for x in was.get_width():
				var a := was.get_pixel(x, y)
				var b := now.get_pixel(x, y)
				if a == b or (a.a == 0.0 and b.a == 0.0):
					continue
				gone[name] += 1
				var at := Vector2i(x % 96, y - 3 * 96)
				wrong += 0 if (x / 96) in steps[who] and at.x >= 57 and at.x < 63 and at.y >= 51 and at.y <= 60 else 1
		for cut in Look.cuts(who).map(func(c): return str(c["id"])):
			var l := HandArt.look(who, _weapon(name.get_slice("_", 1)), "", Look.clean({"cut": cut}, who))
			for step in steps[who]:
				if not _img(l["under"]).get_region(Rect2i(step * 96 + 59, 3 * 96 + 53, 4, 6)).is_invisible():
					drawn.append("%s %s step %d" % [name, cut, step])
	_check(gone == {"man_sword": 53, "woman_sword": 28, "man_bow": 48, "woman_bow": 18} and wrong == 0,
		"the cleaned walks differ from the approved ones only by the scrap of a hand at the hip (%s; %d elsewhere)" % [gone, wrong])
	_check(drawn.is_empty(), "walking down with a sword or a bow no scrap of a hand is drawn by the hip, whatever the hair (%s)" % ", ".join(drawn))


# --- Every part has its cells ---------------------------------------------------------------------------------------
func _every_part() -> void:
	var ids := _highlands_parts()
	var none: Array = []
	var odd: Array = []
	for id in ids:
		var place := _place(str(id))
		if place.is_empty():
			odd.append(id)
			continue
		for body in BODIES:
			if HandArt.look(body, _weapon(place[1], {place[0]: id})).is_empty() and not (id in none):
				none.append(id)
	_check(odd.is_empty(), "every part the Highlands makes, finds or gives is a part of one of the four weapons (%d ids)%s" % [ids.size(), "" if odd.is_empty() else ": not " + str(odd)])
	_check(none.is_empty(), "each of them can be drawn in the man's and the woman's hand%s" % ("" if none.is_empty() else ": NOT " + str(none.slice(0, 12))))
	# Every sheet named in the cells' book is there, a whole number of cells across and down, colours over ink.
	var cells := HandArt.cells()
	var sheets_ok := true
	var bad := ""
	for name in cells:
		var tex := Art.texture(HandArt.PARTS + str(name) + ".png")
		var c := int(cells[name])
		var ok := tex != null and c > 0 and tex.get_width() % c == 0 and tex.get_height() % (2 * c) == 0
		if not ok and bad == "":
			bad = str(name)
		sheets_ok = sheets_ok and ok
	_check(sheets_ok and cells.size() > 300, "all %d part sheets are whole cells: the colours' rows over the same rows of ink%s" % [cells.size(), "" if bad == "" else " (not " + bad + ")"])
	# The arena's and the lab's oldest test parts have theirs too: no weapon is left without.
	var kept: Array = []
	for table in [SwingBuild.BLADES, SwingBuild.LIMBS, SwingBuild.HEADS, SwingBuild.STAFF_HEADS, SwingBuild.GRIPS, SwingBuild.BOW_GRIPS,
			SwingBuild.HAFTS, SwingBuild.SHAFTS, SwingBuild.POMMELS, SwingBuild.WEIGHTS, SwingBuild.CAPS]:
		for id in table:
			var place := _place(str(id))
			if not place.is_empty() and HandArt.look("man", _weapon(place[1], {place[0]: id})).is_empty():
				kept.append(str(id))
	_check(kept.is_empty(), "no part of any table is without its turned pictures (%s)" % ("none" if kept.is_empty() else ", ".join(kept)))


# --- The approved examples, forged ----------------------------------------------------------------------------------
func _examples() -> void:
	for item in EXAMPLES:
		var w := _example(item)
		var kind := str(w["weapon"])
		var picked := HeldArt.pick(w)
		for body in BODIES:
			var l := HandArt.look(body, w)
			var h := HeldArt.look(body, w)
			if l.is_empty() or h.is_empty() or picked != [item, str(HeldArt.book()["items"][item]["metal"])]:
				_check(false, "%s's %s forged from its own parts is drawn from the hand track beside its approved frames (%s)" % [body, item, picked])
				continue
			var approved := Image.load_from_file("res://tests/pictures/held/%s" % HeldArt.book()["bodies"][body][item]["sheets"][picked[1]])
			var cell: Vector2 = l["cell"]
			var same := 0
			var n := 0
			var worst := [0, 0]
			var sum := [0, 0]
			var where := ""
			var turned := 0
			var moved := 0
			var turn_sum := [0, 0]
			var hand_sum := [0, 0]
			for row in 6:
				for col in (int(HeldArt.book()["cols"]) if row < 3 else HeldArt.FLOW_STAND):
					var d := _differ(_frame(l, row, col), approved.get_region(Rect2i(col * int(cell.x), row * int(cell.y), int(cell.x), int(cell.y))))
					if kind == "bow" and col in ONE_HAND.get(row, []):
						hand_sum = [hand_sum[0] + d[0], hand_sum[1] + d[1]]
						continue
					if _turned(kind, body, row, col):
						turned += 1
						moved += 1 if d != [0, 0] else 0
						turn_sum = [turn_sum[0] + d[0], turn_sum[1] + d[1]]
						continue
					n += 1
					same += 1 if d == [0, 0] else 0
					sum = [sum[0] + d[0], sum[1] + d[1]]
					if d[0] > worst[0] or (d[0] == worst[0] and d[1] > worst[1]):
						where = "row %d, frame %d" % [row, col]
					worst = [maxi(worst[0], d[0]), maxi(worst[1], d[1])]
			var near: Array = NEAR[kind]
			_check(worst[0] <= int(near[0]) and worst[1] <= int(near[1]) and sum[0] <= int(near[2]) and sum[1] <= int(near[3]),
				"%s's %s forged from its own parts is the approved animation but for pixels along the weapon's edges: at most %d px of another shape and %d of another colour in a frame (%s), %d and %d over its %d frames (%d to the pixel)" % [body, item, worst[0], worst[1], where, sum[0], sum[1], n, same])
			if kind == "bow":
				_check(hand_sum == ONE_HAND_NOW[body], "and the %s's frames with the bow kept in one hand are the art thread's, as they went in (%s)" % [body, str(hand_sum)])
			if TURNED.has(kind):
				var want: Array = TURNED_NOW.get(body + "/" + item, [])
				_check(turned > 0 and moved == turned and turn_sum == want,
					"and its %d turned frames (version 140) are the newly approved ones, as they went in (%d px of another shape and %d of another colour than the older frames: %s)" % [turned, turn_sum[0], turn_sum[1], str(want)])


## Is this frame one of version 140's turned ones?
func _turned(kind: String, body: String, row: int, col: int) -> bool:
	if col in (TURNED.get(kind, {}) as Dictionary).get(row, []):
		return true
	return body == "woman" and col in (TURNED_HERS.get(kind, {}) as Dictionary).get(row, [])


# --- Every frame of every weapon ------------------------------------------------------------------------------------
## Weapons from one end of each kind to the other: the kit, the smallest and the largest found heads, a unique.
func _samples() -> Array:
	var f := func(base: String, rarity := "common", effect := "") -> String: return SwingBuild.found_id(base, rarity, "bronze", 0, effect)
	return [
		_weapon("sword"), _weapon("sword", {"blade": "bronze_falchion", "grip": "bronze_grip", "pommel": "bronze_knob"}),
		_weapon("sword", {"blade": f.call("dagger"), "grip": f.call("ochre_grip", "rare"), "pommel": f.call("houndtooth_pommel")}),
		_weapon("sword", {"blade": f.call("rapier", "epic", "wind"), "grip": f.call("cliffbone_grip", "epic", "anchor")}),
		_weapon("sword", {"blade": f.call("greatsword", "epic", "earth"), "pommel": f.call("scrapweight_pommel", "rare")}),
		_weapon("sword", {"blade": "faultline_blade"}),
		_weapon("hammer"), _weapon("hammer", {"blade": "copper_warhammer", "grip": "copper_haft", "pommel": "copper_weight"}),
		_weapon("hammer", {"blade": "bronze_spiked"}), _weapon("hammer", {"blade": f.call("sledge", "rare"), "grip": f.call("goathorn_haft")}),
		_weapon("hammer", {"blade": f.call("mallet", "epic", "wind"), "pommel": f.call("boulder_weight", "rare")}),
		_weapon("hammer", {"blade": f.call("greathaft", "epic", "earth")}), _weapon("hammer", {"blade": "cairn_head"}),
		_weapon("staff"), _weapon("staff", {"blade": "bronze_knot", "grip": "bronze_shaft", "pommel": "bronze_cap", "arrows": "bronze_crystal"}),
		_weapon("staff", {"blade": "copper_fork"}), _weapon("staff", {"blade": f.call("shard"), "grip": f.call("heather_shaft", "rare")}),
		_weapon("staff", {"blade": f.call("spire", "epic", "damage"), "pommel": f.call("cairnstone_cap")}),
		_weapon("staff", {"blade": f.call("orb", "rare"), "arrows": "geode_crystal"}),
		_weapon("bow"), _weapon("bow", {"blade": "copper_flatbow", "grip": "copper_bow_grip", "arrows": "copper_arrows"}),
		_weapon("bow", {"blade": "bronze_warbow", "pommel": "plain_string"}), _weapon("bow", {"blade": f.call("longbow", "rare"), "grip": f.call("harehide_grip")}),
		_weapon("bow", {"blade": f.call("recurve", "epic", "wind"), "grip": f.call("cliffhorn_grip", "epic", "grit")}),
		_weapon("bow", {"blade": f.call("greatbow", "epic", "earth"), "arrows": ""}), _weapon("bow", {"blade": "cliffstone_limbs"}),
	]


func _every_frame() -> void:
	var looks := 0
	var frames := 0
	var order_ok := true
	var inside := true
	var by_body := true
	var hidden_ok := true
	var cached := true
	var far := 0.0
	var bad := ""
	for w in _samples():
		for body in BODIES:
			var l := HandArt.look(body, w)
			if l.is_empty():
				order_ok = false
				bad = "no look for %s" % str(w)
				continue
			looks += 1
			var cell: Vector2 = l["cell"]
			var canvas := Rect2(Vector2.ZERO, cell)
			var own := _body_sheets(l)
			for row in 6:
				for col in (int(HeldArt.book()["cols"]) if row < 3 else HeldArt.FLOW_STAND):
					var lays := HandArt.layers(l, row, col)
					frames += 1
					cached = cached and is_same(lays, HandArt.layers(l, row, col))
					var under := -1
					var over := -1
					var parts := 0
					for i in lays.size():
						var lay: Array = lays[i]
						var tex: Texture2D = lay[0]
						var src: Rect2 = lay[1]
						if tex == null or not Rect2(Vector2.ZERO, tex.get_size()).encloses(src) or src.size.x <= 0.0 or src.size.y <= 0.0:
							inside = false
							bad = "%s %s row %d frame %d layer %d" % [body, w["blade"], row, col, i]
							continue
						if tex == l["under"]:
							under = i if under < 0 else 99
						elif tex == l["over"]:
							over = i if over < 0 else 99
						elif not (tex in own):
							# A part of the weapon (or the bow's string): it lies by the body, its middle no further out
							# of the frame than the body is wide.
							parts += 1
							var mid: Vector2 = (lay[2] as Vector2) + src.size * 0.5
							var out_by := maxf(maxf(-mid.x, mid.x - cell.x), maxf(-mid.y, mid.y - cell.y))
							far = maxf(far, out_by)
							if out_by > 24.0:
								by_body = false
								bad = "%s %s row %d frame %d: a part %d px outside the frame" % [body, w["blade"], row, col, int(out_by)]
					if under < 0 or over < 0 or under >= over or over == 99 or under == 99:
						order_ok = false
						bad = "%s %s row %d frame %d: under %d, over %d" % [body, w["blade"], row, col, under, over]
					# (A hammer in front of a body seen from behind is not drawn at all: mode 1.)
					var t: Array = l["track"][row][col]
					if str(l["kind"]) == "hammer" and t.size() > 5 and int(t[5]) == 1:
						hidden_ok = hidden_ok and parts == 0
					else:
						hidden_ok = hidden_ok and parts > 0
	_check(order_ok and looks == _samples().size() * 2, "%d weapons from one end of each kind to the other, on both bodies: every one of %d frames has the body under the weapon and the hand over it%s" % [_samples().size(), frames, "" if order_ok else " (" + bad + ")"])
	_check(inside, "every layer is cut from inside its own picture%s" % ("" if inside else " (" + bad + ")"))
	_check(by_body, "every part lies by the body (its middle at most %d px outside the frame)%s" % [int(far), "" if by_body else " (" + bad + ")"])
	_check(hidden_ok, "a weapon is in every frame but where a hammer is hidden in front of a body seen from behind")
	_check(cached, "a frame's layers are worked out once and kept")


# --- Different parts show as themselves -----------------------------------------------------------------------------
## How many pixels of a frame the weapon changes (against the same frame with only the body's own pictures).
func _weapon_px(l: Dictionary, row: int, col: int) -> int:
	var d := _differ(_frame(l, row, col), _frame(l, row, col, _body_sheets(l)))
	return int(d[0]) + int(d[1])


func _as_themselves() -> void:
	var f := func(base: String, rarity := "common", effect := "") -> String: return SwingBuild.found_id(base, rarity, "tin", 0, effect)
	# Standing facing right (row 1, frame 0) on the man.
	var px := {}
	for name in ["dagger", "greatsword", "rapier"]:
		px[name] = _weapon_px(HandArt.look("man", _weapon("sword", {"blade": f.call(name)})), 1, 0)
	px["broadsword"] = _weapon_px(HandArt.look("man", _weapon("sword")), 1, 0)
	_check(px["dagger"] > 10 and px["dagger"] < px["broadsword"] and px["broadsword"] < px["greatsword"],
		"a dagger in the hand is a dagger (%d px), smaller than the broadsword (%d), smaller than the greatsword (%d; a rapier %d)" % [px["dagger"], px["broadsword"], px["greatsword"], px["rapier"]])
	var pairs := [
		["a sword's grip", _weapon("sword"), _weapon("sword", {"grip": f.call("ochre_grip")})],
		["a sword's pommel", _weapon("sword"), _weapon("sword", {"pommel": f.call("slingstone_pommel")})],
		["a blade's metal", _weapon("sword", {"blade": "tin_sabre"}), _weapon("sword", {"blade": "bronze_sabre"})],
		["a found blade's rarity", _weapon("sword", {"blade": f.call("rapier")}), _weapon("sword", {"blade": f.call("rapier", "rare")})],
		["an epic blade's effect", _weapon("sword", {"blade": f.call("rapier", "epic", "wind")}), _weapon("sword", {"blade": f.call("rapier", "epic", "earth")})],
		["a hammer's head", _weapon("hammer"), _weapon("hammer", {"blade": "tin_spiked"})],
		["a hammer's haft", _weapon("hammer"), _weapon("hammer", {"grip": f.call("moor_oak_haft")})],
		["a hammer's weight", _weapon("hammer"), _weapon("hammer", {"pommel": f.call("ochre_weight")})],
		["a staff's head", _weapon("staff"), _weapon("staff", {"blade": "tin_fork"})],
		["a staff's shaft", _weapon("staff"), _weapon("staff", {"grip": f.call("shalebone_shaft")})],
		["a staff's cap", _weapon("staff"), _weapon("staff", {"pommel": f.call("old_keepers_cap")})],
		["a staff's crystal", _weapon("staff"), _weapon("staff", {"arrows": "geode_crystal"})],
		["a bow's limbs", _weapon("bow"), _weapon("bow", {"blade": f.call("longbow")})],
		["a bow's grip", _weapon("bow"), _weapon("bow", {"grip": f.call("ptarmigan_grip")})],
	]
	var deaf: Array = []
	for pair in pairs:
		var seen := false
		for body in BODIES:
			var a := HandArt.look(body, pair[1])
			var b := HandArt.look(body, pair[2])
			if a.is_empty() or b.is_empty():
				continue
			for row in 3:
				var d := _differ(_frame(a, row, 0), _frame(b, row, 0))
				seen = seen or int(d[0]) + int(d[1]) > 0
		if not seen:
			deaf.append(pair[0])
	_check(deaf.is_empty(), "changing any one part changes what is in the hand (%d kinds of change)%s" % [pairs.size(), "" if deaf.is_empty() else ": NOT " + str(deaf)])
	# The bow's string is the string part's own colour, and the arrow on it the arrows forged (none: an empty string).
	var hit := int(HeldArt.book()["kinds"]["bow"]["hit"])
	var draw_col := hit - 1                                    # (the last frame before the arrow leaves: full draw)
	var gut := HandArt.look("man", _weapon("bow"))
	var plain := HandArt.look("man", _weapon("bow", {"pommel": "plain_string"}))
	var bare := HandArt.look("man", _weapon("bow", {"arrows": ""}))
	var copper := HandArt.look("man", _weapon("bow", {"arrows": "copper_arrows"}))
	var cord_differs: bool = gut["cord"] != plain["cord"]
	var d_cord := _differ(_frame(gut, 1, draw_col), _frame(plain, 1, draw_col))
	_check(not cord_differs or (int(d_cord[0]) == 0 and int(d_cord[1]) > 0),
		"a bow's string is drawn in the string's own colour (gut %s, plain %s: %d px of another colour at full draw, the shape the same)" % [(gut["cord"] as Color).to_html(false), (plain["cord"] as Color).to_html(false), int(d_cord[1])])
	var with := _weapon_px(gut, 1, draw_col)
	var without := _weapon_px(bare, 1, draw_col)
	var d_arrow := _differ(_frame(gut, 1, draw_col), _frame(copper, 1, draw_col))
	_check(with > without + 5 and int(d_arrow[0]) + int(d_arrow[1]) > 0,
		"at full draw side-on the forged arrow is on the string (%d px with tin arrows, %d with none; copper arrows %d px different)" % [with, without, int(d_arrow[0]) + int(d_arrow[1])])
	# A greatbow is drawn a fifth smaller in the hand (Darren, 11 December: "A fifth smaller in the hand"); its string
	# still ties on at its tips.
	var great := HandArt.look("man", _weapon("bow", {"blade": f.call("greatbow", "epic", "wind")}))
	var longbow := HandArt.look("man", _weapon("bow", {"blade": f.call("longbow")}))
	var span := func(l: Dictionary) -> float:
		var tips: Array = HandArt.bow_tips(l, l["track"][1][0])
		return (tips[0] as Vector2).distance_to(tips[1])
	var whole: float = float(SwordArt.new_book()["bow"]["limbs"]["greatbow@epic_wind"]["draw"]["tips"][0][1][1]) - float(SwordArt.new_book()["bow"]["limbs"]["greatbow@epic_wind"]["draw"]["tips"][0][0][1])
	var kept: float = float(SwordArt.new_book()["bow"]["limbs"]["longbow@common"]["draw"]["tips"][0][1][1]) - float(SwordArt.new_book()["bow"]["limbs"]["longbow@common"]["draw"]["tips"][0][0][1])
	var drawn := func(id: String) -> int:
		var img: Image = Art.texture("swing/new/bow/limbs/%s_held.png" % id).get_image()
		var n := 0
		for y in img.get_height() / 2:
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.0:
					n += 1
		return n
	var thick: float = float(drawn.call("greatbow@common")) / float(drawn.call("longbow@common"))
	_check(absf(span.call(great) / span.call(longbow) - whole / kept) < 0.08 and thick < 1.35,
		"a greatbow keeps its size in the hand, its string tip to tip %.0f px (a longbow's %.0f), but its limbs are drawn thinner: %.2f times a longbow's pixels (1.70 as drawn): Darren, 11 December" % [span.call(great), span.call(longbow), thick])
	# Rolled as it comes up to the shot (version 140: a bow turn's third number is the share of its width that
	# shows), the string still ends on the limbs' tips: each end within a pixel and a half of a drawn pixel of the limbs.
	var off_tip := 0.0
	var ends := 0
	var rolled := 0
	var where_off := ""
	for body in BODIES:
		for id in ["tin_shortbow", "tin_flatbow", "bronze_warbow", f.call("longbow"), f.call("recurve", "rare"), f.call("greatbow", "epic", "wind"), "cliffstone_limbs"]:
			var l := HandArt.look(body, _weapon("bow", {"blade": id}))
			var limbs: Dictionary = l["parts"][0]
			var pic := _img(limbs["tex"])
			for row in [0, 2]:
				for col in (TURNED["bow"] as Dictionary)[row]:
					var t: Array = l["track"][row][col]
					if t.size() <= 5 or int(t[5]) == 0:
						continue
					var turn: Array = l["turns"][int(t[2])]
					rolled += 1 if float(turn[2]) < 1.0 else 0
					var c: Array = HandArt._cell(l, limbs, int(t[2]), Vector2(float(t[0]), float(t[1])))
					for tip in HandArt.bow_tips(l, t):
						var near := 99.0
						for dy in range(-4, 5):
							for dx in range(-4, 5):
								var q: Vector2 = (tip as Vector2) + Vector2(dx, dy) - (c[3] as Vector2)      # (in the limbs' cell)
								if q.x < 0.0 or q.y < 0.0 or q.x >= float(limbs["cell"]) or q.y >= float(limbs["cell"]):
									continue
								for src in [c[1], c[2]]:
									if pic.get_pixelv(Vector2i((src as Rect2).position + q)).a > 0.0:
										near = minf(near, Vector2(dx, dy).length())
						ends += 1
						if near > off_tip:
							off_tip = near
							where_off = "%s's %s, row %d, frame %d" % [body, id, row, col]
	_check(ends > 0 and rolled * 2 == ends and off_tip <= 1.5,
		"a bow rolled up to the shot keeps its string on its tips: %d string ends on %d rolled frames, the furthest %.1f px from the limbs (%s)" % [ends, rolled, off_tip, where_off])
	# A staff's crystal is in the forged head, wherever that head holds it.
	var tips := {}
	for id in ["tin_apprentice", "tin_fork", f.call("spire"), f.call("orb")]:
		var l := HandArt.look("man", _weapon("staff", {"blade": id}))
		tips[id] = HandArt.point(l, 1, int(HeldArt.book()["kinds"]["staff"]["hit"]))
	var spread := 0.0
	for a in tips:
		for b in tips:
			spread = maxf(spread, (tips[a] as Vector2).distance_to(tips[b]))
	_check(spread >= 2.0, "a staff's crystal sits where the forged head holds it (four heads' crystals up to %d px apart on the thrust)" % int(spread))


# --- In the arena ---------------------------------------------------------------------------------------------------
func _give(data: Array) -> void:
	m.swap_weapon(0, SwingBuild.weapon_of(str(data[0])))
	m.builds[0].set_data(data)
	p.set_weapon(m.builds[0].compute())
	await _frames(3)


func _in_the_arena() -> void:
	for who in BODIES:
		p.character = who
		for kind in KINDS:
			var kit: Array = (SwingBuild.TIN_KIT[kind] as Array).duplicate(true)
			await _give(kit)
			var h: Dictionary = p._held()
			var hand: Dictionary = h.get("hand", {})
			_check(not h.is_empty() and not hand.is_empty() and str(hand.get("kind", "")) == kind and is_same(h, p._held()),
				"%s with the tin %s: its own parts are in the hand, the look made once and kept" % [who, kind])
			if hand.is_empty():
				continue
			var standing := true
			for d in FACINGS:
				await _face(d)
				var b: Dictionary = p._body_now()
				var hf: Array = p._held_frame(h)
				standing = standing and b.get("anim", "") == "held" and b.has("layers") and is_same(b["layers"], HandArt.layers(hand, int(hf[0]), int(hf[1]))) \
					and int(hf[0]) == int(HeldArt.DIRS[d]) and int(hf[1]) < HeldArt.FLOW_STAND and ((b["scale"] as Vector2).x < 0.0) == (d == "left") \
					and b["origin"] == h["feet"][HeldArt.dir_name(d)]
			_check(standing, "%s with the tin %s standing each way: the layers of that way's frame, the right-facing ones mirrored for the left, on the approved feet" % [who, kind])
			# Walking right: the walk's rows.
			await _face("right")
			p.input.move = Vector2.RIGHT
			await _frames(20)
			var walking: Array = p._held_frame(h)
			var wb: Dictionary = p._body_now()
			p.input.move = Vector2.ZERO
			_check(int(walking[0]) >= 3 and wb.has("layers") and is_same(wb["layers"], HandArt.layers(hand, int(walking[0]), int(walking[1]))),
				"%s with the tin %s walking: the walk's own frames, the weapon carried in them" % [who, kind])
			await _frames(20)
			# A blow: every column it shows is drawn from the hand track, through the approved hit column.
			await _face("right")
			p.input.attack_pressed = true
			await _frames(1)
			p.input.attack_pressed = false
			var cols: Array = []
			var layered := true
			for i in 160:
				if p.current_step < 0:
					break
				var hf: Array = p._held_frame(p._blow_look(h))
				var b: Dictionary = p._body_now()
				# (A blow with a drawn move of its own is asked of that move's look, not the plain one.)
				var mine: Dictionary = p._blow_look(h)["hand"]
				layered = layered and b.has("layers") and is_same(b["layers"], HandArt.layers(mine, int(hf[0]), int(hf[1])))
				if not (int(hf[1]) in cols):
					cols.append(int(hf[1]))
				await _frames(1)
			_check(layered and int(h["hit"]) in cols and cols.size() >= 5, "%s with the tin %s striking: the blow's frames %s are the hand track's, through the hit" % [who, kind, str(cols)])
			await _frames(40)
			# Walking while striking (version 126, Darren: "the character attack animation makes them stop walking"):
			# the body always kept moving, but a blow's approved frames have standing legs, so it slid. Now the blow's
			# frames above the belt sit on the walk's own legs, step by step.
			await _face("right")
			p.input.move = Vector2.RIGHT
			await _frames(20)
			p.input.attack_pressed = true
			await _frames(1)
			p.input.attack_pressed = false
			var legs = (hand.get("stride", {}) as Dictionary).get("legs")
			var strode := 0
			var steps: Array = []
			var on_legs := true
			for i in 160:
				if p.current_step < 0:
					break
				var hf: Array = p._held_frame(p._blow_look(h))
				var st: int = p._stride_step(p._blow_look(h), int(hf[0]), int(hf[1]))
				var b: Dictionary = p._body_now()
				if st >= 0:
					strode += 1
					if not (st in steps):
						steps.append(st)
					var mine: Dictionary = p._blow_look(h)["hand"]
					legs = (mine.get("stride", {}) as Dictionary).get("legs")
					on_legs = on_legs and b.has("layers") and is_same(b["layers"], HandArt.stride(mine, int(hf[0]), int(hf[1]), st)) \
						and (b["layers"] as Array).any(func(lay): return lay[0] == legs)
				await _frames(1)
			p.input.move = Vector2.ZERO
			_check(legs != null and strode >= 6 and steps.size() >= 2 and on_legs,
				"%s with the tin %s striking while walking: %d of the blow's frames stand on the walk's own legs, through %d steps of the stride" % [who, kind, strode, steps.size()])
			await _frames(40)
	# What the player forges is what shows: another head, and the look is made again.
	p.character = "man"
	await _give(SwingBuild.TIN_KIT["sword"])
	var before: Dictionary = p._held()["hand"]
	var dagger := SwingBuild.found_id("dagger", "rare", "copper", 0, "")
	var forged: Array = (SwingBuild.TIN_KIT["sword"] as Array).duplicate(true)
	forged[0] = dagger
	await _give(forged)
	var after: Dictionary = p._held().get("hand", {})
	_check(not after.is_empty() and not is_same(before, after) and (after["parts"][0]["name"] as String).contains("dagger@rare")
		and (before["parts"][0]["name"] as String).contains("tin_blade"),
		"forging a found dagger onto the tin sword puts the dagger in the hand (%s, was %s)" % [after.get("parts", [{}])[0].get("name", "-"), before["parts"][0]["name"]])
	# The staff's bolt leaves from the forged staff's own crystal.
	await _give(SwingBuild.TIN_KIT["staff"])
	await _face("right")
	var crook: Vector2 = p._crystal_world() - p.global_position
	var spire: Array = (SwingBuild.TIN_KIT["staff"] as Array).duplicate(true)
	spire[0] = SwingBuild.found_id("spire", "common", "tin", 0, "")
	await _give(spire)
	await _face("right")
	var hand: Dictionary = p._held()["hand"]
	var tip: Vector2 = HandArt.point(hand, 1, int(p._held()["hit"])) - (p._held()["feet"]["east"] as Vector2)
	var want: Vector2 = Player.FEET * p.SIZE + tip * Art.NEW_PX
	var got: Vector2 = p._crystal_world() - p.global_position
	await _face("left")
	var left: Vector2 = p._crystal_world() - p.global_position
	_check(got.distance_to(want) < 0.01 and got.distance_to(crook) > 1.0 and absf(left.x + got.x - 2.0 * Player.FEET.x * p.SIZE) < 0.01 and absf(left.y - got.y) < 0.01,
		"a staff's bolt leaves from the forged head's crystal (a spire's at %s, the crook's at %s), mirrored facing left" % [str(got.round()), str(crook.round())])
