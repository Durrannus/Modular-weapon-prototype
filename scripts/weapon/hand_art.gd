extends RefCounted
## THE HAND TRACK (version 121). Darren, 11 December 2026: "make it so that the player holds whatever they forge".
## Until now a new body holding a weapon was drawn from one of two example weapons a kind (HeldArt, version 117).
## Here the body is drawn empty-handed and the weapon's own parts are laid in its fist, frame by frame, the way the
## sprite thread put the approved examples together (its "hand track", agreed with Darren on 6 December).
##
## tools/new_art/cut_hand.py bakes it all from the approved hand-off and its code:
##  - art/body/hand/<body>_<kind>_under.png, _over.png, _fx.png: each approved frame without its weapon, in the held
##    sheets' own rows and columns: what is drawn under the weapon, what over it (the fist, or the whole body when the
##    weapon is behind it), and the slash;
##  - art/body/hand/hand.json: for each frame where the hold is, which TURN the weapon is at (a turn is a facing, an
##    angle and how much the weapon is shortened towards the eye), and whether the slash goes behind;
##  - art/swing/new/<weapon>/<group>/<part>_held.png: each part turned to every turn of its kind (the RotSprite way
##    the examples were made, which is far too slow to do while playing), `grid` cells across, the part's own joining
##    point in the middle of each cell; under those rows the same cells as ink one pixel wider (the outline).
## The game lays every part's ink first and then every part's colours, so the weapon wears one outline (the approved
## examples' look: no glow, no rarity rim and no softened seams in the hand).
##
## Every part has its sheet, the arena's iron test parts too (tests/hand_parts.gd). `look` gives {} for one without, and
## the body is then drawn with nothing in its hand.
##
## LEGS THAT KEEP WALKING UNDER A BLOW (version 126). Darren, 15 December: "ok the character attack animation makes
## them stop walking": the body always went on moving through a blow, but the approved attack frames stand on planted
## feet, so it slid. tools/new_art/cut_stride.py cuts each blow's frame at the belt (<body>_<kind>_up.png, _up_over.png:
## the frame without its legs) and the hammer walk's legs alone (<body>_legs.png: the one walk whose hands are clear
## of them), with every frame's waist in art/body/hand/stride.json. `stride` lays a blow's frame on a walking step:
## the legs where the kind's own walk stands, everything else moved so its waist sits on theirs and rides their bob.

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")
const HeldArt := preload("res://scripts/weapon/held_art.gd")
const Art := preload("res://scripts/art.gd")
const Look := preload("res://scripts/look.gd")

const DIR := "body/hand/"
const PARTS := "swing/new/"
## The walks drawn from a cleaned copy of their approved sheet (a scrap of the far hand by the hip, walking down, taken out:
## tools/new_art/clean_carry.py). [] draws every approved sheet as it is.
const CLEANED := ["man_sword", "woman_sword", "man_bow", "woman_bow"]
const CUT := 3.0       # a sword: the grip's rows down to this many above its hold are its guard: the blade's foot


static func book() -> Dictionary:
	return Art.json(DIR + "hand.json")


## The walking legs and each blow's waist (version 126, cut_stride.py).
static func stride_book() -> Dictionary:
	return Art.json(DIR + "stride.json")


## The side of each part sheet's square cells, by the sheet's name.
static func cells() -> Dictionary:
	return Art.json(PARTS + "held_cells.json")


## Has this kind of weapon a hand track at all?
static func rigged(body: String, kind: String) -> bool:
	return book().get("bodies", {}).get(body, {}).has(kind)


## THE NEW BLOWS (22 December 2026, Darren: "check this for all weapons and fix it": every shape of a weapon was drawn
## with the kind's one approved blow, so a rapier's thrust and a hammer's side swing hit one way and looked another).
## A blow of its own (a sword's "thrust", "lunge", "sweep" and "back", a hammer's "swing", "back", "jab" and "spin") has
## an entry in art/body/hand/moves.json: "bodies" > body > kind > blow > {cell, feet {south, east, north}, hit (the
## column it lands on), track (3 rows of the ten columns 8 to 17, each as in hand.json, its turns in the kind's own
## list), fx, top, stride {off, at, back, over}}; its sheets are <body>_<kind>_<blow>_under, _over, _fx, _top, _up and
## _up_over.png, 3 rows of 10 cells; "fx_shapes" (optional) names types with a streak of their own, <..>_fx_<type>.png. Three more (23 December, all optional):
## "ms", the blow's own ten times (used with its own "hit" instead of the kind's: `blow_ms`); "track_shapes" {type: track},
## a type's own track in place of "track" (the greathaft's jab); and "behind", 3 rows of ten turn numbers or -1: where
## it is 0 or more the whole weapon is laid at that turn and the same hold under the body too (the jab facing you: the
## haft pushed back past the shoulder). A blow with no entry is drawn with the kind's approved one, as before.
static var blow_book_now := {}      # (the checks' own book; empty: the file's)


static func blow_book() -> Dictionary:
	return blow_book_now if not blow_book_now.is_empty() else Art.json(DIR + "moves.json")      # ({} without the file)


