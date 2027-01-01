extends RefCounted
## THE ROLE TREES' SCREEN: FOUR STANDING STONES (26 December 2026; Darren, shown it as layout A: "Yes put A in for now").
## A STAND-IN until the banners he picked have proper art; then they take this file's place. So everything here is looks,
## moving about and the mouse. The rules are perks.gd's, levels.gd's and trees_wait.gd's, the asking is forge_hall.gd's.
##
## One more view of the forge's own screen (forge_hall.gd, view "trees"). A stone a tree, and THE TREE GROWS UP: the
## signature at the foot, three rows of two, the capstone on top. Perks are sockets cut in the stone: without brass while
## shut, a brass ring once one can be learnt, warm and lit once it is yours. Grooves lead up from perk to perk and light
## as the way opens. Round a capstone six notches fill, one for each point in that tree. The paper tag on the right has
## the words of the perk the cursor is on and what a press would do, or why nothing.
##
## While the smith has no journal (trees_wait.gd) the stones stand there dark: they can be read, and that is all.
##
## The pieces, places and colours are the menus thread's (its build kit "trees A"; art/ui/trees/). The tag, its eyelet and
## the plates are the forge's own (crafted.gd). Claude's: that the light of a perk comes up and goes down softly.

const Art := preload("res://scripts/art.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Crafted := preload("res://scripts/ui/crafted.gd")
const Perks := preload("res://scripts/highlands/perks.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")

const PIECES := "ui/trees/pieces.png"
const ICONS := "roles/perk_icons.png"        # 16 x 16, white and grey, a tree a row in Perks.TREES' order (perk_lights.gd's too)
const DARKER := 185.0 / 255.0                # the world behind
const STONE_X := 14.0                        # the first stone, and how far on the next one is
const STONE_STEP := 106.0
const STONE_W := 98.0
const TOP := 52.0
const FOOT_Y := 300.0                        # the stones' feet
const ROW_Y := [276.0, 232.0, 186.0, 140.0, 92.0]      # the rows' middles: the signature, rows 2 to 4, the capstone
const PAIR := 23.0                           # how far a row's two stand either side of the middle
const BOX := {"sig": 34.0, "pair": 28.0, "cap": 54.0}  # a socket's picture, and how big it is for the mouse
const NOTCHES := [Vector2(33, 87), Vector2(40, 72), Vector2(55, 63), Vector2(71, 63), Vector2(86, 72), Vector2(93, 87)]
const TAG := Rect2(446, 52, 182, 280)
const TAG_IN := 12.0
const WORDS_Y := 90.0                        # from the tag's top to the perk's words
const COUNTS_UP := 46.0                      # from the tag's foot to the three counts
const SHEET := Rect2(170, 104, 300, 126)     # "Forget every perk?"
const FOOT := Vector2(22, 337)               # the buttons' row
const SOFT := 2.5                            # a light comes up or goes down in 1 / this many seconds

const ASLEEP := Color8(190, 168, 112)        # an icon: yours, but this world's forge is lower
const CAN := Color8(236, 224, 196)           # ... you may learn it now
const SHUT := Color(150.0 / 255.0, 146.0 / 255.0, 140.0 / 255.0, 0.6)
const QUIET := Color8(190, 170, 140)
const TAG_INK := Color8(52, 36, 30)
const TAG_LIT := Color8(150, 108, 30)
const TAG_PALE := Color8(112, 84, 60)
const TAG_GOOD := Color8(52, 100, 50)
const TAG_BAD := Color8(150, 50, 44)
const TAG_CAN := Color8(110, 58, 0)
const TAG_RULE := Color8(170, 146, 108)
const WAITING := Color(0.5, 0.5, 0.55)       # the stones while the smith has no journal

static var _glows := {}


# --- Where things are ---------------------------------------------------------------------

static func kind_of(k: int) -> String:
	return "sig" if int(Perks.ROWS[k]) == 0 else ("cap" if int(Perks.ROWS[k]) == Perks.CAPSTONE else "pair")


## The middle of perk k of tree c.
static func middle(c: int, k: int) -> Vector2:
	var mid := STONE_X + STONE_STEP * float(c) + STONE_W * 0.5
	if kind_of(k) == "pair":
		mid += -PAIR if (k - 1) % 2 == 0 else PAIR
	return Vector2(mid, ROW_Y[int(Perks.ROWS[k])])


## Its socket, for the mouse.
static func socket(c: int, k: int) -> Rect2:
	var side: float = BOX[kind_of(k)]
	return Rect2(middle(c, k) - Vector2(side, side) * 0.5, Vector2(side, side))


# --- Moving, pressing, the mouse ----------------------------------------------------------

## Up and down go row to row, keeping to the side you are on; up is toward the capstone. Left and right go socket to
## socket along the row, on into the next stone and round.
static func move(hall, dx: int, dy: int) -> void:
	if hall.asking or dx == 0 and dy == 0:
		return
	var n := Perks.TREES.size()
	var r: int = Perks.ROWS[hall.place]
	var pair := r > 0 and r < Perks.CAPSTONE
	var side: int = (hall.place - 1) % 2 if pair else 0
	if pair and dx != 0:
		var along := posmod(hall.tree * 2 + side + dx, n * 2)
		hall.tree = along / 2
		side = along % 2
	else:
		hall.tree = posmod(hall.tree + dx, n)
	r = clampi(r - dy, 0, Perks.CAPSTONE)
	hall.place = 0 if r == 0 else (7 if r == Perks.CAPSTONE else 1 + (r - 1) * 2 + side)
	hall.note = ""
	Sounds.play(hall, "ui_move", "click", -16.0)


## A on the perk the cursor is on. Nothing while the smith has no journal: the tag says why.
static func press(hall) -> void:
	if hall.levels.trees_wait.shut():
		return
	var id: String = hall.perk_on()
	hall.ask("learn", id, func(why):
		if str(why) == "":
			Sounds.play(hall, "ui_wear", "pickup", -8.0, 1.2)
			hall.note = ""
		else:
			hall._no(str(why)))


## A click on what the mouse is on ([Rect2, what, a, b], forge_hall.gd `rects`).
static func click(hall, hit: Array) -> void:
	match str(hit[1]):
		"perk", "press":
			hall.confirm()
		"forget":
			hall.ask_forget()
		"back":
			hall.go_back()


# --- Drawing ------------------------------------------------------------------------------

static func _piece(ci: CanvasItem, name: String, at: Vector2, tint := Color.WHITE) -> void:
	var r := _rect(name)
	ci.draw_texture_rect_region(Art.texture(PIECES), Rect2(at.floor(), r.size), r, tint)


static func _rect(name: String) -> Rect2:
	var b: Array = (Art.json(PIECES.replace(".png", ".json")).get("pieces", {}) as Dictionary).get(name, [0, 0, 1, 1])
	return Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3]))


