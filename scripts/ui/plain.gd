## THE NEW MENUS' LOOK, "No plates" (version 135; Darren 15 December: "no plates", 19 December: "Build it"). The menus
## thread's build kit is /mnt/project-files/art/menus-v2/build-kit/ (read only; HANDOFF.md the rules, screens/ the
## targets). No panels or boxes behind a menu: the world is dimmed instead, slots are soft rounded squares, the cursor
## is a pale gold frame (never orange: orange is legendary), words are the game's pixel fonts with a soft dark shadow,
## headings are bronze with a diamond, and the button pictures are pale stone (art/ui/prompts/, tools/new_art/
## cut_menus.py). Everything here is drawn in the screens' dots (640 x 360) but its thin lines and round corners are
## drawn at the window's own pixels (half a dot), as the mock-ups were drawn at 1280 x 720.
extends RefCounted

const Art := preload("res://scripts/art.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")

const SCREEN := Vector2(640, 360)
const WORLD_DIM := Color(6.0 / 255.0, 5.0 / 255.0, 6.0 / 255.0, 215.0 / 255.0)   # over the world while a menu is open
const FORGE_DIM := 240.0 / 255.0
const PAUSE_DIM := 200.0 / 255.0
const HUD_FADE := 0.55                  # the HUD's top left while a menu is open (the bottom bars stay lit)
const CREAM := Color8(238, 230, 212)
const DIM := Color8(178, 168, 150)
const HEAD := Color8(236, 222, 190)    # a heading, a picked tab
const BRONZE := Color8(207, 150, 92)   # bronze lines
const BRONZE_HEAD := Color8(232, 186, 124)
const SEL := Color8(246, 226, 160)     # the cursor
const SHADE := Color8(8, 6, 6, 230)    # a word's drop shadow
const TEAL_WORD := Color8(120, 190, 176)
const HEALTH := [Color8(110, 22, 32), Color8(178, 42, 50), Color8(222, 82, 74), Color8(246, 140, 120)]

## The fonts by what they are for, and the size each is drawn at (in dots: twice that in window pixels).
const FONTS := {"bold": [Art.TEXT_BOLD, Art.TEXT_BOLD_SIZE], "text": [Art.TEXT, Art.TEXT_SIZE],
	"small": [Art.TEXT_SMALL, Art.TEXT_SMALL_SIZE], "caps": ["Silkscreen-Regular", 8],
	"big": [Art.TEXT_BOLD, Art.TEXT_BOLD_SIZE * 2], "name": [Art.TEXT_BOLD, 18]}


static func font_of(kind: String) -> Font:
	return Art.font(str(FONTS.get(kind, FONTS["text"])[0]))


static func size_of(kind: String) -> int:
	return int(FONTS.get(kind, FONTS["text"])[1])


static func width(words: String, kind := "text") -> float:
	if kind == "caps":
		words = words.to_upper()
	return font_of(kind).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_of(kind)).x


## How far from a line's top its words' foot is (draw_string goes by the foot).
static func ascent(kind := "text") -> float:
	return font_of(kind).get_ascent(size_of(kind))


## Words with their top left at `top` (the mock-ups' way), a soft dark shadow round them and a drop under them. CAPS
## are made upper case. `align` and `room` as draw_string's. How wide they were.
static func text(ci: CanvasItem, top: Vector2, words: String, kind := "text", col := CREAM, align := HORIZONTAL_ALIGNMENT_LEFT, room := -1.0, shadow := true) -> float:
	if words == "":
		return 0.0
	if kind == "caps":
		words = words.to_upper()
	var f := font_of(kind)
	var s := size_of(kind)
	var foot := Vector2(top.x, top.y + f.get_ascent(s))
	if shadow and col.a > 0.0:
		ci.draw_string_outline(f, foot, words, align, room, s, 1, Color(0, 0, 0, 0.28 * col.a))
		ci.draw_string(f, foot + Vector2(0, 1), words, align, room, s, Color(SHADE, SHADE.a * col.a))
	ci.draw_string(f, foot, words, align, room, s, col)
	return f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x


## Words broken into lines no wider than `room`.
static func lines(words: String, kind: String, room: float) -> Array:
	var f := font_of(kind)
	var s := size_of(kind)
	var out: Array = []
	for part in words.split("\n"):
		var now := ""
		for word in part.split(" ", false):
			var longer := word if now == "" else now + " " + word
			if now != "" and f.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > room:
				out.append(now)
				now = word
			else:
				now = longer
		if now != "":
			out.append(now)
	return out