## The entry of one blow of its own, or {} when it is drawn as the kind's approved blow.
static func blow_info(body: String, kind: String, blow: String) -> Dictionary:
	if blow == "":
		return {}
	return blow_book().get("bodies", {}).get(body, {}).get(kind, {}).get(blow, {})


## The times of all eighteen columns for a blow of its own (`info`): the kind's, with the blow's own ten ("ms") over the
## last ten when it has them.
static func blow_ms(info: Dictionary, kind_ms: Array) -> Array:
	var own: Array = info.get("ms", [])
	return kind_ms if own.size() != 10 else kind_ms.slice(0, HeldArt.FLOW_READY) + own


## A part's sheet of turned cells: {tex, cell (a cell's side)}, or {} when it has none. `group` is the sword's word for the part's
## place ("blades", "grips", "pommels"); a fitting drawn in each metal takes the head's.
static func sheet(weapon: String, group: String, id: String, metal := "") -> Dictionary:
	if id == "":
		return {}
	var sub := "%s/%s/%s" % [weapon, group, SwordArt.art(id)]
	var name := sub + "_held"
	if metal != "" and metal != "tin" and metal in (SwordArt.new_book().get("metal_fittings", {}) as Dictionary).get(sub, []) \
			and cells().has(name + "@" + metal):
		name += "@" + metal
	if not cells().has(name):
		return {}
	var tex := Art.texture(PARTS + name + ".png")
	if tex == null:
		return {}
	var c := float(cells()[name])
	# (The colours' cells fill the sheet's top half, the ink's the same rows under them.)
	return {"tex": tex, "cell": c, "rows": int(round(float(tex.get_height()) / (2.0 * c))), "name": name}


## What a body shows holding this weapon: its sheets, its track and the weapon's parts, or {} when the kind has no
## track yet or a part has no sheet. `layers` reads it. With a `blow` it is that blow's own frames ({} when it has none);
## its columns are still the held sheets' (8 to 17), so everything asks for the same column either way ("from").
## `dress` is the character's look (scripts/look.gd): the body's sheets in its colours, the weapon's parts as they are.
static func look(body: String, weapon: Dictionary, blow := "", dress := {}) -> Dictionary:
	var kind := str(weapon.get("weapon", "sword"))
	var rig: Dictionary = book().get("bodies", {}).get(body, {}).get(kind, {}) if blow == "" else blow_info(body, kind, blow)
	var k: Dictionary = book().get("kinds", {}).get(kind, {})
	if rig.is_empty() or k.is_empty():
		return {}
	var out := {"kind": kind, "track": rig.get("track_shapes", {}).get(HeldArt.head_shape(weapon), rig["track"]), "behind": rig.get("behind", []), "turns": k["turns"], "blocks": k["blocks"],
		"grid": int(k.get("grid", 12)), "made": {}, "from": 0 if blow == "" else 8}
	match kind:
		"sword":
			if not _sword(out, weapon):
				return {}
		"staff":
			if not _staff(out, weapon):
				return {}
		"hammer":
			if not _hammer(out, weapon):
				return {}
		"bow":
			if not _bow(out, weapon):
				return {}
		_:
			return {}
	var name := "%s_%s" % [body, kind] if blow == "" else "%s_%s_%s" % [body, kind, blow]
	out["under"] = Look.texture(DIR + under_sheet(name), dress)
	out["over"] = Look.texture(DIR + name + "_over.png", dress)
	# (A blow's streak may be drawn again for a type that reaches further or less far: "fx_shapes" names those types.)
	var shape := HeldArt.head_shape(weapon)
	var streak := name + "_fx" + ("_" + shape if shape in (rig.get("fx_shapes", []) as Array) else "")
	out["fx"] = Art.texture(DIR + streak + ".png") if rig.get("fx", false) else null
	out["top"] = Look.texture(DIR + name + "_top.png", dress) if rig.get("top", false) else null
	if out["under"] == null or out["over"] == null:
		return {}
	var cell: Array = rig.get("cell", [96, 96])
	out["cell"] = Vector2(float(cell[0]), float(cell[1]))
	out["stride"] = _stride_look(body, kind, {}, dress) if blow == "" else _stride_look(body, name.trim_prefix(body + "_"), rig.get("stride", {}), dress)
	return out


## The body's sheet under the weapon: a cleaned copy for the kinds in `CLEANED`, else the approved one.
static func under_sheet(name: String) -> String:
	return name + ("_under_clean.png" if name in CLEANED else "_under.png")


