extends Node
## The three test crafting stations by the cave mouth (version 86): a SMELTER, a WORKBENCH and an ANVIL.
##
## Darren, 24 November 2026 (the Items doc's newer decisions): "until the building system exists, a workbench, a smelter
## and an anvil stand ready in the base clearing next to the forge, with no story. The smelter turns tin and copper ore
## into bars (bronze later). The workbench makes wood, hide and heather parts. The anvil makes tin and copper armour and
## metal tools." His go, 29 November: "Let's add the animal drops and smelter etc". They are to be taken away again once
## players can make and place stations themselves.
##
## They stand on the land as the kit's things do (the Art builder's crafting-stations-v1: each sits in the ground with
## its mark and its shadow, rule 26), put there every time the land is opened, like the Snow's den mouth: no save holds
## them (`stamp`). Walk up to one and press E (A on a controller) and its screen opens (scripts/ui/station_screen.gd):
## what it makes, what each needs, and what you have. The rules are here: `why_not` and `make`.
##
## What each makes, and from what, is Claude's choice from the Weapon Parts doc and the Items doc:
##   smelter    a tin bar from 2 tin ore, a copper bar from 2 copper ore. It glows for a while after (smelter_lit).
##   workbench  the Hide Pack (a backpack: 30 slots) and the Hide Satchel (3 by 4); the weapon parts of wood, hide,
##              heather, gut and horn: the Wrapped Grip, the Wrapped Bow Grip, the Horn Bow Grip, the Gut String, the
##              Bound Haft and the Heather-Wrapped Shaft; and tin arrows, fletched with ptarmigan feathers.
##   anvil      tin and copper armour (helm, breastplate, leg plates; "mail" and "boots" until version 95) and tin and
##              copper pickaxes and axes.
## A part is made once: from then on it is yours at the forge, like a found one. A backpack, a satchel and a tool are
## made once too, and only when they are better than what you have. Bars and armour can be made again and again.
##
## The game stands still while a station's screen is open, and the player who opened it has it (as at Pip's shop).
## Nothing in here is random.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const StationScreen := preload("res://scripts/ui/station_screen.gd")
const UNIT := Art.PIXEL

const KINDS := ["smelter", "workbench", "anvil"]
const NAMES := {"smelter": "Smelter", "workbench": "Workbench", "anvil": "Anvil"}
const WHAT := {"smelter": "Ore into bars", "workbench": "Wood, hide, heather and gut", "anvil": "Bars into armour and tools"}
## Where each would stand, in tiles from the cave mouth's rock (its feet are at that tile's bottom edge): a small work
## yard beside the door. If the land is in the way there, the nearest good tile.
const WANT := {"smelter": Vector2i(-4, 2), "anvil": Vector2i(-4, 5), "workbench": Vector2i(4, 3)}
const APART := 3                 # tiles between two stations, at least
const KEEP := 4.0                # tiles from a chest and from Pip's camp, at least
const CLEAR := 40.0              # art pixels from any other thing standing on the land, at least
const REACH := 56.0              # how near (world units) a player stands to use one
static var LIT := 6.0            # seconds the smelter glows after a bar is made

