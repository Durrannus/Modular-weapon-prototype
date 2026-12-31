extends RefCounted
## Paints a piece of Highlands land as one picture, from the kit the art thread's
## own drawing code was cut into (art/highlands/, made by tools/highlands_kit/bake.py).
##
## The art draws every ground pixel as a material and a step on that material's
## ramp, and a shadow is the same material two steps darker. To keep that here,
## two pictures of the ground are laid out side by side, one lit and one in
## shadow; a mask says where shadow falls; and the rock goes on last.
##
## A picture covers one chunk of 16 x 16 tiles (256 art pixels). Everything is
## chosen from the tile's own place on the map, so two chunks always meet without
## a seam and the same map always paints the same. Painting touches nothing but
## its own pictures, so the view runs it on other threads.
##
## tools/highlands_kit/compose_check.py does the same thing in Python beside the
## art thread's own drawing, for comparing by eye.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const Art := preload("res://scripts/art.gd")
const Veins := preload("res://scripts/highlands/veins.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const LandGrow := preload("res://scripts/highlands/land_grow.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Painted := preload("res://scripts/highlands/painted_land.gd")
const Helper := preload("res://scripts/highlands/land_helper.gd")

## Version 115 (Darren 4 Dec: "Add these into game"; the 40 px world, 3 Dec 23:09Z): the land is painted at 40 art
## pixels a tile from the kit baked at that size (tools/highlands_kit/bake.py --tile 40, the look Darren approved in
## art/highlands-ground-32/40px/). The map itself still counts 16 of its own pixels a tile (LandMap.TILE_PX): where a
## thing, a lamp, a decal or a seam is on the map is in those, and is K times that in the picture.
const T := 40                  # one tile, in art pixels
const MT := LandMap.TILE_PX    # one tile, in the map's own pixels (16)
const UP := 2.5                # art pixels to one of the map's (K in the Art builder's code)
const CH := LandMap.CHUNK
const PX := CH * T             # a chunk's picture is 640 pixels a side
const PAD := 2                 # tiles looked at past the chunk's edge
const KW := CH + PAD * 2
const COLS := 32               # pieces per row of a sheet
const GM := 10                 # how far a ground piece reaches past its tile (the 16 px kit's 4, times K)
const GW := T + GM * 2
const RM_L := 10               # and a rock piece: left, top (the far sides hold its shadow): 4, 6, 12 times K
const RM_T := 15
const RW := RM_L + T + 30
const RH := RM_T + T + 30
const KIT := "res://art/highlands/"
const AROUND := [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]   # N NE E SE S SW W NW

const GRASS := LandMap.GRASS
const SCRUB := LandMap.SCRUB
const HEATH := LandMap.HEATH
const PATH := LandMap.PATH
const YARD := LandMap.YARD
const WATER := LandMap.WATER
const ROCK := LandMap.ROCK
const TIN := LandMap.TIN
const COPPER := LandMap.COPPER
const FLOOR := LandMap.FLOOR
const SCREE := LandMap.SCREE

## Tufts, from the art's own patterns (hl3.py): L two steps lighter than the
## ground they stand on, l one, d one darker.
const TUFTS := [["l.L", ".l.", ".dd"], ["L.", "ld"], ["l.", ".d"]]
const LONG := [["..L...l..", "l.l.L.l.l", ".llLlllL.", "..lllll..", "...dddddd"], ["l..L..l", ".lllLl.", ".lllll.", "..ddddd"]]
## Lamplight, warm (hl3.py, "image"): four levels, none to the brightest. Hard rings with a hatched edge before version
## 78; now the pool fades in LandLight's fine dithered steps (`pool`), each between two of these levels.
const LAMP_GAIN := [1.0, 1.32, 1.7, 2.15]
const LAMP_WARM := [Vector3(1, 1, 1), Vector3(1.10, 0.98, 0.84), Vector3(1.18, 0.98, 0.76), Vector3(1.26, 1.0, 0.72)]
const LAMP_ADD := [Vector3(0, 0, 0), Vector3(10, 4, 0), Vector3(22, 9, 0), Vector3(34, 16, 2)]

static var ready := false
static var kit := {}
static var things := {}            # name -> {rect, foot, shadow, shadow_at, solid, frames, ...}: in the map's own pixels, as
                                   # the world and the game's rules read them (the 16 px kit's numbers)
static var art := {}               # name -> the same, in this kit's art pixels: what the land and the view draw (version 115)
static var snow_art := {}
static var painted_snow := {}   # (version 129, batch 3) a painted thing's snowy picture: as `art`, from the "<piece>_snow" piece
static var boxes := {}             # heather and scrub bushes: name -> Rect2i of the bush itself, from its foot
static var sheets := {}            # file name without ".png" -> Image
static var variants := 4
static var grass: Array = []       # the grass ramp, dark to light
static var grass32: Array = []
static var floor_lit := Color()
static var floor_shade := Color()
static var flowers: Array = []     # [[lit, in shadow], ...]: pale, pink, yellow
static var tuft_lit: Image
static var tuft_shade: Image
static var tuft_size: Array = []   # per pattern: Vector2i
static var vein_cols := {}         # ore veins: "tin", "copper", "verd", "face", "cap" -> that ramp's colours, step 0 upward
## The snow kit (version 62, art/highlands/snow/): the same pieces with snow lying in them, for round the Hound Den.
## A rockslide's rock and the rubble round its foot (version 76, the Art builder's ground-fx-v1): see `_slides`.
static var slide_rock: Image       # 4 jumbles of boulders, 24 by 24, the tile at 4..19
static var slide_skirt: Image      # 24 by 24 cells: a row for each side the slid rock is on (n e s w), 3 edges and a corner

static var snow_ready := false
static var snow_things := {}       # as `things`, from the snow kit's sheet ("snow/things")
static var snow_cols: Array = []   # the snow's ramp, dark to light
static var snow32 := {}            # a snow colour (rgba32) -> its step on the ramp
static var snow_lit: Image         # plain snowy ground, a tileable 64 x 64 patch (the Art builder's snow_ground.png)
static var snow_shade: Image       # and the same in shadow, two steps darker


## Each painted tree's own stump (version 138: the art thread's approved felling), things of their own on the land
## (tools.gd `stump_of`). In the old look they are the old stump's picture.
const OWN_STUMPS := ["stump_pine", "stump_pine_b", "stump_rowan"]
## The Fault's crystals on its own ground, that stop you as a barrel does.
const SHARDS := ["shard_2", "shard_3"]
## The stones with the map's symbols cut into them (version 168: world_gen.gd `_signs`): a sheet of their own, and in all else,
## what stops you, foot, shadow, the approved standing stone they are cut from (tools/new_art/make_signstones.py; stand-ins).
const SIGNSTONES := "highlands/painted/signstones.json"
const SIGNSTONE := "signstone_"
## The crafting stations made better, and all of them in the snow (tools/new_art/cut_stations.py; stand-ins): a sheet of their own.
## In all else, foot, shadow, trodden ground, each is the station it was made from.
const STATIONS := "highlands/painted/stations2.json"
const STEP := "_2"
const TUB := {"solid": [24, 5], "solid_x": 5.0}      # (the better anvil's quenching tub, right of it, stops you too)


## The things that have a painted picture and none of the kit's: to the kit they are what they are most like.
static func _painted_only() -> void:
	var stones: Array = Art.json(SIGNSTONES).keys().filter(func(n): return not str(n).ends_with(Painted.SNOWY))
	for pair in [["barrel", SHARDS], ["stone_0", stones], ["pine_stump", OWN_STUMPS]]:
		if things.has(pair[0]):
			for one in pair[1]:
				things[one] = (things[pair[0]] as Dictionary).duplicate(true)


## A carved stone's own pictures, in place of the plain one's.
static func _carve() -> void:
	var sheet: Image = Art.image("res://art/highlands/painted/signstones.png")
	if sheet == null:
		return
	sheets["signstones"] = _rgba(sheet)
	var book: Dictionary = Art.json(SIGNSTONES)
	for name in things:
		if book.has(name) and art[name].has("piece"):
			art[name].merge({"rect": book[name], "sheet": "signstones"}, true)
			painted_snow[name].merge({"rect": book[name + Painted.SNOWY], "sheet": "signstones"}, true)


static func _better_stations() -> void:
	for name in Art.json(STATIONS):
		var plain := str(name).trim_suffix(STEP)
		if str(name).ends_with(STEP) and things.has(plain):
			things[name] = (things[plain] as Dictionary).duplicate(true)
			if plain == "anvil":
				things[name].merge(TUB, true)


## The better stations' own pictures, and every station's snowy one.
static func _stations() -> void:
	var sheet: Image = Art.image("res://art/highlands/painted/stations2.png")
	if sheet == null:
		return
	sheets["stations2"] = _rgba(sheet)
	var book: Dictionary = Art.json(STATIONS)
	for name in book:
		var its := str(name).trim_suffix(Painted.SNOWY)
		if not art.has(its) or not art[its].has("piece"):
			continue
		var foot: Array = book[name]["foot"]
		var pic := {"rect": book[name]["rect"], "foot": foot, "foot_at": foot, "foot_w": 1, "sheet": "stations2", "piece": art[its]["piece"]}
		if str(name).ends_with(Painted.SNOWY):
			painted_snow[its] = pic
		else:
			art[its] = pic


static func load_kit() -> void:
	if ready:
		return
	kit = Art.json("highlands/kit.json")
	things = kit.get("things", {})
	# What a felled pine leaves (scripts/highlands/tools.gd). Its picture is on the tool art's sheet, not the kit's
	# ("sheet": "tools"); its shadow and what stops you are the kit stump's, which is the same size at the root.
	var stump_box: Array = Art.json("tools/tools.json").get("sprites", {}).get("pine_stump", {}).get("box", [])
	if stump_box.size() == 4:
		var old: Dictionary = things.get("stump", {})
		var stump := {"rect": stump_box, "foot": [6, 10], "solid": old.get("solid", [6, 3]), "sheet": "tools"}
		sheets["tools"] = up(Art.image("tools/tools.png"))     # (the tool art is drawn at 16 px: a stand-in at 40)
		if old.has("shadow"):
			stump["shadow"] = old["shadow"]
			stump["shadow_at"] = old["shadow_at"]
		things["pine_stump"] = stump
	_painted_only()
	variants = int(kit.get("variants", 4))
	for group in kit.get("sheets", {}).values():
		for file in group:
			sheets[str(file).get_basename()] = _rgba(Art.image(KIT + str(file)))
	# The things that stand on the land are still the 16 px kit's (version 115): their numbers are the map's (the world
	# and the game's rules read them) and their pictures are drawn at 40 px from the same sheet, each pixel K of ours,
	# until they are drawn again at the new size (a stand-in, listed for Darren).
	sheets["things"] = _rgba(Art.image(KIT + "things.png"))
	sheets["art_things"] = up(sheets["things"])
	# What each thing leaves in the ground under it (version 65: land_grow.gd); numbers, not colours.
	var marks_art: Image = Art.image(KIT + "marks.png")
	if marks_art != null:
		sheets["marks"] = up(marks_art)
	LandGrow.setup(kit)
	# The three test crafting stations by the cave mouth (version 86: the Art builder's crafting-stations-v1), kit things
	# on a sheet of their own beside the kit's: their pictures and shadows on "stations", their marks on
	# "stations_marks" (in marks.png's numbers). The view stands them from it, the shadows and the marks come from it.
	var station_art: Image = Art.image(KIT + "stations.png")
	var station_marks: Image = Art.image(KIT + "stations_marks.png")
	if station_art != null and station_marks != null:
		sheets["stations"] = up(station_art)
		sheets["stations_marks"] = up(station_marks)
		LandGrow.extra_marks["stations_marks"] = sheets["stations_marks"]
		var book: Dictionary = Art.json("highlands/stations.json").get("things", {})
		for name in book:
			var info: Dictionary = (book[name] as Dictionary).duplicate(true)
			info["sheet"] = "stations"
			info["shadow_sheet"] = "stations"
			info["marks_sheet"] = "stations_marks"
			things[name] = info
		_better_stations()
	# What a gathered heather bush or flower leaves in the ground (version 84: the Art builder's gatherables-v1, drawn
	# into the ground like the plants; one sheet for the moor and the snow, whose heather is the same picture).
	var cut_art: Image = Art.image(KIT + "gathered.png")
	if cut_art != null:
		var cuts: Dictionary = Art.json("highlands/gathered.json").get("things", {})
		LandGrow.cut_things = {}
		for name in cuts:
			LandGrow.cut_things[name] = _art_of(cuts[name])
		LandGrow.cut_sheet = up(cut_art)
	# (The Scrapyard's floors were painted in here until version 121. Since version 122 its rooms are one painted
	# picture laid over the land by yard.gd, and nothing is painted into its dug floor.)
	# How big each heather and scrub bush really is (its picture has room round it), for standing them apart.
	for name in things:
		if not (str(name).begins_with("heath_") or str(name).begins_with("scrub_")) or str(name).ends_with("~"):
			continue
		var r: Array = things[name]["rect"]
		var foot: Array = things[name]["foot"]
		var used: Rect2i = (sheets["things"] as Image).get_region(Rect2i(r[0], r[1], r[2], r[3])).get_used_rect()
		boxes[name] = Rect2i(used.position.x - int(foot[0]), used.position.y - int(foot[1]), used.size.x, used.size.y)
	var pal: Dictionary = kit.get("palette", {})
	for h in pal.get("grass", []):
		grass.append(Color(str(h)))
		grass32.append(Color(str(h)).to_rgba32())
	floor_lit = Color(str(pal["floor"][1]))
	# Dug floor in shadow is one step darker and never the black of the undug rock's top (the art's rule of 22 November:
	# a tunnel one tile wide must show its floor and whoever stands in it). Its plain fill is step 1 already.
	floor_shade = Color(str(pal["floor"][1]))
	flowers = [[Color(str(pal["flag"][5])), Color(str(pal["flag"][3]))], [Color(str(pal["heath"][3])), Color(str(pal["heath"][1]))], [Color(str(pal["gold"][2])), Color(str(pal["gold"][0]))]]
	for name in kit.get("vein", {}):
		var ramp: Array = []
		for h in kit["vein"][name]:
			ramp.append(Color(str(h)))
		vein_cols[name] = ramp
	var slid: Image = Art.image(KIT + "slide_rock.png")
	slide_rock = up(slid) if slid != null else null
	var skirt: Image = Art.image(KIT + "slide_skirt.png")
	slide_skirt = up(skirt) if skirt != null else null
	_load_snow()
	for name in things:
		art[name] = _art_of(things[name])
	# The PixelLab objects (version 115, tools/new_art/cut_objects.py), set into the ground by the Art builder's seating
	# code: they take the place of the old kit's cairns, standing stones and boulders, drawn at 40 px as they are, with
	# their own shadows and marks. They stop you as wide as their base (in the map's pixels, as the rest of `things`).
	var obj_art: Image = Art.image(KIT + "objects.png")
	var obj_marks: Image = Art.image(KIT + "objects_marks.png")
	if obj_art != null and obj_marks != null:
		sheets["objects"] = _rgba(obj_art)
		sheets["objects_marks"] = _rgba(obj_marks)
		LandGrow.extra_marks["objects_marks"] = sheets["objects_marks"]
		var book: Dictionary = Art.json("highlands/objects.json")
		for name in book:
			if not things.has(name):
				continue
			var e: Dictionary = (book[name] as Dictionary).duplicate(true)
			e["sheet"] = "objects"
			e["shadow_sheet"] = "objects"
			e["marks_sheet"] = "objects_marks"
			e["foot_w"] = 1                 # (its foot is one of its own pixels, not a 16 px one made big)
			art[name] = e
			if e.has("solid_w") and things[name].has("solid"):
				things[name]["solid"] = [int(e["solid_w"]), int(things[name]["solid"][1])]
	# THE PAINTED HIGHLANDS (version 128, painted_land.gd): the land is painted from the art thread's pieces, and the
	# crisp objects stand in for the pines and rowans (one pine, until more trees are painted), the boulders and the
	# three stations (the lit smelter too: only the cold one is painted). Their feet are where what touches the ground
	# is ("stands_x"); what stops you stays the game's own; their shadow is an oval of the ground the painter draws.
	Painted.load_art()
	if Painted.ready:
		sheets["painted_objects"] = Painted.objects
		if Painted.feet != null:
			sheets["painted_feet"] = Painted.feet       # (version 129: the grass, or the snow, over a standing piece's foot)
		for name in things.keys():
			var pc := _piece_for(str(name))
			if pc == "":
				continue
			var p: Dictionary = Painted.pieces[pc]
			Painted.piece_of[name] = pc
			if not things[name].has("rect") or Painted.VARIED.has(pc):
				Painted.painted_in[name] = true          # (version 129: a low plant with no picture of its own: painted into the ground)
			var f := [int(p["stands_x"]), int(p["foot"][1])]
			art[name] = {"rect": p["rect"], "foot": f, "foot_at": f, "foot_w": 1, "sheet": "painted_objects", "piece": pc}
			if Painted.pieces.has(pc + Painted.SNOWY):
				painted_snow[name] = {"rect": Painted.pieces[pc + Painted.SNOWY]["rect"], "foot": f, "foot_at": f, "foot_w": 1,
						"sheet": "painted_objects", "piece": pc}
			if pc in Painted.STONES and things[name].has("solid"):
				# (batch 3: the crisp cairns and standing stones stop you a quarter of their picture's width, as the
				# 4 December ones did)
				things[name]["solid"] = [roundi(float(p["rect"][2]) * 0.25), int(things[name]["solid"][1])]
		_carve()
		_stations()
		# The Hound Den's mouth (version 142; Darren, 22 December: "hound cave entrance old art"): the art thread's narrow
		# mouth, half buried in its own drift. Only the snow kit has a "den" and it always stands in the snow, so its
		# painted picture goes straight into that kit's: what stops you is as wide as the drift under the arch.
		if snow_things.has("den") and Painted.pieces.has("den_mouth_narrow"):
			var dp: Dictionary = Painted.pieces["den_mouth_narrow"]
			var df := [int(dp["stands_x"]), int(dp["foot"][1])]
			snow_art["den"] = {"rect": dp["rect"], "foot": df, "foot_at": df, "foot_w": 1, "sheet": "painted_objects",
					"piece": "den_mouth_narrow"}
			snow_things["den"]["solid"] = [30, 10]
	# The tufts, drawn once for each grass they can stand on (a hollow, plain, a rise). At 40 px each is twice as tall
	# and wide with its blades still 1 px, spaced (the Art builder's up_pat, patch32.py).
	var pats: Array = []
	for pat in TUFTS + LONG:
		pats.append(up_pat(pat, TUFT_K))
	tuft_lit = Image.create(pats.size() * TUFT_W, TUFT_H * 3, false, Image.FORMAT_RGBA8)
	tuft_shade = Image.create(pats.size() * TUFT_W, TUFT_H * 3, false, Image.FORMAT_RGBA8)
	for p in pats.size():
		var pat: Array = pats[p]
		tuft_size.append(Vector2i(str(pat[0]).length(), pat.size()))
		for b in 3:
			for j in pat.size():
				for i in str(pat[j]).length():
					var ch := str(pat[j])[i]
					if ch == ".":
						continue
					var step := clampi(b + 2 + (2 if ch == "L" else (1 if ch == "l" else -1)), 0, 5)
					tuft_lit.set_pixel(p * TUFT_W + i, b * TUFT_H + j, grass[step])
					tuft_shade.set_pixel(p * TUFT_W + i, b * TUFT_H + j, grass[maxi(step - 2, 0)])
	ready = true


## Which crisp piece of the painted Highlands (version 128) a thing of the map is drawn as, or "".
static func _piece_for(name: String) -> String:
	if name.ends_with("~"):
		return ""
	if name.ends_with(STEP) and Art.json(STATIONS).has(name):
		return name.trim_suffix(STEP)
	# Version 129 (the art thread's batch 2): two pines, the rowan, the stump, bracken, gorse (and juniper: Claude's
	# choice, there is no juniper picture), reeds, cotton grass and the cave mouth.
	var n := int(name.get_slice("_", name.get_slice_count("_") - 1)) if name.contains("_") else 0
	var b2 := Painted.pieces.has("rowan")
	if name == "pine_stump":
		return "stump" if b2 else ""     # (what a felled pine leaves: version 128 wrongly drew it as the pine)
	if name in OWN_STUMPS:
		return name if Painted.pieces.has(name) else ("stump" if b2 else "")     # (version 138: each tree's own)
	if name == "lantern":
		# Version 138 (Darren, 21 December: "First lantern is good"): lantern post A, at the tunnels' and the quarry's lamps.
		return "lantern" if Painted.pieces.has("lantern") else ""
	if name.begins_with("pine_"):
		return "pine_b" if b2 and n % 2 == 1 else "pine"
	if name.begins_with("rowan_"):
		return "rowan" if b2 else "pine"
	if b2:
		if name == "stump" or name == "cave_mouth":
			return name
		if name.begins_with("bracken_"):
			return "bracken_b" if n % 2 == 1 else "bracken_a"
		if name.begins_with("gorse_") or name.begins_with("juniper_"):
			return "gorse"
		if name.begins_with("reeds_"):
			return ["reeds_a", "reeds_b", "reeds_c", "reeds_d"][n % 4]
		if name.begins_with("cotton_"):
			return "cotton_grass_b" if n % 2 == 1 else "cotton_grass_a"
	if name.begins_with("boulder_"):
		# Version 129 (Darren 17 December: "Need another type of boulder or two"): the boulders' types in turn.
		var types: Array = Painted.BOULDERS.filter(func(t): return Painted.pieces.has(t))
		return str(types[n % types.size()]) if not types.is_empty() else "boulder"
	if name == "smelter_lit" and Painted.pieces.has("smelter_lit"):
		return "smelter_lit"           # (batch 3: fire in its mouth)
	if name == "smelter" or name == "smelter_lit":
		return "smelter"
	# Batch 3 (Darren: "Do all but animals", "Yes"): the crisp cairns and standing stones.
	if name in ["cairn_0", "cairn_1", "stone_0", "stone_1"] and Painted.pieces.has("cairn_a"):
		return {"cairn_0": "cairn_a", "cairn_1": "cairn_b", "stone_0": "stone_a", "stone_1": "stone_b"}[name]
	if name == "anvil" or name == "workbench":
		return name
	# The moor's last old pictures (the places builder, 23 December: tools/new_art/make_moor.py): fallen stone and bones
	# (Painted.VARIED: which of three, by where it lies), the goblins' barrel, the scrap heaps and the keepers' post.
	if name in ["rubble", "bones"] and Painted.pieces.has(name + "_a"):
		return name + "_a"
	if name in SHARDS:
		return name if Painted.pieces.has(name) else "rubble_a"
	if name.begins_with(SIGNSTONE):
		return "stone_a" if Painted.pieces.has("stone_a") else ""
	if name in ["barrel", "post"] and Painted.pieces.has(name):
		return name
	if name in ["heap_0", "heap_1", "heap_2"] and Painted.pieces.has("scrap_a"):
		return "scrap_" + "abc"[n]
	return ""


const TUFT_K := 2              # how much bigger a tuft is at 40 px (the Art builder's KI(): 2.5, as a count)
const TUFT_W := 20             # each tuft's cell in its picture
const TUFT_H := 10


## A tuft's rows k times as tall and wide: blades stay 1 px, spaced k apart; the shade row ("d") is filled across
## (the Art builder's up_pat, art/highlands-ground-32/code/patch32.py).
static func up_pat(pat: Array, k: int) -> Array:
	var out: Array = []
	for row in pat:
		var r := str(row)
		var shade_only := true
		for ch in r:
			if ch != "." and ch != "d":
				shade_only = false
		if shade_only:
			var o := ""
			for ch in r:
				o += ch.repeat(k)
			out.append(o)
		else:
			var o := ""
			for ch in r:
				o += ch + ".".repeat(k - 1)
			for i in k:
				out.append(o)
	return out


## A picture of the 16 px kit at this kit's size: each of its pixels K of ours, by nearest (so its colours, and a mark
## sheet's numbers, stay what they were). The stand-in for what is not drawn at 40 px yet (version 115).
static func up(img: Image) -> Image:
	if img == null:
		return null
	img = _rgba(img)
	var w := ceili(img.get_width() / 2.0) * 2       # (even, so it grows by exactly K)
	var h := ceili(img.get_height() / 2.0) * 2
	var src := img.duplicate() as Image
	if w != img.get_width() or h != img.get_height():
		src = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		src.blit_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), Vector2i.ZERO)
	src.resize(int(w * UP), int(h * UP), Image.INTERPOLATE_NEAREST)
	return src