## The sheets `look` and `_stride_look` take for one blow of a weapon ("" is the kind's own): [those with the body on them,
## those without (the streak)]. scripts/look_ahead.gd gets them ready before the fight.
static func sheets(body: String, weapon: Dictionary, blow: String) -> Array:
	var kind := str(weapon.get("weapon", "sword"))
	var rig: Dictionary = book().get("bodies", {}).get(body, {}).get(kind, {}) if blow == "" else blow_info(body, kind, blow)
	if rig.is_empty():
		return [[], []]
	var name := "%s_%s" % [body, kind] if blow == "" else "%s_%s_%s" % [body, kind, blow]
	var out: Array = [DIR + under_sheet(name), DIR + name + "_over.png"]
	if rig.get("top", false):
		out.append(DIR + name + "_top.png")
	var who: Dictionary = stride_book().get("bodies", {}).get(body, {})
	var k: Dictionary = who.get(name.trim_prefix(body + "_"), {} if blow == "" else rig.get("stride", {}))
	if not k.is_empty() and not (who.get("legs", {}) as Dictionary).is_empty():
		out.append(DIR + str(who["legs"]["file"]))
		out.append(DIR + name + "_up.png")
		if k.get("over", false):
			out.append(DIR + name + "_up_over.png")
	var shape := HeldArt.head_shape(weapon)
	return [out, [DIR + name + "_fx" + ("_" + shape if shape in (rig.get("fx_shapes", []) as Array) else "") + ".png"] if rig.get("fx", false) else []]


## A bow's look with the arrow just gone from it: at column `col` (the full draw) the string straight and no arrow on it.
static func loosed(l: Dictionary, col: int) -> Dictionary:
	var out := l.duplicate()
	out["made"] = {}
	out["track"] = (l["track"] as Array).duplicate(true)
	for line in out["track"]:
		var c: int = col - int(l["from"])
		if c < 0 or c + 1 >= line.size() or (line[c] as Array).size() < 9:
			continue
		line[c][5] = mini(int(line[c + 1][5]), 1)      # (facing you the string is behind the bow, as in the frame after)
		line[c][8] = 0
	return out


## What `stride` needs of a body and a kind: the legs' sheet and waists, the blow's frames without their legs and
## their waists, or {} when they are not baked (the frames are then drawn as they are).
static func _stride_look(body: String, kind: String, own := {}, dress := {}) -> Dictionary:
	var b: Dictionary = stride_book()
	var who: Dictionary = b.get("bodies", {}).get(body, {})
	var k: Dictionary = who.get(kind, own)
	var legs: Dictionary = who.get("legs", {})
	if k.is_empty() or legs.is_empty():
		return {}
	var out := {"first": int(b.get("first", 8)), "cols": int(b.get("cols", 10)), "at": k["at"], "off": k["off"], "back": k["back"],
		"legs": Look.texture(DIR + str(legs["file"]), dress), "legs_at": legs["at"],
		"legs_cell": Vector2(float(legs["cell"][0]), float(legs["cell"][1])),
		"up": Look.texture(DIR + "%s_%s_up.png" % [body, kind], dress),
		"up_over": Look.texture(DIR + "%s_%s_up_over.png" % [body, kind], dress) if k.get("over", false) else null}
	if out["legs"] == null or out["up"] == null or (k.get("over", false) and out["up_over"] == null):
		return {}
	return out


## Can this frame of a look be laid on walking legs (a blow's frame, and the legs baked)?
static func strides(l: Dictionary, row: int, col: int) -> bool:
	var s: Dictionary = l.get("stride", {})
	return not s.is_empty() and row >= 0 and row < (s["at"] as Array).size() and col >= int(s["first"]) and col < int(s["first"]) + int(s["cols"])


## How far a blow's frame is moved to sit on the walking legs of this step.
static func stride_shift(l: Dictionary, row: int, col: int, step: int) -> Vector2:
	if not strides(l, row, col):
		return Vector2.ZERO
	var s: Dictionary = l["stride"]
	var legs: Array = s["legs_at"][row][posmod(step, (s["legs_at"][row] as Array).size())]
	var off: Array = s["off"][row]
	var top: Array = s["at"][row][col - int(s["first"])]
	return Vector2(float(legs[0]) + float(off[0]) - float(top[0]), float(legs[1]) + float(off[1]) - float(top[1]))


## A blow's frame on walking legs (version 126): `layers` with the body's two sheets swapped for the ones without legs,
## everything moved by `stride_shift`, and the walking legs of this step laid under it all, or, where the weapon
## passes behind the body, just under what is drawn over the weapon. Worked out once for each frame and step.
static func stride(l: Dictionary, row: int, col: int, step: int) -> Array:
	if not strides(l, row, col):
		return layers(l, row, col)
	var s: Dictionary = l["stride"]
	var steps: int = (s["legs_at"][row] as Array).size()
	step = posmod(step, steps)
	var made: Dictionary = l["made"]
	var key := 100000 + (row * 64 + col) * 16 + step
	if made.has(key):
		return made[key]
	var c := col - int(s["first"])
	var cell: Vector2 = l["cell"]
	var lc: Vector2 = s["legs_cell"]
	var shift := stride_shift(l, row, col, step)
	var src := Rect2(float(c) * cell.x, float(row) * cell.y, cell.x, cell.y)
	var off: Array = s["off"][row]
	var legs := [s["legs"], Rect2(float(step) * lc.x, float(row) * lc.y, lc.x, lc.y), Vector2(float(off[0]), float(off[1]))]
	var back := int(s["back"][row][c]) == 1
	var out := []
	var laid := false
	for p in layers(l, row, col):
		var tex = p[0]
		if tex == l["under"]:
			if not back and not laid:
				out.append(legs)
				laid = true
			out.append([s["up"], src, shift])
		elif tex == l["over"]:
			if not laid:
				out.append(legs)
				laid = true
			out.append([s["up_over"], src, shift] if s["up_over"] != null else [tex, p[1], (p[2] as Vector2) + shift])
		else:
			out.append([tex, p[1], (p[2] as Vector2) + shift])
	if not laid:
		out.push_front(legs)
	made[key] = out
	return out