# --- Boxes, slots, the cursor -----------------------------------------------------------------------------------

static var _boxes := {}

## A rounded box: `radius` and `line` in WINDOW pixels (the mock-ups' numbers as they are), the box in dots.
static func box(ci: CanvasItem, r: Rect2, radius: float, fill: Color, edge := Color(0, 0, 0, 0), line := 1.0) -> void:
	var key := "%s|%s|%s|%s" % [radius, fill, edge, line]
	var sb: StyleBoxFlat = _boxes.get(key)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = fill
		sb.draw_center = fill.a > 0.0
		sb.set_corner_radius_all(int(radius))
		sb.corner_detail = maxi(int(radius), 2)
		sb.anti_aliasing = false
		if edge.a > 0.0:
			sb.border_color = edge
			sb.set_border_width_all(int(line))
		_boxes[key] = sb
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(0.5, 0.5))
	ci.draw_style_box(sb, Rect2(r.position * 2.0, r.size * 2.0))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A slot: a soft dark rounded square with a faint white edge.
static func slot(ci: CanvasItem, r: Rect2, alpha := 1.0) -> void:
	box(ci, r, 8, Color(0, 0, 0, 70.0 / 255.0 * alpha), Color(1, 1, 1, 30.0 / 255.0 * alpha))


## A slot of the two bars at the bottom of the HUD, which stands on the world with nothing dimmed behind it: the same soft
## rounded square, filled so far that nothing on the ground reads as a thing lying in it (version 169: a new player took the
## Watchpost's pot and fire for things in his empty slots). In a menu the world is dimmed already: `slot`.
static var HUD_SLOT := Color8(28, 26, 23, 240)

static func hud_slot(ci: CanvasItem, r: Rect2, alpha := 1.0, edge := 30.0 / 255.0) -> void:
	box(ci, r, 8, Color(HUD_SLOT, HUD_SLOT.a * alpha), Color(1, 1, 1, edge * alpha))


## The cursor: a pale gold frame of two window pixels round a slot, grown by one dot, with a faint gold fill.
static func cursor(ci: CanvasItem, r: Rect2, col := SEL) -> void:
	box(ci, r.grow(1.0), 10, Color(col, 26.0 / 255.0), Color(col, 220.0 / 255.0), 2)


## One row of a list on a dark plate (the stations, the shop, the forge's hall, the waystones): the old well, and round the
## one the cursor is on the same pale gold frame as everywhere else. (Until version 145 it was a glowing orange frame;
## orange is for legendary things alone.) False if the picture is missing.
static func row(ci: CanvasItem, r: Rect2, on: bool) -> bool:
	var drawn := Art.draw_nine(ci, "swing/ui/well.png", r, 3)
	if on:
		box(ci, r, 4, Color(SEL, 26.0 / 255.0), Color(SEL, 220.0 / 255.0), 2)
	return drawn


## A soft dark shade (behind words on the world: the goal), its edge faded over a few dots.
static func shade(ci: CanvasItem, r: Rect2, alpha := 90.0 / 255.0, soft := 4) -> void:
	for k in soft:
		box(ci, r.grow(float(soft - k)), 10 + 2 * (soft - k), Color(0, 0, 0, alpha / float(soft + 1)))
	box(ci, r, 10, Color(0, 0, 0, alpha / float(soft + 1)))


## A heading: a bronze diamond, then the words in bronze CAPS. `top` is the words' top left; the diamond is left of it.
static func heading(ci: CanvasItem, top: Vector2, words: String, col := BRONZE_HEAD) -> float:
	diamond(ci, Vector2(top.x - 6.0, top.y + 4.0), 2.0, Color(BRONZE, 230.0 / 255.0))
	return text(ci, top, words, "caps", col)


static func diamond(ci: CanvasItem, mid: Vector2, half: float, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -half), mid + Vector2(half, 0), mid + Vector2(0, half), mid + Vector2(-half, 0)]), col)


## The whole screen dimmed (6, 5, 6 at `alpha`).
static func dim(ci: CanvasItem, alpha := WORLD_DIM.a) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(WORLD_DIM, alpha))


# --- Buttons ------------------------------------------------------------------------------------------------------

static var _used := {}

## A button's picture in pale stone ("pad_a", "e", ...; the old teal one where there is no stone one): [texture, the
## part of it that is drawn], or [].
static func prompt_piece(name: String) -> Array:
	var tex := Art.texture("ui/prompts/prompt_%s.png" % name)
	if tex == null:
		tex = Art.texture("cave/ui/prompt_%s.png" % name)
	if tex == null:
		return []
	if not _used.has(name):
		_used[name] = Rect2(tex.get_image().get_used_rect())
	return [tex, _used[name]]