## Where the 16 px kit's pixel edge v falls in a picture `up` made (Godot's nearest puts our pixel i on its i / K).
static func up_n(v: float) -> int:
	return ceili(v * UP - 0.0001)


## A rect [x, y, w, h] of the 16 px kit, in a picture `up` made.
static func up_rect(r: Array) -> Array:
	var x0 := up_n(float(r[0]))
	var y0 := up_n(float(r[1]))
	return [x0, y0, up_n(float(r[0]) + float(r[2])) - x0, up_n(float(r[1]) + float(r[3])) - y0]


## An offset in the map's (and the 16 px kit's) pixels, in ours.
static func up_off(a: Array) -> Array:
	return [roundi(float(a[0]) * UP), roundi(float(a[1]) * UP)]


## What the kit says of a thing (rect, foot, shadow, mark, at, frames), in this kit's art pixels: for drawing it from a
## sheet `up` made. Its foot is the middle of its foot pixel there.
static func _art_of(info: Dictionary) -> Dictionary:
	var a := info.duplicate(true)
	if info.has("rect"):
		var r: Array = info["rect"]
		var ur := up_rect(r)
		a["rect"] = ur
		if info.has("foot"):
			var f: Array = info["foot"]
			a["foot"] = [floori((float(r[0]) + float(f[0]) + 0.5) * UP) - int(ur[0]), floori((float(r[1]) + float(f[1]) + 0.5) * UP) - int(ur[1])]
			a["foot_at"] = [(float(r[0]) + float(f[0])) * UP - float(ur[0]), (float(r[1]) + float(f[1])) * UP - float(ur[1])]   # its foot pixel's corner (the view stands it there)
		if info.has("frame_w"):
			a["frame_w"] = roundi(float(info["frame_w"]) * UP)
	for key in ["shadow", "mark"]:
		if info.has(key):
			a[key] = up_rect(info[key])
	for key in ["shadow_at", "mark_at", "at"]:
		if info.has(key):
			a[key] = up_off(info[key])
	return a