## What each station makes, in the order its screen lists it. A recipe: key, what it gives ("item": that many in the
## inventory; "part": a weapon part, yours at the forge; "pack" and "satchel": that one, by its place in Bag.PACKS and
## Gear.SATCHELS; "tool": that make of that tool), and its id.
const RECIPES := {
	"smelter": [
		{"key": "tin_bar", "gives": "item", "id": "tin_bar", "n": 1},
		{"key": "copper_bar", "gives": "item", "id": "copper_bar", "n": 1},
	],
	"workbench": [
		{"key": "hide_pack", "gives": "pack", "id": "pack_hide", "level": 1},
		{"key": "hide_satchel", "gives": "satchel", "id": "satchel_hide", "level": 1},
		{"key": "wrapped_grip", "gives": "part", "id": "wrapped_grip"},
		{"key": "wrapped_bow_grip", "gives": "part", "id": "wrapped_bow_grip"},
		{"key": "horn_bow_grip", "gives": "part", "id": "horn_bow_grip"},
		{"key": "gut_string", "gives": "part", "id": "gut_string"},
		{"key": "bound_haft", "gives": "part", "id": "bound_haft"},
		{"key": "heather_shaft", "gives": "part", "id": "heather_shaft"},
		{"key": "tin_arrows", "gives": "part", "id": "tin_arrows"},
	],
	"anvil": [
		{"key": "tin_helm", "gives": "item", "id": "tin_helm", "n": 1},
		{"key": "tin_mail", "gives": "item", "id": "tin_mail", "n": 1},
		{"key": "tin_boots", "gives": "item", "id": "tin_boots", "n": 1},
		{"key": "copper_helm", "gives": "item", "id": "copper_helm", "n": 1},
		{"key": "copper_mail", "gives": "item", "id": "copper_mail", "n": 1},
		{"key": "copper_boots", "gives": "item", "id": "copper_boots", "n": 1},
		{"key": "tin_pickaxe", "gives": "tool", "id": "pickaxe", "make": "tin"},
		{"key": "tin_axe", "gives": "tool", "id": "axe", "make": "tin"},
		{"key": "copper_pickaxe", "gives": "tool", "id": "pickaxe", "make": "copper"},
		{"key": "copper_axe", "gives": "tool", "id": "axe", "make": "copper"},
	],
}
## What each recipe takes from the inventory (the lab has some of these: the page "Inventory").
static var NEEDS := {
	"tin_bar": {"tin_ore": 2}, "copper_bar": {"copper_ore": 2},
	"hide_pack": {"hide_small": 6, "gut": 2}, "hide_satchel": {"hide_large": 3, "gut": 2},
	"wrapped_grip": {"hide_small": 2, "wood": 1}, "wrapped_bow_grip": {"hide_small": 2, "wood": 1},
	"horn_bow_grip": {"goat_horn": 2, "hide_small": 1, "wood": 1}, "gut_string": {"gut": 2},
	"bound_haft": {"wood": 2, "hide_small": 2}, "heather_shaft": {"heather": 3, "wood": 2},
	"tin_arrows": {"tin_bar": 1, "feather": 2, "wood": 1},
	"tin_helm": {"tin_bar": 3}, "tin_mail": {"tin_bar": 5}, "tin_boots": {"tin_bar": 2},
	"copper_helm": {"copper_bar": 3}, "copper_mail": {"copper_bar": 5}, "copper_boots": {"copper_bar": 2},
	"tin_pickaxe": {"tin_bar": 2, "wood": 1}, "tin_axe": {"tin_bar": 2, "wood": 1},
	"copper_pickaxe": {"copper_bar": 2, "wood": 1}, "copper_axe": {"copper_bar": 2, "wood": 1},
}

var game                          # the Highlands scene (its interactables, `owned`, save_now)
var map: LandMap
var land                          # land_view.gd
var tools                         # tools.gd: the inventories, the tools
var gear                          # gear.gd: the satchels
var players: Array = []
var spots: Array = []             # [{kind, tile: Vector2i, foot: Vector2 (art pixels), thing: the map's entry}]
var screen                        # station_screen.gd
var clock := 0.0
var lit_until := -1.0             # the smelter glows until then


# --- On the land ---------------------------------------------------------------------------

## Puts the three stations on the land beside the cave mouth: as things of the map, so the land paints their marks and
## shadows and stands them like any other thing. `keep_clear` are tiles nothing may stand on (the chests). Returns
## where each went: [{kind, tile, foot, thing}]. Done every time the land is opened, after the plans: no save holds them.
static func stamp(m: LandMap, keep_clear: Array = []) -> Array:
	Painter.load_kit()
	var out: Array = []
	var taken: Array = []
	for kind in KINDS:
		if not Painter.things.has(kind):
			continue
		var tile := _place_for(m, kind, keep_clear, taken)
		if tile.x < 0:
			continue
		taken.append(tile)
		var t := {"n": kind, "x": tile.x * LandMap.TILE_PX + 8, "y": tile.y * LandMap.TILE_PX + 13, "f": false}
		m.things.append(t)
		out.append({"kind": kind, "tile": tile, "foot": Vector2(float(t["x"]), float(t["y"])), "thing": t})
	m.index()
	return out


## The tile a station of this kind stands on: the nearest to where it would like to be, with open ground under it and
## round it, clear of the cave's door, the chests and Pip's camp, the other stations and everything else standing there. (-1, -1) if
## there is none within eight tiles.
static func _place_for(m: LandMap, kind: String, keep_clear: Array, taken: Array) -> Vector2i:
	var want: Vector2i = m.mouth + (WANT[kind] as Vector2i)
	var best := Vector2i(-1, -1)
	var best_d := INF
	for dy in range(-8, 9):
		for dx in range(-8, 9):
			var t := want + Vector2i(dx, dy)
			var d := Vector2(dx, dy).length()
			if d >= best_d or not _fits(m, kind, t, keep_clear, taken):
				continue
			best = t
			best_d = d
	return best


