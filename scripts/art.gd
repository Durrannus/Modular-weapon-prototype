extends RefCounted
## Loads sprites from res://art/ by name, and returns null when one doesn't
## exist yet, so the game falls back to simple shapes until the art lands.
##
## The art folder has a .gdignore file, so the editor doesn't import it and the
## game also runs from a fresh copy that the editor never opened (Steam Deck).
## Before making an exported build, remove .gdignore and switch to load().
##
## Naming:
##   art/parts/<part id>_hand.png   the part as it looks in hand (5 px per grid cell)
##   art/parts/<part id>_grid.png   the part on the forge grid (18 px per grid cell)
##   art/enemies/<kind>.png         slime, charger, brute, dummy
##   art/tiles/floor.png, art/tiles/wall.png    16x16
##   art/props/forge_bench.png

const ART_DIR := "res://art/"

## Sprites are drawn at this many world units per art pixel. Until version 115 the camera was zoomed to 0.5, so one
## art pixel was one screen pixel at 640x360. The older art keeps this size: 2.5 window pixels to its pixel now.
const PIXEL := 2.0
## The new look (version 115; Darren, 4 December 2026: "Add these into game", every new picture switched in together):
## the game renders 1280x720 with a tile 40 pixels a side, so a picture of the new look is drawn NEW_PX world units to
## its pixel (a tile is still 32 world units: every speed, reach and size in the game keeps its number) and one of its
## pixels is one window pixel. The camera's ZOOM makes that so: 0.625 of a 640x360 screen dot to a world unit, at the
## window's scale of 2. VIEW_UNIT is world units to a 640x360 screen dot (for the HUD's arrows to things in the world).
const NEW_PX := 0.8
const ZOOM := 0.625
const VIEW_UNIT := 1.6

static var _cache := {}


## Has this picture been asked for before? And: keeps one that was read ahead (scripts/look_ahead.gd).
static func has_loaded(rel_path: String) -> bool:
	return _cache.has(rel_path)


static func keep(rel_path: String, tex: Texture2D) -> void:
	_cache[rel_path] = tex


static func texture(rel_path: String) -> Texture2D:
	if _cache.has(rel_path):
		return _cache[rel_path]
	var tex: Texture2D = null
	var path := ART_DIR + rel_path
	var img := image(path)
	if img == null and stand_in(rel_path) != "":
		var lent := stand_in(rel_path)
		img = image(ART_DIR + lent)
		# (A metal's stand-in borrowed from another metal's picture is recoloured for its own: version 103.)
		var metal := rel_path.get_file().get_slice("_", 0)
		var ramp = json(STAND_INS).get("tint", {}).get(metal, null)
		if img != null and ramp is Array and not lent.get_file().begins_with(metal + "_"):
			img = _tinted(img, ramp)
	if img != null:
		tex = ImageTexture.create_from_image(img)
	_cache[rel_path] = tex
	return tex


## A picture drawn at HALF its size (version 121). The screens are laid out in dots of two window pixels (640 x 360 in
## a 1280 x 720 window), and the new look's part icons are drawn one picture pixel to a WINDOW pixel ("at true pixel
## size", the art thread's hand-off): so a 40 x 40 icon is a texture that says it is 20 x 20, and every draw that goes by
## a texture's size puts it right. `get_image()` still gives the whole picture.
static func half(rel_path: String) -> Texture2D:
	var key := "half:" + rel_path
	if _cache.has(key):
		return _cache[key]
	var tex: ImageTexture = null
	var img := image(ART_DIR + rel_path)
	if img != null:
		tex = ImageTexture.create_from_image(img)
		tex.set_size_override(Vector2i(ceili(img.get_width() * 0.5), ceili(img.get_height() * 0.5)))
	_cache[key] = tex
	return tex