## What the land and the view draw a thing from: its numbers in this kit's art pixels (the snow kit's when `snow`).
static func art_info(name: String, snow := false) -> Dictionary:
	if snow and Painted.ON and painted_snow.has(name):
		return painted_snow[name]
	if snow and snow_art.has(name):
		return snow_art[name]
	return art.get(name, snow_art.get(name, {}))


## The snow kit, beside the plain one: its sheets go in `sheets` as "snow/<name>".
static func _load_snow() -> void:
	var sk: Dictionary = Art.json("highlands/snow/kit.json")
	if sk.is_empty():
		return
	snow_things = sk.get("things", {})
	for group in sk.get("sheets", {}).values():
		for file in group:
			sheets["snow/" + str(file).get_basename()] = _rgba(Art.image(KIT + "snow/" + str(file)))
	sheets["snow/things"] = _rgba(Art.image(KIT + "snow/things.png"))
	sheets["snow/art_things"] = up(sheets["snow/things"])
	for name in snow_things:
		snow_art[name] = _art_of(snow_things[name])
	var snow_marks: Image = Art.image(KIT + "snow/marks.png")
	if snow_marks != null:
		sheets["snow/marks"] = up(snow_marks)
	for h in sk.get("snow", {}).get("ramp", []):
		snow_cols.append(Color(str(h)))
	for k in snow_cols.size():
		snow32[(snow_cols[k] as Color).to_rgba32()] = k
	snow_lit = up(Art.image(KIT + "snow/snow_ground.png"))     # (the Art builder's 64 px patch at 40 px: 160, four to a chunk)
	if snow_lit == null or snow_cols.size() < 6:
		return
	snow_shade = snow_lit.duplicate()
	for y in snow_shade.get_height():
		for x in snow_shade.get_width():
			var k: int = snow32.get(snow_lit.get_pixel(x, y).to_rgba32(), -1)
			if k >= 0:
				snow_shade.set_pixel(x, y, snow_cols[maxi(k - 2, 0)])
			else:
				snow_shade.set_pixel(x, y, snow_lit.get_pixel(x, y).darkened(0.3))
	for name in ["rock_nat", "rock_dug", "rock_nat_foot", "rock_dug_foot", "rock_shadow", "rock_core", "hollow", "rise", "path", "yard",
			"scree", "water", "floor", "things", "art_things"]:
		if sheets.get("snow/" + name) == null:
			return
	snow_ready = true