## What to draw for the frame at this row and column of the sheets, bottom first: [texture, its region, where the
## region's top left goes in the frame]. Worked out once for each frame of a look.
static func layers(l: Dictionary, row: int, col: int) -> Array:
	var made: Dictionary = l["made"]
	var key := row * 64 + col
	if made.has(key):
		return made[key]
	var cell: Vector2 = l["cell"]
	var line: Array = l["track"][clampi(row, 0, (l["track"] as Array).size() - 1)]
	var t: Array = line[clampi(col - int(l["from"]), 0, line.size() - 1)]
	var src := Rect2(float(col - int(l["from"])) * cell.x, float(row) * cell.y, cell.x, cell.y)
	var out := []
	var behind := int(t[4]) == 1
	var hammer: bool = l["kind"] == "hammer"
	var bow: bool = l["kind"] == "bow"
	var dust := _dust_shift(l, t) if hammer else Vector2.ZERO      # (the dust is where this head lands)
	if l["fx"] != null and behind:
		out.append([l["fx"], src, dust])
	var back: Array = l.get("behind", [])
	if not back.is_empty() and int(back[row][col - int(l["from"])]) >= 0:
		var bt := t.duplicate()
		bt[2] = back[row][col - int(l["from"])]
		var under: Array = _placed_hammer(l, bt) if hammer else _placed(l, bt)
		for ink in [true, false]:
			for p in under:
				out.append([p[0], p[2] if ink else p[1], p[3]])
	out.append([l["under"], src, Vector2.ZERO])
	var parts: Array = _placed_hammer(l, t) if hammer else _placed(l, t)
	for ink in [true, false]:
		for p in parts:
			out.append([p[0], p[2] if ink else p[1], p[3]])
	if bow:
		var cord := _string(l, t)
		if not cord.is_empty():
			out.append(cord)
	out.append([l["over"], src, Vector2.ZERO])
	if bow:                       # the arrow lies over the arm, the fists (`top`) over the arrow
		for p in _arrow(l, t):
			out.append(p)
	if l.get("top") != null:
		out.append([l["top"], src, Vector2.ZERO])
	if l["fx"] != null and not behind:
		out.append([l["fx"], src, dust])
	made[key] = out
	return out


## The middle of a weapon's head as one layer (`layers`) draws it, in the frame's whole pixels: where a glint goes. A
## blade's is the middle of all that is drawn. A hammer's (`outer`) is the middle of the last so many pixels away from
## where it is joined: the Greathaft's head has most of its haft in its picture.
const HEAD_DEEP := 13.0

static func middle_of(layer: Array, outer := false) -> Vector2:
	var tex: Texture2D = layer[0]
	var src: Rect2 = layer[1]
	var mine: Dictionary = _middles.get_or_add(tex, {})
	if not mine.has(src):
		if not mine.has("img"):
			mine["img"] = tex.get_image()
		mine[src] = _middle(mine["img"], Rect2i(src), outer)
	return (layer[2] as Vector2) + mine[src]


static func _middle(sheet: Image, src: Rect2i, outer: bool) -> Vector2:
	var joint := (Vector2(src.size) * 0.5).floor()
	if sheet == null:
		return joint
	var img := sheet.get_region(src)
	var used := img.get_used_rect()
	if not used.has_area():
		return joint
	var all := (Vector2(used.position) + Vector2(used.size) * 0.5).floor()
	if not outer or all.distance_to(joint) < 1.0:
		return all
	var out := (all - joint).normalized()
	var far := -INF
	var drawn: Array = []
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			if img.get_pixel(x, y).a > 0.5:
				drawn.append(Vector2(x, y))
				far = maxf(far, (Vector2(x, y) - joint).dot(out))
	var sum := Vector2.ZERO
	var n := 0
	for at: Vector2 in drawn:
		if (at - joint).dot(out) >= far - HEAD_DEEP:
			sum += at
			n += 1
	return (sum / float(maxi(n, 1))).floor()


static var _middles := {}              # a sheet to {"img": its picture, a cell: the middle of what is drawn in it}


## The weapon's parts for one frame of the track, in the order laid down: [texture, the colours' cell, the ink's cell,
## where the cell's top left goes].
static func _placed(l: Dictionary, t: Array) -> Array:
	var ti := int(t[2])
	var turns: Array = l["turns"]
	var turn: Array = turns[ti]
	var at := Vector2(float(t[0]), float(t[1]))
	var out := []
	for p in l["parts"]:
		out.append(_cell(l, p, turns.size() * int(p.get("variant", 0)) + ti, at + _off(l, p, turn)))
	return out


## One cell of a part's sheet with its joining point at `at`: [texture, the colours' cell, the ink's cell, where the
## cell's top left goes].
static func _cell(l: Dictionary, p: Dictionary, idx: int, at: Vector2) -> Array:
	var grid: int = l["grid"]
	var c: float = p["cell"]
	var r := floorf(c * 0.5)
	var x := float(idx % grid) * c
	var y := float(idx / grid) * c      # (whole rows)
	return [p["tex"], Rect2(x, y, c, c), Rect2(x, y + float(p["rows"]) * c, c, c), at - Vector2(r, r)]


