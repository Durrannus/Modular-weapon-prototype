## THE FORGE, STATION AND SHOP MENUS' LOOK (version 160; Darren 23 December: "Same with the forge and like the forge
## menus and everything like that. I want them redone", 24 December, of the mock-ups: "The ideas are decent but need new
## visuals eventually", "But put them in"). Each menu is made of its own station: paper slips pinned to the anvil's iron
## plate, the workbench's planks or the smelter's stone, leather tabs for the pages, a paper tag for the one that is
## picked. EVERY PICTURE HERE IS A STAND-IN: proper art comes after 3 January, under the same names.
##
## The pieces are art/ui/stations/ (tools/new_art/cut_menus4.py copies the menus thread's kits there). A piece is a
## nine-slice whose edges and middle are TILED, never stretched (each one's texture repeats with its middle); its
## layout.json gives "nine" [left, top, right, bottom] and "shadow", how much bigger the picture is than the thing, to
## the right and below. Everything is drawn in the screens' dots (640 x 360), one picture pixel to a dot.
extends RefCounted

const Art := preload("res://scripts/art.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")

const DIR := "ui/stations/"
const SCREEN := Vector2(640, 360)
const DIM := 150.0 / 255.0                  # how dark the world is behind these menus (the edges darker still)
## The colours, from the kit (layout.json's "inks").
static var INK := _ink("ink")               # words on paper ...
static var INK2 := _ink("pale")             # ... and the paler ones: labels, what a thing is, "have it"
static var GOOD := _ink("good")             # enough, ready
static var BAD := _ink("bad")               # short of something, not taught
static var LENT := _ink("lent")             # what a chest nearby lends
static var TO_DO := _ink("to_do")           # there is something to do here
static var GOLD := _ink("gold")             # the cursor on the waystones' sheet (pale gold cannot be read on paper)
static var PLATE_INK := _ink("plate")       # letters cut in brass
static var TAB_INK := _ink("tab_on")
static var TAB_DIM := _ink("tab_off")
static var PALE := _ink("on_board")         # words on stone, iron and wood ...
static var PALE2 := _ink("on_board_dim")    # ... and the fainter ones
static var COINS := _ink("coins")
static var ROLL := _ink("roll_label")       # words on the tool roll's leather
## A rarity's colour, dark enough for paper.
static var PAPER := {"common": _ink("common"), "rare": _ink("rare"), "epic": _ink("epic"), "legendary": _ink("legendary"),
	"quest": _ink("quest"), "accessory": Color8(168, 56, 106)}

static var _boxes := {}
static var _parts := {}                      # a part's icon to [its size, how tall what is drawn of it is]
static var _vig: Texture2D


static func _ink(name: String) -> Color:
	var c: Array = Art.json(DIR + "layout.json").get("inks", {}).get(name, [52, 36, 30])
	return Color8(int(c[0]), int(c[1]), int(c[2]))


static func book() -> Dictionary:
	return Art.json(DIR + "layout.json").get("pieces", {})


## Draws a piece so that the thing itself fills `r` (its shadow falls outside, right and below). False without a picture.
static func piece(ci: CanvasItem, name: String, r: Rect2, tint := Color.WHITE) -> bool:
	var sb: StyleBoxTexture = _boxes.get(name)
	if sb == null:
		var info: Dictionary = book().get(name, {})
		var tex: Texture2D = Art.texture(DIR + name + ".png") if not info.is_empty() else null
		if tex == null:
			return false
		sb = StyleBoxTexture.new()
		sb.texture = tex
		if info["nine"] is Array:
			for side in 4:
				sb.set_texture_margin(side, float(info["nine"][side]))
		for side in [SIDE_RIGHT, SIDE_BOTTOM]:
			sb.set_expand_margin(side, float(info["shadow"]))
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		_boxes[name] = sb
	sb.modulate_color = tint
	ci.draw_style_box(sb, r)
	return true


## A piece of one size (the nail, the marks), its top left at `at`.
static func mark(ci: CanvasItem, name: String, at: Vector2, tint := Color.WHITE) -> void:
	var tex: Texture2D = Art.texture(DIR + name + ".png")
	if tex != null:
		ci.draw_texture(tex, at.floor(), tint)