## Does this thing on the land stand in the snow (and so show its snowy picture)? The Hound Den's mouth is only in the
## snow kit, so it always does.
static func snowy_thing(m: LandMap, t: Dictionary) -> bool:
	var name := str(t["n"])
	if Painted.piece_of.has(name) and Painted.ON:
		# (version 129, batch 3: a painted piece with a snowy picture shows it where it stands in snow)
		return painted_snow.has(name) and Snow.snowy_px(m, Vector2(float(t["x"]), float(t["y"])))
	if not snow_ready or not snow_things.has(name) or things.get(name, {}).has("frames"):
		return false             # (an animal is never snowed on)
	return not things.has(name) or Snow.snowy_px(m, Vector2(float(t["x"]), float(t["y"])))


## What the kit says of a thing: from the plain kit, or the snow kit's if only that has it (the Hound Den's mouth).
static func thing_info(name: String) -> Dictionary:
	return things.get(name, snow_things.get(name, {}))


static func _rgba(img: Image) -> Image:
	if img != null and img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


## The same "random" number for the same tile, every time.
static func hsh(x: int, y: int, salt: int) -> int:
	return ((x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)) & 0x7fffffff


## Smooth noise from 0 to 1 over the tiles, `period` tiles from one bump to the
## next: where the long grass grows and where each colour of flower drifts.
static func _field(x: int, y: int, period: int, salt: int) -> float:
	var ix := floori(float(x) / float(period))
	var iy := floori(float(y) / float(period))
	var tx := float(x - ix * period) / float(period)
	var ty := float(y - iy * period) / float(period)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := float(_mix(ix, iy, salt) & 0xffff) / 65535.0
	var b := float(_mix(ix + 1, iy, salt) & 0xffff) / 65535.0
	var c := float(_mix(ix, iy + 1, salt) & 0xffff) / 65535.0
	var d := float(_mix(ix + 1, iy + 1, salt) & 0xffff) / 65535.0
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)


static func _mix(x: int, y: int, s: int) -> int:
	var n := (x * 73856093) ^ (y * 19349663) ^ (s * 83492791)
	n = (n ^ (n >> 15)) * 2246822519
	n = (n ^ (n >> 13)) * 3266489917
	return (n ^ (n >> 16)) & 0x7fffffff


## Which of a tile's eight neighbours are of kind k: bits N NE E SE S SW W NW.
static func _bits(a: PackedByteArray, i: int, k: int) -> int:
	var c := 0
	if a[i - KW] == k: c |= 1
	if a[i - KW + 1] == k: c |= 2
	if a[i + 1] == k: c |= 4
	if a[i + KW + 1] == k: c |= 8
	if a[i + KW] == k: c |= 16
	if a[i + KW - 1] == k: c |= 32
	if a[i - 1] == k: c |= 64
	if a[i - KW - 1] == k: c |= 128
	return c


static func _near(a: PackedByteArray, i: int, k: int) -> bool:
	return a[i - KW] == k or a[i - KW + 1] == k or a[i + 1] == k or a[i + KW + 1] == k or a[i + KW] == k or a[i + KW - 1] == k or a[i - 1] == k or a[i - KW - 1] == k


static func _grassy(k: int) -> bool:
	return k == GRASS or k == SCRUB or k == HEATH


## One kind of ground, laid over the grass: each tile's piece is picked by which
## neighbours are the same kind.
static func _lay(lit: Image, shade: Image, name: String, a: PackedByteArray, k: int, x0: int, y0: int) -> void:
	var sa: Image = sheets[name]
	var sb: Image = sheets[name + "_shade"]
	for lj in range(1, KW - 1):
		for li in range(1, KW - 1):
			var i := lj * KW + li
			if a[i] != k:
				continue
			var n := (hsh(x0 + li - PAD, y0 + lj - PAD, 1) % variants) * 256 + _bits(a, i, k)
			var src := Rect2i((n % COLS) * GW, (n / COLS) * GW, GW, GW)
			var dst := Vector2i((li - PAD) * T - GM, (lj - PAD) * T - GM)
			lit.blend_rect(sa, src, dst)
			if shade != null:
				shade.blend_rect(sb, src, dst)


## The picture of chunk (cx, cy) of the map: PX x PX, with the chunk's top left
## tile at its top left. Round the Hound Den it is painted from the snow kit (snow.gd); where the snow's edge crosses
## the chunk it is painted both ways, and each pixel shows the one the snow says.
## `glow` (if given) is filled with the ore that shines on the lit face of the rock: [x, y (the chunk's own pixels),
## copper?] each, for the light (land_light.gd, version 68).
static func paint(m: LandMap, cx: int, cy: int, glow = null) -> Image:
	load_kit()
	if Painted.ON and Painted.ready and not Painted.snow.is_empty():
		return _painted(m, cx, cy, glow)       # (version 129: the painted look paints its own snow)
	var snow := Snow.chunk(m, cx, cy) if snow_ready else 0
	if snow == 0:
		return _paint(m, cx, cy, false, glow)
	if snow == 2:
		return _paint(m, cx, cy, true, glow)
	var plain := _paint(m, cx, cy, false, glow)
	_snow_edge(plain, _paint(m, cx, cy, true), m, cx, cy)
	return plain