## Draws a button with the middle of its foot at `foot`. How wide it was.
static func prompt(ci: CanvasItem, name: String, foot: Vector2, tint := Color.WHITE) -> float:
	var got := prompt_piece(name)
	if got.is_empty():
		return 0.0
	var r: Rect2 = got[1]
	ci.draw_texture_rect_region(got[0], Rect2(Vector2(foot.x - floorf(r.size.x * 0.5), foot.y - r.size.y), r.size), r, tint)
	return r.size.x


## Draws a button centred on `mid`. How wide it was.
static func prompt_mid(ci: CanvasItem, name: String, mid: Vector2, tint := Color.WHITE) -> float:
	var got := prompt_piece(name)
	if got.is_empty():
		return 0.0
	var r: Rect2 = got[1]
	ci.draw_texture_rect_region(got[0], Rect2((mid - r.size * 0.5).floor(), r.size), r, tint)
	return r.size.x


## A key the kit has no stone for (G), drawn by code in the stones' own colours, from `top` (version 141, Claude's
## stand-in: the kit's keys are 14 by 15 with a darker lip under them). How wide it was.
static func key_cap(ci: CanvasItem, top: Vector2, letter: String, tint := Color.WHITE) -> float:
	var ink := Color(Color8(15, 11, 24), tint.a)
	var w := maxf(14.0, ceilf(width(letter, "caps")) + 7.0)
	ci.draw_rect(Rect2(top, Vector2(w, 13.0)), ink)
	ci.draw_rect(Rect2(top + Vector2(1, 1), Vector2(w - 2.0, 11.0)), Color(Color8(194, 200, 160), tint.a))
	ci.draw_rect(Rect2(top + Vector2(1, 1), Vector2(w - 2.0, 1.0)), Color(Color8(232, 228, 188), tint.a))
	ci.draw_rect(Rect2(top + Vector2(0, 13), Vector2(w, 1.0)), Color(Color8(68, 98, 100), tint.a))
	ci.draw_rect(Rect2(top + Vector2(1, 14), Vector2(w - 2.0, 1.0)), Color(Color8(68, 98, 100), tint.a))
	text(ci, top + Vector2(0.0, 2.0), letter, "caps", ink, HORIZONTAL_ALIGNMENT_CENTER, w, false)
	return w


## How wide `prompts` draws a row (to its last word's end).
static func prompts_width(items: Array) -> float:
	var x := 0.0
	var last := 0.0
	for item in items:
		var name := str(item[0])
		if name.begins_with("key:"):
			x += maxf(14.0, ceilf(width(name.substr(4), "caps")) + 7.0) + 4.0
			name = ""
		var got := prompt_piece(name) if name != "" else []
		if not got.is_empty():
			x += (got[1] as Rect2).size.x + 4.0
		var words := str(item[1])
		if words != "":
			last = x + width(words, "text")
			x = last + 13.0
		else:
			last = x
			x += 3.0
	return last


## A row of buttons and what they do, from `top` (its top left): [[button, words], ...]; a button "" is words alone,
## a button "key:G" a key drawn by `key_cap`. `ink`: the words' own colour, without a shadow (on paper). Where the row ended.
static func prompts(ci: CanvasItem, top: Vector2, items: Array, tint := Color.WHITE, ink := Color.TRANSPARENT) -> float:
	var x := top.x
	for item in items:
		var name := str(item[0])
		if name.begins_with("key:"):
			x += key_cap(ci, Vector2(x, top.y), name.substr(4), tint) + 4.0
			name = ""
		var got := prompt_piece(name) if name != "" else []
		if not got.is_empty():
			var r: Rect2 = got[1]
			ci.draw_texture_rect_region(got[0], Rect2(Vector2(x, top.y), r.size), r, tint)
			x += r.size.x + 4.0
		var words := str(item[1])
		if words != "":
			var plain := ink.a > 0.0
			x += text(ci, Vector2(x, top.y + 1.0), words, "text", Color(ink if plain else CREAM, tint.a), HORIZONTAL_ALIGNMENT_LEFT, -1.0, not plain) + 13.0
		else:
			x += 3.0
	return x