## A small tick in the ink of "enough", its top left at `at` (9 dots by 7).
static func tick(ci: CanvasItem, at: Vector2) -> void:
	for n in 9:
		ci.draw_rect(Rect2(at.floor() + Vector2(n, (n + 2 if n < 4 else 8 - n) - (1 if n >= 4 else 0)), Vector2(1, 2)), GOOD)


## The world put in the dark behind a menu, darker toward the edges.
static func backdrop(ci: CanvasItem, alpha := DIM) -> void:
	Plain.dim(ci, alpha)
	if _vig == null:
		var img := Image.create(160, 90, false, Image.FORMAT_RGBA8)
		for y in 90:
			for x in 160:
				var dx := (float(x) * 4.0 + 2.0 - 320.0) / 380.0
				var dy := (float(y) * 4.0 + 2.0 - 180.0) / 235.0
				img.set_pixel(x, y, Color(6.0 / 255.0, 5.0 / 255.0, 6.0 / 255.0, clampf(dx * dx + dy * dy, 0.0, 1.0) * 150.0 / 255.0))
		_vig = ImageTexture.create_from_image(img)
	ci.draw_texture_rect(_vig, Rect2(Vector2.ZERO, SCREEN), false)


## Words in ink, without a shadow, their top left at `top`.
static func ink(ci: CanvasItem, top: Vector2, words: String, kind := "text", col := INK, align := HORIZONTAL_ALIGNMENT_LEFT, room := -1.0) -> float:
	return Plain.text(ci, top, words, kind, col, align, room, false)


## A row of button pictures and what they do, written on paper (Plain.prompts), its middle at `mid`: how wide it is.
static func prompts(ci: CanvasItem, mid: Vector2, items: Array, col := INK2) -> float:
	var wide := Plain.prompts_width(items)
	Plain.prompts(ci, Vector2(mid.x - wide * 0.5, mid.y - 7.0).floor(), items, Color.WHITE, col)
	return wide


## The cursor: the pale gold frame, 2 dots wide and 2 outside what is picked.
static func cursor(ci: CanvasItem, r: Rect2) -> void:
	Plain.box(ci, r.grow(2.0), 6, Color(0, 0, 0, 0), Plain.SEL, 4)


## A brass plate with a name cut into it: 110 wide, or wider for a longer name.
static func plate_width(words: String) -> float:
	return maxf(110.0, ceilf(Plain.width(words.to_upper(), "bold")) + 24.0)