static func _mid(ci: CanvasItem, name: String, at: Vector2, tint := Color.WHITE) -> void:
	_piece(ci, name, at - (_rect(name).size * 0.5).floor(), tint)


## A groove from a to b, its picture laid along it over and over.
static func _groove(ci: CanvasItem, state: String, a: Vector2, b: Vector2, tint: Color) -> void:
	var across := is_equal_approx(a.y, b.y)
	var r := _rect("groove_%s_%s" % ["h" if across else "v", state])
	var from := Vector2(minf(a.x, b.x), minf(a.y, b.y))
	var to := Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
	var tex := Art.texture(PIECES)
	var at := from
	while (at.x < to.x) if across else (at.y < to.y):
		var size := Vector2(minf(r.size.x, to.x - at.x), r.size.y) if across else Vector2(r.size.x, minf(r.size.y, to.y - at.y))
		ci.draw_texture_rect_region(tex, Rect2(at - (Vector2(0, 2) if across else Vector2(2, 0)), size), Rect2(r.position, size), tint)
		at += Vector2(r.size.x, 0) if across else Vector2(0, r.size.y)


## The light along it: past each end by 15, where it fades out.
static func _groove_glow(ci: CanvasItem, state: String, a: Vector2, b: Vector2, much: float) -> void:
	if much <= 0.0:
		return
	var across := is_equal_approx(a.y, b.y)
	var name := "groove_glow_%s_%s" % ["h" if across else "v", state]
	var sb: StyleBoxTexture = _glows.get(name)
	if sb == null:
		sb = StyleBoxTexture.new()
		sb.texture = Art.texture(PIECES)
		sb.region_rect = _rect(name)
		for side in ([SIDE_LEFT, SIDE_RIGHT] if across else [SIDE_TOP, SIDE_BOTTOM]):
			sb.set_texture_margin(side, 16.0)
		_glows[name] = sb
	sb.modulate_color = Color(1, 1, 1, much)
	var r := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs())
	ci.draw_style_box(sb, r.grow_individual(15, 14, 15, 14) if across else r.grow_individual(14, 15, 14, 15))


