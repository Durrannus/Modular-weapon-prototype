extends RefCounted
## THE PICTURES OF WHAT A PLANT HAS TOUCHED (traces.gd): heather with its tips in the plant's colour, and a potion in the colour
## of what is mixed in it (Darren, 31 December 2026: "The potion bottles make the potions just the colour of what's mixed").
##
## The art thread's stand-ins: a potion's own bottle with a hole in it and its liquid in three greys (art/items/bottles.png), and
## the three colours of every mix (art/items/mix.json, worked out there). item_art.gd asks here for whatever has a "~" in it.

const Traces := preload("res://scripts/highlands/traces.gd")
const Art := preload("res://scripts/art.gd")

const BOTTLES := "items/bottles.png"
const GREYS := [80, 160, 240]            # the liquid's light, middle and dark

static var _made := {}                   # [potion, mix, size] -> its picture


## The 24 by 24 picture of a touched thing.
static func icon(id: String) -> Texture2D:
	if Traces.base(id) == Traces.HEATHER:
		return Art.texture("items/heather_%s_icon.png" % Traces.key(id))
	return bottle(Traces.base(id), Traces.key(id), 24)


## What item_art.gd `find` says of "item_<touched>" or "drop_<touched>": [the sheet, {box ...}] or [].
static func book(name: String) -> Array:
	var ground := name.begins_with("drop_")
	var id := name.substr(5)
	if Traces.base(id) == Traces.HEATHER:
		if not ground:
			var tex := icon(id)
			return [tex, {"box": [4, 0, 16, 16]}] if tex != null else []       # (its flowers, without the stems)
		var its: Dictionary = Art.json("items/heather_small.json").get("sprites", {}).get("drop_heather_" + Traces.key(id), {})
		return [Art.texture("items/heather_small.png"), its] if its.has("box") else []
	var tex := bottle(Traces.base(id), Traces.key(id), 12 if ground else 16)
	if tex == null:
		return []
	return [tex, {"box": [0, 0, 24, 12], "frames": 2, "frame": [12, 12], "foot": [6, 12]} if ground else {"box": [0, 0, 16, 16]}]


## A potion's bottle with this mix in it ("" plain), 24, 16 or 12 (two frames) dots big.
static func bottle(potion: String, mix: String, size: int) -> Texture2D:
	var like := [potion, mix, size]
	if _made.has(like):
		return _made[like]
	var its: Dictionary = Art.json("items/bottles.json").get("bottles", {}).get(potion, {})
	var cols: Array = Art.json("items/mix.json").get("mix", {}).get(potion, {}).get(mix, [])
	var sheet := Art.texture(BOTTLES)
	if its.is_empty() or cols.size() != 3 or sheet == null:
		return null
	var all := sheet.get_image()
	if all.is_compressed():
		all.decompress()
	all.convert(Image.FORMAT_RGBA8)
	var out := all.get_region(_rect(its["glass_%d" % size]))
	var liquid := all.get_region(_rect(its["liquid_%d" % size]))
	for y in liquid.get_height():
		for x in liquid.get_width():
			var c := liquid.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var n := 0
			while n < 2 and c.r8 > (int(GREYS[n]) + int(GREYS[n + 1])) / 2:
				n += 1
			out.set_pixel(x, y, Color(str(cols[n])))
	_made[like] = ImageTexture.create_from_image(out)
	return _made[like]


static func _rect(r: Array) -> Rect2i:
	return Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))


## The colours of a plant, as what it leaves on the ground shows them (art/farm/remembers.png): for its petals as they fall.
static var _petals := {}

static func petals(plant: String) -> Array:
	if _petals.has(plant):
		return _petals[plant]
	var its: Dictionary = Art.json("farm/remembers.json").get("pieces", {}).get("left_%s_dry_0" % plant, {})
	var sheet := Art.texture("farm/remembers.png")
	var out: Array = []
	if its.has("box") and sheet != null:
		var img := sheet.get_image()
		if img.is_compressed():
			img.decompress()
		img = img.get_region(_rect(its["box"]))
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.9:
					out.append(c)
	_petals[plant] = out
	return out