## Where a part's joining point is from the hold at this turn, in the frame's whole pixels. In the upright weapon's
## picture it is "side" to the right of the hold and "far" + "far_short" * the turn's shortening below it (the
## approved pictures' pixels); the turn's angle is counter-clockwise, as the baker turned the cells.
static func _off(l: Dictionary, p: Dictionary, turn: Array) -> Vector2:
	var k := 8.0 / float(l["blocks"][str(turn[0])])      # (the approved pictures' pixels to the frame's, this facing)
	var th := deg_to_rad(float(turn[1]))
	var down := (float(p.get("far", 0.0)) + float(p.get("far_short", 0.0)) * float(turn[2])) * k
	var side := float(p.get("side", 0.0)) * k * (-1.0 if int(p.get("variant", 0)) == 1 else 1.0)    # (mirrored cells)
	return Vector2(floorf(side * cos(th) + down * sin(th) + 0.5), floorf(-side * sin(th) + down * cos(th) + 0.5))


## Where a point of the weapon is in the frame at this row and column (the staff's crystal: "tip"), or the hold itself.
static func point(l: Dictionary, row: int, col: int, what := "tip") -> Vector2:
	var line: Array = l["track"][clampi(row, 0, (l["track"] as Array).size() - 1)]
	var t: Array = line[clampi(col - int(l["from"]), 0, line.size() - 1)]
	var at := Vector2(float(t[0]), float(t[1]))
	if not l.has(what):
		return at
	return at + _off(l, l[what], l["turns"][int(t[2])])


# --- The sword --------------------------------------------------------------------------------------------------
## A sword is its blade, its grip and its pommel, each turned about its own joining point: the blade's foot (the
## middle of its bottom row, which lies on the grip's top row), the grip's hold, the pommel's top. Towards the eye the
## blade and the guard shorten and the grip below the guard does not, so the blade's foot is CUT + (hold - CUT) * short
## above the hold (half a row less each, row middle to row middle). A curved blade (one cutting edge) is held the
## other way round: every part's mirrored cells (the sheets' second half).
static func _sword(out: Dictionary, weapon: Dictionary) -> bool:
	var blade := str(weapon.get("blade", ""))
	var grip := str(weapon.get("grip", ""))
	var pommel := str(weapon.get("pommel", "plain_pommel"))
	var metal := SwordArt.metal_for(blade)
	var g: Dictionary = (SwordArt.new_book().get("sword", {}) as Dictionary).get("grips", {}).get(SwordArt.art(grip), {}).get("forge", {})
	if g.is_empty():
		return false
	var hold := floorf(float(g["pivot"][1]) * 0.5)          # (the forge picture is twice the approved one)
	var foot := floorf(float(g["pommel_at"][1]) * 0.5)
	var flip := 1 if SwordArt.one_edged(blade) else 0
	var parts := []
	for row in [["blades", blade, -(CUT + 0.5), -(hold - CUT - 0.5)], ["grips", grip, 0.0, 0.0], ["pommels", pommel, foot - hold, 0.0]]:
		var s := sheet("sword", row[0], row[1], metal)
		if s.is_empty():
			return false
		s["variant"] = flip
		s["far"] = row[2]
		s["far_short"] = row[3]
		parts.append(s)
	out["parts"] = parts
	return true


# --- The staff --------------------------------------------------------------------------------------------------
## A staff is its head, its shaft, its cap and the crystal in the head. Joining points: the head's the middle of its
## box's last row, the shaft's its hold on the centre line, the cap's its top, the crystal's its middle (on the head's
## "crystal_at"). Tipped at or away from us only what is under the head shortens: the hold is 2 + (hold - 1) * short
## under the head's foot. The bolt leaves from the crystal ("tip").
static func _staff(out: Dictionary, weapon: Dictionary) -> bool:
	var head := str(weapon.get("blade", ""))
	var shaft := str(weapon.get("grip", ""))
	var cap := str(weapon.get("pommel", "plain_cap"))
	var crystal := str(weapon.get("arrows", ""))
	var metal := SwordArt.metal_for(head)
	var book: Dictionary = SwordArt.new_book().get("staff", {})
	var g: Dictionary = (book.get("grips", {}) as Dictionary).get(SwordArt.art(shaft), {}).get("forge", {})
	var h: Dictionary = (book.get("blades", {}) as Dictionary).get(SwordArt.art(head), {}).get("forge", {})
	if g.is_empty() or h.is_empty():
		return false
	var hold := floorf(float(g["pivot"][1]) * 0.5)
	var foot := floorf(float(g["pommel_at"][1]) * 0.5)
	var size: Array = h["size"]
	var seat: Array = h.get("crystal_at", [float(size[0]) * 0.5, float(size[0]) * 0.5])
	# The crystal's seat from the head's joining point (its middle column, its box's last row).
	var tip := {"side": floorf(float(seat[0]) * 0.5) - floorf((float(size[0]) * 0.5 - 1.0) * 0.5),
		"far": -2.0 + floorf(float(seat[1]) * 0.5) - (float(size[1]) * 0.5 - 1.0), "far_short": -(hold - 1.0)}
	var parts := []
	for row in [["blades", head, {"far": -2.0, "far_short": -(hold - 1.0)}], ["grips", shaft, {}],
			["pommels", cap, {"far_short": foot - hold}], ["crystals", crystal, tip]]:
		if row[0] == "crystals" and crystal == "":
			continue
		var s := sheet("staff", row[0], row[1], metal)
		if s.is_empty():
			return false
		s.merge(row[2])
		parts.append(s)
	out["parts"] = parts
	out["tip"] = tip
	return true