static func _paint(m: LandMap, cx: int, cy: int, snow: bool, glow = null) -> Image:
	if not snow and Painted.ON and Painted.ready:
		return _painted(m, cx, cy, glow)
	var pre := "snow/" if snow else ""
	var kit_things: Dictionary = snow_art if snow else art      # (in this kit's art pixels: what is drawn)
	var x0 := cx * CH
	var y0 := cy * CH
	var ox := x0 * T
	var oy := y0 * T
	# The tiles in and just round the chunk, with rock, tin and copper all as "rock" in R.
	var K := PackedByteArray()
	var R := PackedByteArray()
	var TN := PackedByteArray()
	K.resize(KW * KW)
	R.resize(KW * KW)
	TN.resize(KW * KW)
	var any_open := false
	for lj in KW:
		for li in KW:
			var k := m.kind(x0 + li - PAD, y0 + lj - PAD)
			K[lj * KW + li] = k
			R[lj * KW + li] = 1 if LandMap.rocky(k) else 0
			TN[lj * KW + li] = m.tone(x0 + li - PAD, y0 + lj - PAD) if not LandMap.rocky(k) else 1
			if not LandMap.rocky(k):
				any_open = true
	var lit := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	var core: Image = sheets[pre + "rock_core"]
	if not any_open:
		# The heart of a hill: nothing but the dark rock top.
		for j in CH:
			for i in CH:
				var n := hsh(x0 + i, y0 + j, 3) % 32
				lit.blit_rect(core, Rect2i((n % 8) * T, (n / 8) * T, T, T), Vector2i(i * T, j * T))
		_slides(lit, m, x0, y0)
		_veins(lit, m, cx, cy)        # (a seam can still reach in from a rock face just past the tiles looked at)
		return lit
	var shade := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	if snow:
		# Plain ground under snow: the Art builder's snowy patch, laid edge to edge (four to a chunk each way).
		var sw := snow_lit.get_width()
		for j in PX / sw:
			for i in PX / sw:
				lit.blit_rect(snow_lit, Rect2i(0, 0, sw, sw), Vector2i(i * sw, j * sw))
				shade.blit_rect(snow_shade, Rect2i(0, 0, sw, sw), Vector2i(i * sw, j * sw))
	else:
		lit.fill(grass[3])
		shade.fill(grass[1])
	var mask := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	var th: Image = sheets[pre + "art_things"]
	# 1. The ground: hollows and rises in the grass, then what lies on it.
	_lay(lit, shade, pre + "hollow", TN, 0, x0, y0)
	_lay(lit, shade, pre + "rise", TN, 2, x0, y0)
	if snow or not LandGrow.ready:
		_lay(lit, shade, pre + "path", K, PATH, x0, y0)
		_lay(lit, shade, pre + "yard", K, YARD, x0, y0)
	else:
		# Out on the moor a trodden track is a path like the others (the concept's tracks), joining them; the
		# Scrapyard's yard is trodden into the moor round its heaps (land_grow.gd).
		var KP := K.duplicate()
		for i in KP.size():
			if KP[i] == YARD:
				KP[i] = PATH
		_lay(lit, shade, pre + "path", KP, PATH, x0, y0)
	_lay(lit, shade, pre + "scree", K, SCREE, x0, y0)
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for d in m.decals_in(cx + di, cy + dj):
				var info: Dictionary = kit_things.get(str(d["n"]), {})
				if info.is_empty():
					continue
				var r: Array = info["rect"]
				var at: Array = info.get("at", [0, 0])
				var dst := Vector2i(int(float(d["x"]) * UP) + int(at[0]) - ox, int(float(d["y"]) * UP) + int(at[1]) - oy)
				lit.blend_rect(th, Rect2i(r[0], r[1], r[2], r[3]), dst)
				var r2: Array = kit_things[str(d["n"]) + "~"]["rect"]
				shade.blend_rect(th, Rect2i(r2[0], r2[1], r2[2], r2[3]), dst)
	_lay(lit, shade, pre + "water", K, WATER, x0, y0)
	# Lamps near this chunk. Where there are any, `floored` remembers which pixels are dug floor,
	# so the light falls on the floor and not on the grass at its ragged edge.
	var lamps: Array = []
	for dj in range(-1, 2):
		for di in range(-1, 2):
			lamps.append_array(m.lamps_in(cx + di, cy + dj))
	var floored: Image = null
	if not lamps.is_empty():
		floored = Image.create_empty(PX, PX, false, Image.FORMAT_RGBA8)
	# Dug floor: a flat bed first, so no grass shows between a floor and the rock beside it.
	for lj in range(1, KW - 1):
		for li in range(1, KW - 1):
			var i := lj * KW + li
			var px := (li - PAD) * T
			var py := (lj - PAD) * T
			if K[i] == FLOOR:
				var b := Rect2i(px, py, T, T)
				if R[i - 1] == 0 and K[i - 1] != FLOOR:
					b.position.x += FLOOR_IN
					b.size.x -= FLOOR_IN
				if R[i + 1] == 0 and K[i + 1] != FLOOR:
					b.size.x -= FLOOR_IN
				if R[i - KW] == 0 and K[i - KW] != FLOOR:
					b.position.y += FLOOR_IN
					b.size.y -= FLOOR_IN
				if R[i + KW] == 0 and K[i + KW] != FLOOR:
					b.size.y -= FLOOR_IN
				lit.fill_rect(b, floor_lit)
				shade.fill_rect(b, floor_shade)
				if floored != null:
					floored.fill_rect(b, Color.WHITE)
			elif R[i] == 1 and _near(K, i, FLOOR):
				const E := FLOOR_RIM
				for q in [[-KW, 0, 0, T, E], [KW, 0, T - E, T, E], [-1, 0, 0, E, T], [1, T - E, 0, E, T], [-KW - 1, 0, 0, E, E], [-KW + 1, T - E, 0, E, E], [KW - 1, 0, T - E, E, E], [KW + 1, T - E, T - E, E, E]]:
					if K[i + int(q[0])] == FLOOR:
						var b := Rect2i(px + int(q[1]), py + int(q[2]), int(q[3]), int(q[4]))
						lit.fill_rect(b, floor_lit)
						shade.fill_rect(b, floor_shade)
	_lay(lit, shade, pre + "floor", K, FLOOR, x0, y0)
	if floored != null:
		_lay(floored, null, pre + "floor", K, FLOOR, x0, y0)
	# Pictures painted into the dug floor (the Throne Room's paving, sunk traps and stands, version 50), so the rock's
	# shadow and the lamplight fall on them as on the floor itself.
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for d in m.floor_decals_in(cx + di, cy + dj):
				var art: Image = sheets.get(str(d["sheet"]))
				if art == null:
					continue
				var r: Array = up_rect(d["rect"])          # (the Scrapyard's floors are 16 px pictures: at 40, a stand-in)
				var r2: Array = up_rect(d["shade"])
				var dst := Vector2i(up_n(float(d["x"])) - ox, up_n(float(d["y"])) - oy)
				lit.blend_rect(art, Rect2i(r[0], r[1], r[2], r[3]), dst)
				shade.blend_rect(art, Rect2i(r2[0], r2[1], r2[2], r2[3]), dst)
	# 2. Tufts in the grass. Nearly every tile has one; long grass stands in clumps in the hollows, against the rock and
	# in patches of its own; the rises are grazed short; and flowers grow in drifts, each drift one colour.
	# (Under snow there are none: the snowy patch has the lumps where tufts lie under it and the odd grass head.)
	var world := int(m.seed_value & 0xffff) * 31
	for lj in range(1, KW - 1):
		for li in range(1, KW - 1):
			var i := lj * KW + li
			if snow or not _grassy(K[i]):
				continue
			var wx := x0 + li - PAD
			var wy := y0 + lj - PAD
			var h := _mix(wx, wy, 5)
			var tone := int(TN[i])
			var cover := K[i] != GRASS                                       # heather or scrub stands here: tufts only, the bushes are the show
			var hollow := tone == 0 or _near(R, i, 1)
			var rank := not hollow and not cover and tone == 1 and _field(wx, wy, 5, 300 + world) > 0.70     # a patch of long grass out in the open
			var rise := tone == 2 and not hollow
			var n := 2 if cover else (3 if hollow or rank else ((1 if h % 100 < 55 else 0) + (1 if (h >> 7) % 100 < 15 else 0) if rise else (1 if h % 100 < 90 else 0) + (1 if (h >> 7) % 100 < 40 else 0)))
			var mx := 3 + (h >> 14) % 7
			var my := 3 + (h >> 17) % 8
			for q in n:
				var hq := _mix(wx * 4 + q, wy, 6)
				var clump := (hollow or rank) and not cover
				var tx := int(float((mx + hq % 9 - 4) if clump else hq % 12) * UP)
				var ty := int(float((my + (hq >> 4) % 7 - 3) if clump else (hq >> 4) % 13) * UP)
				var p := (3 + (hq >> 8) % 2) if (clump and q < 2) else (hq >> 8) % 3
				var size: Vector2i = tuft_size[p]
				var px := (li - PAD) * T + tx
				var py := (lj - PAD) * T + ty
				if not _tuft_fits(K, R, px, py, size):
					continue
				var src := Rect2i(p * TUFT_W, tone * TUFT_H, size.x, size.y)
				lit.blend_rect(tuft_lit, src, Vector2i(px, py))
				shade.blend_rect(tuft_shade, src, Vector2i(px, py))
	# 3. What grows in the ground (version 65, land_grow.gd): the trodden yard, turf where the ground is damp, the
	# ground's texture, flowers in drifts of specks, the heather and sage drawn into the ground, and the mark each thing
	# standing on the land leaves in it (roots, canopy shadow, litter, a damp bed, rust).
	if LandGrow.ready:
		LandGrow.grow(lit, shade, m, cx, cy, snow, kit_things, th, sheets.get(pre + "marks"), world)
	else:
		_old_plants(lit, shade, mask, m, cx, cy, kit_things, th)
	# 4. Shadows: what stands on the land throws one down and to the right, and so does the rock.
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for t in m.things_in(cx + di, cy + dj):
				# (A thing throws the shadow of the picture the view stands for it: snowy in the snow, as snow.gd says.)
				var sn := snowy_thing(m, t)
				var info: Dictionary = (snow_art if sn else art).get(str(t["n"]), {})
				if not info.has("shadow"):
					continue
				var s: Array = info["shadow"]
				var sat: Array = info["shadow_at"]
				mask.blend_rect(sheets["snow/art_things" if sn else str(info.get("shadow_sheet", "art_things"))], Rect2i(s[0], s[1], s[2], s[3]),
					Vector2i(int(float(t["x"]) * UP) + int(sat[0]) - ox, int(float(t["y"]) * UP) + int(sat[1]) - oy))
	var rock_shadow: Image = sheets[pre + "rock_shadow"]
	var rocks: Array = []       # [local index, piece number, dug]
	for lj in range(1, KW - 1):
		for li in range(1, KW - 1):
			var i := lj * KW + li
			if R[i] == 0:
				continue
			var cfg := _bits(R, i, 1)
			if cfg == 255:
				rocks.append([i, -1, false])
				continue
			var n := (hsh(x0 + li - PAD, y0 + lj - PAD, 2) % variants) * 256 + cfg
			rocks.append([i, n, _near(K, i, FLOOR)])
			mask.blend_rect(rock_shadow, Rect2i((n % COLS) * RW, (n / COLS) * RH, RW, RH), Vector2i((li - PAD) * T - RM_L, (lj - PAD) * T - RM_T))
	lit.blit_rect_mask(shade, mask, Rect2i(0, 0, PX, PX), Vector2i.ZERO)
	# 5. The rock: the stones at its foot, then the rock itself from the top row down, then the ore that runs through it.
	for r in rocks:
		if int(r[1]) < 0:
			continue
		var i: int = r[0]
		var n: int = r[1]
		lit.blend_rect(sheets[pre + ("rock_dug_foot" if r[2] else "rock_nat_foot")], Rect2i((n % COLS) * RW, (n / COLS) * RH, RW, RH), Vector2i((i % KW - PAD) * T - RM_L, (i / KW - PAD) * T - RM_T))
	for r in rocks:
		var i: int = r[0]
		var n: int = r[1]
		var px := (i % KW - PAD) * T
		var py := (i / KW - PAD) * T
		if n < 0:
			var c := hsh(x0 + i % KW - PAD, y0 + i / KW - PAD, 3) % 32
			lit.blit_rect(core, Rect2i((c % 8) * T, (c / 8) * T, T, T), Vector2i(px, py))
			continue
		var src := Rect2i((n % COLS) * RW, (n / COLS) * RH, RW, RH)
		var dst := Vector2i(px - RM_L, py - RM_T)
		lit.blend_rect(sheets[pre + ("rock_dug" if r[2] else "rock_nat")], src, dst)
	_slides(lit, m, x0, y0)
	_veins(lit, m, cx, cy, glow)
	# 6. Lamplight on dug floor and the cut rock beside it.
	if floored != null:
		_light(lit, floored, lamps, K, ox, oy)
	return lit


## The painted Highlands (version 128, painted_land.gd), then what is still the old kit's over it: water, and the
## lamplight on dug floor.
static func _painted(m: LandMap, cx: int, cy: int, glow = null) -> Image:
	var got: Dictionary = Painted.paint(m, cx, cy, art, sheets, glow)
	var lit: Image = got["img"]
	var x0 := cx * CH
	var y0 := cy * CH
	var K := PackedByteArray()
	K.resize(KW * KW)
	var wet := false
	for lj in KW:
		for li in KW:
			var k := m.kind(x0 + li - PAD, y0 + lj - PAD)
			K[lj * KW + li] = k
			wet = wet or k == WATER
	if wet and Painted.water.is_empty():
		_lay(lit, null, "water", K, WATER, x0, y0)      # (since version 129 the painted look paints its own water)
	light_painted(m, cx, cy, lit, got["floor"])
	lit.set_meta("painted", true)    # (land_view tells the light's shader: the rock's tops are in its alpha)
	return lit


