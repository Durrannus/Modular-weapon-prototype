extends RefCounted
## How rare a thing is, and its colour (version 120).
##
## Darren, 8 December 2026 (the Game Bible, Items): rarity is common WHITE, rare BLUE, epic PURPLE, legendary ORANGE.
## "The colour is used for the ground beam and for the item's slot in chest windows, your inventory and the part
## storage." Quest items glow a soft GREEN ("Yes green good"), and since legendary is orange now the bosses' danger
## marks are RED ("Change to red").
##
## What has which rarity today:
##   - A found weapon part has the rarity it was rolled with (SwingBuild.rarity, version 121: common, rare or epic);
##     a unique part is LEGENDARY.
##   - The Rusted Warhorn's pieces are QUEST items.
##   - An ACCESSORY has a colour of its own, rose (version 172; accessories.gd). Not a rarity: it says what sort of thing
##     it is.
##   - Claude's, until Darren says: a piece of scrap armour is COMMON (nothing in the Bible gives it a rarity yet); a passive blank stone is RARE and an active one EPIC (they are the rarest things a chest and
##     a boss hold). Coins, ore, bars and the other materials have no rarity: they glow no colour.
##
## A WEAPON PART AS A THING. Since version 137 a found part is carried in the inventory, one to a slot, until its
## finder uses the forge, which keeps it (loot.gd `keep_parts`); it lies on the ground and in a chest like anything else. There it is written
## "part:<id>:0" (`part_thing`). Since version 121 what was rolled when it dropped is in the id itself
## (SwingBuild.found_id), so whoever takes it gets that very part; the number after it is version 120's damage roll
## and is no longer read. A part from before the 9 December plan is read as what it became (SwingBuild.renew).
##
## Nothing in here is random, and it knows nothing about the screen.