# --- The hammer -------------------------------------------------------------------------------------------------
## A hammer is its head, its haft and its weight. It is held at its WRAP, 6 rows above the haft's foot, between the
## two fists. Joining points: the head's neck (the middle of its last row, which lies on the haft's top row), the
## haft's wrap, the weight's top (6 rows under the wrap). Tipped at or away from us only what is under the head
## shortens (the head's cells for those turns show its face turning to us). A head with a flat face and a beak or a
## point (a warhammer, a greathaft) is held with the flat face leading: its mirrored cells, except seen from behind.
##
## A frame of the hammer's track may end in a MODE and its numbers (cut_hand.py `Hammer._frame`):
##   1                      no hammer to be seen (it is in front of a body seen from behind);
##   2, reach, x, y         side-on: when the hands are nearer the head than this hammer's wrap is (`reach` is less
##                          than its wrap-to-head length), the head's middle goes to x, y and the hands slide up;
##   3, x, y, ground, land  THE HIT side-on: the lower fist at x, y; the haft swings down from it until the head
##                          stands on its flat face on the ground line (the example's dust was drawn at `land`);
##   4, x, y, gx, ground    THE HIT facing us: the head stands squat on the ground at gx, with only the bit of haft
##                          between its top and the fists at x, y;
##   5                      THE HIT seen from behind: only the head's face, on the ground behind the legs.
static func _hammer(out: Dictionary, weapon: Dictionary) -> bool:
	var head := str(weapon.get("blade", ""))
	var haft := str(weapon.get("grip", ""))
	var weight := str(weapon.get("pommel", "plain_weight"))
	var metal := SwordArt.metal_for(head)
	var book: Dictionary = SwordArt.new_book().get("hammer", {})
	var g: Dictionary = (book.get("grips", {}) as Dictionary).get(SwordArt.art(haft), {}).get("forge", {})
	var h: Dictionary = (book.get("blades", {}) as Dictionary).get(SwordArt.art(head), {}).get("forge", {})
	if g.is_empty() or h.is_empty():
		return false
	var foot := floorf(float(g["pommel_at"][1]) * 0.5)
	var tall := floorf(float(h["size"][1]) * 0.5) + 1.0       # (the head's picture: its box and the row on the haft)
	var rtop := foot - 6.0                                     # the wrap to the head's neck
	var parts := []
	for row in [["grips", haft, {}], ["pommels", weight, {"far_short": 6.0}], ["blades", head, {"far": -1.0, "far_short": -(rtop - 1.0)}]]:
		var s := sheet("hammer", row[0], row[1], metal)
		if s.is_empty():
			return false
		s.merge(row[2])
		parts.append(s)
	out["parts"] = parts
	out["rtop"] = rtop
	out["tall"] = tall
	out["reach"] = rtop + (tall - 1.0) - floorf(tall * 0.5)   # the wrap to the middle of the head
	out["flip"] = 1 if str(SwingBuild.HEADS.get(head, {}).get("shape", "")) in ["warhammer", "greathaft"] else 0
	out["nums"] = Art.json(PARTS + "held_nums.json").get(parts[2]["name"], {})
	return true