## Stand-ins (version 101): a weapon part with no pictures of its own yet borrows another part's, as
## art/swing/stand_ins.json says (the new head types, arrowheads and crystal cuts, until the Art builder draws them).
## Its own pictures, and its own entry in its book, win as soon as they are there.
const STAND_INS := "swing/stand_ins.json"


## The picture `rel_path` borrows, or "" (swing/bow/limbs/iron_recurve_hand.png: swing/bow/limbs/iron_shortbow_hand.png).
static func stand_in(rel_path: String) -> String:
	var dir := rel_path.get_base_dir()
	var file := rel_path.get_file()
	var books: Dictionary = json(STAND_INS).get("books", {})
	for book in books:
		for section in books[book]:
			if dir != str(book).get_base_dir() + "/" + str(section):
				continue
			for from in books[book][section]:
				if file.begins_with(str(from) + "_"):
					return dir + "/" + str(books[book][section][from]) + file.substr(str(from).length())
	return ""


## A picture recoloured for a metal (version 103): its steel-blue and grey pixels (not the outline, the wood, the
## leather or the gem) take the metal's three colours, dark to light, by how light each was.
static func _tinted(src: Image, ramp: Array) -> Image:
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var cols: Array = ramp.map(func(c): return Color(str(c)))
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0.0 or c.v <= 0.17:
				continue
			var hue := c.h * 360.0
			if not (c.s < 0.12 or (hue >= 190.0 and hue <= 270.0 and c.s < 0.5)):
				continue
			var l := clampf((c.v - 0.25) / 0.73, 0.0, 1.0)
			var k: Color = (cols[0] as Color).lerp(cols[1], l / 0.5) if l < 0.5 else (cols[1] as Color).lerp(cols[2], (l - 0.5) / 0.5)
			k.a = c.a
			img.set_pixel(x, y, k)
	return img


## A book (bow.json, hammer.json, staff.json) lends a stand-in the entry of the part it borrows from.
static func _lend(rel_path: String, out: Dictionary) -> void:
	var lent: Dictionary = json(STAND_INS).get("books", {}).get(rel_path, {})
	for section in lent:
		var part = out.get(section, null)
		if not part is Dictionary:
			continue
		for from in lent[section]:
			var to := str(lent[section][from])
			if not part.has(from) and part.has(to):
				part[from] = (part[to] as Dictionary).duplicate(true)
				# A borrowed crystal keeps its own bolt colour (SwingBuild's), not the
				# lender's: a copper crystal's bolts are copper (version 103).
				(part[from] as Dictionary).erase("colour")


## A PNG from the game's files, or null. It is read through the game's own file
## system, not straight off the disk, so it also works when the whole game is
## packed into one file (tools/make_windows_exe.gd).
static func image(path: String) -> Image:
	return picture(FileAccess.get_file_as_bytes(path)) if FileAccess.file_exists(path) else null


## The mark a small picture begins with. In the packed game (tools/make_exe.gd, version 158) most pictures are kept
## smaller under their old names, with not a pixel changed: this mark, a byte for the kind of picture the PNG gives, and
## the picture as WebP (tools/small_pictures.gd makes them and compares each one).
static var SMALL := "AVWP".to_ascii_buffer()


## A picture from a file's bytes, a PNG or a small one, or null.
static func picture(bytes: PackedByteArray) -> Image:
	var img := Image.new()
	if bytes.slice(0, 4) == SMALL:
		if img.load_webp_from_buffer(bytes.slice(5)) != OK:
			return null
		if img.get_format() != bytes[4]:       # (a picture with nothing see-through comes back without that part)
			img.convert(bytes[4])
		return img
	return img if img.load_png_from_buffer(bytes) == OK else null


static func part_hand(id: String) -> Texture2D:
	return texture("parts/%s_hand.png" % id)


static func part_grid(id: String) -> Texture2D:
	return texture("parts/%s_grid.png" % id)


