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
## caged, the Roost's smoke is on both maps, seen or not: a small grey plume rising over a spark of its fire. On the
## small map it stays just inside the edge while the Roost is farther off, so it shows the way; the whole map always
## takes the Roost in, with the word "Smoke" by it until the Roost itself has been seen. (Claude's choices: the look,
## the word, and that the map widens to take it in.)

const Net := preload("res://scripts/net/net.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Art := preload("res://scripts/art.gd")
const Pad := preload("res://scripts/input_setup.gd")      # (which controller button does what)
const Hud := preload("res://scripts/ui/hud.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")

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
## What the named places are called on the whole map.
const PLACE_NAMES := {
	"quarry": "Old Quarry", "watchpost": "Keeper's Watchpost", "roost": "Slinger Roost", "den": "Hound Den",
	"cairns": "Cairn Field", "gorge": "Echo Gorge", "fault": "The Fault", "scrapyard": "Rattlecrown's Scrapyard",
}

const Crafted := preload("res://scripts/ui/crafted.gd")
## The whole map's frame, its paper, and how tall the slip with a place's name is (version 160).
const FRAME := Rect2(8, 8, 624, 336)
const PAPER := Rect2(19, 19, 602, 314)
const SLIP_H := 14.0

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
uniform vec4 whole = vec4(0.0);      // (the lab's switch shows it all: the land's own edges, in tiles, fade then)
const int FADE = 7;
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
	if (on_paper) {
		vec2 size = vec2(textureSize(seen, 0));
		vec2 dot_at = floor(UV * size * dots);
		float grain = (GRAIN[(int(dot_at.y) % 4) * 4 + int(dot_at.x) % 4] + 0.5) / 16.0;
		COLOR.a = s ? min(floor(inland(dot_at, size) * 4.0 + grain) / 4.0, 1.0) : 0.0;
	}
}
"""

var game                           # the Highlands (highlands.gd)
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
var explored := PackedByteArray()  # SIZE x SIZE: 255 where somebody has seen the land, 0 where nobody has
var is_open := false
var clock := 0.0
var _look := 0.0
var _seen_dirty := true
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
var nav                            # the enemies' way-finding grid (nav.gd): which tiles can be stood on


## Where the snow lies, a tile to a pixel (255 under snow), for the maps to show it.
static func snow_image(m: LandMap) -> Image:
	var data := PackedByteArray()
	data.resize(LandMap.SIZE * LandMap.SIZE)
	var c := Snow.centre(m)
	if c != Vector2.INF:
		var r := int(Snow.REACH + Snow.EDGE * 4.0) + 2
		for y in range(maxi(int(c.y) - r, 0), mini(int(c.y) + r + 1, LandMap.SIZE)):
			for x in range(maxi(int(c.x) - r, 0), mini(int(c.x) + r + 1, LandMap.SIZE)):
				if Snow.depth(m, x + 0.5, y + 0.5) > 0.0:
					data[y * LandMap.SIZE + x] = 255
	return Image.create_from_data(LandMap.SIZE, LandMap.SIZE, false, Image.FORMAT_R8, data)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if explored.size() != LandMap.SIZE * LandMap.SIZE:
		explored = PackedByteArray()
		explored.resize(LandMap.SIZE * LandMap.SIZE)
	var pal := Image.create(16, 2, false, Image.FORMAT_RGBA8)
	pal.fill(Color(PLATE, 0.86))
	for k in COLOURS:
		pal.set_pixel(int(k), 0, Color(str(COLOURS[k])))
		pal.set_pixel(int(k), 1, Color(str(SNOW_COLOURS.get(k, COLOURS[k]))))
	pal.set_pixel(FOG, 0, Color(PLATE, 0.86))
	seen_img = Image.create_from_data(LandMap.SIZE, LandMap.SIZE, false, Image.FORMAT_R8, explored)
	seen_tex = ImageTexture.create_from_image(seen_img)
	kinds_img = Image.create_from_data(LandMap.SIZE, LandMap.SIZE, false, Image.FORMAT_R8, map.kinds)
	kinds_tex = ImageTexture.create_from_image(kinds_img)
	_dug = map.dug.size()
	_found = map.opened.size()
	var shader := Shader.new()
	shader.code = SHADER
	mat = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("seen", seen_tex)
	mat.set_shader_parameter("palette", ImageTexture.create_from_image(pal))
	mat.set_shader_parameter("snow", ImageTexture.create_from_image(snow_image(map)))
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
		pal.set_pixel(int(k), 1, Color(str(SNOW_COLOURS.get(k, PAPER_COLOURS[k]))))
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
	var x0 := maxi(floori(c.x - wide.x), 0)
	var x1 := mini(ceili(c.x + wide.x), LandMap.SIZE - 1)
	var y0 := maxi(floori(c.y - wide.y), 0)
	var y1 := mini(ceili(c.y + wide.y), LandMap.SIZE - 1)
	for y in range(y0, y1 + 1):
		var dy := (float(y) + 0.5 - c.y) / wide.y
		if dy * dy > 1.0:
			continue
		var half := wide.x * sqrt(1.0 - dy * dy)
		var a := maxi(floori(c.x - half + 0.5), x0)
		var b := mini(floori(c.x + half - 0.5), x1)
		var row := y * LandMap.SIZE
		for x in range(a, b + 1):
			if explored[row + x] == 0:
				explored[row + x] = 255
				_seen_dirty = true


## Everything within `r` tiles of `at` (world units) comes out of the fog: a waystone was mended there (waystones.gd).
func clear_round(at: Vector2, r: float) -> void:
	var c := at / TILE
	for y in range(maxi(floori(c.y - r), 0), mini(ceili(c.y + r), LandMap.SIZE - 1) + 1):
		for x in range(maxi(floori(c.x - r), 0), mini(ceili(c.x + r), LandMap.SIZE - 1) + 1):
			if explored[y * LandMap.SIZE + x] == 0 and (Vector2(x, y) + Vector2(0.5, 0.5)).distance_to(c) <= r:
				explored[y * LandMap.SIZE + x] = 255
				_seen_dirty = true


## Has somebody seen tile (x, y)?
func seen(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < LandMap.SIZE and y < LandMap.SIZE and explored[y * LandMap.SIZE + x] != 0


## Is tile (x, y) drawn on the maps? What has been seen, or all of it while the lab's switch is on.
func shows(x: int, y: int) -> bool:
	return lab_on() or seen(x, y)


func lab_on() -> bool:
	return int(LAB_MAP) >= 1


## How many tiles have been seen (for the checks).
func seen_count() -> int:
	return explored.count(255)


## Bring the pictures up to date with what has been seen and dug.
func _refresh() -> void:
	if _seen_dirty:
		_seen_dirty = false
		seen_img.set_data(LandMap.SIZE, LandMap.SIZE, false, Image.FORMAT_R8, explored)
		seen_tex.update(seen_img)
	if map.dug.size() != _dug or map.opened.size() != _found:
		_dug = map.dug.size()
		_found = map.opened.size()
		kinds_img.set_data(LandMap.SIZE, LandMap.SIZE, false, Image.FORMAT_R8, map.kinds)
		kinds_tex.update(kinds_img)


# --- The whole map, on M ------------------------------------------------------------------------

func can_open() -> bool:
	return allowed and not Net.screen_up(get_tree())


func open() -> bool:
	if is_open or not can_open():
		return false
	is_open = true
	_opened_at = clock
	Net.pause(get_tree(), true)
	_refresh()
	screen.visible = true
	screen.queue_redraw()
	Sfx.play(self, "click", -10.0, 0.8)
	return true


func close() -> void:
	if not is_open:
		return
	is_open = false
	screen.visible = false
	Net.pause(get_tree(), false)
	Sfx.play(self, "click", -14.0, 0.7)


func _input(event: InputEvent) -> void:
	if is_open and event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		if clock - _opened_at >= 0.12 and close_rect().has_point((screen.make_input_local(event) as InputEventMouseButton).position):
			close()
			return
		if lab_on() and clock - _opened_at >= 0.12:
			click((screen.make_input_local(event) as InputEventMouseButton).position)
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
	elif toggles and open():
		get_viewport().set_input_as_handled()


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
	if is_open:
		screen.queue_redraw()


# --- The lab's click on the whole map (version 57) ----------------------------------------------

## The tile under a point of the screen on the whole map, or (-1, -1) off the land.
func tile_at(at: Vector2) -> Vector2i:
	var l := layout()
	var dest: Rect2 = l[0]
	if not dest.has_point(at):
		return Vector2i(-1, -1)
	var t: Vector2 = (l[1] as Rect2).position + (at - dest.position) / float(l[2])
	return Vector2i(t.floor())


## Where the squad would land for a click on `tile`: itself if it can be stood on, else the nearest tile that can
## within GO_NEAR, else (-1, -1).
func landing(tile: Vector2i) -> Vector2i:
	if tile.x < 0 or not map.region.has_point(tile):
		return Vector2i(-1, -1)
	if nav != null:
		var free: Vector2i = nav.nearest_free(tile, GO_NEAR)
		return free if free.x >= 0 and map.walkable(free.x, free.y) else Vector2i(-1, -1)
	for r in GO_NEAR + 1:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and map.walkable(tile.x + dx, tile.y + dy):
					return tile + Vector2i(dx, dy)
	return Vector2i(-1, -1)


## The lab's click at a point of the screen: the squad goes there (and the map closes), or the map says why not.
func click(at: Vector2) -> bool:
	if not is_open or not lab_on():
		return false
	var to := landing(tile_at(at))
	if to.x < 0:
		note = "Can't go there"
		note_until = clock + NOTE_TIME
		Sfx.play(self, "click", -8.0, 0.6)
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
	Sfx.play(self, "pickup", -9.0, 0.6)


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
	return {"seen": Marshalls.raw_to_base64(explored.compress(FileAccess.COMPRESSION_DEFLATE))}


## And back. A save from before version 56, or one that does not read, leaves the land unseen.
func set_world_data(d: Dictionary) -> void:
	if not d.get("seen") is String:
		return
	var text := str(d["seen"])
	if text.length() % 4 != 0 or not RegEx.create_from_string("^[A-Za-z0-9+/]*={0,2}$").search(text):
		return
	var raw := Marshalls.base64_to_raw(text)
	if raw.is_empty():
		return
	var back := raw.decompress(LandMap.SIZE * LandMap.SIZE, FileAccess.COMPRESSION_DEFLATE)
	if back.size() != LandMap.SIZE * LandMap.SIZE:
		return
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
	corner_land.draw_texture_rect_region(kinds_tex, Rect2(Vector2.ZERO, r.size), Rect2(corner_from(), Vector2(VIEW, VIEW)))


func _draw_corner_marks() -> void:
	_draw_marks(corner_marks, rect(), corner_from(), 1.0)


## The cave mouth and the players, over land drawn at `scale` screen pixels a tile from `top_left` (tiles) in `r`.
## Marks past the edge are kept just inside it.
func _draw_marks(ci: CanvasItem, r: Rect2, top_left: Vector2, scale: float) -> void:
	var inside := r.grow(-2.0)
	# The Roost's smoke (version 59): kept inside the edge, its plume included, when it is farther off.
	var smoke := smoke_tile()
	if smoke != Vector2.INF:
		var at := r.position + (smoke - top_left) * scale
		var room := Rect2(r.position + Vector2(4.0, 13.0), r.size - Vector2(8.0, 15.0))
		_draw_smoke(ci, Vector2(clampf(at.x, room.position.x, room.end.x), clampf(at.y, room.position.y, room.end.y)))
	var cave := r.position + (Vector2(map.mouth) + Vector2(0.5, 1.0) - top_left) * scale
	if inside.has_point(cave):
		# A small pale arch: the way down to the forge.
		var c := cave.round()
		ci.draw_rect(Rect2(c + Vector2(-3, -4), Vector2(7, 5)), PLATE)
		ci.draw_rect(Rect2(c + Vector2(-2, -3), Vector2(5, 4)), INK)
		ci.draw_rect(Rect2(c + Vector2(-1, -2), Vector2(3, 3)), PLATE)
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
	if ways != null:
		for m in ways.marks(ci != corner_marks):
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
## no Roost).
func smoke_tile() -> Vector2:
	var folk = game.folk if game != null and "folk" in game else null
	if folk == null or not is_instance_valid(folk) or int(folk.pip) != 0 or not folk.has_roost():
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


## The part of the land the whole map shows (tiles): everything that has been seen, with a little room around it.
func shown_tiles() -> Rect2:
	if lab_on():
		return Rect2(map.region).grow(2.0)
	var lo := Vector2i(LandMap.SIZE, LandMap.SIZE)
	var hi := Vector2i(-1, -1)
	var region: Rect2i = map.region
	for y in range(region.position.y, region.end.y):
		var row := explored.slice(y * LandMap.SIZE + region.position.x, y * LandMap.SIZE + region.end.x)
		var first := row.find(255)
		if first < 0:
			continue
		var last := row.rfind(255)
		lo = Vector2i(mini(lo.x, region.position.x + first), mini(lo.y, y))
		hi = Vector2i(maxi(hi.x, region.position.x + last), maxi(hi.y, y))
	if hi.x < 0:
		lo = map.mouth - Vector2i(20, 12)
		hi = map.mouth + Vector2i(20, 12)
	var r := Rect2(Vector2(lo), Vector2(hi - lo) + Vector2.ONE).grow(6.0)
	# The Roost's smoke, while there is any, is always on it (version 59), with room for its plume above it.
	var smoke := smoke_tile()
	if smoke != Vector2.INF:
		r = r.merge(Rect2(smoke - Vector2(8.0, 10.0), Vector2(16.0, 14.0)))
	if light_tile() != Vector2.INF:
		r = r.merge(Rect2(light_tile() - Vector2(8.0, 10.0), Vector2(16.0, 14.0)))
	# Never closer than three screen pixels a tile.
	var a := area()
	var least := a.size / 3.0
	if r.size.x < least.x:
		r = r.grow_individual((least.x - r.size.x) * 0.5, 0.0, (least.x - r.size.x) * 0.5, 0.0)
	if r.size.y < least.y:
		r = r.grow_individual(0.0, (least.y - r.size.y) * 0.5, 0.0, (least.y - r.size.y) * 0.5)
	return r


## Where the whole map is drawn: [the rectangle on the screen, the tiles it shows, screen pixels a tile].
func layout() -> Array:
	var a := area()
	var src := shown_tiles()
	# Whole pixels a tile once there is room for two or more; between one and two it fills the space, so the map is
	# not drawn needlessly small.
	var scale := minf(a.size.x / src.size.x, a.size.y / src.size.y)
	if scale >= 2.0:
		scale = floorf(scale)
	var size := src.size * scale
	return [Rect2((a.position + (a.size - size) * 0.5).round(), size), src, scale]


## The paper tag at the frame's top right: how the map is shut (and, with the lab's switch, what a click does). The
## buttons' own pictures since version 161.
func close_items() -> Array:
	var out: Array = [["pad_b" if Crafted.on_pad(players, 0) else "key:M", "close"]]
	if lab_on():
		out.push_front(["mouse_left", "go there"])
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
	land.set_meta("src", src)
	mat.set_shader_parameter("on_paper", true)
	mat.set_shader_parameter("dots", scale)
	mat.set_shader_parameter("whole", Vector4(map.region.position.x, map.region.position.y, map.region.end.x, map.region.end.y))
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
	# Each place's name on a slip of paper above it.
	for spot in name_spots(dest, src, scale):
		var r: Rect2 = spot["rect"]
		Crafted.piece(over, "slip", r)
		Crafted.ink(over, r.position + Vector2(0.0, 1.0), str(spot["text"]), "text", spot["col"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_draw_marks(over, dest, src.position, scale)
	Crafted.plate(over, Rect2(22, 2, 170, 22), "Map of the Highlands")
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
		var to := landing(tile_at(screen.get_local_mouse_position()))
		if to.x >= 0:
			var c := (dest.position + (Vector2(to) + Vector2(0.5, 0.5) - src.position) * scale).round()
			over.draw_rect(Rect2(c - Vector2(3, 3), Vector2(7, 7)), AMBER, false, 1.0)


## Where the whole map writes its names: "Your cave" first, then each place somebody has seen (or every place while
## the lab's switch is on). When the map is small, places stand close, so a name that would run into one already
## written goes above, below or to one side of its place instead (version 57; the first spot that is clear, else
## the one that overlaps least). Each is {text, rect, col}.
func name_spots(dest: Rect2, src: Rect2, scale: float) -> Array:
	var pix := Art.font(Art.TEXT)
	var want: Array = []
	var cave := dest.position + (Vector2(map.mouth) + Vector2(0.5, 1.0) - src.position) * scale
	if dest.has_point(cave):
		want.append({"text": "Your cave", "at": cave + Vector2(0, -13), "col": Crafted.INK})
	var smoke := smoke_tile()
	var plume := Vector2.INF       # where the smoke's mark is drawn, if it is (screen)
	# No name is written over the smoke's mark (version 63: the Overseer saw "Slinger Roost" under it): it counts as
	# a place already taken, a little wider than the mark itself.
	var placed: Array = []
	if smoke != Vector2.INF:
		var at := dest.position + (smoke - src.position) * scale
		if dest.has_point(at):
			plume = at
			placed.append({"rect": Rect2(at.round() + Vector2(-5, -18), Vector2(10, 21)), "mark": true})
	if plume != Vector2.INF and not shows(int(smoke.x), int(smoke.y)):
		want.append({"text": "Smoke", "at": plume + Vector2(0, 12), "col": Crafted.INK2})      # (clear of the spark)
	var light := light_tile()
	if light != Vector2.INF:
		var at := dest.position + (light - src.position) * scale
		if dest.has_point(at):
			placed.append({"rect": Rect2(at.round() + Vector2(-3, -10), Vector2(7, 13)), "mark": true})
			want.append({"text": "The light", "at": at + Vector2(0, 11), "col": Crafted.INK})
	# Nor over a waystone's mark (_draw_stone): a place's name stands clear of the stone beside it.
	var ways = game.waystones if game != null and "waystones" in game else null
	if ways != null:
		for m in ways.marks(true):
			var c := (dest.position + ((m[0] as Vector2) - src.position) * scale).round()
			if dest.has_point(c):
				placed.append({"rect": Rect2(c + Vector2(-3, -5), Vector2(6, 8)), "mark": true})
	for name in PLACE_NAMES:
		if not map.sites.has(name):
			continue
		var at: Vector2 = map.sites[name]["at"]
		if not shows(int(at.x), int(at.y)):
			continue
		var p := dest.position + (at - src.position) * scale
		if name == "roost" and plume != Vector2.INF:
			p = plume + Vector2(0, 24)          # the Roost's name, once seen, takes the word "Smoke"'s place under the mark
		if dest.has_point(p):
			want.append({"text": str(PLACE_NAMES[name]), "at": p + Vector2(0, -12), "col": Crafted.INK})      # (its slip above the place)
	for w in want:
		var size := Vector2(70, SLIP_H)
		if pix != null:
			size.x = ceilf(pix.get_string_size(w["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x) + 10.0
		var best := Rect2()
		var least := INF
		for off in [Vector2.ZERO, Vector2(0, -size.y - 3), Vector2(0, size.y + 10), Vector2(size.x * 0.5 + 8, 0), Vector2(-size.x * 0.5 - 8, 0),
				Vector2(size.x * 0.5 + 8, 12), Vector2(-size.x * 0.5 - 8, 12), Vector2(0, -2.0 * size.y - 6), Vector2(0, 2.0 * size.y + 13)]:
			var r := Rect2(((w["at"] as Vector2) + off - size * 0.5).round(), size)
			r.position.x = clampf(r.position.x, dest.position.x, maxf(dest.end.x - size.x, dest.position.x))
			var overlap := 0.0
			for q in placed:
				# (Two names side by side keep a gap between them, or "Echo Gorge" and "Smoke" read as one.)
				overlap += (q["rect"] as Rect2).grow_individual(5.0, 0.0, 5.0, 2.0).intersection(r).get_area()
			if overlap < least:
				least = overlap
				best = r
			if overlap == 0.0:
				break
		placed.append({"text": w["text"], "rect": best, "col": w["col"]})
	return placed.filter(func(q): return not q.has("mark"))


func _words(ci: CanvasItem, f: Font, at: Vector2, text: String, size: int, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	ci.draw_string(f, at + Vector2(1, 1), text, align, width, size, Color(SHADOW, SHADOW.a * col.a))
	ci.draw_string(f, at, text, align, width, size, col)
