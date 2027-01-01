extends RefCounted
## Where the picture of something you carry is. The bag's 16 by 16 pictures ("item_<name>") and the small ones that
## lie on the ground ("drop_<name>") are on two sheets: the tool art's (tools-v1: stone, wood and the two ores) and
## the loot art's (highlands-loot-v1: bars, coins, the Warhorn's pieces, the Memory mote, the screen's coin). The
## tool art's is looked in first. The levelling art's sheet (highlands-levelling-v1: the Memory bar, the level's
## roundel, the marker left where somebody fell, the level-up) and the role trees' (highlands-roles-v1: the marks
## for Challenged and Open, the Spark, the shimmer, the four trees' emblems) are in the same form and are found
## the same way. So is the inventory art's (version 47: the inventory's slot, its cursor, the Hide Pack and the Hide
## Satchel), the gathered heather and flowers' (version 84: gatherables-v1), and the gut's (version 85:
## animal-drops-v1, beside the loot art's hides, horn and feather). Last of all, the bronze bar's book (`art/items/standins.png`,
## which held Claude's stand-ins in versions 97 to 100; the Art builder's bronze-items-v1 since version 101).

const Art := preload("res://scripts/art.gd")
const MixArt := preload("res://scripts/highlands/mix_art.gd")      # (heather and potions touched by a plant)

## Things that share a picture: both kinds of blank rune stone are the loot art's one smooth stone (version 55).
const SAME := {"passive_blank": "blank_rune", "active_blank": "blank_rune", "blank_stone": "blank_rune", "goat_horn": "horn", "goat_rug": "hide_large"}   # (the rug where only the small picture fits: its own icon is art/items/)

const BOOKS := [["tools/lumps.png", "tools/lumps.json"],      # (version 142: stone and ore in the painted rock's own colours)
	["tools/tools.png", "tools/tools.json"], ["loot/loot.png", "loot/loot.json"], ["levelling/levelling.png", "levelling/levelling.json"],
	["roles/roles.png", "roles/roles.json"], ["inventory/inventory.png", "inventory/inventory.json"], ["items/heather_small.png", "items/heather_small.json"], ["gather/gatherables.png", "gather/gatherables.json"],
	["loot/gut.png", "loot/gut.json"], ["items/standins.png", "items/standins.json"],
	["items/twice.png", "items/twice.json"], ["items/den_small.png", "items/den_small.json"], ["items/around_small.png", "items/around_small.json"],
	["items/potions_small.png", "items/potions_small.json"], ["items/sparks_small.png", "items/sparks_small.json"], ["items/finds_small.png", "items/finds_small.json"],
	["items/bronze_small.png", "items/bronze_small.json"], ["items/iron_small.png", "items/iron_small.json"], ["items/steel_small.png", "items/steel_small.json"], ["items/wild_small.png", "items/wild_small.json"], ["items/forest_small.png", "items/forest_small.json"], ["items/herb_small.png", "items/herb_small.json"], ["items/mossweave_small.png", "items/mossweave_small.json"], ["items/farm_small.png", "items/farm_small.json"]]      # (version 124: the Twice thread on the ground, Rattlecrown's own rings)


## [the sheet, what its book says about the picture], or [] if neither sheet has it.
static func find(name: String) -> Array:
	if MixArt.Traces.MARK in name:
		return MixArt.book(name)
	for id in SAME:
		if name.ends_with("_" + str(id)):
			name = name.trim_suffix(str(id)) + str(SAME[id])
	for pair in BOOKS:
		var info: Dictionary = Art.json(pair[1]).get("sprites", {}).get(name, {})
		if info.has("box") and Art.texture(pair[0]) != null:
			return [Art.texture(pair[0]), info]
	return _off_the_ground(name) if name.begins_with("item_") else []


## The 16 by 16 picture of a thing that was drawn only as an icon and lying on the ground (the farm's): that one, in the middle.
static var _made := {}

static func _off_the_ground(name: String) -> Array:
	if not _made.has(name):
		_made[name] = []
		var its := find("drop_" + name.trim_prefix("item_"))
		if its.size() == 2 and its[0] != null and size("drop_" + name.trim_prefix("item_")) == Vector2(12, 12):
			var from: Image = its[0].get_image()
			if from.is_compressed():
				from.decompress()
			from.convert(Image.FORMAT_RGBA8)
			var out := Image.create(16, 16, false, Image.FORMAT_RGBA8)
			out.blit_rect(from, Rect2i(int(its[1]["box"][0]), int(its[1]["box"][1]), 12, 12), Vector2i(2, 2))
			_made[name] = [ImageTexture.create_from_image(out), {"box": [0, 0, 16, 16]}]
	return _made[name]


## How big one frame of it is, in art pixels (zero if there is no such picture).
static func size(name: String) -> Vector2:
	var got := find(name)
	if got.is_empty():
		return Vector2.ZERO
	var info: Dictionary = got[1]
	var box: Array = info["box"]
	if info.has("frames") and info.has("frame"):
		return Vector2(float(info["frame"][0]), float(info["frame"][1]))
	return Vector2(float(box[2]), float(box[3]))