static func _placed_hammer(l: Dictionary, t: Array) -> Array:
	var turns: Array = l["turns"]
	var n := turns.size()
	var ti := int(t[2])
	var mode := int(t[5]) if t.size() > 5 else 0
	var haft: Dictionary = l["parts"][0]
	var weight: Dictionary = l["parts"][1]
	var head: Dictionary = l["parts"][2]
	var flip: int = l["flip"]
	var at := Vector2(float(t[0]), float(t[1]))
	var out := []
	match mode:
		1:
			return out
		3:
			var hit := _east_hit(l, t)
			var hi: int = hit["turn"]
			var w: Vector2 = hit["wrap"]
			out.append(_cell(l, haft, hi, w))
			out.append(_cell(l, weight, hi, w + _off(l, weight, turns[hi])))
			if hit["whole"]:
				out.append(_cell(l, head, n * flip + hi, w + _off(l, head, turns[hi])))
			else:
				out.append(_cell(l, head, n * flip + _turn_at(turns, "east", -90.0), hit["neck"]))
			return out
		4:
			var fm := Vector2(float(t[6]), float(t[7]))
			var stand := Vector2(roundf(float(t[8])), float(t[9]))
			var stub: Array = (l["nums"].get("stub", {}) as Dictionary).get(str(flip), [0, 0])
			var top := stand + Vector2(float(stub[0]), float(stub[1]))
			var v := fm - top
			if v.length() > 2.0:                                  # the haft, only from the head to the hands
				var si := _turn_at(turns, "south_stub", rad_to_deg(atan2(v.x, v.y)))
				var c := _cell(l, haft, si, top)
				var keep := minf(roundf(v.length()) + 2.0, floorf(float(haft["cell"]) * 0.5))
				var cut := floorf(float(haft["cell"]) * 0.5) - keep     # (the rows above what is kept)
				for k in [1, 2]:
					var r: Rect2 = c[k]
					c[k] = Rect2(r.position.x, r.position.y + cut, r.size.x, r.size.y - cut)
				c[3] = (c[3] as Vector2) + Vector2(0.0, cut)
				out.append(c)
			out.append(_cell(l, head, n * flip + _turn_at(turns, "south_hit", 0.0), stand))
			return out
		5:
			out.append(_cell(l, head, ti, at))
			return out
	var turn: Array = turns[ti]
	if mode == 2 and float(t[6]) < float(l["reach"]):
		var th := deg_to_rad(float(turn[1]))
		var d: float = l["reach"]
		at = Vector2(float(t[7]), float(t[8])) + Vector2(floorf(d * sin(th) + 0.5), floorf(d * cos(th) + 0.5))
	var hv := 0 if str(turn[0]) == "north" else flip
	out.append(_cell(l, haft, ti, at))
	out.append(_cell(l, weight, ti, at + _off(l, weight, turn)))
	out.append(_cell(l, head, n * hv + ti, at + _off(l, head, turn)))
	return out


## The hit seen side-on, for this hammer: {wrap, turn (the haft's), neck, whole, land (where the head's middle
## meets the ground)}. A head on a long neck of its own (a greathaft) is swung down whole, at the turn that brings
## it to the ground; any other head stands on its flat face, the haft swung down to its neck.
static func _east_hit(l: Dictionary, t: Array) -> Dictionary:
	var turns: Array = l["turns"]
	var fm := Vector2(float(t[6]), float(t[7]))
	var ground := float(t[8])
	var rtop: float = l["rtop"]
	var flip := str(l["flip"])
	var nums: Dictionary = l["nums"]
	var wrap := Vector2(roundf(fm.x), roundf(fm.y))
	var head: Dictionary = l["parts"][2]
	if nums.has("low"):
		var low: Dictionary = (nums["low"] as Dictionary).get(flip, {})
		var best := -1
		var gap := 1e9
		var land := 0.0
		for i in turns.size():
			var key := str(int(turns[i][1]))
			if str(turns[i][0]) != "east" or float(turns[i][2]) < 1.0 or not low.has(key):
				continue
			var off := _off(l, head, turns[i])
			var g := absf(wrap.y + off.y + float(low[key][1]) - ground)
			if g < gap:
				gap = g
				best = i
				land = wrap.x + off.x + float(low[key][0])
		if best >= 0:
			return {"wrap": wrap, "turn": best, "neck": wrap, "whole": true, "land": land}
	var below := float((nums.get("below", {}) as Dictionary).get(flip, 0.0))
	var th := acos(clampf((ground - below - fm.y) / maxf(rtop, 1.0), -1.0, 1.0))    # down from straight under him
	var neck := fm + rtop * Vector2(sin(th), cos(th))
	return {"wrap": wrap, "turn": _turn_at(turns, "east", -(180.0 - rad_to_deg(th))),
		"neck": Vector2(roundf(neck.x), roundf(neck.y)), "whole": false,
		"land": neck.x + float((nums.get("mid", {}) as Dictionary).get(flip, 0.0))}


## How far the dust (drawn where the example's head landed) is moved for this hammer's head.
static func _dust_shift(l: Dictionary, t: Array) -> Vector2:
	if t.size() < 10 or int(t[5]) != 3:
		return Vector2.ZERO
	return Vector2(roundf(float(_east_hit(l, t)["land"]) - float(t[9])), 0.0)


## The full-length turn of a facing nearest an angle (degrees).
static func _turn_at(turns: Array, facing: String, angle: float) -> int:
	var best := 0
	var gap := 1e9
	for i in turns.size():
		if str(turns[i][0]) != facing or float(turns[i][2]) < 1.0:
			continue
		var g := absf(angle_difference(deg_to_rad(float(turns[i][1])), deg_to_rad(angle)))
		if g < gap:
			gap = g
			best = i
	return best