const Accessories := preload("res://scripts/highlands/accessories.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const Art := preload("res://scripts/art.gd")

const ORDER := ["common", "rare", "epic", "legendary", "quest", "accessory"]
## The colours: clear of each other and of the danger marks' red, and soft enough to belong to the land (no neon).
const INK := {"common": Color("#e9e5d2"), "rare": Color("#5fa0e8"), "epic": Color("#a874de"), "legendary": Color("#f0912e"), "quest": Color("#86d88e"),
	"accessory": Color("#f08ab4")}
const WORDS := {"common": "Common", "rare": "Rare", "epic": "Epic", "legendary": "Legendary", "quest": "Quest item", "accessory": "Accessory"}
## What the parts' tables call each rarity (SwingBuild's "found"): the same words since version 121.
const OF_PART := {"common": "common", "rare": "rare", "epic": "epic", "legendary": "legendary"}
## The bosses' danger marks (Darren, 8 December: red, so that they never mix with legendary orange).
const DANGER := Color("#e0362c")
const PART := "part:"


## A weapon part as a thing that lies somewhere.
static func part_thing(id: String, _roll := 0.0) -> String:
	return "%s%s:0" % [PART, id]


static func is_part(item) -> bool:
	return item is String and (item as String).begins_with(PART)


## The part a part-thing is ("" if it is none, or names no part there is).
static func part_of(item: String) -> String:
	if not is_part(item):
		return ""
	var id := SwingBuild.renew(item.trim_prefix(PART).get_slice(":", 0), true)
	return id if not SwingBuild.part_entry(id).is_empty() else ""


## A found part's roll, as a share (it is in its id since version 121).
static func roll_of(item: String) -> float:
	return float(SwingBuild.part_entry(part_of(item)).get("roll", 0.0))


## Is this something the game knows: a thing for the bag, coins, or a part there is?
static func known(item) -> bool:
	if not (item is String):
		return false
	if is_part(item):
		return part_of(item) != ""
	return item == "coins" or Bag.NAMES.has(Bag.Traces.base(item)) or item in Bag.FarmPlants.SEEDS or Accessories.has(item) or Armour.has(item)


## How rare a thing is: one of ORDER, or "" for a thing with no rarity (coins, materials).
static func of(item: String) -> String:
	if Bag.is_boss(item):
		return "quest"
	if is_part(item):
		return str(OF_PART.get(SwingBuild.rarity(part_of(item)), "common"))
	if item == "active_blank" or item == "blank_stone":
		return "epic"
	if item == "passive_blank":
		return "rare"
	if Accessories.has(item):
		return "accessory"
	if Armour.has(item):
		return "common"
	return ""


## Its colour (no colour at all for a thing with no rarity).
static func ink(item: String) -> Color:
	return ink_of(of(item))


static func ink_of(rarity: String) -> Color:
	return INK[rarity] if INK.has(rarity) else Color(0, 0, 0, 0)


## What a thing is called, wherever it lies.
static func name_of(item: String) -> String:
	if item == "coins":
		return "Coins"
	if is_part(item):
		return str(SwingBuild.part_entry(part_of(item)).get("name", "A weapon part"))
	return Bag.name_of(item)


## One line about it.
static func text_of(item: String) -> String:
	if item == "coins":
		return "Spent at Pip's shop. They go straight into your purse."
	if is_part(item):
		# (Version 121: what it is and its numbers, short enough for the foot's two lines. SwingBuild.brief.)
		return SwingBuild.brief(part_of(item))
	return Bag.text_of(item)


## Its picture: a part's icon (SwordArt.icon), an accessory's, or the thing's own 24 by 24 icon (null: it has only the
## bag's 16 by 16 picture, which ItemArt draws by name).
static func icon(item: String) -> Texture2D:
	if is_part(item):
		return SwordArt.icon(part_of(item))
	if Accessories.has(item):
		return ItemArt.trinket(item)
	return ItemArt.icon(item)


## ON THE GROUND a thing is drawn SMALL (Darren, 10 December 2026, of version 120's first pictures: "Make loot a
## little smaller, accessories are huge"): its icon's drawn part made to fit GROUND_BOX, and never more than
## GROUND_MOST of its own size, so that an accessory is about the size of the player's head and the longest blade
## about half the player's height. (The numbers are Claude's.)
const GROUND_BOX := Vector2(30, 13)
const GROUND_MOST := 0.7
const GROUND_THING := Vector2(24, 20)      # ... and what is neither a trinket, a part nor armour, once it is painted (stone, a bar, a plant): as big as its old picture there was

static var _small := {}
static var _piece_glows := {}


## The small picture of a thing for the ground (null if it has no icon: the caller draws its ground picture by name).
## Made once for each thing and kept.
static func small(item: String) -> Texture2D:
	var key := part_of(item) if is_part(item) else item
	if _small.has(key):
		return _small[key]
	var got: Texture2D = null
	# (A part's is made from its picture lying across, not from its square icon: version 121.)
	var tex := SwordArt.lying(part_of(item)) if is_part(item) else icon(item)
	if tex != null:
		var img := tex.get_image()
		if img != null and not img.is_empty():
			var thing := ItemArt.painted(item) and not Accessories.has(item) and not Armour.has(item)
			got = ImageTexture.create_from_image(shrunk(img, GROUND_THING if thing else GROUND_BOX, GROUND_MOST))
	_small[key] = got
	return got


## A painted thing on its way through the air to whoever won it, as it lies on the ground, its middle at `at` (world units).
## Returns false, and draws nothing, for one whose picture is an old one still.
static func fly(ci: CanvasItem, item: String, at: Vector2) -> bool:
	var tex := small(item) if ItemArt.painted(item) else null
	if tex != null:
		ci.draw_texture(tex, (at - tex.get_size() * 0.5).floor())
	return tex != null


## A picture's drawn part made small enough for `box` (and at most `most` of its size) WITHOUT blurring it or dropping
## rows: each new pixel is there if half of what it covers is drawn on, and takes the colour that covers most of it;
## on the picture's edge the darkest colour wins if it covers a quarter, so the outline is kept. A picture that fits
## already is only cut to its drawn part.
static func shrunk(src: Image, box: Vector2, most := 1.0) -> Image:
	var used := src.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return src
	var img := src.get_region(used)
	img.convert(Image.FORMAT_RGBA8)
	var sw := img.get_width()
	var sh := img.get_height()
	var f := minf(most, minf(box.x / float(sw), box.y / float(sh)))
	if f >= 1.0:
		return img
	var tw := maxi(1, roundi(float(sw) * f))
	var th := maxi(1, roundi(float(sh) * f))
	var cover: Array = []                 # for each new pixel: {colour: how much of it that colour covers}
	var solid := PackedByteArray()
	solid.resize(tw * th)
	for oy in th:
		var y0 := float(oy) * float(sh) / float(th)
		var y1 := float(oy + 1) * float(sh) / float(th)
		for ox in tw:
			var x0 := float(ox) * float(sw) / float(tw)
			var x1 := float(ox + 1) * float(sw) / float(tw)
			var h := {}
			var all := 0.0
			var drawn := 0.0
			for sy in range(int(floor(y0)), mini(sh, int(ceil(y1)))):
				var wy := minf(y1, float(sy) + 1.0) - maxf(y0, float(sy))
				for sx in range(int(floor(x0)), mini(sw, int(ceil(x1)))):
					var w := (minf(x1, float(sx) + 1.0) - maxf(x0, float(sx))) * wy
					if w <= 0.0:
						continue
					all += w
					var c := img.get_pixel(sx, sy)
					if c.a >= 0.5:
						drawn += w
						var key := c.to_rgba32()
						h[key] = float(h.get(key, 0.0)) + w
			cover.append(h)
			solid[oy * tw + ox] = 1 if all > 0.0 and drawn / all >= 0.5 else 0
	var out := Image.create(tw, th, false, Image.FORMAT_RGBA8)
	for oy in th:
		for ox in tw:
			if solid[oy * tw + ox] == 0:
				continue
			var h: Dictionary = cover[oy * tw + ox]
			var best := 0
			var best_w := -1.0
			var dark := 0
			var dark_l := INF
			var drawn := 0.0
			for key in h:
				var w: float = h[key]
				drawn += w
				if w > best_w:
					best_w = w
					best = key
				var c := Color.hex(key)
				var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				if l < dark_l:
					dark_l = l
					dark = key
			var edge := false
			for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = ox + step.x
				var ny: int = oy + step.y
				if nx < 0 or ny < 0 or nx >= tw or ny >= th or solid[ny * tw + nx] == 0:
					edge = true
			if edge and dark != best and float(h[dark]) >= 0.25 * drawn:
				best = dark
			out.set_pixel(ox, oy, Color.hex(best))
	# (A thin edge, a rapier's point or a wisp of an epic's wind, can fall under half and leave an empty row or
	# column: the picture is cut to what is drawn, so that it stands on its foot. Version 121.)
	var kept := out.get_used_rect()
	if kept.size.x > 0 and kept.size.y > 0 and kept.size != out.get_size():
		out = out.get_region(kept)
	return out


## Draws a thing in the middle of `rect`, shrunk to fit if its picture is bigger (a blade's is long). One picture
## pixel is `px` of `ci`'s where it fits; a small picture may be drawn up to `most` times that, by whole steps (on the
## ground, where a grip's nine pixels would be lost).
static func draw_in(ci: CanvasItem, item: String, rect: Rect2, px := 1.0, tint := Color.WHITE, most := 1) -> void:
	var tex := icon(item)
	if tex == null:
		var name := "item_" + item
		var one := ItemArt.size(name)
		if one != Vector2.ZERO:
			var by := px
			for k in range(most, 1, -1):
				if one.x * px * float(k) <= rect.size.x and one.y * px * float(k) <= rect.size.y:
					by = px * float(k)
					break
			ItemArt.draw(ci, name, (rect.position + (rect.size - one * by) * 0.5).floor(), by, tint)
		return
	if is_part(item):
		# (Its rarity's soft glow in the slot, under the icon: version 121.)
		var g := SwordArt.slot_glow(of(item))
		if g != null:
			ci.draw_texture(g, (rect.get_center() - g.get_size() * 0.5).round(), Color(1, 1, 1, tint.a))
	var size := tex.get_size() * px
	for k in range(most, 1, -1):
		if size.x * float(k) <= rect.size.x and size.y * float(k) <= rect.size.y:
			size *= float(k)
			break
	var fit := minf(1.0, minf(rect.size.x / size.x, rect.size.y / size.y))
	size = (size * fit).round().max(Vector2.ONE)
	ci.draw_texture_rect(tex, Rect2((rect.position + (rect.size - size) * 0.5).floor(), size), false, tint)


## The soft glow under a thing's picture in a slot, its middle at `mid`: a rare, epic or legendary one's, or an accessory's
## own, stronger with each step of combining (accessories.gd `glow`). Nothing for anything else.
static func draw_glow(ci: CanvasItem, item: String, mid: Vector2, alpha := 1.0) -> void:
	var tex := Art.half("accessories/slot_glow.png") if Accessories.has(item) else SwordArt.slot_glow(of(item))
	if tex != null:
		var much := Accessories.glow(Accessories.grade(item)) if Accessories.has(item) else 1.0
		ci.draw_texture(tex, (mid - tex.get_size() * 0.5).round(), Color(1, 1, 1, alpha * much))


## The same light for an accessory lying in the satchel, one glow along every cell it fills (made once for each turn of it;
## 24 dots a cell).
static func piece_glow(id: String, rot: int) -> Texture2D:
	var key := "%s %d" % [id, posmod(rot, 4)]
	if _piece_glows.has(key):
		return _piece_glows[key]
	var one := Art.image("res://art/accessories/slot_glow.png")
	var n := one.get_width()
	var cells: Array = Accessories.cells(id, rot)
	var along: Array = []                   # the cells' middles, and points on the way from each to the next beside it
	var size := Vector2i.ZERO
	for c in cells:
		size = Vector2i(maxi(size.x, c.x + 1), maxi(size.y, c.y + 1))
		for to in [c, c + Vector2i.RIGHT, c + Vector2i.DOWN]:
			if to in cells:
				for q in 4:
					along.append((Vector2(c).lerp(Vector2(to), float(q) * 0.25) + Vector2(0.5, 0.5)) * float(n))
	var img := Image.create(size.x * n, size.y * n, false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var d := INF
			for p in along:
				d = minf(d, (p as Vector2).distance_squared_to(Vector2(float(x) + 0.5, float(y) + 0.5)))
			d = sqrt(d)
			if d < float(n) * 0.5:
				img.set_pixel(x, y, one.get_pixel(n / 2 + int(d), n / 2))
	var tex := ImageTexture.create_from_image(img)
	tex.set_size_override(img.get_size() / 2)
	_piece_glows[key] = tex
	return tex


## The edge of a slot that holds a thing with a rarity: a ring of a pixel in its colour, with a fainter one inside.
static func draw_edge(ci: CanvasItem, r: Rect2, item: String) -> void:
	var rarity := of(item)
	if rarity == "":
		return
	var col: Color = INK[rarity]
	_ring(ci, r.grow(-1.0), Color(col, 0.95))
	_ring(ci, r.grow(-2.0), Color(col, 0.3))


static func _ring(ci: CanvasItem, r: Rect2, col: Color) -> void:
	r = Rect2(r.position.floor(), r.size.floor())
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), col)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1.0, r.size.x, 1), col)
	ci.draw_rect(Rect2(r.position.x, r.position.y + 1.0, 1, r.size.y - 2.0), col)
	ci.draw_rect(Rect2(r.end.x - 1.0, r.position.y + 1.0, 1, r.size.y - 2.0), col)