## The lamps of a chunk and of the eight chunks round it, painted into its painted picture (`fl`: painted_land.gd's
## ground, a byte a pixel). False if no lamp is near. `by_tiles` lays the light by each pixel's tile alone, as it was
## before version 138: only for the check that a straight cut in the light can be seen (tests/highlands.gd).
static func light_painted(m: LandMap, cx: int, cy: int, lit: Image, fl: PackedByteArray, by_tiles := false) -> bool:
	var lamps: Array = []
	for dj in range(-1, 2):
		for di in range(-1, 2):
			lamps.append_array(m.lamps_in(cx + di, cy + dj))
	if lamps.is_empty():
		return false
	var x0 := cx * CH
	var y0 := cy * CH
	var K := PackedByteArray()
	K.resize(KW * KW)
	for lj in KW:
		for li in KW:
			K[lj * KW + li] = m.kind(x0 + li - PAD, y0 + lj - PAD)
	# (Version 142: by the land helper where there is one; `_light` below is the same sums. Change both or neither.)
	if Helper.quick() and not by_tiles and LandLight.smooth():
		var out := lit.get_data()
		if Helper.light(PackedInt64Array([x0 * T, y0 * T, KW, PAD, LandLight.RING_STEPS, lamps.size(), FLOOR, LandMap.WATER, LandMap.ROCK, LandMap.TIN, LandMap.COPPER, FACE_FOOT]),
				_light_nums(lamps, x0 * T, y0 * T), K, out, fl):
			lit.set_data(PX, PX, false, Image.FORMAT_RGBA8, out)
			return true
	var d := PackedByteArray()
	d.resize(PX * PX * 4)
	for i in PX * PX:
		if fl[i] == 2:
			d[i * 4 + 3] = 255
	_light(lit, Image.create_from_data(PX, PX, false, Image.FORMAT_RGBA8, d), lamps, K, x0 * T, y0 * T, PackedByteArray() if by_tiles else fl)
	return true


## The numbers the lamps' light is worked out with, as the land helper reads them (land.c's L_ names, in their order),
## and then each lamp's place in the chunk's picture and its reach.
static func _light_nums(lamps: Array, ox: int, oy: int) -> PackedFloat64Array:
	var n := PackedFloat64Array([LAMP_FADE, LAMP_EDGE, FLOOR_EDGE, FACE_FULL, FACE_FADE, RIM_FADE, RIM_LIGHT,
			LandLight.RIM, LandLight.FADE, LandLight.LAMP_FULL, LandLight.RING_SOFT])
	for g in LAMP_GAIN:
		n.append(g)
	for of in [LAMP_WARM, LAMP_ADD]:
		for v: Vector3 in of:
			n.append(v.x)
			n.append(v.y)
			n.append(v.z)
	for l in lamps:
		n.append(float(int(float(l["x"]) * UP) - ox))
		n.append(float(int(float(l["y"]) * UP) - oy))
		n.append(float(l["r"]) * UP)
	return n


## A rockslide (version 76; the rock came in version 74, events.gd): the Art builder's jumble of boulders over every
## slid tile (`LandMap.filled`), the top row first so the lower stones lie over the ones above, and then the rubble and
## dust round its foot on every open tile beside it, so the heap looks come down from the rock and not put there.
## Both are cells of 24 with the tile at 4..19. A straight edge has three looks, taken in turn along it so neighbours
## differ; an open tile with slid rock only on a diagonal gets the outer corner. (Ore that came with the slide is drawn
## after, by _veins, through the stones.)
const SL := 60                 # a slide picture's cell (the Art builder's 24 at 16 px, times K: a stand-in at 40)
const SL_M := 10               # and how far it reaches past its tile
const FLOOR_IN := 12           # how far a dug floor's flat bed stays in from open ground beside it (5, times K)
const FLOOR_RIM := 15          # and how far it reaches under the rock beside it (6, times K)


static func _slides(lit: Image, m: LandMap, x0: int, y0: int) -> void:
	if m.filled.is_empty() or slide_rock == null:
		return
	var slid := func(x: int, y: int) -> bool: return m.filled.has(y * LandMap.SIZE + x)
	var any := false
	for lj in KW:
		for li in KW:
			var x := x0 + li - PAD
			var y := y0 + lj - PAD
			if not slid.call(x, y):
				continue
			any = true
			var v := hsh(x, y, 11) % 4
			lit.blend_rect(slide_rock, Rect2i(v * SL, 0, SL, SL), Vector2i((li - PAD) * T - SL_M, (lj - PAD) * T - SL_M))
	if not any or slide_skirt == null:
		return
	for lj in KW:
		for li in KW:
			var x := x0 + li - PAD
			var y := y0 + lj - PAD
			var k := m.kind(x, y)
			if LandMap.rocky(k) or k == WATER:
				continue
			var at := Vector2i((li - PAD) * T - SL_M, (lj - PAD) * T - SL_M)
			var side := [slid.call(x, y - 1), slid.call(x + 1, y), slid.call(x, y + 1), slid.call(x - 1, y)]
			for r in 4:
				if side[r]:
					var c := posmod(x if r % 2 == 0 else y, 3)
					lit.blend_rect(slide_skirt, Rect2i(c * SL, r * SL, SL, SL), at)
			# The outer corners: rock only on the diagonal clockwise of a side (north: the north east, and round).
			var diag := [Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]
			for r in 4:
				var d: Vector2i = diag[r]
				if slid.call(x + d.x, y + d.y) and not side[r] and not side[(r + 1) % 4]:
					lit.blend_rect(slide_skirt, Rect2i(3 * SL, r * SL, SL, SL), at)


## Heather and sage as separate bushes standing on the grass (the land before version 65, for a kit without marks).
static func _old_plants(lit: Image, shade: Image, mask: Image, m: LandMap, cx: int, cy: int, kit_things: Dictionary, th: Image) -> void:
	var ox := cx * PX
	var oy := cy * PX
	var plants: Array = []          # (kit_things: in art pixels)
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for pl in m.plants_in(cx + di, cy + dj):
				plants.append([int(float(pl["y"]) * UP) - oy, int(float(pl["x"]) * UP) - ox, str(pl["n"])])
	plants.sort()
	for p in plants:
		var info: Dictionary = kit_things[p[2]]
		var r: Array = info["rect"]
		var foot: Array = info["foot"]
		var dst := Vector2i(int(p[1]) - int(foot[0]), int(p[0]) - int(foot[1]))
		lit.blend_rect(th, Rect2i(r[0], r[1], r[2], r[3]), dst)
		var r2: Array = kit_things[str(p[2]) + "~"]["rect"]
		shade.blend_rect(th, Rect2i(r2[0], r2[1], r2[2], r2[3]), dst)
		if info.has("shadow"):
			var s: Array = info["shadow"]
			var sat: Array = info["shadow_at"]
			mask.blend_rect(th, Rect2i(s[0], s[1], s[2], s[3]), Vector2i(int(p[1]) + int(sat[0]), int(p[0]) + int(sat[1])))


## Where the snow's edge crosses a chunk (version 62): each pixel of `plain` becomes the snow picture's where snow lies
## there. The edge wanders and breaks into patches (snow.gd), and each pixel's own jitter keeps it ragged. Where the
## snow stops on open ground, its thin side shows on the near edge and its far rim catches the light, as round the
## scoured patches in the Art builder's snow (hl3_snow.py).
static func _snow_edge(plain: Image, snow: Image, m: LandMap, cx: int, cy: int) -> void:
	var x0 := cx * CH
	var y0 := cy * CH
	var W1 := CH + 1
	# How deep in the snow each tile corner is; a pixel's is worked out from the four round it.
	var D := PackedFloat32Array()
	D.resize(W1 * W1)
	for j in W1:
		for i in W1:
			D[j * W1 + i] = Snow.depth(m, float(x0 + i), float(y0 + j))
	var on := PackedByteArray()
	on.resize(PX * PX)
	for py in PX:
		var j := py / T
		var fy := (float(py % T) + 0.5) / T
		for px in PX:
			var k := j * W1 + px / T
			var fx := (float(px % T) + 0.5) / T
			var v := lerpf(lerpf(D[k], D[k + 1], fx), lerpf(D[k + W1], D[k + W1 + 1], fx), fy)
			if v + float(hsh((x0 * T + px) >> 1, (y0 * T + py) >> 1, 41) & 63) * 0.0006 - 0.02 > 0.0:
				on[py * PX + px] = 1
	var a := plain.get_data()
	var b := snow.get_data()
	var green := {}
	for c in grass32:
		green[c] = true
	for name in ["turf", "mixg", "mixe", "earth"]:          # (version 65: the moor's turf and worn ground are open ground too)
		for k in LandGrow.ramps.get(name, PackedInt32Array()):
			var v: int = k & 0xffffffff
			green[((v & 0xff) << 24) | (((v >> 8) & 0xff) << 16) | (((v >> 16) & 0xff) << 8) | ((v >> 24) & 0xff)] = true
	var thin: Color = snow_cols[2]
	for q in PX * PX:
		var o := q * 4
		var up_on := q >= PX and on[q - PX] == 1
		if on[q] == 1:
			if q >= PX and not up_on and green.has(_rgba32(a, o - PX * 4)):
				var st: int = snow32.get(_rgba32(b, o), -1)
				if st >= 0:
					var c: Color = snow_cols[mini(st + 1, 5)]       # the far rim of the snow, lit
					a[o] = c.r8
					a[o + 1] = c.g8
					a[o + 2] = c.b8
					a[o + 3] = 255
					continue
			a[o] = b[o]
			a[o + 1] = b[o + 1]
			a[o + 2] = b[o + 2]
			a[o + 3] = b[o + 3]
		elif up_on and green.has(_rgba32(a, o)):
			a[o] = thin.r8                                       # open grass just under the snow: the snow's thin side
			a[o + 1] = thin.g8
			a[o + 2] = thin.b8
	plain.set_data(PX, PX, false, Image.FORMAT_RGBA8, a)


static func _rgba32(d: PackedByteArray, o: int) -> int:
	return (d[o] << 24) | (d[o + 1] << 16) | (d[o + 2] << 8) | d[o + 3]