## Which frame of a strip shows `t` seconds into it. Most strips are `fps` frames a second; one may give each frame a
## time of its own, "ms" (version 118: the goblins' approved moves, drawn with a held wind-up and a long last fall),
## and its fps then gives the same whole length for anything that only reads fps. Past its end a strip stays on its
## last frame, unless it loops (a looping strip's frame number keeps counting: draw_strip wraps it).
static func strip_frame(strip: Dictionary, t: float, loop := false) -> int:
	var n := maxi(int(strip.get("frames", 1)), 1)
	var ms: Array = strip.get("ms", [])
	if ms.size() != n:
		var f := int(t * float(strip.get("fps", 10)))
		return f if loop else mini(f, n - 1)
	return frame_at(ms, t, loop)


## The frame showing `t` seconds into frames that last `ms` milliseconds each.
static func frame_at(ms: Array, t: float, loop := false) -> int:
	var total := 0.0
	for m in ms:
		total += float(m)
	var at := t * 1000.0
	if loop and total > 0.0:
		at = fposmod(at, total)
	var upto := 0.0
	for i in ms.size():
		upto += float(ms[i])
		if at < upto:
			return i
	return ms.size() - 1


## Draws frame `frame` of a horizontal strip with its feet origin at `feet`.
## Sprites face right (or are already drawn per direction); flip mirrors them.
static func draw_strip(ci: CanvasItem, tex: Texture2D, frames: int, frame: int, feet: Vector2,
		origin: Vector2, flip := false, tint := Color.WHITE, px := PIXEL, angle := 0.0) -> void:
	var fw := tex.get_width() / maxi(frames, 1)
	var src := Rect2(float(posmod(frame, frames) * fw), 0.0, float(fw), float(tex.get_height()))
	ci.draw_set_transform(feet, angle, Vector2(-px if flip else px, px))
	ci.draw_texture_rect_region(tex, Rect2(-origin, src.size), src, tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The image holding a sprite's glowing pixels ("cave/brazier_lit.png" ->
## "cave/brazier_lit_glow.png"), or null when it has none.
static func glow_texture(rel_path: String) -> Texture2D:
	return texture(rel_path.trim_suffix(".png") + "_glow.png")


## The HUD's soft dark backings, stronger while the ground behind them is busy (the Throne Room's stands and
## crowd, version 50, after the Overseer's review); scripts/highlands/crown.gd says when.
static var busy_ground := false
const BUSY_SHADE := 0.82
## In the Highlands the HUD's backings are solid (version 66, after the Overseer's review of the new look: the ground
## is busier, and text must never sit on the land).
static var solid_backings := false

static func shade(base: Color) -> Color:
	if solid_backings:
		return Color(base.r, base.g, base.b, 1.0)
	return Color(base.r, base.g, base.b, BUSY_SHADE) if busy_ground else base


static var _unshaded: CanvasItemMaterial = null

## For things that must stay bright in the dark: lights and the dark tint skip them.
static func unshaded() -> CanvasItemMaterial:
	if _unshaded == null:
		_unshaded = CanvasItemMaterial.new()
		_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded


static var _anchors: Dictionary = {}

## The numbers from art/anchors.json (frame sizes, origins, hand points).
static func anchors() -> Dictionary:
	if _anchors.is_empty():
		var f := FileAccess.open(ART_DIR + "anchors.json", FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_anchors = parsed
		if _anchors.is_empty():
			_anchors = {"missing": true}
	return _anchors


## Light texture: a soft round falloff, made in code.
## Who is who: player one madder red, player two sea blue (their scarves), then two spares.
const PLAYER_COLORS := [Color("#f06a40"), Color("#78c0cc"), Color("#86d4a4"), Color("#a878d0")]

static var _boxes := {}

## Draws a nine-patch image from art/ (a plate, a well, a button, a chip) stretched
## over rect. margins: one number, or [left, top, right, bottom], in the image's pixels.
## Returns false when the image is missing, so the caller can draw a plain box instead.
static func draw_nine(ci: CanvasItem, rel_path: String, rect: Rect2, margins = 4, tint := Color.WHITE) -> bool:
	var sb := nine(rel_path, margins)
	if sb == null:
		return false
	sb.modulate_color = tint
	ci.draw_style_box(sb, rect)
	return true


## The same nine-patch as a style box, for buttons and panels.
static func nine(rel_path: String, margins = 4) -> StyleBoxTexture:
	var key := "%s|%s" % [rel_path, margins]
	if not _boxes.has(key):
		var tex := texture(rel_path)
		if tex == null:
			_boxes[key] = null
		else:
			var sb := StyleBoxTexture.new()
			sb.texture = tex
			var m: Array = margins if margins is Array else [margins, margins, margins, margins]
			sb.texture_margin_left = m[0]
			sb.texture_margin_top = m[1]
			sb.texture_margin_right = m[2]
			sb.texture_margin_bottom = m[3]
			_boxes[key] = sb
	return _boxes[key]


const LIGHT_STEPS := {48: 2, 64: 3, 96: 3, 128: 4, 240: 5}   # light radius -> its file's step count

## One of the art's stepped, hatched lights, by radius in art pixels (null if the
## art is missing). Use it at texture_scale PIXEL and no other, or the hatch blurs.
static func stepped_light(radius: int) -> Texture2D:
	return texture("lights/light_r%d_s%d.png" % [radius, LIGHT_STEPS.get(radius, 3)])


static var _light_tex: Texture2D = null

static func light_texture() -> Texture2D:
	if _light_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.55))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 256
		t.height = 256
		_light_tex = t
	return _light_tex