## How bright the light called `key` is now, on its way to on or off (never at once: all light fades). On the frame the
## stones are first seen everything is as it is.
static func _light(hall, key: String, on: bool) -> float:
	var want := 1.0 if on else 0.0
	var is_new: bool = hall.tree_lights.is_empty() or hall.tree_lights.get("first") == hall.t
	if is_new:
		hall.tree_lights["first"] = hall.t
	var now: float = want if is_new else move_toward(float(hall.tree_lights.get(key, 0.0)), want, SOFT * hall.tree_step)
	hall.tree_lights[key] = now
	return now


static func draw(hall) -> void:
	var ci: CanvasItem = hall.root
	var shut: bool = hall.levels.trees_wait.shut()
	Crafted.backdrop(ci, DARKER)
	Plain.shade(ci, Rect2(-10, -10, 660, 50), 0.5, 12)
	Plain.shade(ci, Rect2(-10, 332, 660, 40), 0.5, 8)
	for c in Perks.TREES.size():
		_stone(hall, c, shut)
	_cursor(ci, hall.tree, hall.place)
	_header(hall, shut)
	_tag(hall, shut)
	if hall.asking:
		_sheet(hall)
	else:
		_foot(hall, shut)


## The way from row r to the next, or out to a perk: "dark", "open" or "lit".
static func _way(open: bool, lit: bool, shut: bool) -> String:
	return "lit" if lit else ("open" if open and not shut else "dark")


## One stone: its plate, its grooves, its sockets, and over them all the light.
static func _stone(hall, c: int, shut: bool) -> void:
	var ci: CanvasItem = hall.root
	var tree := str(Perks.TREES[c])
	var ids: Array = Perks.TREE[tree]
	var mine: Array = hall.levels.perks[hall.who]
	var tint := WAITING if shut else Color.WHITE
	var x := STONE_X + STONE_STEP * float(c)
	var have := Perks.in_tree(mine, tree)
	_piece(ci, "stone_" + tree, Vector2(x - 4.0, TOP), tint)
	Crafted.plate(ci, Rect2(x + 8.0, FOOT_Y + 2.0, STONE_W - 16.0, 18.0), str(Perks.TREE_NAMES[tree]))
	var row_has: Array = range(5).map(func(r): return range(8).any(func(k): return int(Perks.ROWS[k]) == r and ids[k] in mine))
	var ways: Array = []             # [state, from, to, a name for its light]
	for r in Perks.CAPSTONE:
		var last: bool = r + 1 == Perks.CAPSTONE
		var open: bool = have >= Perks.CAPSTONE_NEEDS if last else row_has[r]
		ways.append([_way(open, row_has[r + 1] and (last or row_has[r]), shut), Vector2(x + STONE_W * 0.5, ROW_Y[r + 1]), Vector2(x + STONE_W * 0.5, ROW_Y[r]), "trunk%d" % r])
	for k in range(1, 7):
		var at := middle(c, k)
		ways.append([_way(row_has[int(Perks.ROWS[k]) - 1], ids[k] in mine, shut), Vector2(x + STONE_W * 0.5, at.y), at, "branch%d" % k])
	for w in ways:
		_groove(ci, w[0], w[1], w[2], tint)
	for k in 8:
		_socket(hall, c, k, shut, tint)
	for n in NOTCHES.size():
		_mid(ci, "notch_lit" if n < have else "notch_empty", NOTCHES[n] + Vector2(STONE_STEP * float(c), 0), tint)
	for w in ways:
		for state in ["open", "lit"]:
			_groove_glow(ci, state, w[1], w[2], _light(hall, "%s %s %s" % [tree, w[3], state], w[0] == state and not shut))
	for n in NOTCHES.size():
		var much := _light(hall, "%s notch%d" % [tree, n], n < have and not shut)
		if much > 0.0:
			_mid(ci, "glow_notch", NOTCHES[n] + Vector2(STONE_STEP * float(c), 0), Color(1, 1, 1, much))
	var ready := _light(hall, tree + " ready", not shut and _state(hall, str(ids[7]), shut) == "can")
	if ready > 0.0:
		_mid(ci, "glow_cap_ready", middle(c, 7), Color(1, 1, 1, ready))