static func plate(ci: CanvasItem, r: Rect2, words: String) -> void:
	piece(ci, "plate", r)
	ink(ci, r.position + Vector2(0, floorf((r.size.y - 13.0) * 0.5)), words.to_upper(), "bold", PLATE_INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


## Leather tabs whose feet are at `foot` (4 dots under the board's top edge, so they are drawn BEFORE the board): the
## picked one taller and lighter, the one under the mouse lighter; with a controller (`shoulders`) the shoulder button
## that turns the page at each end. `room`: how far along they may run; many tabs get narrower to keep to it. Where each
## tab is. (No key beside them since version 166: they are clicked.)
static func tabs(ci: CanvasItem, x: float, foot: float, names: Array, picked: int, pad: bool, shoulders := true, room := 0.0) -> Array:
	var out: Array = []
	var from := x
	var wide := -3.0
	for name in names:
		wide += ceilf(Plain.width(str(name).to_upper(), "caps")) + 14.0 + 3.0
	var side := 14.0 if room <= 0.0 else maxf(14.0 - maxf(ceilf((wide - room) / float(maxi(names.size(), 1))), 0.0), 6.0)
	for n in names.size():
		var on := n == picked
		var w := ceilf(Plain.width(str(names[n]).to_upper(), "caps")) + side
		var r := Rect2(x, foot - (17.0 if on else 14.0), w, 21.0 if on else 18.0)
		out.append(r)
		piece(ci, "tab_on" if on else "tab_off", Rect2(r.position, r.size - Vector2(0, 2)))
		var lit := on or (not pad and r.has_point(ci.get_local_mouse_position()))
		Plain.text(ci, r.position + Vector2(0, 1 if on else 0), str(names[n]), "caps", TAB_INK if lit else TAB_DIM, HORIZONTAL_ALIGNMENT_CENTER, w)
		x += w + 3.0
	# (A shoulder button at each end, clear of a card beside the board.)
	if pad and shoulders:
		Plain.prompt_mid(ci, "pad_lb", Vector2(from - 14.0, foot - 17.0))
		Plain.prompt_mid(ci, "pad_rb", Vector2(x + 11.0, foot - 17.0))
	return out


## The picked thing's card: the paper tag and its eyelet.
static func tag(ci: CanvasItem, r: Rect2) -> void:
	piece(ci, "tag", r)
	mark(ci, "eyelet", r.position + Vector2(floorf(r.size.x * 0.5) - 7.0, 4))


## A paper slip with its nail (a row of a list has none); the picked one lies 2 dots higher with a deeper shadow. Its
## rectangle as drawn.
static func slip(ci: CanvasItem, r: Rect2, picked: bool, dim := false, nailed := true) -> Rect2:
	if picked:
		r.position.y -= 2.0
	# (A dim slip has no lifted picture of its own: only its place and the cursor say it is picked.)
	piece(ci, "slip_dim" if dim else ("slip_lifted" if picked else "slip"), r)
	if nailed:
		mark(ci, "nail", r.position + Vector2(floorf(r.size.x * 0.5) - 2.0, 1))
	return r


## A row of a list on a slip: its name in capitals, and at its right what there is to say of it ([[words, ink, kind], ...]
## from the right edge inwards).
static func slip_row(ci: CanvasItem, r: Rect2, picked: bool, words: String, rights: Array, name_ink := INK, dim := false) -> void:
	r = slip(ci, r, picked, dim, false)
	ink(ci, Vector2(r.position.x + 10.0, r.position.y + floorf((r.size.y - 11.0) * 0.5)), words, "caps", name_ink)
	var x := r.end.x - 10.0
	for one in rights:
		if str(one[0]) == "":
			continue
		var kind := str(one[2]) if one.size() > 2 else "text"
		x -= ceilf(Plain.width(str(one[0]), kind))
		ink(ci, Vector2(x, r.position.y + floorf((r.size.y - 13.0) * 0.5)), str(one[0]), kind, one[1])
		x -= 10.0
	if picked:
		cursor(ci, r)


## A weapon part's icon with its middle at `mid`, one of its pixels to a dot (the kit's targets; in a slot of the bag it
## is half that), or twice or half as big again, up to `most`, while what is drawn of it is no taller than `room`. Its
## rarity's soft glow is under it. False if it has no icon.
static func part(ci: CanvasItem, id: String, mid: Vector2, most := 1.0, room := 0.0, tint := Color.WHITE) -> bool:
	var tex := SwordArt.icon(id)
	if tex == null:
		return false
	if not _parts.has(tex):
		var img := tex.get_image()
		_parts[tex] = [Vector2(img.get_size()), float(img.get_used_rect().size.y)]
	var by := 1.0
	for k: float in [2.0, 1.5]:
		if k <= most and float(_parts[tex][1]) * k <= room:
			by = k
			break
	var size: Vector2 = _parts[tex][0] * by
	var glow := SwordArt.slot_glow(SwordArt.SwingBuild.rarity(id))
	if glow != null:
		ci.draw_texture_rect(glow, Rect2(((mid - size * 0.5) * 2.0).round() * 0.5, size), false, Color(1, 1, 1, tint.a))
	ci.draw_texture_rect(tex, Rect2(((mid - size * 0.5) * 2.0).round() * 0.5, size), false, tint)
	return true


## Something you carry in the middle of `r`, as `ItemArt.draw_small` draws it, but half as big where it would run out of
## `r` (a piece of armour in the row of what breaking it down takes).
static func small(ci: CanvasItem, ItemArt, item: String, r: Rect2, tint := Color.WHITE) -> void:
	var used: Rect2 = ItemArt.icon_used(item)
	if used.size.x <= r.size.x and used.size.y <= r.size.y:
		ItemArt.draw_small(ci, item, r, tint)
		return
	ci.draw_set_transform(r.get_center(), 0.0, Vector2(0.5, 0.5))
	ItemArt.draw_small(ci, item, Rect2(-r.size, r.size * 2.0), tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Words broken into at most `most` lines no wider than `room`; a name too long for that breaks after a hyphen too, and
## what still does not fit ends in dots.
static func name_lines(words: String, kind: String, room: float, most := 2) -> Array:
	var out: Array = Plain.lines(words, kind, room)
	if out.size() > most and words.contains("-"):
		out = Plain.lines(words.replace("-", "- "), kind, room).map(func(l): return str(l).replace("- ", "-"))
	if out.size() > most:
		var last := str(out[most - 1])
		while last != "" and Plain.width(last + "...", kind) > room:
			last = last.left(-1)
		out = out.slice(0, most - 1) + [last.strip_edges() + "..."]
	return out


## A price tag on its string, as wide as its words or its [[picture, how many], ...]: its middle at the top is `mid`.
static func price_tag(ci: CanvasItem, mid: Vector2, words: String, things: Array, ItemArt, tint := Color.WHITE) -> void:
	var w := ceilf(Plain.width(words)) + 14.0
	if not things.is_empty():
		w = 12.0
		for one in things:
			w += 17.0 + ceilf(Plain.width("x%d" % int(one[1]))) + 3.0
	w = maxf(w, 30.0)
	# (Two dots taller for a painted picture, which would lie over its edge otherwise.)
	var up := 2.0 if things.any(func(one): return ItemArt.painted(str(one[0]))) else 0.0
	var r := Rect2((mid - Vector2(w * 0.5, up)).floor(), Vector2(w, 16.0 + up))
	piece(ci, "price_tag", r, tint)
	var x := r.position.x + 10.0
	if things.is_empty():
		ink(ci, Vector2(x, r.position.y + 2.0), words, "text", Color(INK, tint.a), HORIZONTAL_ALIGNMENT_CENTER, w - 13.0)
	for one in things:
		var pic := Rect2(x - 1.0, r.position.y - 1.0 + up * 0.5, 18, 18)
		if ItemArt.icon_used(str(one[0])).size.x > 20.0:      # (the goat-hide rug, too big for a tag)
			small(ci, ItemArt, str(one[0]), pic, tint)
		else:
			ItemArt.draw_small(ci, str(one[0]), pic, tint)
		ink(ci, Vector2(x + 17.0, r.position.y + 2.0 + up * 0.5), "x%d" % int(one[1]), "text", Color(INK, tint.a))
		x += 20.0 + ceilf(Plain.width("x%d" % int(one[1])))


## Is a player on a controller now (for the buttons a menu names)?
static func on_pad(players: Array, i: int) -> bool:
	return i >= 0 and i < players.size() and is_instance_valid(players[i]) and players[i].input.on_pad()


## The two buttons of a question, side by side in the middle of its sheet `r`, their tops at `y`: each a button's stone and
## what it does, in a frame that is lit under the mouse (version 172; Darren, 29 December: "forget perk confirmation doest
## say which button to press"). Where each is, as Plain.foot says it: [[Rect2, the button's name, its words], ...].
static func choices(ci: CanvasItem, r: Rect2, y: float, items: Array, ink: Color) -> Array:
	var x := floorf(r.position.x + (r.size.x - Plain.prompts_width(items) - 14.0 * float(items.size() - 1)) * 0.5)
	var out: Array = []
	var m := ci.get_local_mouse_position()
	for item in items:
		var w := Plain.prompts_width([item])
		var at := Rect2(x - 7.0, y - 4.0, w + 14.0, 23.0)
		Plain.box(ci, at, 5, Color(ink, 0.2 if at.has_point(m) else 0.07), Color(ink, 0.75))
		Plain.prompts(ci, Vector2(x, y), [item], Color.WHITE, ink)
		out.append([at, str(item[0]), str(item[1])])
		x += w + 27.0
	return out


## Which player has the menu, where more than one plays on this screen.
static func whose(ci: CanvasItem, at: Vector2, players: Array, i: int, room := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if players.size() > 1:
		Plain.text(ci, at, "PLAYER %d" % (i + 1), "caps", Art.PLAYER_COLORS[i % Art.PLAYER_COLORS.size()], align, room)