## The point of it that stands on the place it is drawn at, in art pixels from its top left corner (zero if its
## book names none).
static func origin(name: String) -> Vector2:
	var got := find(name)
	if got.is_empty():
		return Vector2.ZERO
	var o = (got[1] as Dictionary).get("origin", [0, 0])
	return Vector2(float(o[0]), float(o[1])) if o is Array and o.size() == 2 else Vector2.ZERO


## Draws one frame of it with its top left corner at `at`. `px` is the size of one art pixel there. Returns its size
## in art pixels (zero if there is no such picture).
static func draw(ci: CanvasItem, name: String, at: Vector2, px := 1.0, tint := Color.WHITE, frame := 0) -> Vector2:
	var got := find(name)
	if got.is_empty():
		return Vector2.ZERO
	var info: Dictionary = got[1]
	var box: Array = info["box"]
	var one := size(name)
	var n := int(info.get("frames", 1))
	ci.draw_texture_rect_region(got[0], Rect2(at, one * px), Rect2(float(box[0]) + one.x * float(posmod(frame, maxi(n, 1))), float(box[1]), one.x, one.y), tint)
	return one


## The icon of something you carry (art/items/<name>_icon.png), or null. The painted ones (31 December 2026: PixelLab's, in the
## weapon parts' manner) are 40 by 40 and drawn half size, a dot of theirs to a WINDOW pixel; the older ones are 24 by 24.
static func icon(name: String) -> Texture2D:
	return MixArt.icon(name) if MixArt.Traces.MARK in name else _sized("items/%s_icon.png" % name)


## An accessory's (a trinket's) icon, by the same rule.
static func trinket(id: String) -> Texture2D:
	return _sized("accessories/%s_icon.png" % id)


static func _sized(path: String) -> Texture2D:
	var tex := Art.texture(path)
	return Art.half(path) if tex != null and tex.get_width() >= PAINTED else tex


const PAINTED := 40                    # an icon this wide is one of the painted ones

## Has this thing one of the painted icons? (Then the 16 by 16 pictures of the old sheets are not used for it.)
static func painted(name: String) -> bool:
	var tex: Texture2D = null if MixArt.Traces.MARK in name else Art.texture("items/%s_icon.png" % name)
	return tex != null and tex.get_width() >= PAINTED


static var _used := {}


## The part of an icon that is drawn on (its picture without the empty edge), in the dots it is drawn in (a painted one's: halves).
static func icon_used(name: String) -> Rect2:
	if _used.has(name):
		return _used[name]
	var tex := icon(name)
	var got := Rect2()
	if tex != null:
		var img := tex.get_image()
		var k: float = tex.get_width() / float(img.get_width()) if img != null else 1.0
		got = Rect2(Vector2(img.get_used_rect().position) * k, Vector2(img.get_used_rect().size) * k) if img != null else Rect2(Vector2.ZERO, tex.get_size())
	_used[name] = got
	return got


## Draws something you carry, as big as it fits, in the middle of `rect` (the hotbar's slots, version 70): its own
## icon's drawn part when it has one, else its 16 by 16 bag picture. One art pixel is one pixel of `ci` (half a one for a painted icon).
static func draw_small(ci: CanvasItem, name: String, rect: Rect2, tint := Color.WHITE) -> void:
	var tex := icon(name)
	if tex != null:
		var used := icon_used(name)
		var grid := 2.0 if painted(name) else 1.0
		var at := ((rect.position + (rect.size - used.size) * 0.5) * grid).floor() / grid
		ci.draw_texture_rect_region(tex, Rect2(at, used.size), used, tint)
		return
	var one := size("item_" + name)
	if one != Vector2.ZERO:
		draw(ci, "item_" + name, (rect.position + (rect.size - one) * 0.5).floor(), 1.0, tint)


## The same out in the world, where a pixel of `ci` is one of the window's: the whole icon pixel for pixel, its middle at `mid`.
static func draw_true(ci: CanvasItem, name: String, mid: Vector2, tint := Color.WHITE) -> void:
	var tex := icon(name)
	if tex != null:
		var size := tex.get_size() * (2.0 if painted(name) else 1.0)
		ci.draw_texture_rect(tex, Rect2((mid - size * 0.5).floor(), size), false, tint)


## The double edge of a boss thing (version 97, fix list item 11: "a special outline that marks boss items"), round the
## slot `r` it lies in: two rings of a pixel, a pixel apart, the outer in the quest items' soft green and the inner
## paler. (Gold until version 120, Claude's; Darren, 8 December 2026, of the quest items' colour: "Yes green good", and
## the Bible wants a thing's slot in the colour of its beam. The Warhorn's pieces are the quest items: rarity.gd.)
const BOSS_EDGE := [Color("#86d88e"), Color("#cdf2d0")]


static func draw_boss_edge(ci: CanvasItem, r: Rect2) -> void:
	_ring(ci, r.grow(-1.0), BOSS_EDGE[0])
	_ring(ci, r.grow(-3.0), Color(BOSS_EDGE[1], 0.85))


static func _ring(ci: CanvasItem, r: Rect2, col: Color) -> void:
	r = Rect2(r.position.floor(), r.size.floor())
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), col)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1.0, r.size.x, 1), col)
	ci.draw_rect(Rect2(r.position.x, r.position.y + 1.0, 1, r.size.y - 2.0), col)
	ci.draw_rect(Rect2(r.end.x - 1.0, r.position.y + 1.0, 1, r.size.y - 2.0), col)
