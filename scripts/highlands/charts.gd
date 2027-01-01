extends Node
## The squad's map of the Highlands: a small one in the top right corner, and the whole of it on M (version 56).
##
## Darren, 24 November 2026, after playing version 55: "need a small map top right so can see what fog of war has
## been cleared. and a full map using M button."
##
## Claude's choices, until Darren says otherwise (they are listed in the README and the Game Bible):
##   - What has been seen is what has been on the screen: an oval a little wider than the screen around its middle
##     (REVEAL), worked out four times a second. It is the world's, saved with it, and shared by the whole squad.
##   - The small map is one screen pixel to a tile, 80 tiles a side (two screens wide), around the middle of the
##     screen; the quests' list moves down under it.
##   - Its colours are the land's own (the Highlands kit's palette): moor green ground (ochre before version 131), pale footpaths, blue-grey rock,
##     lighter dug floor, dark water. Ore is drawn as the rock it is in, so the map stays plain. Land nobody has
##     seen is the dark of the screens' plates.
##   - Marks: each player as a dot in their colour, the cave mouth as a small pale arch. The whole map adds the
##     names of the places somebody has seen.
##   - The whole map stops the game, like the inventory. It opens and closes on M (or a click of the right stick,
##     when that is not the test setup's weapon swap); Esc, B and Start close it too.
##   - Online (on hold) has no map yet.
##
## Version 57, Darren, 24 November: "add map reveal to the lab and click on it to teleport. can only teleport to ground
## walkable". The lab's switch (LAB_MAP) draws the whole land as seen, on both maps, without counting it as seen in the
## world's save (switched off, the map is what the squad has really seen again); and while it is on, a click on the
## whole map takes the squad there. Only to ground somebody can stand on: a click on rock, water or a trunk goes to the
## nearest such ground within GO_NEAR tiles, or else the map says "Can't go there" and stays open. (Claude's choices.)
##
## Version 59, Darren, 25 November: "the smoke signal should show on the map not just floating there". While Pip is
## caged, the Roost's smoke is on both maps, seen or not, once the smith has told of it (28 December: smoke_word.gd): a
## small grey plume rising over a spark of its fire. On the small map it stays just inside the edge while the Roost is
## farther off, so it shows the way; the whole map always takes the Roost in, with the word "Smoke" by it until the Roost
## itself has been seen. (Claude's choices: the look,
## the word, and that the map widens to take it in.)
##
## Darren, 26 December: "map names too big cant see under them, and mark locations on map like the keepers watchpost with
## an icon when the player finds it, they can hover the icon to see what it is. for my tresting i have all revealed
## though". So no name stands on the whole map any more: each place somebody has found has an icon (`pins`), and what it
## is called shows on a small slip while the mouse, or a controller's cursor, is on it. (Claude's choices: the names are
## gone until asked for rather than only smaller; the other marks, a waystone, an ember, the smoke, say what they are the
## same way; on a controller the left stick moves the cursor, which slows over an icon, and the cross hops from icon to
## icon; with the lab's switch on, A goes there as a click does.)