## What a perk is to whoever has the screen: "have", "asleep" (yours, but this world's forge is lower), "can" or "shut".
static func _state(hall, id: String, shut: bool) -> String:
	var mine: Array = hall.levels.perks[hall.who]
	if id in mine:
		return "have" if id in hall.levels.awake(hall.who) else "asleep"
	return "can" if not shut and Perks.why_not(id, mine, hall.levels.points(hall.who)) == "" else "shut"


static func _socket(hall, c: int, k: int, shut: bool, tint: Color) -> void:
	var ci: CanvasItem = hall.root
	var id := str(Perks.TREE[Perks.TREES[c]][k])
	var state := _state(hall, id, shut)
	var kind := kind_of(k)
	var at := middle(c, k)
	hall.rects.append([socket(c, k), "perk", c, k])
	_mid(ci, "socket_%s_%s" % [kind, "have" if state == "asleep" else state], at, tint)
	var glow := _light(hall, id, state == "have" and not shut)
	if glow > 0.0:
		_mid(ci, "glow_" + kind, at, Color(1, 1, 1, glow))
	icon(ci, id, at, 1.0, {"have": Plain.SEL, "asleep": ASLEEP, "can": CAN, "shut": SHUT}[state] * tint)


## A perk's picture with its middle at `at`, `by` times its size.
static func icon(ci: CanvasItem, id: String, at: Vector2, by: float, col: Color) -> void:
	var n: int = (Art.json(ICONS.replace(".png", ".json")).get("order", []) as Array).find(id)
	var tex := Art.texture(ICONS)
	if tex != null and n >= 0:
		ci.draw_texture_rect_region(tex, Rect2(at - Vector2(8, 8) * by, Vector2(16, 16) * by), Rect2(float(n % 8) * 16.0, float(n / 8) * 16.0, 16, 16), col)


static func _cursor(ci: CanvasItem, c: int, k: int) -> void:
	var at := middle(c, k)
	if kind_of(k) != "sig":
		ci.draw_arc(at, 19.0 if kind_of(k) == "cap" else 14.0, 0.0, TAU, 64, Plain.SEL, 2.0, true)
		return
	var ring := PackedVector2Array([at + Vector2(0, -18), at + Vector2(18, 0), at + Vector2(0, 18), at + Vector2(-18, 0), at + Vector2(0, -18), at + Vector2(18, 0)])
	ci.draw_polyline(ring, Plain.SEL, 2.0, true)