static var _json_cache := {}
static var _json_lock := Mutex.new()

## Any JSON file under art/, parsed once.
## (Version 141: the books' list is locked. A Highlands world's land is laid out on a thread of its own while the
## loading screen draws, and both ask here. What comes back is shared and only read. The other lists in this file,
## the pictures and the fonts, are still the main thread's alone: nothing off it may call `texture` or `font`.)
static func json(rel_path: String) -> Dictionary:
	_json_lock.lock()
	var got = _json_cache.get(rel_path)
	_json_lock.unlock()
	if got != null:
		return got
	var out := {}
	var f := FileAccess.open(ART_DIR + rel_path, FileAccess.READ)
	if f != null:
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			out = parsed
	if rel_path != STAND_INS:
		_lend(rel_path, out)
	_json_lock.lock()
	if _json_cache.has(rel_path):
		out = _json_cache[rel_path]         # (another thread read it meanwhile: everybody has the same one)
	else:
		_json_cache[rel_path] = out
	_json_lock.unlock()
	return out


## One entry of art/gaps.json: the single effects and pieces drawn on 10 November
## (warnings, sparks, shadows, icons). {file, frame, frames, fps, origin, glow, note}.
static func piece(name: String) -> Dictionary:
	var own: Dictionary = json("gaps.json").get("files", {}).get(name, {})
	if not own.is_empty():
		return own
	# The hammer's and the staff's pieces (15 November) are listed in their own
	# files, without a path: they are additive strips in swing/fx/ (or "folder").
	for book in ["swing/hammer/hammer.json", "swing/staff/staff.json"]:
		var e: Dictionary = json(book).get("fx", {}).get(name, {})
		if not e.is_empty():
			if not e.has("file"):
				e["file"] = "%s/%s.png" % [str(e.get("folder", "swing/fx")), name]
				e["note"] = "ADDITIVE. " + str(e.get("note", ""))
			return e
	return {}


static func piece_texture(name: String) -> Texture2D:
	var info := piece(name)
	return texture(str(info["file"])) if info.has("file") else null