const Net := preload("res://scripts/net/net.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Herbalist := preload("res://scripts/forest/herbalist.gd")
const Art := preload("res://scripts/art.gd")
const Pad := preload("res://scripts/input_setup.gd")      # (which controller button does what)
const Hud := preload("res://scripts/ui/hud.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const MapMarks := preload("res://scripts/highlands/map_marks.gd")
const MapHills := preload("res://scripts/highlands/map_hills.gd")

const SCREEN := Vector2(640, 360)
const MARGIN := 10.0
const VIEW := 80                   # the small map: tiles a side, one screen pixel each
var sight := 1.0                     # how many times as far is seen (the Night-eye potion: brews.gd)
const REVEAL := Vector2(22.0, 13.5)   # half the width and height of what is seen, in tiles (the screen is 40 by 22.5)
const LOOK := 0.25                 # seconds between looks
const TILE := 32.0                 # world units in a tile
const INK := Color("#e8e4bc")
const DIM := Color("#8ba688")
const FAINT := Color("#5f8072")
const AMBER := Color("#ffc850")
const PLATE := Color("#19142a")
const SHADOW := Color(0.06, 0.04, 0.09, 0.9)
const FOG := 15                    # the palette's entry for land nobody has seen
const GO_NEAR := 3                 # the lab's click: how far (tiles) it looks for ground to stand on
const NOTE_TIME := 2.0
## The smoke's mark (the Art builder's smoke and fire colours).
const SMOKE_COLS := [Color8(168, 174, 152), Color8(140, 136, 148), Color8(108, 122, 124)]
const FIRE_COLS := [Color8(255, 200, 80), Color8(240, 106, 42)]
const SLIDE_COLS := [Color8(168, 160, 148), Color8(118, 108, 104), Color8(78, 70, 74)]   # a rockslide's mark (version 74)

## The lab (version 57): 1 shows the whole map, and a click on the whole map takes the squad there.
static var LAB_MAP := 0

## Each kind of land's colour on the map, from the Highlands kit's palette (art/highlands/kit.json). Version 131 (the
## moor green ground, Darren: "I like green ground B"): grass, scrub, heath and the yard toned as the art thread toned
## the ground's paintings (grass hue +30 degrees, saturation x 0.60; earth saturation x 0.66, value x 0.80), the grass
## kept lighter than the paintings' (value x 0.88, not 0.74) so the map still reads on its dark plate, and the paths
## pale as they were (Claude's choices). The ochre ones were a68e52, 8a7448 and 6a5642.
const COLOURS := {
	LandMap.GRASS: "899266", LandMap.SCRUB: "747957", LandMap.HEATH: "747957", LandMap.PATH: "dcc888",
	LandMap.YARD: "554a40", LandMap.WATER: "1a5654", LandMap.ROCK: "2b3247", LandMap.TIN: "2b3247",
	LandMap.COPPER: "2b3247", LandMap.FLOOR: "446264", LandMap.SCREE: "6e6a7c",
}
## And under the snow round the Hound Den (version 62): the snow's own ramp (art/highlands/snow/kit.json), the water
## frozen to ice; rock, paths, the yard and dug floor as they are.
const SNOW_COLOURS := {
	LandMap.GRASS: "b6c0c4", LandMap.SCRUB: "8a96a8", LandMap.HEATH: "8a96a8", LandMap.WATER: "6a8a9c", LandMap.SCREE: "8a96a8",
}
## On the paper map (version 161, the Overseer: the land's edge "in brown rather than navy") the rock is brown ink
## and the scree at its foot a paler one (Claude's colours). Snow keeps its own.
const PAPER_COLOURS := { LandMap.ROCK: "6b4f36", LandMap.TIN: "6b4f36", LandMap.COPPER: "6b4f36", LandMap.SCREE: "8c7a60" }
const PAPER_SNOW := "8b919c"        # the rock under the snow there (Claude's)
## What the named places are called on the whole map.
const PLACE_NAMES := {
	"quarry": "Old Quarry", "watchpost": "Keeper's Watchpost", "roost": "Slinger Roost", "den": "Hound Den",
	"cairns": "Cairn Field", "gorge": "Echo Gorge", "fault": "The Fault", "scrapyard": "Rattlecrown's Scrapyard",
}

const Crafted := preload("res://scripts/ui/crafted.gd")
const Signs := preload("res://scripts/forest/forest_signs.gd")
## The whole map's frame, its paper (version 160), and how tall the slip with a name is.
const FRAME := Rect2(8, 8, 624, 336)
const PAPER := Rect2(19, 19, 602, 314)
const SLIP_H := 13.0

## The places' icons: one strip of square cells and its book, {"cell": 16, "order": [names]}. A picture pixel is a dot.
const ICONS := "ui/map/icons.png"
const ICONS_BOOK := "ui/map/icons.json"
const ICON_APART := 14.0             # two icons nearer than this (dots) are drawn a little aside from each other ...
const ICON_ASIDE := 9.0              # ... but never farther than this from where they are
const POINT_SPEED := 190.0           # the controller's cursor: dots a second with the stick pushed all the way ...
const POINT_SLOW := 0.4              # ... and this share of it over an icon, so it is easy to stop on one
const STICK_DEAD := 0.25

const SHADER := """
shader_type canvas_item;
uniform sampler2D seen : filter_nearest;
uniform sampler2D palette : filter_nearest;
uniform sampler2D snow : filter_nearest;
uniform bool all_seen = false;
uniform bool clear_dark = false;
// The whole map lies on paper (version 160): what nobody has seen is not drawn at all, and what has been seen fades
// into the paper over FADE dots, never cut off (version 161). `dots`: the screen's dots to a tile.
uniform bool on_paper = false;
uniform float dots = 1.0;
// The rock is drawn as hills (map_hills.gd): r the light on a slope (half: level), g a ridge's ink.
uniform sampler2D hills : filter_linear;
uniform bool hilly = false;
uniform vec4 whole = vec4(0.0);      // (the lab's switch shows it all: the land's own edges, in the picture's tiles, fade then)
// Another biome's ground (biomes.gd): what colour of its own a tile has there (0: the Highlands' own).
uniform sampler2D woods : filter_nearest;
uniform sampler2D woods_colours : filter_nearest;
uniform vec4 woods_box = vec4(0.0);  // (its corner and size, in the picture's tiles)
const int FADE = 7;
const bool rocky[16] = { ROCKY };
const float GRAIN[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
// How far this dot is from what nobody has seen: 0 beside it, 1 from FADE dots in.
float inland(vec2 dot_at, vec2 size) {
	if (all_seen) {
		vec2 at = (dot_at + 0.5) / dots;
		vec2 in_by = min(at - whole.xy, whole.zw - at) * dots;
		return clamp(min(in_by.x, in_by.y) / float(FADE * 2), 0.0, 1.0);
	}
	for (int r = 1; r <= FADE; r++) {
		for (int n = 0; n < 12; n++) {
			float a = float(n) * 0.5235988;
			if (texture(seen, (dot_at + 0.5 + vec2(cos(a), sin(a)) * float(r)) / (size * dots)).r < 0.5) {
				return float(r - 1) / float(FADE);
			}
		}
	}
	return 1.0;
}
void fragment() {
	int k = int(texture(TEXTURE, UV).r * 255.0 + 0.5);
	bool s = texture(seen, UV).r > 0.5 || all_seen;
	int row = texture(snow, UV).r > 0.5 ? 1 : 0;
	COLOR = texelFetch(palette, ivec2(s ? k : 15, s ? row : 0), 0);
	if (clear_dark && max(COLOR.r, max(COLOR.g, COLOR.b)) < 70.0 / 255.0) {
		COLOR.a = 0.0;
	}
	int own = 0;
	if (s && woods_box.z > 0.0) {
		vec2 at = floor(UV * vec2(textureSize(seen, 0))) - woods_box.xy;
		if (min(at.x, at.y) >= 0.0 && at.x < woods_box.z && at.y < woods_box.w) {
			own = int(texelFetch(woods, ivec2(at), 0).r * 255.0 + 0.5);
			if (own > 0) { COLOR = texelFetch(woods_colours, ivec2(own, 0), 0); }
		}
	}
	if (on_paper) {
		vec2 size = vec2(textureSize(seen, 0));
		vec2 dot_at = floor(UV * size * dots);
		float grain = (GRAIN[(int(dot_at.y) % 4) * 4 + int(dot_at.x) % 4] + 0.5) / 16.0;
		COLOR.a = s ? min(floor(inland(dot_at, size) * 4.0 + grain) / 4.0, 1.0) : 0.0;
		if (hilly && s && rocky[k] && own == 0) {
			vec2 hill = texture(hills, (dot_at + 0.5) / (size * dots)).rg;
			bool white = (texture(snow, UV).r - 0.5) * 2.0 > grain;
			// (Three lights and three shades, a dot wholly one or the other, as everything on the paper is.)
			float lit = clamp(floor((hill.r - 0.5) * 6.0 + grain), -3.0, 3.0) / 3.0;
			vec3 light = white ? vec3(0.90, 0.92, 0.92) : vec3(0.80, 0.68, 0.48);
			vec3 shade = white ? vec3(0.30, 0.33, 0.42) : vec3(0.20, 0.13, 0.11);
			COLOR.rgb = texelFetch(palette, ivec2(k, white ? 1 : 0), 0).rgb;
			COLOR.rgb = lit > 0.0 ? mix(COLOR.rgb, light, lit * 0.42) : mix(COLOR.rgb, shade, -lit * 0.42);
			COLOR.rgb = mix(COLOR.rgb, shade, hill.g > 0.45 ? 0.45 : 0.0);
		}
	}
}
"""

var title := "Map of the Highlands"
var game                           # the Highlands (highlands.gd), or whichever land this is the map of
var map: LandMap
var players: Array = []
var rig                            # the camera (camera_rig.gd)
var allowed := true                # the game says whether the whole map may be opened now
var can_swap := false              # the test setup's weapon swap has the right stick's click
## THE WHOLE MAP ON A CONTROLLER (version 138, the Overseer's pick, shown to Darren 22 December): where a click of the
## right stick swaps the weapon, HOLDING it for MAP_HOLD seconds opens the whole map instead, and a tap still swaps
## (the swap is now on letting go: `swap_tapped`, which highlands.gd answers). Where nothing swaps, a click opens
## the map at once, as before. With the map open the click shuts it either way.
const MAP_HOLD := 0.35
signal swap_tapped(device: int)
var _stick_at := {}                # a controller -> the clock when its right stick went down (a tap or a hold yet to be told)

var corner_mat: ShaderMaterial     # the small map's own copy of the map's look (version 135)
var explored := PackedByteArray()  # by LandMap.key: 255 where somebody has seen the land, 0 where nobody has
var is_open := false
var clock := 0.0
var _look := 0.0
var _seen_dirty := true:
	set(on):
		_seen_dirty = on
		if on:
			_spans.clear()
var _spans := {}                   # a part of the land (Rect2i) to what of it has been seen (`_span`): kept until more is
var _dug := -1
var _found := -1                    # how many places hidden in the rock had been found when the map was last drawn
var seen_img: Image
var seen_tex: ImageTexture
var kinds_img: Image
var kinds_tex: ImageTexture
var mat: ShaderMaterial
var corner: Control                # the small map's frame
var corner_land: Control           # its land (drawn by the shader)
var corner_marks: Control          # and the marks over it
var screen: Control
var _opened_at := 0.0
var note := ""                     # a line on the whole map ("Can't go there"), for NOTE_TIME
var note_until := -9.0
var point := Vector2(-99, -99)     # what is pointed at on the whole map: the mouse, or the controller's cursor (dots)
var by_pad := false                # the cursor is the controller's (it is drawn then: the mouse has its own)
var _push := {}                    # a controller -> where its left stick is pushed
var marks := MapMarks.new()        # the small marks on the whole map (map_marks.gd)
var hilly := true                  # (not the forest: its colours and its solid ground are other things)
var hills := MapHills.new()        # and its rock as hills (map_hills.gd)
var _woods                         # another biome's colours (forest_on_map.gd; null: none is there) ...
var _woods_map: LandMap            # ... its map, and how much of it had been dug when they were drawn
var _woods_dug := 0
var _woods_tex: ImageTexture
var nav                            # the enemies' way-finding grid (nav.gd): which tiles can be stood on


## Where the snow lies, a tile to a pixel (255 under snow), for the maps to show it.
static func snow_image(m: LandMap) -> Image:
	var data := PackedByteArray()
	data.resize(LandMap.COUNT)
	var c := Snow.centre(m)
	if c != Vector2.INF:
		var r := int(Snow.REACH + Snow.EDGE * 4.0) + 2
		for y in range(maxi(floori(c.y) - r, LandMap.LOW), mini(floori(c.y) + r + 1, LandMap.END)):
			for x in range(maxi(floori(c.x) - r, LandMap.LOW), mini(floori(c.x) + r + 1, LandMap.END)):
				var deep := Snow.depth(m, x + 0.5, y + 0.5)
				if deep > 0.0:
					data[LandMap.key(x, y)] = 128 + int(clampf(deep, 0.0, 1.0) * 127.0)       # (over half: snow. How deep: the hills on the whole map whiten bit by bit)
	return Image.create_from_data(LandMap.ROW, LandMap.ROW, false, Image.FORMAT_R8, data)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if explored.size() != LandMap.COUNT:
		explored = PackedByteArray()
		explored.resize(LandMap.COUNT)
	var pal := Image.create(16, 2, false, Image.FORMAT_RGBA8)
	pal.fill(Color(PLATE, 0.86))
	for k in COLOURS:
		pal.set_pixel(int(k), 0, Color(str(COLOURS[k])))
		pal.set_pixel(int(k), 1, Color(str(SNOW_COLOURS.get(k, COLOURS[k]))))
	pal.set_pixel(FOG, 0, Color(PLATE, 0.86))
	seen_img = Image.create_from_data(LandMap.ROW, LandMap.ROW, false, Image.FORMAT_R8, explored)
	seen_tex = ImageTexture.create_from_image(seen_img)
	kinds_img = Image.create_from_data(LandMap.ROW, LandMap.ROW, false, Image.FORMAT_R8, map.kinds)
	kinds_tex = ImageTexture.create_from_image(kinds_img)
	_dug = map.dug.size()
	_found = map.opened.size()
	var shader := Shader.new()
	shader.code = SHADER.replace("ROCKY", ", ".join(range(16).map(func(k): return "true" if LandMap.rocky(k) else "false")))
	mat = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("seen", seen_tex)
	mat.set_shader_parameter("palette", ImageTexture.create_from_image(pal))
	mat.set_shader_parameter("snow", ImageTexture.create_from_image(snow_image(map)))
	mat.set_shader_parameter("hills", hills.tex)
	mat.set_shader_parameter("hilly", hilly)
	if hilly:
		hills.ask(map)
	marks.game = game
	marks.charts = self
	marks.map = map
	# The small map, with the HUD.
	var low := CanvasLayer.new()
	low.layer = 5
	add_child(low)
	corner = Control.new()
	corner.size = SCREEN
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	low.add_child(corner)
	corner.draw.connect(_draw_corner)
	corner_land = Control.new()
	corner_land.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner_land.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# (Version 135: the small map is a little see-through, the unseen land and the rock left out: its own copy.)
	corner_mat = mat.duplicate()
	corner_mat.set_shader_parameter("clear_dark", true)
	for k in PAPER_COLOURS:
		pal.set_pixel(int(k), 0, Color(str(PAPER_COLOURS[k])))
		pal.set_pixel(int(k), 1, Color(PAPER_SNOW if LandMap.rocky(k) else str(SNOW_COLOURS.get(k, PAPER_COLOURS[k]))))
	mat.set_shader_parameter("palette", ImageTexture.create_from_image(pal))
	corner_land.material = corner_mat
	corner.add_child(corner_land)
	corner_land.draw.connect(_draw_corner_land)
	corner_marks = Control.new()
	corner_marks.size = SCREEN
	corner_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_child(corner_marks)
	corner_marks.draw.connect(_draw_corner_marks)
	# The whole map, over everything but the pause menu.
	var high := CanvasLayer.new()
	high.layer = 11
	add_child(high)
	screen = Control.new()
	screen.size = SCREEN
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.visible = false
	high.add_child(screen)
	screen.draw.connect(_draw_screen)


# --- What has been seen -----------------------------------------------------------------------

## Called on the game's physics tick: look around four times a second.
func tick(delta: float) -> void:
	_look -= delta
	if _look > 0.0:
		return
	_look = LOOK
	marks.tick()
	if Net.online():
		# (Each player's screen shows other land, and both computers' maps must hold the same: what either has seen.)
		for p in players:
			if is_instance_valid(p):
				reveal(p.global_position)
		return
	reveal(_middle())


## The middle of what is on the screen (world units).
func _middle() -> Vector2:
	if rig != null and is_instance_valid(rig) and rig.camera != null and rig.camera.is_inside_tree():
		return rig.view_rect().get_center()
	var sum := Vector2.ZERO
	var n := 0
	for p in players:
		if is_instance_valid(p):
			sum += p.global_position
			n += 1
	return sum / float(n) if n > 0 else Vector2(LandMap.MID, LandMap.MID) * TILE


## Mark as seen the oval of land around `at` (world units).
func reveal(at: Vector2) -> void:
	var c := at / TILE
	var wide := REVEAL * sight
	var x0 := maxi(floori(c.x - wide.x), LandMap.LOW)
	var x1 := mini(ceili(c.x + wide.x), LandMap.END - 1)
	var y0 := maxi(floori(c.y - wide.y), LandMap.LOW)
	var y1 := mini(ceili(c.y + wide.y), LandMap.END - 1)
	for y in range(y0, y1 + 1):
		var dy := (float(y) + 0.5 - c.y) / wide.y
		if dy * dy > 1.0:
			continue
		var half := wide.x * sqrt(1.0 - dy * dy)
		var a := maxi(floori(c.x - half + 0.5), x0)
		var b := mini(floori(c.x + half - 0.5), x1)
		var row := LandMap.key(0, y)
		for x in range(a, b + 1):
			if explored[row + x] == 0:
				explored[row + x] = 255
				_seen_dirty = true


## Everything within `r` tiles of `at` (world units) comes out of the fog: a waystone was mended there (waystones.gd).
func clear_round(at: Vector2, r: float) -> void:
	var c := at / TILE
	for y in range(maxi(floori(c.y - r), LandMap.LOW), mini(ceili(c.y + r), LandMap.END - 1) + 1):
		for x in range(maxi(floori(c.x - r), LandMap.LOW), mini(ceili(c.x + r), LandMap.END - 1) + 1):
			if explored[LandMap.key(x, y)] == 0 and (Vector2(x, y) + Vector2(0.5, 0.5)).distance_to(c) <= r:
				explored[LandMap.key(x, y)] = 255
				_seen_dirty = true


## Has somebody seen tile (x, y)?
func seen(x: int, y: int) -> bool:
	return LandMap.WHOLE.has_point(Vector2i(x, y)) and explored[LandMap.key(x, y)] != 0


## Is tile (x, y) drawn on the maps? What has been seen, or all of it while the lab's switch is on.
func shows(x: int, y: int) -> bool:
	return lab_on() or seen(x, y)


func lab_on() -> bool:
	return int(LAB_MAP) >= 1


## How many tiles have been seen (for the checks).
func seen_count() -> int:
	return explored.count(255)


## Another biome's ground is there now (biomes.gd): `its` says what colours it has (forest_on_map.gd), `own` is its map.
func land_came(its, own: LandMap) -> void:
	_dug = -1
	_woods = its
	_woods_map = own
	_woods_dug = 0                     # (what was dug and opened before is coloured at the next look)
	var img := Image.create_from_data(its.box.size.x, its.box.size.y, false, Image.FORMAT_R8, its.codes)
	_woods_tex = ImageTexture.create_from_image(img)
	var colours := ImageTexture.create_from_image(its.colours())
	for m: ShaderMaterial in [mat, corner_mat]:
		m.set_shader_parameter("woods", _woods_tex)
		m.set_shader_parameter("woods_colours", colours)
		m.set_shader_parameter("woods_box", Vector4(its.box.position.x - LandMap.LOW, its.box.position.y - LandMap.LOW, its.box.size.x, its.box.size.y))


## What has been dug there since has the colour of what it is now.
func _refresh_woods() -> void:
	if _woods_map == null or _woods_map.dug.size() + _woods_map.opened.size() == _woods_dug:
		return
	_woods_dug = _woods_map.dug.size() + _woods_map.opened.size()
	_dug = -1
	var tiles: Array = _woods_map.dug.keys()
	for v in _woods_map.opened:
		tiles.append_array(_woods_map.veils[int(v)]["tiles"])
	for i: int in tiles:
		var at: Vector2i = LandMap.tile(i) - _woods.box.position
		_woods.codes[at.y * _woods.box.size.x + at.x] = _woods.in_world(_woods_map, i)
	_woods_tex.update(Image.create_from_data(_woods.box.size.x, _woods.box.size.y, false, Image.FORMAT_R8, _woods.codes))


## What every tile is, as the maps draw it.
func _drawn() -> PackedByteArray:
	if _woods == null:
		return map.kinds
	var out := map.kinds.duplicate()
	for i: int in _woods.bare:
		out[i] = LandMap.ROCK
	return out


## Bring the pictures up to date with what has been seen and dug.
func _refresh() -> void:
	if _seen_dirty:
		_seen_dirty = false
		seen_img.set_data(LandMap.ROW, LandMap.ROW, false, Image.FORMAT_R8, explored)
		seen_tex.update(seen_img)
	_refresh_woods()
	if map.dug.size() != _dug or map.opened.size() != _found:
		_dug = map.dug.size()
		_found = map.opened.size()
		kinds_img.set_data(LandMap.ROW, LandMap.ROW, false, Image.FORMAT_R8, _drawn())
		kinds_tex.update(kinds_img)


# --- The whole map, on M ------------------------------------------------------------------------

func can_open() -> bool:
	return allowed and not Net.screen_up(get_tree())


func open() -> bool:
	if is_open or not can_open():
		return false
	is_open = true
	_opened_at = clock
	if hilly:
		hills.ask(map)
	Net.pause(get_tree(), true)
	_refresh()
	_push.clear()
	by_pad = Crafted.on_pad(players, clampi(Net.me(), 0, maxi(players.size() - 1, 0)))
	_open_on()
	point = _first_point() if by_pad else screen.get_local_mouse_position()
	screen.visible = true
	screen.queue_redraw()
	Sounds.play(self, "ui_open", "click", -10.0, 0.8)
	return true


func close() -> void:
	if not is_open:
		return
	is_open = false
	screen.visible = false
	Net.pause(get_tree(), false)
	Sounds.play(self, "ui_back", "click", -14.0, 0.7)


func _input(event: InputEvent) -> void:
	if is_open and event is InputEventMouseMotion:
		by_pad = false
		point = (screen.make_input_local(event) as InputEventMouseMotion).position
		return
	if is_open and event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis == JOY_AXIS_LEFT_X or jm.axis == JOY_AXIS_LEFT_Y:
			var to: Vector2 = _push.get(jm.device, Vector2.ZERO)
			to[0 if jm.axis == JOY_AXIS_LEFT_X else 1] = jm.axis_value
			_push[jm.device] = to
		return
	if is_open and event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		if clock - _opened_at >= 0.12 and close_rect().has_point((screen.make_input_local(event) as InputEventMouseButton).position):
			close()
			return
		if lab_on() and clock - _opened_at >= 0.12:
			point = (screen.make_input_local(event) as InputEventMouseButton).position
			click(point)
		return
	var stick: bool = Pad.is_pad(event, "whole_map")
	if stick and can_swap and not is_open:
		# A tap or a hold: told when it is let go, or when MAP_HOLD has passed (_process).
		if event.is_pressed():
			# (A friend's open chest keeps nobody else from swapping weapons: highlands.gd says whose tap counts.)
			if not Net.screen_up(get_tree()) or not (Net.online() or get_tree().paused):
				_stick_at[event.device] = clock
		elif _stick_at.has(event.device):
			_stick_at.erase(event.device)
			swap_tapped.emit(event.device)
		return
	if not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed() or event.is_echo():
		return
	var toggles: bool = (event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_M) \
		or (stick and (is_open or not can_swap))
	if is_open:
		get_viewport().set_input_as_handled()
		if clock - _opened_at < 0.12:
			return
		var shuts := toggles
		if event is InputEventKey:
			shuts = shuts or (event as InputEventKey).physical_keycode in [KEY_ESCAPE, KEY_BACKSPACE]
		else:
			shuts = shuts or Pad.is_pad(event, "menu_back") or Pad.is_pad(event, "pause")
		if shuts:
			close()
			return
		var way := _hop_way(event)
		if way != Vector2.ZERO:
			hop(way)
		elif lab_on() and Pad.is_pad(event, "menu_place"):
			click(point)
	elif toggles and open():
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	hills.settle()


func _process(delta: float) -> void:
	clock += delta
	for device in _stick_at.keys():
		if clock - float(_stick_at[device]) >= MAP_HOLD:
			_stick_at.erase(device)        # held: the whole map, and no swap when it is let go
			if Pad.pad_button(device, "whole_map"):
				open()
	if mat != null:
		mat.set_shader_parameter("all_seen", lab_on())
	if corner_mat != null:
		corner_mat.set_shader_parameter("all_seen", lab_on())
		corner_mat.set_shader_parameter("clear_dark", Hud.fresh(players.size()))
	var shown := _corner_shown()
	corner.visible = shown
	if shown:
		_refresh()
		corner.queue_redraw()
		corner_land.queue_redraw()
		corner_marks.queue_redraw()
	hills.look()
	if is_open:
		_move_point(delta)
		screen.queue_redraw()


# --- Pointing at things on the whole map ------------------------------------------------------------

## Where the controller's cursor starts: on the first player.
func _first_point() -> Vector2:
	var l := layout()
	var dest: Rect2 = l[0]
	for p in players:
		if is_instance_valid(p):
			var at: Vector2 = dest.position + (p.global_position / TILE - (l[1] as Rect2).position) * float(l[2])
			return at.clamp(dest.position, dest.end)
	return dest.get_center()


## The controller's cursor goes where the left stick is pushed (the farthest pushed one), slower over an icon.
func _move_point(delta: float) -> void:
	var push := Vector2.ZERO
	for device in _push:
		if (_push[device] as Vector2).length() > push.length():
			push = _push[device]
	if push.length() < STICK_DEAD:
		if not by_pad and clock - _opened_at > 0.4:
			_shift(_against(point) * MOVE_SPEED * delta)
		return
	if not by_pad:
		by_pad = true
		point = point.clamp(PAPER.position, PAPER.end)
	var on := pointed(pins(), point)
	var over: bool = not on.is_empty() and not on.has("small")      # (there are too many small ones to be slowed by each)
	point += push.limit_length(1.0) * POINT_SPEED * (POINT_SLOW if over else 1.0) * delta
	# (Against the paper's edge the map moves under the cursor instead.)
	var band := PAPER.grow(-EDGE * 2.0)
	var past := point - point.clamp(band.position, band.end)
	if past != Vector2.ZERO:
		point -= _shift(past.sign() * minf(past.length(), MOVE_SPEED * delta) if absf(past.x * past.y) < 0.01 else past.limit_length(MOVE_SPEED * delta))
	point = point.clamp(PAPER.position, PAPER.end)


## Which way an arrow key or a controller's cross asks the cursor to hop; ZERO: none of them.
func _hop_way(event: InputEvent) -> Vector2:
	if event is InputEventKey:
		match (event as InputEventKey).physical_keycode:
			KEY_LEFT: return Vector2.LEFT
			KEY_RIGHT: return Vector2.RIGHT
			KEY_UP: return Vector2.UP
			KEY_DOWN: return Vector2.DOWN
	else:
		# (The cross, as the equipment bar has it: input_setup.gd.)
		for row in [["tool_prev", Vector2.LEFT], ["tool_next", Vector2.RIGHT], ["bar_weapon", Vector2.UP], ["bar_back", Vector2.DOWN]]:
			if Pad.is_pad(event, row[0]):
				return row[1]
	return Vector2.ZERO


## The cursor hops to the nearest thing that way: what lies straight ahead counts as nearer than what lies aside.
func hop(way: Vector2) -> void:
	by_pad = true
	var list := pins(true)
	var on := pointed(list, point)
	var from: Vector2 = on["at"] if not on.is_empty() else point.clamp(PAPER.position, PAPER.end)
	var best := {}
	var least := INF
	for pin in list:
		if pin.has("small"):
			continue
		var to: Vector2 = (pin["at"] as Vector2) - from
		var ahead := to.dot(way)
		if ahead < 2.0:
			continue
		var aside := absf(to.dot(way.orthogonal()))
		if ahead + aside * 2.0 < least:
			least = ahead + aside * 2.0
			best = pin
	if not best.is_empty():
		point = best["at"]
		var band := PAPER.grow(-EDGE * 2.0)
		point -= _shift(point - point.clamp(band.position, band.end))
		Sounds.play(self, "ui_move", "click", -18.0, 1.1)


## Everything on the whole map that has a name: [{id, text, at (where it is drawn, dots), reach (how near the cursor
## must be), icon (it has one of the places' pictures)}]. Your own cave, each place somebody has found (or all of them
## while the lab's switch is on), and the smaller marks (those of map_marks.gd have "small": true, and come last).
## `beyond`: also those the paper does not hold now.
func pins(beyond := false) -> Array:
	var l := layout()
	var dest: Rect2 = l[0]
	var src: Rect2 = l[1]
	var scale: float = l[2]
	var out: Array = []
	var add := func(id: String, text: String, tile: Vector2, reach := 5.0, icon := false, aside := Vector2.ZERO) -> void:
		var at: Vector2 = dest.position + (tile - src.position) * scale + aside
		if beyond or dest.has_point(at):
			out.append({"id": id, "text": text, "at": at.round(), "reach": reach, "icon": icon})
	add.call("cave", "Your cave", Vector2(map.mouth) + Vector2(0.5, 0.0), 8.0, true)
	var smoke := smoke_tile()
	for name in PLACE_NAMES:
		if not map.sites.has(name):
			continue
		var at: Vector2 = map.sites[name]["at"]
		if shows(floori(at.x), floori(at.y)):
			# (While Pip is caged the Roost's icon stands under its smoke, which goes up from it.)
			var burns: bool = name == "roost" and smoke != Vector2.INF
			add.call(name, str(PLACE_NAMES[name]), smoke if burns else at, 8.0, true, Vector2(0, 8) if burns else Vector2.ZERO)
	var deep: Dictionary = game.deep_plan if game != null and "deep_plan" in game else {}
	if deep.get("ok", false) and shows(deep["front"].x, deep["front"].y):
		add.call("deep", "Deep Quarry", Vector2(deep["front"]) + Vector2(0.5, 0.5), 8.0, true)
	for p in _woods_map.places if _woods_map != null else []:       # (Hollowoak Forest's, by the same rule)
		if shows(floori(p["at"].x), floori(p["at"].y)) and game.biomes.has_found(p["id"]):
			add.call(p["id"], p["name"], Vector2(p["at"]), 8.0, true)
	for m in _asked_for():
		add.call(m["id"], m["text"], m["at"], m["r"] * scale)
	var ways = game.waystones if game != null and "waystones" in game else null
	if ways != null:
		for m in ways.marks(true):
			add.call("waystone", "Waystone" if m[1] else "Broken waystone", m[0])
	_set_apart(out, dest if not beyond else dest.grow(5000.0))
	if smoke != Vector2.INF and not out.any(func(o): return o["id"] == "roost"):
		add.call("smoke", "Smoke", smoke, 7.0, false, Vector2(0, -5))
	if light_tile() != Vector2.INF:
		add.call("light", "The light", light_tile(), 7.0, false, Vector2(0, -4))
	var events = game.events if game != null and "events" in game else null
	var falling = game.ember_fall if game != null and "ember_fall" in game else null
	if events != null and is_instance_valid(events):
		for m in events.marks() + (falling.marks() if falling != null else []):
			add.call(str(m[1]), "Rockslide" if str(m[1]) == "slide" else "Fallen ember", m[0])
	var den = game.den if game != null and "den" in game else null
	if den != null and den.nib != null:
		for c in den.nib.crosses():
			add.call("cache", "Buried cache", c)
	return out + marks.pins(out, l)


## Icons that would lie over each other are moved aside, each a little (no farther than ICON_ASIDE from its place).
func _set_apart(list: Array, dest: Rect2) -> void:
	var home := list.map(func(o): return o["at"])
	for turn in 24:
		var moved := false
		for i in list.size():
			for j in range(i + 1, list.size()):
				var want := ICON_APART if list[i]["icon"] and list[j]["icon"] else ICON_APART - 3.0
				var gap: Vector2 = list[j]["at"] - list[i]["at"]
				if gap.length() >= want:
					continue
				var way := gap.normalized() if gap.length() > 0.5 else Vector2(1, 0).rotated(float(i))
				var by := way * (want - gap.length()) * 0.5
				list[i]["at"] = _held((list[i]["at"] as Vector2) - by, home[i], dest)
				list[j]["at"] = _held((list[j]["at"] as Vector2) + by, home[j], dest)
				moved = true
		if not moved:
			break
	for o in list:
		o["at"] = (o["at"] as Vector2).round()


static func _held(at: Vector2, home: Vector2, dest: Rect2) -> Vector2:
	return (home + (at - home).limit_length(ICON_ASIDE)).clamp(dest.position, dest.end)


## What is at a point of the screen among `list`: the nearest within its reach, or {}.
func pointed(list: Array, at: Vector2) -> Dictionary:
	var best := {}
	var least := INF
	for pin in list:
		var d: float = (pin["at"] as Vector2).distance_to(at)
		if d <= float(pin["reach"]) + 1.0 and d < least and not (pin.has("small") and not best.is_empty()):
			least = d
			best = pin
	return best


## Where the slip with a thing's name lies: over it, or under it at the top of the paper; never off the paper.
func slip_rect(pin: Dictionary) -> Rect2:
	var wide := ceilf(Crafted.Plain.width(str(pin["text"]), "small")) + 12.0
	var at: Vector2 = pin["at"]
	var up: float = (float(pin["reach"]) + 4.0) + SLIP_H
	var y := at.y - up if at.y - up >= PAPER.position.y + 6.0 else at.y + float(pin["reach"]) + 5.0
	return Rect2(clampf(roundf(at.x - wide * 0.5), PAPER.position.x + 4.0, PAPER.end.x - wide - 4.0), roundf(y), wide, SLIP_H)


## One of the places' icons, its middle at `c`. Without its picture: the small pale arch the cave mouth always had.
func _draw_icon(ci: CanvasItem, id: String, c: Vector2) -> void:
	var book := Art.json(ICONS_BOOK)
	var cell := float(book.get("cell", 16))
	var k: int = (book.get("order", []) as Array).find(id)
	var tex: Texture2D = Art.texture(ICONS) if k >= 0 else null
	if k < 0 and _woods_map != null:
		k = (Art.json("forest/signs.json").get("order", []) as Array).find(Signs.SIGNS.get(id, id))
		tex = Art.texture("forest/icons.png") if k >= 0 else null
	if tex != null:
		ci.draw_texture_rect_region(tex, Rect2(c - Vector2(cell, cell) * 0.5, Vector2(cell, cell)), Rect2(cell * float(k), 0.0, cell, cell))
	else:
		_draw_arch(ci, c)


## A small pale arch: the way down to the forge.
func _draw_arch(ci: CanvasItem, c: Vector2) -> void:
	ci.draw_rect(Rect2(c + Vector2(-3, -4), Vector2(7, 5)), PLATE)
	ci.draw_rect(Rect2(c + Vector2(-2, -3), Vector2(5, 4)), INK)
	ci.draw_rect(Rect2(c + Vector2(-1, -2), Vector2(3, 3)), PLATE)


## The controller's cursor: a small open cross in pale gold on dark, so what it is on shows through its middle.
func _draw_point(ci: CanvasItem, c: Vector2) -> void:
	c = c.round()
	for way in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var a: Vector2 = c + way * 3.0
		var b: Vector2 = c + way * 6.0
		ci.draw_rect(Rect2(a, Vector2.ONE).merge(Rect2(b, Vector2.ONE)).grow(1.0), Color(PLATE, 0.85))
	for way in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ci.draw_rect(Rect2(c + way * 3.0, Vector2.ONE).merge(Rect2(c + way * 6.0, Vector2.ONE)), Plain.SEL)


# --- The lab's click on the whole map (version 57) ----------------------------------------------

## The tile under a point of the screen on the whole map, or (-1, -1) off the land.
func tile_at(at: Vector2) -> Vector2i:
	var l := layout()
	var dest: Rect2 = l[0]
	if not dest.has_point(at):
		return LandMap.NOWHERE
	var t: Vector2 = (l[1] as Rect2).position + (at - dest.position) / float(l[2])
	return Vector2i(t.floor())


## Where the squad would land for a click on `tile`: itself if it can be stood on, else the nearest tile that can
## within GO_NEAR, else (-1, -1).
func landing(tile: Vector2i) -> Vector2i:
	if tile == LandMap.NOWHERE or not map.all_ground().has_point(tile):
		return LandMap.NOWHERE
	if nav != null:
		var free: Vector2i = nav.nearest_free(tile, GO_NEAR)
		return free if free != LandMap.NOWHERE and map.walkable(free.x, free.y) else LandMap.NOWHERE
	for r in GO_NEAR + 1:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and map.walkable(tile.x + dx, tile.y + dy):
					return tile + Vector2i(dx, dy)
	return LandMap.NOWHERE


## The lab's click at a point of the screen: the squad goes there (and the map closes), or the map says why not.
func click(at: Vector2) -> bool:
	if not is_open or not lab_on():
		return false
	var to := landing(tile_at(at))
	if to == LandMap.NOWHERE:
		note = "Can't go there"
		note_until = clock + NOTE_TIME
		Sounds.play(self, "ui_no", "click", -8.0, 0.6)
		return false
	go_to(to)
	close()
	return true


## Put the whole squad on `tile` (the second and later players on the free tiles nearest it).
func go_to(tile: Vector2i) -> void:
	var taken: Array = []
	for p in players:
		if not is_instance_valid(p):
			continue
		var t := tile
		if not taken.is_empty():
			t = _free_beside(tile, taken)
		taken.append(t)
		p.global_position = (Vector2(t) + Vector2(0.5, 0.5)) * TILE
		p.velocity = Vector2.ZERO
		p.reset_physics_interpolation()
	if game != null:
		if game.rig != null:
			game.rig.snap()
		if game.land != null:
			game.land.jumped()          # (version 145: covered until it is painted)
		if game.has_method("_swallow_presses"):
			game._swallow_presses()
	reveal((Vector2(tile) + Vector2(0.5, 0.5)) * TILE)
	Sounds.play(self, "ui_choose", "pickup", -9.0, 0.6)


func _free_beside(tile: Vector2i, taken: Array) -> Vector2i:
	for r in range(1, GO_NEAR + 2):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var t := tile + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == r and not (t in taken) and map.walkable(t.x, t.y) and (nav == null or nav.is_free(t)):
					return t
	return tile


# --- What is saved (with the world) ---------------------------------------------------------

func world_data() -> Dictionary:
	var box := _seen_box()
	var rows := PackedByteArray()
	for y in range(box.position.y, box.end.y):
		var from := LandMap.key(box.position.x, y)
		rows.append_array(explored.slice(from, from + box.size.x))
	return {"seen": Marshalls.raw_to_base64(rows.compress(FileAccess.COMPRESSION_DEFLATE)), "camps": marks.data(),
		"seen_box": [box.position.x, box.position.y, box.size.x, box.size.y]}


## The box of tiles that holds all that has been seen (one tile, unseen, where nothing has).
func _seen_box() -> Rect2i:
	var x0 := LandMap.ROW
	var x1 := 0
	var y0 := LandMap.ROW
	var y1 := 0
	for y in LandMap.ROW:
		var row := explored.slice(y * LandMap.ROW, (y + 1) * LandMap.ROW)
		var first := row.find(255)
		if first >= 0:
			x0 = mini(x0, first)
			x1 = maxi(x1, row.rfind(255) + 1)
			y0 = mini(y0, y)
			y1 = y + 1
	return Rect2i(x0 + LandMap.LOW, y0 + LandMap.LOW, x1 - x0, y1 - y0) if x1 > x0 else Rect2i(map.mouth, Vector2i.ONE)


## The camps crossed out, for the two computers of an online game to compare.
func net_state() -> Array:
	return marks.net_state()


## And back. A save from before version 56, or one that does not read, leaves the land unseen.
func set_world_data(d: Dictionary) -> void:
	marks.set_data(d.get("camps"))
	if not d.get("seen") is String:
		return
	# (Before the land grew past the Highlands all of it was saved, 768 tiles by 768 from tile (0, 0).)
	var b = d.get("seen_box", [0, 0, LandMap.SIZE, LandMap.SIZE])
	if not b is Array or b.size() != 4:
		return
	var box := Rect2i(int(b[0]), int(b[1]), int(b[2]), int(b[3]))
	var text := str(d["seen"])
	if box.size.x < 1 or box.size.y < 1 or not LandMap.WHOLE.encloses(box) or text.length() % 4 != 0 or not RegEx.create_from_string("^[A-Za-z0-9+/]*={0,2}$").search(text):
		return
	var raw := Marshalls.base64_to_raw(text)
	if raw.is_empty():
		return
	var rows := raw.decompress(box.size.x * box.size.y, FileAccess.COMPRESSION_DEFLATE)
	if rows.size() != box.size.x * box.size.y:
		return
	var back := PackedByteArray()
	var before := box.position.x - LandMap.LOW
	var after := PackedByteArray()
	after.resize(LandMap.ROW - before - box.size.x)
	var ahead := PackedByteArray()
	ahead.resize(before)
	var above := PackedByteArray()
	above.resize((box.position.y - LandMap.LOW) * LandMap.ROW)
	back.append_array(above)
	for y in box.size.y:
		back.append_array(ahead)
		back.append_array(rows.slice(y * box.size.x, (y + 1) * box.size.x))
		back.append_array(after)
	back.resize(LandMap.COUNT)
	explored = back
	_seen_dirty = true
	if seen_img != null:
		_refresh()


# --- Looks only ---------------------------------------------------------------------------------

func _corner_shown() -> bool:
	if game != null and "room" in game and game.room != null and game.room.over_map():
		return false                  # (the forge room is there now)
	if Net.screen_up(get_tree()) or is_open or Hud.covered:      # (version 135: it hides while a menu is open)
		return false
	if game != null and game.ui != null and (game.ui.busy() or game.ui.fade > 0.5):
		return false
	return true


## Where the small map is on the screen: the top right corner, or under the second player's bars.
func rect() -> Rect2:
	var y := 10.0 if players.size() < 2 or Hud.fresh(players.size()) else 78.0
	return Rect2(SCREEN.x - MARGIN - float(VIEW), y, float(VIEW), float(VIEW))


## The tile at the small map's top left corner: it is kept on the middle of the screen.
func corner_from() -> Vector2:
	return (_middle() / TILE - Vector2(VIEW, VIEW) * 0.5).floor()


func _draw_corner() -> void:
	var r := rect()
	# The no-plates look (version 135, one player): no frame, the map a little see-through over a soft shade.
	corner_land.self_modulate.a = 0.85 if Hud.fresh(players.size()) else 1.0
	if Hud.fresh(players.size()):
		Plain.shade(corner, r.grow(1.0), 80.0 / 255.0, 3)
	elif not Art.draw_nine(corner, "swing/ui/well.png", r.grow(3.0), 3):
		corner.draw_rect(r.grow(3.0), PLATE)
	if day_shown():
		_draw_day(corner, day_rect())


## THE DAY STRIP (version 73): under the small map, the whole of a day and a night as a thin strip, the day pale,
## dusk and dawn in their steps, the night dark, and a mark for now that walks along it, so a glance says how long
## until the dark (when the land grows dangerous: night.gd). A stand-in drawn in code until the Art builder draws one.
const DAY_COL := Color("#c9c39a")
const DUSK_COL := Color("#7c7890")
const NIGHT_COL := Color("#3c3a6e")
const DAY_TALL := 3.0

## Is the strip there? (Only while day and night go round, and not while a check holds the night.)
func day_shown() -> bool:
	return LandLight.ALWAYS_DAY <= 0 and LandLight.fixed < 0.0


## Where the strip is: right under the small map's frame, as wide as the map.
func day_rect() -> Rect2:
	var r := rect()
	return Rect2(r.position.x, r.end.y + 6.0, r.size.x, DAY_TALL)


func _draw_day(ci: CanvasItem, d: Rect2) -> void:
	ci.draw_rect(d.grow(1.0), PLATE)
	# The day's parts, as LandLight.night_at has them: six tenths day, a tenth dusk, two tenths night, a tenth dawn.
	var parts := [[0.0, 0.6, DAY_COL], [0.6, 0.7, DUSK_COL], [0.7, 0.9, NIGHT_COL], [0.9, 1.0, DUSK_COL]]
	for part in parts:
		var x0 := roundf(d.position.x + d.size.x * float(part[0]))
		var x1 := roundf(d.position.x + d.size.x * float(part[1]))
		ci.draw_rect(Rect2(x0, d.position.y, x1 - x0, d.size.y), part[2])
	var x := roundf(d.position.x + d.size.x * clampf(LandLight.share(), 0.0, 0.999))
	ci.draw_rect(Rect2(x - 1.0, d.position.y - 2.0, 3.0, d.size.y + 4.0), PLATE)
	ci.draw_rect(Rect2(x, d.position.y - 1.0, 1.0, d.size.y + 2.0), AMBER)


func _draw_corner_land() -> void:
	var r := rect()
	corner_land.position = r.position
	corner_land.size = r.size
	corner_land.draw_texture_rect_region(kinds_tex, Rect2(Vector2.ZERO, r.size), Rect2(corner_from() - Vector2(LandMap.WHOLE.position), Vector2(VIEW, VIEW)))


func _draw_corner_marks() -> void:
	_draw_marks(corner_marks, rect(), corner_from(), 1.0)


## The marks and the players, over land drawn at `scale` screen pixels a tile from `top_left` (tiles) in `r`.
## Marks past the edge are kept just inside it. (The whole map draws the cave, the places and the waystones from `pins`,
## where they keep clear of each other.)
func _draw_marks(ci: CanvasItem, r: Rect2, top_left: Vector2, scale: float) -> void:
	var inside := r.grow(-2.0)
	# The Roost's smoke (version 59): kept inside the edge, its plume included, when it is farther off.
	var smoke := smoke_tile()
	if smoke != Vector2.INF:
		var at := r.position + (smoke - top_left) * scale
		var room := Rect2(r.position + Vector2(4.0, 13.0), r.size - Vector2(8.0, 15.0))
		_draw_smoke(ci, Vector2(clampf(at.x, room.position.x, room.end.x), clampf(at.y, room.position.y, room.end.y)))
	var cave := r.position + (Vector2(map.mouth) + Vector2(0.5, 1.0) - top_left) * scale
	if ci == corner_marks and inside.has_point(cave):
		_draw_arch(ci, cave.round())
	# The land's events (version 74, events.gd): a rockslide's fallen rocks, the embers lying on the moor. Only where
	# they are on this map (never kept at its edge: a ring of embers round the small map would only clutter it).
	var events = game.events if game != null and "events" in game else null
	var falling = game.ember_fall if game != null and "ember_fall" in game else null
	if events != null and is_instance_valid(events):
		for m in events.marks() + (falling.marks() if falling != null else []):
			var at: Vector2 = r.position + ((m[0] as Vector2) - top_left) * scale
			if inside.has_point(at):
				_draw_event(ci, at.round(), str(m[1]))
	# The light to follow (greenwood_light.gd), kept inside the edge when it is farther off, as the Roost's smoke is.
	var light := light_tile()
	if light != Vector2.INF:
		var room := inside.grow_individual(-4.0, -10.0, -4.0, -2.0)
		var at: Vector2 = r.position + (light - top_left) * scale
		_draw_light(ci, Vector2(clampf(at.x, room.position.x, room.end.x), clampf(at.y, room.position.y, room.end.y)))
	# The waystones the squad knows of (waystones.gd): a small standing stone, amber once it is mended.
	var ways = game.waystones if game != null and "waystones" in game else null
	if ways != null and ci == corner_marks:
		for m in ways.marks(false):
			var at: Vector2 = r.position + ((m[0] as Vector2) - top_left) * scale
			if inside.has_point(at):
				_draw_stone(ci, at.round(), bool(m[1]))
	# A buried cache that has been found and not dug: a small red cross, as Pip scratches it (nib.gd).
	var den = game.den if game != null and "den" in game else null
	if den != null and den.nib != null:
		for c in den.nib.crosses():
			var at: Vector2 = r.position + ((c as Vector2) - top_left) * scale
			if inside.has_point(at):
				_draw_cross(ci, at.round())
	if ci == corner_marks:                 # (dropped Memory and the goblin after it: map_marks.gd `whose`)
		for m in marks.whose():
			var at: Vector2 = r.position + ((m[1] as Vector2) - top_left) * scale
			if inside.grow(-4.0).has_point(at):
				marks._put(ci, m[0], m[3], at)
	for m in _asked_for():
		Herbalist.draw_mark(ci, m, r, top_left, scale)
	for i in players.size():
		var p = players[i]
		if not is_instance_valid(p):
			continue
		var at: Vector2 = r.position + (p.global_position / TILE - top_left) * scale
		at = Vector2(clampf(at.x, inside.position.x, inside.end.x), clampf(at.y, inside.position.y, inside.end.y)).round()
		var col: Color = Art.PLAYER_COLORS[i % Art.PLAYER_COLORS.size()]
		if p.is_down:
			col = Color(col, 0.5)
		ci.draw_rect(Rect2(at - Vector2(2, 2), Vector2(5, 5)), PLATE)
		ci.draw_rect(Rect2(at - Vector2(1, 1), Vector2(3, 3)), col)


## What the forest's herbalist has drawn on the maps (biomes.gd).
func _asked_for() -> Array:
	return game.biomes.marks() if game != null and "biomes" in game and game.biomes != null else []


## A waystone's mark at `c` (screen pixels): a standing stone, grey while it is broken, its spiral amber once it is lit.
func _draw_stone(ci: CanvasItem, c: Vector2, lit: bool) -> void:
	ci.draw_rect(Rect2(c + Vector2(-3, -5), Vector2(6, 8)), PLATE)
	ci.draw_rect(Rect2(c + Vector2(-2, -4), Vector2(4, 6)), INK if lit else SLIDE_COLS[0])
	ci.draw_rect(Rect2(c + Vector2(-1, -3), Vector2(2, 3)), FIRE_COLS[0] if lit else SLIDE_COLS[2])


const CROSS_COL := Color("#a8483a")

func _draw_cross(ci: CanvasItem, c: Vector2) -> void:
	ci.draw_rect(Rect2(c + Vector2(-3, -3), Vector2(7, 7)), Color(PLATE, 0.75))
	for k in range(-2, 3):
		ci.draw_rect(Rect2(c + Vector2(k, k), Vector2(1, 1)), CROSS_COL)
		ci.draw_rect(Rect2(c + Vector2(k, -k), Vector2(1, 1)), CROSS_COL)


## An event's mark at `c` (screen pixels), with the plates' dark round it so it reads on any ground: a rockslide is a
## little heap of grey rocks, an ember a small amber spark (brighter now and then). Stand-ins drawn in code.
func _draw_event(ci: CanvasItem, c: Vector2, what: String) -> void:
	if what == "slide":
		ci.draw_rect(Rect2(c + Vector2(-4, -3), Vector2(9, 5)), PLATE)
		ci.draw_rect(Rect2(c + Vector2(-2, -4), Vector2(5, 1)), PLATE)
		ci.draw_rect(Rect2(c + Vector2(-3, -1), Vector2(7, 2)), SLIDE_COLS[1])
		ci.draw_rect(Rect2(c + Vector2(-2, -2), Vector2(2, 1)), SLIDE_COLS[0])
		ci.draw_rect(Rect2(c + Vector2(1, -2), Vector2(2, 1)), SLIDE_COLS[0])
		ci.draw_rect(Rect2(c + Vector2(-1, -3), Vector2(3, 1)), SLIDE_COLS[0])
		ci.draw_rect(Rect2(c + Vector2(0, -1), Vector2(1, 1)), SLIDE_COLS[2])
	elif what == "ember":
		# A small spark (a cross, not a square, so it is never taken for a player).
		var bright := int(clock * 3.0) % 3 == 0
		ci.draw_rect(Rect2(c + Vector2(-2, -1), Vector2(5, 3)), PLATE)
		ci.draw_rect(Rect2(c + Vector2(-1, -2), Vector2(3, 5)), PLATE)
		ci.draw_rect(Rect2(c + Vector2(-1, 0), Vector2(3, 1)), FIRE_COLS[0])
		ci.draw_rect(Rect2(c + Vector2(0, -1), Vector2(1, 3)), FIRE_COLS[0])
		ci.draw_rect(Rect2(c, Vector2(1, 1)), Color.WHITE.lerp(FIRE_COLS[0], 0.4) if bright else FIRE_COLS[1])


## Where the forge's light stands far off (tiles), while it is there to be followed (greenwood_light.gd); INF: it is not.
func light_tile() -> Vector2:
	var light = game.light_on if game != null and "light_on" in game else null
	return light.foot / TILE if light != null and is_instance_valid(light) and light.leads() else Vector2.INF


## Its mark, its foot at `c` (screen pixels): a small upright ray, brighter at the foot, on the plates' dark.
func _draw_light(ci: CanvasItem, c: Vector2) -> void:
	c = c.round()
	ci.draw_rect(Rect2(c + Vector2(-2, -9), Vector2(5, 11)), Color(PLATE, 0.7))
	for k in 9:
		var a := 1.0 - float(k) / 10.0
		ci.draw_rect(Rect2(c + Vector2(0, -k), Vector2(1, 1)), Color(1.0, 0.93, 0.76, a))
		if k < 5:
			ci.draw_rect(Rect2(c + Vector2(-1, -k), Vector2(3, 1)), Color(0.96, 0.74, 0.44, a * 0.5))
	ci.draw_rect(Rect2(c + Vector2(-1, 0), Vector2(3, 1)), FIRE_COLS[0])


## Where the Roost's smoke rises from (tiles), while Pip is caged; INF when there is none (he is out, or this land has
## no Roost) or while the smith has not told of it yet (smoke_word.gd: a new world's map starts blank).
func smoke_tile() -> Vector2:
	var folk = game.folk if game != null and "folk" in game else null
	if folk == null or not is_instance_valid(folk) or int(folk.pip) != 0 or not folk.has_roost() or folk.smoke_word.waits():
		return Vector2.INF
	return folk.smoke_feet() / TILE


## The smoke's mark, its fire at `foot` (screen pixels): a spark of fire and three small puffs going up from it, each a
## little paler as it goes and gone at the top, with the plates' dark under every pixel so it reads on any ground.
func _draw_smoke(ci: CanvasItem, foot: Vector2) -> void:
	var c := foot.round()
	var shapes: Array = []          # [rect, colour]
	var flick := int(clock * 5.0) % 2
	shapes.append([Rect2(c + Vector2(-1, -1), Vector2(3, 2)), FIRE_COLS[1]])
	shapes.append([Rect2(c + Vector2(0, -2 + flick), Vector2(1, 2 - flick)), FIRE_COLS[0]])
	for k in 4:
		var t := fposmod(clock * 0.5 + float(k) / 4.0, 1.0)
		var at := c + Vector2(-roundf(t * 2.0), -4.0 - roundf(t * 10.0))
		var col: Color = SMOKE_COLS[mini(int(t * 3.0), 2)]
		col.a = 1.0 if t < 0.7 else (1.0 - t) / 0.3
		if t < 0.3:
			shapes.append([Rect2(at + Vector2(-1, -1), Vector2(2, 2)), col])
		elif t < 0.6:
			shapes.append([Rect2(at + Vector2(-1, -1), Vector2(3, 2)), col])
			shapes.append([Rect2(at + Vector2(0, -2), Vector2(1, 1)), col])
		else:
			shapes.append([Rect2(at + Vector2(-2, -1), Vector2(4, 2)), col])
			shapes.append([Rect2(at + Vector2(-1, -2), Vector2(2, 1)), col])
	for sh in shapes:
		var back := Color(PLATE, (sh[1] as Color).a)
		ci.draw_rect((sh[0] as Rect2).grow(1.0), back)
	for sh in shapes:
		ci.draw_rect(sh[0], sh[1])


## The whole map: the land somebody has seen, as big as it fits.
func area() -> Rect2:
	return Rect2(24.0, 34.0, 592.0, 294.0)


## With another biome on it the whole map is wider than the paper: it stays as big as the Highlands alone are drawn, opens
## on whoever opened it, and moves when the cursor is pushed against an edge (Claude's: small enough to show all of it at
## once it was half that size, too small to read on a Steam Deck).
const EDGE := 16.0                 # dots from the paper's edge where the mouse moves the map ...
const MOVE_SPEED := 260.0          # ... and dots a second it moves at most
const MORE_COL := Color("#efe0b8")
var _view := Vector2.INF           # the tile in the middle of the paper (INF: wherever the players are)


func _open_on() -> void:
	_view = _middle() / TILE
	var p = players[clampi(Net.me(), 0, players.size() - 1)] if not players.is_empty() else null
	if is_instance_valid(p):
		_view = p.global_position / TILE


## Moves the map under the paper by `by` dots (only where there is more of it that way). -> how far it went.
func _shift(by: Vector2) -> Vector2:
	var was: Array = layout()
	if not was[3]:
		return Vector2.ZERO
	_view = (was[1] as Rect2).get_center() + by / float(was[2])
	var now: Array = layout()
	_view = (now[1] as Rect2).get_center()
	return ((now[1] as Rect2).position - (was[1] as Rect2).position) * float(was[2])


## How far past the paper's edge band `at` lies, 0 to 1 each way: the way the mouse moves the map.
func _against(at: Vector2) -> Vector2:
	var out := Vector2.ZERO
	for a in 2:
		var low := PAPER.position[a] + EDGE - at[a]
		var high := at[a] - (PAPER.end[a] - EDGE)
		out[a] = clampf(high / EDGE, 0.0, 1.0) - clampf(low / EDGE, 0.0, 1.0)
	return out


## Small arrows on the paper's edges, where there is more of the land that way.
func _draw_more(ci: CanvasItem, src: Rect2) -> void:
	var all_ := shown_tiles()
	var mid := PAPER.get_center()
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var more := (all_.end - src.end).dot(d) if d.x + d.y > 0.0 else (all_.position - src.position).dot(d)
		if more < 1.0:
			continue
		var at := mid + d * (PAPER.size * 0.5 - Vector2(12, 12)) + (Vector2(0, 8) if d == Vector2.UP else Vector2.ZERO)
		for ink: Array in [[1.5, PLATE], [0.0, MORE_COL]]:
			for k in range(-1, 6) if ink[0] > 0.0 else range(0, 5):
				var line := d.orthogonal().abs() * minf(5.0 - k + ink[0], 6.0)
				ci.draw_rect(Rect2((at + d * k - line).floor(), line * 2.0 + Vector2.ONE), ink[1])


## The part of the land there is to show (tiles): everything that has been seen, with a little room around it.
func shown_tiles() -> Rect2:
	return _shown_in(map.all_ground())


func _shown_in(region: Rect2i) -> Rect2:
	if lab_on():
		return Rect2(region).grow(2.0)
	var span := _span(region)
	var lo := span.position
	var hi := span.end - Vector2i.ONE
	if span.size == Vector2i.ZERO:
		lo = map.mouth - Vector2i(20, 12)
		hi = map.mouth + Vector2i(20, 12)
	var r := Rect2(Vector2(lo), Vector2(hi - lo) + Vector2.ONE).grow(6.0)
	# The Roost's smoke, while there is any, is always on it (version 59), with room for its plume above it.
	var smoke := smoke_tile()
	if smoke != Vector2.INF:
		r = r.merge(Rect2(smoke - Vector2(8.0, 10.0), Vector2(16.0, 14.0)))
	if light_tile() != Vector2.INF:
		r = r.merge(Rect2(light_tile() - Vector2(8.0, 10.0), Vector2(16.0, 14.0)))
	for m in _asked_for():
		r = r.merge(Rect2(m["at"], Vector2.ZERO).grow(m["r"] + 6.0))
	# Never closer than three screen pixels a tile.
	var a := area()
	var least := a.size / 3.0
	if r.size.x < least.x:
		r = r.grow_individual((least.x - r.size.x) * 0.5, 0.0, (least.x - r.size.x) * 0.5, 0.0)
	if r.size.y < least.y:
		r = r.grow_individual(0.0, (least.y - r.size.y) * 0.5, 0.0, (least.y - r.size.y) * 0.5)
	return r


## The tiles of `region` round everything that has been seen of it (no size: nothing has). A look through all of it, so the answer is kept:
## the open map asks several times a frame.
func _span(region: Rect2i) -> Rect2i:
	if not _spans.has(region):
		var lo := LandMap.WHOLE.end
		var hi := LandMap.WHOLE.position - Vector2i.ONE
		for y in range(region.position.y, region.end.y):
			var row := explored.slice(LandMap.key(region.position.x, y), LandMap.key(region.end.x, y))
			var first := row.find(255)
			if first < 0:
				continue
			var last := row.rfind(255)
			lo = Vector2i(mini(lo.x, region.position.x + first), mini(lo.y, y))
			hi = Vector2i(maxi(hi.x, region.position.x + last), maxi(hi.y, y))
		_spans[region] = Rect2i(lo, hi - lo + Vector2i.ONE) if hi.x >= lo.x else Rect2i()
	return _spans[region]


## Screen pixels a tile when `src` is to fit. Whole ones once there is room for two or more; between one and two it
## fills the space, so the map is not drawn needlessly small.
func _scale_of(src: Rect2) -> float:
	var scale := minf(area().size.x / src.size.x, area().size.y / src.size.y)
	return floorf(scale) if scale >= 2.0 else scale


## Where the whole map is drawn: [the rectangle on the screen, the tiles it shows, screen pixels a tile, whether there is more
## of it than the paper holds].
func layout() -> Array:
	var a := area()
	var src := shown_tiles()
	var scale := _scale_of(src)
	if _woods_map != null:
		var own := _scale_of(_shown_in(map.region))
		if own > scale + 0.01:
			return _part_of(src.grow_individual(12.0 / own, 30.0 / own, 12.0 / own, 12.0 / own), own)      # (room for a mark at its edge, clear of the name's plate)
	var size := src.size * scale
	return [Rect2((a.position + (a.size - size) * 0.5).round(), size), src, scale, false]


## The part of `src` round `_view` that fills the paper at `scale`.
func _part_of(src: Rect2, scale: float) -> Array:
	var size := PAPER.size / scale
	var from := (_view if _view != Vector2.INF else _middle() / TILE) - size * 0.5
	for a in 2:
		from[a] = src.get_center()[a] - size[a] * 0.5 if src.size[a] <= size[a] else clampf(from[a], src.position[a], src.end[a] - size[a])
	return [PAPER, Rect2((from * scale).round() / scale, size), scale, true]


## The paper tag at the frame's top right: how the map is shut (and, with the lab's switch, what a click does). The
## buttons' own pictures since version 161.
func close_items() -> Array:
	var pad: bool = by_pad and Crafted.on_pad(players, 0)
	var out: Array = [["pad_b" if pad else "key:M", "close"]]
	if lab_on():
		out.push_front(["pad_a" if pad else "mouse_left", "go there"])
	if pad:
		out.push_front(["stick_l", "point"])
	return out


func close_rect() -> Rect2:
	var wide := maxf(ceilf(Crafted.Plain.prompts_width(close_items())) + 26.0, 70.0)
	return Rect2(618.0 - wide, 2, wide, 21)


func _draw_screen() -> void:
	if not is_open:
		return
	# A sheet of paper in a wooden frame, its name on a brass plate (version 160: scripts/ui/crafted.gd).
	screen.material = null
	Crafted.backdrop(screen)
	Crafted.piece(screen, "map_paper", PAPER)
	Crafted.piece(screen, "map_frame", FRAME)
	var l := layout()
	var dest: Rect2 = l[0]
	var src: Rect2 = l[1]
	var scale: float = l[2]
	# The land, drawn by a child so the plate and the words keep their own looks.
	var land := screen.get_node_or_null("Land") as Control
	if land == null:
		land = Control.new()
		land.name = "Land"
		land.mouse_filter = Control.MOUSE_FILTER_IGNORE
		land.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		land.material = mat
		land.draw.connect(func(): land.draw_texture_rect_region(kinds_tex, Rect2(Vector2.ZERO, land.size), land.get_meta("src")))
		screen.add_child(land)
	land.position = dest.position
	land.size = dest.size
	land.set_meta("src", Rect2(src.position - Vector2(LandMap.WHOLE.position), src.size))      # (the picture begins at the whole land's corner)
	mat.set_shader_parameter("on_paper", true)
	mat.set_shader_parameter("dots", scale)
	var ground := map.all_ground()
	mat.set_shader_parameter("whole", Vector4(ground.position.x, ground.position.y, ground.end.x, ground.end.y) - Vector4.ONE * LandMap.LOW)
	land.queue_redraw()
	# The marks and the names go over it, on a child drawn after it.
	var over := screen.get_node_or_null("Over") as Control
	if over == null:
		over = Control.new()
		over.name = "Over"
		over.size = SCREEN
		over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		over.draw.connect(_draw_over)
		screen.add_child(over)
	over.set_meta("dest", dest)
	over.set_meta("src", src)
	over.set_meta("scale", scale)
	over.queue_redraw()


func _draw_over() -> void:
	var over := screen.get_node("Over") as Control
	var dest: Rect2 = over.get_meta("dest")
	var src: Rect2 = over.get_meta("src")
	var scale: float = over.get_meta("scale")
	var list := pins()
	var on := pointed(list, point)
	for pin in list:
		if pin.has("small") and not pin["id"] in MapMarks.WHOSE:
			marks.draw(over, pin)
	for pin in list:
		if pin["icon"]:
			_draw_icon(over, pin["id"], pin["at"])
		elif pin["id"] == "waystone":
			_draw_stone(over, pin["at"], pin["text"] == "Waystone")
	_draw_marks(over, dest, src.position, scale)
	for pin in list:
		if pin["id"] in MapMarks.WHOSE:
			marks.draw(over, pin)
	if layout()[3]:
		_draw_more(over, src)
	# What is pointed at: its name on a small slip.
	if not on.is_empty():
		var r := slip_rect(on)
		var around := 8.5 if on["icon"] else float(on["reach"]) + 1.0
		Plain.box(over, Rect2(on["at"], Vector2.ZERO).grow(around), 4, Color(0, 0, 0, 0), Plain.SEL, 2)
		Crafted.piece(over, "slip", r)
		Crafted.ink(over, r.position + Vector2(0.0, 1.0), str(on["text"]), "small", Crafted.INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	Crafted.plate(over, Rect2(22, 2, 170, 22), title)
	var shut := close_rect()
	Crafted.piece(over, "price_tag", shut)
	Crafted.prompts(over, shut.get_center() + Vector2(2.0, 0.0), close_items(), Crafted.INK)
	if clock < note_until and note != "":
		var wide := Crafted.Plain.width(note, "text") + 24.0
		var r := Rect2(floorf((SCREEN.x - wide) * 0.5), 314, wide, 15)
		Crafted.piece(over, "slip", r)
		Crafted.ink(over, r.position + Vector2(0.0, 1.0), note, "text", Crafted.BAD, HORIZONTAL_ALIGNMENT_CENTER, wide)
	# The lab's click: where it would take the squad.
	if lab_on():
		var to := landing(tile_at(point))
		if to != LandMap.NOWHERE:
			var c := (dest.position + (Vector2(to) + Vector2(0.5, 0.5) - src.position) * scale).round()
			over.draw_rect(Rect2(c - Vector2(3, 3), Vector2(7, 7)), AMBER, false, 1.0)
	if by_pad and on.is_empty():         # (on something, the frame round it says so)
		_draw_point(over, point)