static func _header(hall, shut: bool) -> void:
	var ci: CanvasItem = hall.root
	var points: int = hall.levels.points(hall.who)
	Crafted.plate(ci, Rect2(14, 8, 160, 24), "Role trees")
	var words := "NO POINTS TO SPEND" if points == 0 else ("1 POINT TO SPEND" if points == 1 else "%d POINTS TO SPEND" % points)
	var under := "Squad level %d. One point a level, 15 at most." % hall.levels.level
	if shut:
		words = "NO POINTS YET" if points == 0 else ("1 POINT KEPT" if points == 1 else "%d POINTS KEPT" % points)
		under = "Squad level %d. Kept for when the trees open." % hall.levels.level
	var wide := Plain.text(ci, Vector2(184, 13), words, "bold", QUIET if shut or points == 0 else Plain.SEL)
	Plain.text(ci, Vector2(184, 27), under, "small", CAN)
	for n in (0 if shut else points):
		var at := Vector2(184.0 + wide + 11.0 + 13.0 * float(n), 20)
		_mid(ci, "glow_token", at)
		_mid(ci, "token", at)
	Crafted.whose(ci, Vector2(428, 40), hall.players, hall.who, 200.0, HORIZONTAL_ALIGNMENT_RIGHT)


## Words in lines no wider than the tag, a number never parted from its "s" (5 s).
static func tag_lines(words: String) -> Array:
	var held := RegEx.create_from_string("(\\d) s\\b").sub(words, "${1}_s", true)
	return Plain.lines(held, "text", TAG.size.x - TAG_IN * 2.0).map(func(l): return str(l).replace("_s", " s"))


## What the tag says under a perk's words: [[words, ink, bold], ...], and is a press worth anything.
static func tells(hall, id: String, shut: bool) -> Dictionary:
	var state := _state(hall, id, shut)
	if shut:
		return {"lines": tag_lines(hall.levels.trees_wait.why()), "ink": TAG_BAD}
	if hall.t < hall.note_until and hall.note != "":
		return {"lines": tag_lines(hall.note), "ink": TAG_BAD if hall.note_bad else TAG_GOOD}
	if state == "have":
		return {"head": "Yours", "ink": TAG_GOOD}
	if state == "asleep":
		return {"head": "Yours, but asleep", "lines": tag_lines("This world's forge is only level %d." % hall.levels.level), "ink": TAG_PALE}
	if state == "can":
		return {"press": "learn it, 1 point", "ink": TAG_CAN}
	return {"lines": tag_lines(Perks.why_not(id, hall.levels.perks[hall.who], hall.levels.points(hall.who))), "ink": TAG_BAD}


static func _tag(hall, shut: bool) -> void:
	var ci: CanvasItem = hall.root
	var id: String = hall.perk_on()
	var tree := str(Perks.TREES[hall.tree])
	var at := TAG.position
	var in_x := at.x + TAG_IN
	var room := TAG.size.x - TAG_IN * 2.0
	var mid := HORIZONTAL_ALIGNMENT_CENTER
	Crafted.tag(ci, TAG)
	icon(ci, id, at + Vector2(TAG.size.x * 0.5, 40), 2.0, TAG_LIT if _state(hall, id, shut) == "have" else TAG_INK)
	Crafted.ink(ci, Vector2(in_x, at.y + 62.0), Perks.name_of(id), "bold", TAG_INK, mid, room)
	Crafted.ink(ci, Vector2(in_x, at.y + 76.0), "%s  ·  %s" % [str(Perks.TREE_NAMES[tree]), str(Perks.ROW_NAMES[Perks.ROWS[hall.place]])], "small", TAG_PALE, mid, room)
	var y := at.y + WORDS_Y
	for line in tag_lines(Perks.text_of(id)):
		Crafted.ink(ci, Vector2(in_x, y), line, "text", TAG_INK)
		y += 12.0
	y += 6.0
	var told := tells(hall, id, shut)
	if told.has("press"):
		var key := "pad_a" if Crafted.on_pad(hall.players, hall.who) else "e"
		var wide := Plain.width(str(told["press"]), "bold") + 20.0
		var from := floorf(at.x + (TAG.size.x - wide) * 0.5)
		Plain.prompt_mid(ci, key, Vector2(from + 7.0, y + 7.0))
		Crafted.ink(ci, Vector2(from + 20.0, y), str(told["press"]), "bold", told["ink"])
		hall.rects.append([Rect2(from - 4.0, y - 4.0, wide + 8.0, 22.0), "press", 0, 0])
	if told.has("head"):
		Crafted.ink(ci, Vector2(in_x, y), str(told["head"]), "bold", told["ink"], mid, room)
		y += 15.0
	for line in told.get("lines", []):
		Crafted.ink(ci, Vector2(in_x, y), line, "text", told["ink"], mid, room)
		y += 12.0
	_counts(hall, tree)