static func _fits(m: LandMap, kind: String, t: Vector2i, keep_clear: Array, taken: Array) -> bool:
	var info: Dictionary = Painter.things[kind]
	var half := ceili(float(info["solid"][0]) / 32.0) + 1        # tiles each side of its foot that must be open
	# Open ground under it and a tile round it (to stand beside it), all of it the clearing's: no rock, no water.
	for y in range(t.y - 2, t.y + 2):
		for x in range(t.x - half, t.x + half + 1):
			if not m.walkable(x, y) or m.kind(x, y) == LandMap.WATER:
				return false
	# Not in front of the cave's door, or where the squad comes out.
	if absi(t.x - m.mouth.x) <= 2 and t.y - m.mouth.y <= 5:
		return false
	if Vector2(t).distance_to(m.spawn) < 3.0:
		return false
	for c in keep_clear:
		if c is Vector2i and Vector2(t - (c as Vector2i)).length() < KEEP:
			return false
	for o in taken:
		if absi(t.x - (o as Vector2i).x) < APART + half and absi(t.y - (o as Vector2i).y) < APART:
			return false
	var foot := Vector2(t.x * LandMap.TILE_PX + 8, t.y * LandMap.TILE_PX + 13)
	var span := LandMap.CHUNK * LandMap.TILE_PX
	var c0 := Vector2i(floori((foot.x - 64.0) / span), floori((foot.y - 64.0) / span))
	var c1 := Vector2i(floori((foot.x + 64.0) / span), floori((foot.y + 64.0) / span))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			for o in m.things_in(cx, cy) + m.plants_in(cx, cy):
				if foot.distance_to(Vector2(float(o["x"]), float(o["y"]))) < CLEAR + float(info["solid"][0]) * 0.5:
					return false
	return true


func _ready() -> void:
	screen = StationScreen.new()
	screen.stations = self
	add_child(screen)


## Each station can be used from where you stand beside it.
func setup(where: Array) -> void:
	spots = where
	if game == null or not ("interactables" in game):
		return
	for s in spots:
		var kind := str(s["kind"])
		var info: Dictionary = Painter.things[kind]
		var foot: Vector2 = s["foot"]
		game.interactables.append({"at": foot * UNIT - Vector2(0, 6), "radius": REACH, "lift": float(info["rect"][3]) * UNIT + 12.0,
			"text": "Use the " + str(NAMES[kind]).to_lower(), "can": func(_i): return not screen.is_open, "use": func(i): open(i, kind)})


func open(i: int, kind: String) -> void:
	screen.open(i, kind)


func _process(delta: float) -> void:
	clock += delta
	# The smelter's picture: lit while it works (its foot, mark and shadow are the same either way).
	for s in spots:
		if str(s["kind"]) != "smelter" or land == null:
			continue
		var sprite: Sprite2D = land.sprite_of(s["thing"])
		if sprite == null or not Painter.things.has("smelter_lit"):
			continue
		var want: String = "smelter_lit" if working() else "smelter"
		if str(sprite.get_meta("shown", "smelter")) != want:
			sprite.texture = land.thing_texture(want)
			sprite.set_meta("shown", want)


## Is the smelter glowing (a bar was made in the last LIT seconds)?
func working() -> bool:
	return clock < lit_until


func spot_of(kind: String) -> Dictionary:
	for s in spots:
		if str(s["kind"]) == kind:
			return s
	return {}


# --- The rules -----------------------------------------------------------------------------

static func recipe(key: String) -> Dictionary:
	for kind in RECIPES:
		for r in RECIPES[kind]:
			if str(r["key"]) == key:
				return r
	return {}


static func needs_of(key: String) -> Dictionary:
	return NEEDS.get(key, {})


## The table of weapon parts a part is in: [the place it takes, the weapon], or [] if it is not a part.
static func part_place(id: String) -> Array:
	for pair in [[SwingBuild.GRIPS, "grip", "sword"], [SwingBuild.BOW_GRIPS, "grip", "bow"], [SwingBuild.STRINGS, "string", "bow"],
			[SwingBuild.ARROWS, "arrows", "bow"], [SwingBuild.HAFTS, "haft", "hammer"], [SwingBuild.SHAFTS, "shaft", "staff"]]:
		if (pair[0] as Dictionary).has(id):
			return [pair[1], pair[2]]
	return []


static func part_info(id: String) -> Dictionary:
	for table in [SwingBuild.GRIPS, SwingBuild.BOW_GRIPS, SwingBuild.STRINGS, SwingBuild.ARROWS, SwingBuild.HAFTS, SwingBuild.SHAFTS]:
		if (table as Dictionary).has(id):
			return table[id]
	return {}


## Where a part's small picture is (its forge tray icon).
static func part_icon(id: String) -> Texture2D:
	var dirs := {"grip:sword": "grips", "grip:bow": "bow/grips", "string:bow": "bow/strings", "arrows:bow": "bow/arrows",
		"haft:hammer": "hammer/hafts", "shaft:staff": "staff/shafts"}
	var place := part_place(id)
	if place.is_empty():
		return null
	return Art.texture("swing/%s/%s_icon.png" % [dirs["%s:%s" % [place[0], place[1]]], id])