# --- The bow ----------------------------------------------------------------------------------------------------
## A bow is its limbs and its grip, both turned about the grip (the limbs' "grip_at", the grip's centre), a string
## and, while it is drawn side-on, an arrow. A turn of the bow's track is ["any", angle, the share of the bow's width
## that shows (1 flat on; 0.866 and 0.5 on the two frames where it rolls up to the shot, version 140), the limbs'
## drawn frame (0 at rest, 1 half drawn, 2 drawn), edge-on (facing us or away while shooting the bow is a thin
## upright stave)],
## and a frame of the track ends in: the string (0 none, 1 from tip to tip, 2 from each tip to the string hand), the
## string hand's x and y, and whether an arrow is on the string (its nock in that hand, level, pointing ahead).
## The string is one pixel wide in the string part's colour, drawn here: it is the only thing of a weapon in the
## hand that is not a picture, because where it runs depends on the limbs and on the hand both.
static func _bow(out: Dictionary, weapon: Dictionary) -> bool:
	var limbs := str(weapon.get("blade", ""))
	var grip := str(weapon.get("grip", ""))
	var metal := str(SwingBuild.metal_of(limbs))
	var d: Dictionary = (SwordArt.new_book().get("bow", {}) as Dictionary).get("limbs", {}).get(SwordArt.art(limbs), {}).get("draw", {})
	if d.is_empty():
		return false
	var parts := []
	for row in [["limbs", limbs], ["grips", grip]]:
		var s := sheet("bow", row[0], row[1], metal)
		if s.is_empty():
			return false
		parts.append(s)
	out["parts"] = parts
	out["tips"] = d["tips"]
	out["grip_at"] = d["grip_at"]
	out["arrow"] = sheet("bow", "arrows", str(weapon.get("arrows", "")))      # ({} when it has none: nothing on the string)
	out["cord"] = BowArt.string_color(str(weapon.get("pommel", "plain_string")))
	return true


## Where the string ties on in the frame: [top, bottom]. A tip is where its pixel of the limbs' drawn frame goes
## when that frame is turned about the grip (as the baker turned the limbs' cells).
static func bow_tips(l: Dictionary, t: Array) -> Array:
	var turn: Array = l["turns"][int(t[2])]
	var all: Array = l["tips"]
	var tips: Array = all[clampi(int(turn[3]), 0, all.size() - 1)]
	var edge := int(turn[4]) == 1
	var k := 8.0 / float(l["blocks"][str(turn[0])])
	var th := deg_to_rad(float(turn[1]))
	var at := Vector2(float(t[0]), float(t[1]))
	var out := []
	for tip in tips:
		# (A bow turn's third number is the share of the bow's width that shows: under 1 while it is rolled up to the shot.)
		var side := 0.0 if edge else (float(tip[0]) - float(l["grip_at"][0])) * k * float(turn[2])
		var down := (float(tip[1]) - float(l["grip_at"][1])) * k
		out.append(at + Vector2(floorf(side * cos(th) + down * sin(th) + 0.5), floorf(-side * sin(th) + down * cos(th) + 0.5)))
	return out


## The string for a frame, as a layer ([a small picture made here, its region, where it goes]), or [] when none shows.
static func _string(l: Dictionary, t: Array) -> Array:
	var mode := int(t[5]) if t.size() > 5 else 0
	if mode == 0:
		return []
	var tips := bow_tips(l, t)
	var a := Vector2i(tips[0])
	var b := Vector2i(tips[1])
	var pts: Array[Vector2i] = []
	if mode == 2:
		var hand := Vector2i(int(float(t[6])), int(float(t[7])))
		_line(pts, a, hand)
		_line(pts, hand, b)
	else:
		_line(pts, a, b)
	if pts.is_empty():
		return []
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = Vector2i(mini(lo.x, p.x), mini(lo.y, p.y))
		hi = Vector2i(maxi(hi.x, p.x), maxi(hi.y, p.y))
	var img := Image.create(hi.x - lo.x + 1, hi.y - lo.y + 1, false, Image.FORMAT_RGBA8)
	var cord: Color = l["cord"]
	for p in pts:
		img.set_pixelv(p - lo, cord)
	return [ImageTexture.create_from_image(img), Rect2(Vector2.ZERO, Vector2(img.get_size())), Vector2(lo)]


## A one-pixel line the way the approved frames' strings were drawn (the far end left for what the line runs to,
## but for a level line, which has both its ends).
static func _line(pts: Array[Vector2i], a: Vector2i, b: Vector2i) -> void:
	var dx := absi(b.x - a.x)
	var dy := absi(b.y - a.y)
	var xs := 1 if b.x >= a.x else -1
	var ys := 1 if b.y >= a.y else -1
	var x := a.x
	var y := a.y
	if dx == 0:
		for i in dy:
			pts.append(Vector2i(x, y))
			y += ys
	elif dy == 0:
		for i in dx + 1:
			pts.append(Vector2i(x, y))
			x += xs
	elif dx > dy:
		var e := 2 * dy - dx
		for i in dx:
			pts.append(Vector2i(x, y))
			if e >= 0:
				y += ys
				e -= 2 * dx
			e += 2 * dy
			x += xs
	else:
		var e := 2 * dx - dy
		for i in dy:
			pts.append(Vector2i(x, y))
			if e >= 0:
				x += xs
				e -= 2 * dy
			e += 2 * dx
			y += ys


## The arrow on the string for a frame: its ink and its colours, or nothing.
static func _arrow(l: Dictionary, t: Array) -> Array:
	var arrow: Dictionary = l.get("arrow", {})
	if arrow.is_empty() or t.size() < 9 or int(t[8]) != 1:
		return []
	var c := _cell(l, arrow, 0, Vector2(roundf(float(t[6])), roundf(float(t[7]))))
	return [[c[0], c[2], c[3]], [c[0], c[1], c[3]]]