## Where each button of a row of prompts is, for the mouse (as `prompts` draws the row from `top`): [Rect2, ...]. A
## button without words of its own goes with the next one's.
static func prompt_rects(top: Vector2, items: Array) -> Array:
	var out: Array = []
	var from := 0.0
	for n in items.size():
		var end := prompts_width(items.slice(0, n + 1))
		out.append(Rect2(top.x + from - 5.0, top.y - 3.0, end - from + 10.0, 20.0))
		from = end + (13.0 if str(items[n][1]) != "" else 3.0)
	return out


const JUST_WORDS := ["", "choose", "who to", "Type the name", "its slot", "into that slot"]      # (a foot's words that are no button: never lit)

## A row of prompts that can be clicked as well (Darren, 26 December: menus "should just be clickable"): the one under the
## mouse stands in a soft light. Where each is and what it is: [[Rect2, the button's name, its words], ...].
static func foot(ci: CanvasItem, top: Vector2, items: Array, ink := Color.TRANSPARENT) -> Array:
	var out: Array = []
	var where := prompt_rects(top, items)
	var m := ci.get_local_mouse_position()
	for n in items.size():
		out.append([where[n], str(items[n][0]), str(items[n][1])])
		if (where[n] as Rect2).has_point(m) and str(items[n][0]) != "mouse_left" and not str(items[n][1]).get_slice(": ", 1) in JUST_WORDS:
			box(ci, where[n], 6, Color(ink, 0.12) if ink.a > 0.0 else Color(1, 1, 1, 0.10))
	prompts(ci, top, items, Color.WHITE, ink)
	return out


## What of such a row is at `m`: [Rect2, the button's name, its words], or [].
static func foot_at(row: Array, m: Vector2) -> Array:
	for one in row:
		if (one[0] as Rect2).has_point(m):
			return one
	return []


## The tabs over a screen, to be clicked: the pages' names (the picked one lit and underlined, the one under the mouse
## brighter), on a controller between the two shoulder buttons. Where each name is: [Rect2, ...]. (Until version 166 a
## keyboard's key stood beside them, and it read as the way to turn the page. Darren: "should just be clickable".)
static func tabs(ci: CanvasItem, top: Vector2, names: Array, picked: int, pad := true) -> Array:
	var out: Array = []
	var x := top.x
	var m := ci.get_local_mouse_position()
	if pad:
		prompt_mid(ci, "pad_lb", Vector2(x + 10.0, top.y + 5.0))
		x += 24.0
	for n in names.size():
		var w := width(str(names[n]), "caps")
		var r := Rect2(x - 4.0, top.y - 4.0, w + 8.0, 18.0)
		text(ci, Vector2(x, top.y), str(names[n]), "caps", HEAD if n == picked else (CREAM if not pad and r.has_point(m) else DIM))
		if n == picked:
			ci.draw_rect(Rect2(x, top.y + 11.0, ceilf(w), 1.0), HEAD)
		out.append(r)
		x += w + 17.0
	if pad:
		prompt_mid(ci, "pad_rb", Vector2(x + 6.0, top.y + 5.0))
	return out


# --- Rune and thread icons ------------------------------------------------------------------------------------------

## The new icon of a rune or thread at `px` window pixels (32, 52, 60 or 72), drawn one of its pixels to a window pixel
## (so it says it is half that in dots), or null where it has none (Stagger: the Bible took it out).
static func icon(id: String, px: int) -> Texture2D:
	var name := id
	var f: Dictionary = SwingBuild.FITTINGS.get(id, {})
	if str(f.get("kind", "")) == "band":
		name = "thread_" + id
	return Art.half("ui/icons/%s_%d.png" % [name, px])


## A rune's or thread's icon centred on `mid`: the new one at `px`, else the old one made to the same size.
static func draw_icon(ci: CanvasItem, id: String, mid: Vector2, px: int, tint := Color.WHITE) -> void:
	var tex := icon(id, px)
	if tex == null:
		tex = old_icon(id)
		if tex == null:
			return
		var s := float(px) * 0.5
		ci.draw_texture_rect(tex, Rect2((mid - Vector2(s, s) * 0.5).floor(), Vector2(s, s)), false, tint)
		return
	var size := tex.get_size()
	ci.draw_texture(tex, (mid - size * 0.5).floor(), tint)


## The forge's old icon of a rune or thread (what shows where a new one is missing).
static func old_icon(id: String) -> Texture2D:
	var f: Dictionary = SwingBuild.FITTINGS.get(id, {})
	if str(f.get("kind", "")) == "band":
		return Art.texture("spirit/threads/%s_icon.png" % id)
	var tex := Art.texture("swing/runes/%s_icon.png" % id)
	return tex if tex != null else Art.texture("swing/bands/%s_icon.png" % id)