## What a recipe makes is called.
func name_of(key: String) -> String:
	var r := recipe(key)
	match str(r.get("gives", "")):
		"part":
			return str(part_info(str(r["id"])).get("name", key))
		"pack":
			return str(Bag.PACKS[int(r["level"])]["name"])
		"satchel":
			return str(gear.SATCHELS[int(r["level"])]["name"]) if gear != null else "Hide Satchel"
		"tool":
			return "%s %s" % [str(r["make"]).capitalize(), str(r["id"])]
	return Bag.name_of(str(r.get("id", key)))


## One line about what a recipe makes.
func text_of(key: String) -> String:
	var r := recipe(key)
	var id := str(r.get("id", ""))
	match str(r.get("gives", "")):
		"part":
			var place := part_place(id)
			return "A %s %s. %s Yours at the forge from now on." % [place[1], place[0], str(part_info(id).get("desc", ""))]
		"pack":
			var rows := int(Bag.PACKS[int(r["level"])]["rows"])
			return "A backpack: your inventory grows to %d slots." % (Bag.SLOTS + Bag.COLS * rows)
		"satchel":
			var size: Array = gear.SATCHELS[int(r["level"])]["size"] if gear != null else [3, 4]
			return "A bigger Accessory Satchel: %d by %d." % [int(size[0]), int(size[1])]
		"tool":
			return "Each blow is worth %s of a basic one. It takes your old %s's place." % [_times(float(tools.POWER.get(str(r["make"]), 1.0))) if tools != null else "more", id]
	if Armour.has(id):
		return "%s Defence %d." % [Armour.text_of(id), Armour.defence_of(id)]
	return Bag.text_of(id)


static func _times(x: float) -> String:
	return ("%.2f" % x).rstrip("0").rstrip(".")


## Does player i have what a recipe makes already, so that making it would do nothing?
func has_it(i: int, key: String) -> bool:
	var r := recipe(key)
	var id := str(r.get("id", ""))
	match str(r.get("gives", "")):
		"part":
			if game == null or not ("owned" in game) or i >= (game.owned as Array).size():
				return false
			return not (game.owned[i] is Array) or id in game.owned[i]
		"pack":
			return tools != null and int(tools.bag_of(i).pack) >= int(r["level"])
		"satchel":
			return gear != null and int(gear.kits[i].satchel) >= int(r["level"])
		"tool":
			if tools == null:
				return false
			var now: String = tools.make_of(i, id)
			return now != "" and float(tools.POWER.get(now, 1.0)) >= float(tools.POWER.get(str(r["make"]), 1.0))
	return false


## Why player i cannot make it now ("" if they can).
func why_not(i: int, key: String) -> String:
	var r := recipe(key)
	if r.is_empty() or tools == null:
		return "That cannot be made here."
	if has_it(i, key):
		if str(r["gives"]) == "part" and not (game.owned[i] is Array):
			return "This character can use every part already."
		return "You have a better one already." if str(r["gives"]) == "tool" else "You have it already."
	var bag: Bag = tools.bag_of(i)
	var needs := needs_of(key)
	for item in needs:
		if bag.count(str(item)) < int(needs[item]):
			return "You need %d %s (you have %d)." % [int(needs[item]), Bag.name_of(str(item)).to_lower(), bag.count(str(item))]
	if str(r["gives"]) == "item":
		# Room for it once what it takes has come out.
		var after := Bag.new()
		after.pack = bag.pack
		after.set_data(bag.data())
		for item in needs:
			after.take(str(item), int(needs[item]))
		if after.room(str(r["id"])) < int(r.get("n", 1)):
			return "There is no room in your inventory."
	return ""


## Player i makes one: what it takes comes out of their inventory and what it makes is theirs. "" if it was made,
## otherwise why not (and nothing changes).
func make(i: int, key: String) -> String:
	var why := why_not(i, key)
	if why != "":
		return why
	var r := recipe(key)
	var bag: Bag = tools.bag_of(i)
	var needs := needs_of(key)
	for item in needs:
		bag.take(str(item), int(needs[item]))
	var id := str(r["id"])
	match str(r["gives"]):
		"item":
			bag.add(id, int(r.get("n", 1)))
		"part":
			(game.owned[i] as Array).append(id)
		"pack":
			bag.pack = maxi(int(bag.pack), int(r["level"]))
		"satchel":
			gear.kits[i].satchel = maxi(int(gear.kits[i].satchel), int(r["level"]))
			gear.settle(i)
			gear.refresh(i)
		"tool":
			tools.give_tool(i, id, str(r["make"]))
	if spot_of(_station_of(key)).get("kind", "") == "smelter":
		lit_until = clock + float(LIT)
	return ""


static func _station_of(key: String) -> String:
	for kind in RECIPES:
		for r in RECIPES[kind]:
			if str(r["key"]) == key:
				return kind
	return ""