## Ore, as seams of metal through the rock (Darren, 21 and 22 November: "I want it like veins through the rock",
## "fades into fog of war", "Ok on veins look"). Where the metal is comes from the map (every cluster of ore tiles has
## its seams, the same whichever chunk asks); what colour a pixel of it takes comes from the rock it lies in: bright
## on the lit face, plain near the edge of the dark top, thinner and broken further in, and gone 21 pixels in. So a
## seam shows where rock meets open ground, and the heart of a hill shows nothing until somebody digs towards it.
## Both rules are the art thread's own (veins.gd).
static func _veins(lit: Image, m: LandMap, cx: int, cy: int, glow = null) -> void:
	var seams: Array = m.veins_in(cx, cy)
	if seams.is_empty() or vein_cols.is_empty() or not sheets.has("rock_nat_part") or not sheets.has("rock_nat_part16"):
		return
	# The seams are on the map, a pixel of it each (16 a tile); each is worked out there as it always was (the 16 px kit's
	# rock parts: its face and top), and drawn K of our pixels across, as thick as the bigger world's veins (the Art
	# builder's ore40.py), only where the 40 px rock is (version 115).
	var mox := cx * CH * MT
	var moy := cy * CH * MT
	var mpx := CH * MT
	var ox := cx * PX
	var oy := cy * PX
	var deep := {}                      # tile -> is every tile round it rock (then no edge is near, and nothing shows)
	for v: Dictionary in seams:
		# This cluster's seam pixels that fall in this chunk.
		var px: Dictionary = v["px"]
		var kind := int(v["kind"])
		var found: Array = []           # Vector2i
		var lo := Vector2i(1 << 30, 1 << 30)
		var hi := Vector2i(-1, -1)
		for p: Vector2i in px:
			if p.x < mox or p.y < moy or p.x >= mox + mpx or p.y >= moy + mpx:
				continue
			if not m.vein_shows(v, p):
				continue                # the ore tile this bit of the seam belongs to has been mined
			var tile := Vector2i(p.x >> 4, p.y >> 4)
			if not deep.has(tile):
				var all_rock := true
				for dy in range(-2, 4):
					for dx in range(-2, 3):
						if not m.is_rock(tile.x + dx, tile.y + dy):
							all_rock = false
				deep[tile] = all_rock
			if deep[tile]:
				continue
			found.append(p)
			lo = lo.min(p)
			hi = hi.max(p)
		if found.is_empty():
			continue
		# The rock round them, pixel by pixel: where it is, and which of it is lit face and which dark top. A pixel's
		# colour depends on rock up to 21 pixels away, so the patch reaches a little further than the seams.
		var reach := Veins.GONE + 1
		var tx0 := floori(float(lo.x - reach) / MT)
		var ty0 := floori(float(lo.y - reach) / MT)
		var tw := floori(float(hi.x + reach) / MT) - tx0 + 1
		var tht := floori(float(hi.y + reach) / MT) - ty0 + 1
		var w := tw * MT
		var h := tht * MT
		var data := rock_parts(m, tx0, ty0, tw, tht, true).get_data()
		var big_w := tw * T
		var big := rock_parts(m, tx0, ty0, tw, tht).get_data()     # (the 40 px rock: the seam ends where it does)
		var top := PackedByteArray()    # 1 = the rock's dark top
		top.resize(w * h)
		for i in w * h:
			if data[i * 4 + 3] != 0 and data[i * 4] == 0:
				top[i] = 1
		var metal: Array = vein_cols["tin" if kind == Veins.TIN else "copper"]
		var cols := {}                  # seam pixel -> [its colour, on the face]
		for p: Vector2i in found:
			var x := p.x - tx0 * MT
			var y := p.y - ty0 * MT
			var i := y * w + x
			if data[i * 4 + 3] == 0:
				continue                # not rock: the seam ends where the rock does
			var cls := int(px[p])
			var on_face := data[i * 4] != 0
			var hgt := 0
			var depth := 0
			if on_face:
				while hgt < 8 and y + 1 + hgt < h and data[((y + 1 + hgt) * w + x) * 4 + 3] != 0:
					hgt += 1
			else:
				# (Only the thin edge of a seam is followed past 12 pixels in; the rest has gone by then.)
				depth = Veins.depth(top, w, h, x, y, Veins.GONE if cls == Veins.FORK or cls == Veins.EDGE else 12)
			var code := Veins.step(cls, kind, on_face, hgt, depth, Veins.vmix(p.x, p.y, m.seed_value, 7) % 100)
			if code < 0:
				continue
			var ramp: Array = metal
			match code / 8:
				Veins.M_VERD: ramp = vein_cols["verd"]
				Veins.M_FACE: ramp = vein_cols["face"]
				Veins.M_CAP: ramp = vein_cols["cap"]
			cols[p] = [ramp[mini(code % 8, ramp.size() - 1)], on_face]
		# Drawn two of our pixels thick, as the Art builder's 40 px veins are (hl3.seams' offsets: "veins as thick as the
		# bigger world"): each of the map's seam pixels a 2 x 2 block, joined to its neighbours along the seam.
		var put := func(X: int, Y: int, col: Color, face: bool) -> void:
			var bx := X - tx0 * T
			var by := Y - ty0 * T
			if bx < 0 or by < 0 or bx >= big_w or by >= tht * T or big[(by * big_w + bx) * 4 + 3] == 0:
				return
			if X - ox < 0 or Y - oy < 0 or X - ox >= PX or Y - oy >= PX:
				return
			lit.set_pixel(X - ox, Y - oy, col)
			if glow != null and face:
				(glow as Array).append(Vector3i(X - ox, Y - oy, 1 if kind != Veins.TIN else 0))
		for p: Vector2i in cols:
			var col: Color = cols[p][0]
			var face: bool = cols[p][1]
			var x0 := _vein_at(p.x)
			var y0 := _vein_at(p.y)
			var at := [Vector2i(x0, y0)]
			for q: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
				if not cols.has(p + q):
					continue
				var to := Vector2i(_vein_at(p.x + q.x), _vein_at(p.y + q.y))
				var n := maxi(absi(to.x - x0), absi(to.y - y0))
				for k in range(1, n):
					at.append(Vector2i(x0 + roundi(float(k * (to.x - x0)) / n), y0 + roundi(float(k * (to.y - y0)) / n)))
			for a: Vector2i in at:
				for Y in range(a.y, a.y + 2):
					for X in range(a.x, a.x + 2):
						put.call(X, Y, col, face)


## Where one of the map's seam pixels starts in ours (its 2 x 2 block: 0, 2, 5, 7, 10 ...).
static func _vein_at(v: int) -> int:
	return floori(float(v) * UP + 0.25)


## The rock of tw x th tiles from tile (tx0, ty0), as a picture: clear where there is no rock, black where it is the
## rock's dark top, red where it is its lit face. Laid out from the same pieces, in the same order, as the rock itself.
## `small`: from the 16 px kit's pieces (the map's own pixels: the ore's rules are worked out there), else at 40 px.
static func rock_parts(m: LandMap, tx0: int, ty0: int, tw: int, th: int, small := false) -> Image:
	load_kit()
	var t := MT if small else T
	var rw := 32 if small else RW
	var rh := 34 if small else RH
	var ml := 4 if small else RM_L
	var mt := 6 if small else RM_T
	var tag := "16" if small else ""
	var out := Image.create_empty(tw * t, th * t, false, Image.FORMAT_RGBA8)
	for ty in range(ty0 - 1, ty0 + th + 1):
		for tx in range(tx0 - 1, tx0 + tw + 1):
			if not m.is_rock(tx, ty):
				continue
			var cfg := 0
			var dug := false
			for b in 8:
				var d: Vector2i = AROUND[b]
				var k := m.kind(tx + d.x, ty + d.y)
				if LandMap.rocky(k):
					cfg |= 1 << b
				elif k == FLOOR:
					dug = true
			var px := (tx - tx0) * t
			var py := (ty - ty0) * t
			if cfg == 255:
				out.fill_rect(Rect2i(px, py, t, t), Color(0, 0, 0, 1))
				continue
			var n := (hsh(tx, ty, 2) % variants) * 256 + cfg
			out.blend_rect(sheets[("rock_dug_part" if dug else "rock_nat_part") + tag], Rect2i((n % COLS) * rw, (n / COLS) * rh, rw, rh), Vector2i(px - ml, py - mt))
	return out


## A tuft may stand on grass only: none of it on a path, the yard, water or a dug
## floor, though rock may cover a little of it (long grass grows against rock).
static func _tuft_fits(K: PackedByteArray, R: PackedByteArray, px: int, py: int, size: Vector2i) -> bool:
	for c in [Vector2i(px, py), Vector2i(px + size.x - 1, py), Vector2i(px, py + size.y - 1), Vector2i(px + size.x - 1, py + size.y - 1)]:
		var i := (floori(float(c.y) / T) + PAD) * KW + floori(float(c.x) / T) + PAD
		if not _grassy(K[i]):
			return false
	for c in [Vector2i(px - 10, py - 10), Vector2i(px + size.x + 8, py - 10), Vector2i(px - 10, py + size.y + 8), Vector2i(px + size.x + 8, py + size.y + 8)]:
		var i := (floori(float(c.y) / T) + PAD) * KW + floori(float(c.x) / T) + PAD
		if not _grassy(K[i]) and R[i] == 0:
			return false
	return true


const LAMP_FADE := 40.0        # open ground beside a lit floor takes a lamp's light, less and less out to this (pixels: version 137)
const LAMP_EDGE := 0.55        # ... starting from this share of it at the floor's edge, where the floor's own light has come down to it
const FLOOR_EDGE := 24.0       # ... over this much of the floor (pixels from its open edge)
const FACE_FULL := 8.0         # the cut face over a lit floor takes its softer light whole this far up from the floor...
const FACE_FADE := 64.0        # ... fading out by here (the painted face's height)
const RIM_FADE := 40.0         # the chipped rim of the rock's top beside a lit floor catches its softer light, less and less
                               # into the rock (by the depth painted in its alpha, Painted.RIM_D) and out to this from
                               # the floor's tiles (pixels, a tile: version 138)