## Draws frame `frame` of a piece with its origin at `at` (false if the art is missing).
static func draw_piece(ci: CanvasItem, name: String, frame: int, at: Vector2, angle := 0.0,
		flip := false, tint := Color.WHITE, px := PIXEL) -> bool:
	var info := piece(name)
	var tex := piece_texture(name)
	if tex == null:
		return false
	var o: Array = info.get("origin", [0, 0])
	draw_strip(ci, tex, int(info.get("frames", 1)), frame, at, Vector2(o[0], o[1]), flip, tint, px, angle)
	return true


## Where bright effects go: the layer above the lighting when the game has one
## (game_base.gd), otherwise beside the node that asked.
static func fx_root(from: Node) -> Node:
	var layer: Node = null
	if from.is_inside_tree():
		layer = from.get_tree().get_first_node_in_group("fx_root")
	return layer if layer != null else from.get_parent()


## Plays a piece once at a world position and returns it (null if the art is missing).
## Pieces marked ADDITIVE in the art's notes are blended that way and go on the
## bright layer; the rest go beside `from`, lit like everything else.
static func play_piece(from: Node, name: String, where: Vector2, angle := 0.0, size := 1.0) -> Node2D:
	var info := piece(name)
	var tex := piece_texture(name)
	if tex == null:
		return null
	var n: Node2D = load("res://scripts/fx/sprite_once.gd").new()
	n.texture = tex
	n.frames = int(info.get("frames", 1))
	n.fps = float(info.get("fps", 12))
	var o: Array = info.get("origin", [0, 0])
	n.origin = Vector2(o[0], o[1])
	n.angle = angle
	n.size = size
	n.additive = str(info.get("note", "")).contains("ADDITIVE")
	if info.get("glow", false):
		n.glow_texture = glow_texture(str(info["file"]))
	var parent := fx_root(from) if n.additive else from.get_parent()
	parent.add_child(n)
	n.global_position = where
	return n


## Most effect strips are light and are added to what is behind them. The ones
## made of something (rock, cracks in the floor, bronze) are drawn for normal
## blending: art/blend.json lists them, as "<folder>/<name>".
static func blends_normal(folder: String, name: String) -> bool:
	return ("%s/%s" % [folder, name]) in json("blend.json").get("normal", [])


static var _fonts := {}

## Pixel fonts from art/fonts (loaded at runtime so no import is needed).
## The game's text. Until 21 November it was Pixelify Sans at 11, which is not a
## size that font is drawn for: its digits came out smudged (a 5 read as an 8),
## and Darren found it "hard to read on certian numbers". Galmuri (SIL Open Font
## License) is a pixel font drawn for exactly these sizes, with plain digits.
## Each is only ever drawn at its own size or a whole multiple of it.
const TEXT := "Galmuri9"              # sentences, and numbers on plates
const TEXT_SIZE := 10
const TEXT_BOLD := "Galmuri11-Bold"   # names; twice the size for words over heads and crits
const TEXT_BOLD_SIZE := 12
const TEXT_SMALL := "Galmuri7"        # twice the size for the damage numbers
const TEXT_SMALL_SIZE := 8


static func font(name: String) -> Font:
	if _fonts.has(name):
		return _fonts[name]
	var f: Font = ThemeDB.fallback_font
	var path := ART_DIR + "fonts/%s.ttf" % name
	if FileAccess.file_exists(path):
		var ff := FontFile.new()
		ff.data = FileAccess.get_file_as_bytes(path)   # not off the disk: see image()
		if not ff.data.is_empty():
			ff.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			ff.hinting = TextServer.HINTING_NONE
			ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			var ts := TextServerManager.get_primary_interface()
			ff.opentype_feature_overrides = {ts.name_to_tag("liga"): 0, ts.name_to_tag("calt"): 0}
			f = ff
	_fonts[name] = f
	return f


## What the Highlands' places draw, for the checks alone (tests/highlands_reach.gd: does it hide who stands behind it?):
## null, or a list that every piece's node and its picture's place on that node are added to as it is drawn.
static var seen = null

static func saw(n: CanvasItem, r: Rect2) -> void:
	if seen != null:
		seen.append([n, r])