static func _counts(hall, tree: String) -> void:
	var ci: CanvasItem = hall.root
	var mine: Array = hall.levels.perks[hall.who]
	var y := TAG.end.y - COUNTS_UP
	ci.draw_rect(Rect2(TAG.position.x + TAG_IN, y - 6.0, TAG.size.x - TAG_IN * 2.0, 1.0), TAG_RULE)
	for one in [["This tree", "%d of 8" % Perks.in_tree(mine, tree)], ["Trees followed", "%d of %d" % [Perks.signatures_in(mine).size(), Perks.SIGNATURES]], ["Capstone", "%d of 1" % int(Perks.capstone_in(mine) != "")]]:
		Crafted.ink(ci, Vector2(TAG.position.x + TAG_IN, y), str(one[0]), "caps", TAG_PALE)
		Crafted.ink(ci, Vector2(TAG.position.x + TAG_IN, y - 1.0), str(one[1]), "text", TAG_INK, HORIZONTAL_ALIGNMENT_RIGHT, TAG.size.x - TAG_IN * 2.0)
		y += 12.0


## "Forget every perk?", over everything else.
static func _sheet(hall) -> void:
	var ci: CanvasItem = hall.root
	var had: int = (hall.levels.perks[hall.who] as Array).size()
	var cost: int = hall.levels.forget_cost(hall.who)
	var mid := HORIZONTAL_ALIGNMENT_CENTER
	ci.draw_rect(Rect2(0, 0, 640, 360), Color8(6, 5, 6, 150))
	Crafted.tag(ci, SHEET)
	var at := SHEET.position
	Crafted.ink(ci, at + Vector2(0, 22), "Forget every perk?", "bold", TAG_INK, mid, SHEET.size.x)
	Crafted.ink(ci, at + Vector2(0, 42), "You get %s back to spend again." % ("your point" if had == 1 else "all %d points" % had), "text", TAG_INK, mid, SHEET.size.x)
	Crafted.ink(ci, at + Vector2(0, 55), "It costs %d Memory a perk: %d Memory." % [cost / maxi(had, 1), cost], "text", TAG_INK, mid, SHEET.size.x)
	Crafted.ink(ci, at + Vector2(0, 72), "You carry %d Memory." % hall.levels.carried(hall.who), "bold", TAG_GOOD, mid, SHEET.size.x)
	# (The buttons stand on the sheet itself since version 172: until then they were only in the screen's bottom corner.)
	var pad := Crafted.on_pad(hall.players, hall.who)
	var both := Crafted.choices(ci, SHEET, at.y + 98.0, [["pad_a" if pad else "e", "forget them"], ["pad_b" if pad else "esc", "keep them"]], TAG_INK)
	hall.rects = [[both[0][0], "press", 0, 0], [both[1][0], "back", 0, 0]]


## What the buttons do; each can be clicked too. (Not while the sheet is up: it has its own.)
static func _foot(hall, shut: bool) -> void:
	var pad := Crafted.on_pad(hall.players, hall.who)
	var ok := "pad_a" if pad else "e"
	var no := "pad_b" if pad else "esc"
	var items: Array = [[[ok, "learn"], "press"], [["key:WASD", "choose"], ""], [["pad_y" if pad else "r", "forget all"], "forget"], [[no, "back"], "back"]]
	if shut:
		items = items.slice(3)
	elif pad:
		items.remove_at(1)
	var row: Array = items.map(func(i): return i[0])
	Plain.prompts(hall.root, FOOT, row)
	for n in row.size():
		var from := 0.0 if n == 0 else Plain.prompts_width(row.slice(0, n)) + 13.0
		if str(items[n][1]) != "":
			hall.rects.append([Rect2(FOOT + Vector2(from - 3.0, -3.0), Vector2(Plain.prompts_width([row[n]]) + 6.0, 22.0)), items[n][1], 0, 0])