const RIM_LIGHT := 1.0         # ... starting from this share of it

const EDGE_STEP := [-1, 1, -KW, KW, -KW - 1, -KW + 1, KW - 1, KW + 1]


## How far pixel (gx, gy) of tile i is from the nearest of its eight neighbours that is open ground (`open`: not floor,
## rock or water) or else floor, at most `most`.
static func _edge_d(K: PackedByteArray, i: int, gx: int, gy: int, open: bool, most: float) -> float:
	var d := most
	var x0 := float(gx)
	var y0 := float(gy)
	var x1 := float(T - 1 - gx)
	var y1 := float(T - 1 - gy)
	for n in 8:
		var j: int = i + int(EDGE_STEP[n])
		var k: int = K[j]
		var hit := (k != FLOOR and k != LandMap.WATER and not LandMap.rocky(k)) if open else k == FLOOR
		if not hit:
			continue
		match n:
			0: d = minf(d, x0)
			1: d = minf(d, x1)
			2: d = minf(d, y0)
			3: d = minf(d, y1)
			4: d = minf(d, Vector2(x0, y0).length())
			5: d = minf(d, Vector2(x1, y0).length())
			6: d = minf(d, Vector2(x0, y1).length())
			7: d = minf(d, Vector2(x1, y1).length())
	return d


const FACE_FOOT := 10          # the ground a painted face stands on is looked at this far below its foot (pixels)


## How much of a lamp's light the ground at a pixel of the chunk's picture takes, by the tiles round it (the pixel
## may lie up to PAD tiles outside the chunk): all of it on a dug floor and less and less a tile out from the floor's
## tiles, and LAMP_EDGE of that on open ground and near it (over FLOOR_EDGE). One rule for floor, rock and open
## ground, so it has no jump where two kinds of tile meet. Water takes none.
static func _ground_share(K: PackedByteArray, x: int, y: int) -> float:
	var tx := clampi(floori(float(x) / T) + PAD, 1, KW - 2)
	var ty := clampi(floori(float(y) / T) + PAD, 1, KW - 2)
	var gx := posmod(x, T)
	var gy := posmod(y, T)
	var i := ty * KW + tx
	var k: int = K[i]
	if k == LandMap.WATER:
		return 0.0
	var open := k != FLOOR and not LandMap.rocky(k)
	var by_floor := 1.0 if k == FLOOR else 1.0 - _edge_d(K, i, gx, gy, false, RIM_FADE) / RIM_FADE
	var by_open := 1.0 if open else 1.0 - _edge_d(K, i, gx, gy, true, FLOOR_EDGE) / FLOOR_EDGE
	return by_floor * (1.0 - (1.0 - LAMP_EDGE) * by_open)


## The lamps' light painted into a chunk's picture. `painted` is the painted look's ground, pixel by pixel (1 path,
## 2 dug floor: painted_land.gd; empty for the old look), and its picture marks the rock's top in its alpha.
static func _light(lit: Image, floored: Image, lamps: Array, K: PackedByteArray, ox: int, oy: int, painted := PackedByteArray()) -> void:
	var level := PackedFloat32Array()     # 0 none, 1 the brightest (3 of LAMP_GAIN's levels)
	level.resize(PX * PX)
	var any := false
	var smooth := LandLight.smooth()
	var rim := LandLight.RIM if smooth else 1.05
	for l in lamps:
		var lx := int(float(l["x"]) * UP) - ox            # (a lamp is on the map: its place and reach in the map's pixels)
		var ly := int(float(l["y"]) * UP) - oy
		var r := float(l["r"]) * UP
		var rx := int(r * rim) + 1
		var ry := int(r * rim / 1.3) + 1
		for y in range(maxi(ly - ry, 0), mini(ly + ry + 1, PX)):
			for x in range(maxi(lx - rx, 0), mini(lx + rx + 1, PX)):
				var dd := Vector2(x - lx, float(y - ly) * 1.3).length() / r
				if dd >= rim:
					continue
				var lv := 0.0
				if smooth:
					lv = LandLight.pool(dd, LandLight.LAMP_FULL, x + ox, y + oy)
				else:
					var ring := 3 if dd < 0.42 else (2 if dd < 0.72 else (1 if dd < 1.0 else 0))
					var edge := absf(dd - 0.42) < 0.05 or absf(dd - 0.72) < 0.05 or absf(dd - 1.0) < 0.05
					if edge and (x + ox + y + oy) % 4 < 2 and ring > 0:
						ring -= 1
					lv = float(ring) / 3.0
				if lv > level[y * PX + x]:
					level[y * PX + x] = lv
					any = true
	if not any:
		return
	for y in PX:
		for x in PX:
			var lv := level[y * PX + x] * 3.0
			if lv <= 0.0:
				continue
			var i := (y / T + PAD) * KW + x / T + PAD
			var k: int = K[i]
			# How much of the lamp's light this pixel takes (version 137, Darren: "lighting is weird when entering cave it
			# just gets cut off rather than fading"): the floor all of it; open ground beside the floor (a tunnel's mouth
			# onto the moor) less the further from it, out to LAMP_FADE; the cut face over the floor a softer light that
			# fades out up it, by FACE_FADE; rock's dark tops and water none. Until now the light stopped dead at the edge
			# of the floor's tiles and partway up the face, in straight lines.
			var share := 1.0
			var soft := false
			var c := lit.get_pixel(x, y)
			# (Version 138, the Overseer on Darren's note again: in the painted look the light still "stops in dead
			# straight lines", on the tile's edge to the left, the right and below a lit floor, "with the chipped rock
			# outline ignored". The rock's edge is painted pixel by pixel, off the tile grid, so the light goes by what
			# is painted on a pixel, not by its tile: dug floor is lit as floor wherever it lies, even under a chipped
			# edge inside a tile of rock, and the rock's top takes the softer light on its rim, fading out a tile into
			# the rock, where the tile's rule lit it whole inside a floor's tile and not at all beside it.)
			# (The picture's alpha says what each pixel of rock is: painted_land.gd, TOP_A.)
			var a8 := c.a8 if not painted.is_empty() else 255
			var top := Painted.is_top(a8)
			var ground: int = painted[y * PX + x] if not painted.is_empty() else 0
			if top:
				var depth := Painted.rim_depth(a8)
				if depth == 0:
					continue
				var from := 0.0 if k == FLOOR else _edge_d(K, i, x % T, y % T, false, RIM_FADE)
				share = RIM_LIGHT * (1.0 - float(depth - 1) / float(Painted.RIM_D)) * (1.0 - from / RIM_FADE)
				soft = true
			elif Painted.face_up(a8) > 0:
				# A painted face, on whichever tiles its pixels lie (its foot hangs into the floor's tile, its side
				# reaches over the next tile of rock): by its own height above its own painted foot, and by how much
				# light the ground under that foot takes. By its tile it was lit in blocks: bright below the tile's
				# line, cut off on the line beside it.
				var up := Painted.face_up(a8)
				share = clampf(1.0 - (float(up) - FACE_FULL) / (FACE_FADE - FACE_FULL), 0.0, 1.0) * _ground_share(K, x, y + up + FACE_FOOT)
				soft = true
			elif ground == 2 and LandMap.rocky(k):
				share = lerpf(LAMP_EDGE, 1.0, clampf(_edge_d(K, i, x % T, y % T, true, FLOOR_EDGE) / FLOOR_EDGE, 0.0, 1.0))
			elif k == FLOOR:
				# Toward a tunnel's mouth the floor's light comes down to LAMP_EDGE at the open ground, so it carries on
				# out over the moor with no edge.
				share = lerpf(LAMP_EDGE, 1.0, clampf(_edge_d(K, i, x % T, y % T, true, FLOOR_EDGE) / FLOOR_EDGE, 0.0, 1.0))
				if floored.get_pixel(x, y).a < 0.5:
					share = minf(share, 0.7)           # grass showing at the floor's ragged edge
			elif LandMap.rocky(k):
				if not painted.is_empty():
					share = _ground_share(K, x, y)       # (open ground showing under a wall's chipped edge)
				else:
					# The old look knows a face only by its tile: the one or two tiles of rock over a floor.
					var up := -1.0
					if K[i + KW] == FLOOR:
						up = float(T - y % T)
					elif LandMap.rocky(K[i + KW]) and K[i + 2 * KW] == FLOOR:
						up = float(2 * T - y % T)
					if up < 0.0:
						continue
					share = clampf(1.0 - (up - FACE_FULL) / (FACE_FADE - FACE_FULL), 0.0, 1.0)
					soft = true
			elif k == LandMap.WATER:
				continue
			else:
				share = LAMP_EDGE * (1.0 - _edge_d(K, i, x % T, y % T, false, LAMP_FADE) / LAMP_FADE)
			if share <= 0.0:
				continue
			var lo := mini(int(lv), 2)
			var f := lv - float(lo)
			var gain: float = lerpf(LAMP_GAIN[lo], LAMP_GAIN[lo + 1], f)
			var warm: Vector3 = (LAMP_WARM[lo] as Vector3).lerp(LAMP_WARM[lo + 1], f)
			var add: Vector3 = (LAMP_ADD[lo] as Vector3).lerp(LAMP_ADD[lo + 1], f) / 255.0
			if soft:
				gain = 1.0 + (gain - 1.0) * 0.42
				warm = Vector3.ONE + (warm - Vector3.ONE) * 0.5
				add *= 0.4
			if share < 1.0:
				gain = 1.0 + (gain - 1.0) * share
				warm = Vector3.ONE + (warm - Vector3.ONE) * share
				add *= share
			# (The alpha is kept: the painted look's mark of the rock's top.)
			lit.set_pixel(x, y, Color(minf(c.r * gain * warm.x + add.x, 1.0), minf(c.g * gain * warm.y + add.y, 1.0), minf(c.b * gain * warm.z + add.z, 1.0), 1.0 if painted.is_empty() else c.a))
