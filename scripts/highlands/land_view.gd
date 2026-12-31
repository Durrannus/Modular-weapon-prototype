extends Node2D
## Shows the Highlands near the camera: the painted land in chunks, the rock and
## water that stop you, and the things standing on the land.
##
## A chunk is 16 x 16 tiles (one picture of 640 art pixels, 512 world units: the 40 px kit, version 115). The
## chunks on screen and one ring beyond are kept ready; the rest are let go. The
## pictures are painted on other threads (scripts/highlands/land_painter.gd), so
## walking never waits for one; what stops you is made at once, before the picture.

const GrownFoot := preload("res://scripts/highlands/grown_foot.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Art := preload("res://scripts/art.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const LiveLight := preload("res://scripts/highlands/live_light.gd")
const LIGHT_SHADER := preload("res://shaders/highlands_light.gdshader")
const Painted := preload("res://scripts/highlands/painted_land.gd")
const Helper := preload("res://scripts/highlands/land_helper.gd")
const Snow := preload("res://scripts/highlands/snow.gd")

const MAP_UNIT := Art.PIXEL             # world units per pixel of the map's own (16 to a tile): where things stand, what stops you
const UNIT := 32.0 / Painter.T          # world units per art pixel of the land's pictures (40 to a tile since version 115)
const TILE := 16.0 * MAP_UNIT
const CHUNK := LandMap.CHUNK * TILE
const SORT_BIAS := 14.0                 # as the cave's props: players sort by their middle, things by their feet
const TALL := 44                        # things at least this tall (art pixels) fade when somebody walks behind them
const UNLIT := ["lantern"]              # things that are lights themselves: never dimmed (version 68)
const SKIP_GROUPS := ["unlit", "hazards", "crown_shots"]   # what stands in the world and is never dimmed: danger marks, the boss
const AHEAD := 1.0                      # how far past the screen's edge chunks are painted, in chunks (0.6 before version 137)
const VEIL_FADE := 0.35                 # seconds the cover takes to fade once the land on screen is painted (version 137)
const VEIL_MOST := 8.0                  # the cover never stays longer than this
const JUMP_FAR := 300.0                 # world units: a view that moves this far in one frame has jumped, not walked (version 145)
const RELIGHT_BY_HAND := 4              # ... and while somebody goes about with a torch or a lantern in their hand (version 173)
const BURN := 0.15                      # seconds a light in the hand takes to brighten, or to die away
const CHUNK_UNITS := LandLight.PX * 2.0
const RELIGHT_EVERY := 12               # frames between two tints of somebody who is not a player or a foe (chests, folk)

var map: LandMap
var world: Node2D                       # the y-sorted layer the players are in
var _heard: Node2D                      # the world whose comings and goings `_movers` is kept by (`_hear_movers`)
var _movers: Array = []                 # who moves in it: tinted every frame
var rig                                 # the camera rig
var players: Array = []
var chunks := {}                        # key -> {sprite, things: [nodes], at: Vector2i}
var tall: Array = []                    # [sprite, Rect2 in world units, feet y]
var ground: Node2D
var _atlas := {}
var _sheet_tex := {}                    # a sheet of things' pictures (Painter.sheets' name) -> its texture: the kit's things
                                        # ("art_things"), the snow kit's ("snow/art_things"), the stump ("tools"), the stations,
                                        # the PixelLab objects (version 115: "objects")
var _mutex := Mutex.new()
var _painted: Array = []                # [[key, Image]], filled by the painting threads
var _asked := {}                        # key -> task id
var _dirty := {}                        # key -> true: the map changed there, paint it again
var _closing := false
var _frame := 0
var _night_shown := 0.0                 # the night the chunks' things were last tinted for
var _no_glow: ImageTexture              # (a chunk with nothing glowing)
## Version 137 (Darren: "the wall image stays too long when mining it allows you to walk onto it before
## dissapearing"): a chunk's new picture takes a moment to paint, so a dug tile is covered with the dug floor at once
## (`dug_now`), until a picture asked for after the dig comes (each paint job carries its number: `_asks`).
var _asks := 0                          # paint jobs asked for so far
var _patches := {}                      # chunk key -> [[Sprite2D, the jobs asked for before it]]
## Version 137 (Darren: "granite rockfalls happen then the art takes too long to appear"): a rockslide's chunks are
## painted with its rock while its dust falls (`paint_ahead`), and shown the moment it lands (`show_ahead`).
var _veil: ColorRect                    # the dark over the world after a jump, until its chunks are painted (`jumped`)
var _veil_t := 0.0
var _saw := Vector2.INF                 # the middle of the view a frame ago (`_watch_jump`)
var _was_clear := Color(0.3, 0.3, 0.3)  # the window's colour before the land came (version 137)
var _ahead_jobs := {}                   # chunk key -> task id
var _ahead_done: Array = []             # [[key, Image, light, ask]], filled by the painting threads
## Version 140 (the Overseer, of version 139's tunnel: "a hard-edged grey square of dug floor sits there for about
## 0.4 s before the ragged edge is drawn"): a rock tile's chunks are painted AS THEY WILL BE WITH IT DUG while the
## pickaxe is still swinging at it (`dig_ahead`, asked by tools.gd at each swing's start), and that picture goes up
## the moment the tile breaks (`dug_now`). The square patch is only what shows if the picture is not done yet (a
## tile broken by its first blow), and goes when it comes.
## THE JOBS NEVER FILL THE POOL OF THREADS (`dig_cap`): the engine's own work each tick (the physics step) goes through
## the same pool and waits for it. With every thread painting, the game stood still until a picture was done: 0.3 to
## 0.5 s each time a tile broke that shows in three or four chunks, on four cores (seen filming the tunnel in a window
## at real speed; version 137 met the same with missing chunks). So only a tile's own chunk is painted at high
## priority, `dig_cap()` of those at once, and every other such job at low priority, which the pool itself keeps to
## its share of the threads.
## ANOTHER BIOME'S CHUNKS (forest_view.gd) are its own: it draws them, stands their things, and takes them down. While they are up
## they are among `chunks`, at their key and GUEST more ("guest": true), so that every light that comes, goes, is carried or
## put down reaches them as it reaches this land's own. Only their light is worked out here (`invite`, `let_go`).
const GUEST := 1 << 40
const ASK_A_FRAME := 2                  # new chunks asked for in one frame, past those on screen (version 142)
const DIG_AHEAD := 4                    # tiles kept painted ahead at once (the oldest is forgotten)
static var DIG_NOW := true              # (a switch for the checks, not in the lab: false is version 137's patch alone)
var _changes := {}                      # chunk key -> how many times the land changed there (`changed`)
var _digs := {}                         # tile -> {chunk key -> [task id, `_changes` there its picture is good for, the
                                        # tiles its picture has dug, the job's number, those of the tiles counted dug]}
var _dig_serial := 0                    # the last such job's number
var _dig_order: Array = []              # those tiles, the oldest first
var _dig_done: Array = []               # [[tile, key, Image, light, the job's number]], filled by the painting threads
var _dig_ready := {}                    # tile -> {chunk key -> [Image, light]}: painted, waiting for the tile to break
var _dig_due := {}                      # chunk key -> [tile, ask, the job's number]: the tile broke before its picture was done
var _dig_tasks := {}                    # task id -> whether it runs at high priority: every such job not yet waited for
var _dig_high := 0                      # such jobs running at high priority now (never more than `dig_cap()`)
var _ahead_high := 0                    # a rockslide's jobs asked at high priority and not shown yet (counted with those: version 141)
static var AHEAD_CAP := true            # (a switch for the checks and for timing, not in the lab: false asks every one of a slide's chunks at high priority, as until version 141)
var _dig_out := 0                       # such jobs whose pictures have not been taken yet
var solid                               # what stops you on the land (land_solid.gd): told of every change, asked nothing
var ready_made := {}                    # chunk key -> [picture, light]: painted before the view was made (the loading
										# screen, version 141); `_ensure` puts each up where it would have asked for it


func _ready() -> void:
	# Where a chunk's picture has not come yet the screen shows the window's own colour: the dark of the rock's
	# tops (version 137), not Godot's grey. Put back when the land goes.
	_was_clear = RenderingServer.get_default_clear_color()
	RenderingServer.set_default_clear_color(Color8(Painted.BLACK[0], Painted.BLACK[1], Painted.BLACK[2]))
	Painter.load_kit()
	ground = Node2D.new()
	ground.name = "Ground"
	ground.z_index = -10
	add_child(ground)
	var live := LiveLight.new()
	live.land = self
	add_child(live)
	_no_glow = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RG8))


func _exit_tree() -> void:
	RenderingServer.set_default_clear_color(_was_clear)
	# Let any painting still under way finish before the pictures it reads go away.
	_closing = true
	for key in _asked:
		WorkerThreadPool.wait_for_task_completion(_asked[key])
	_asked.clear()
	for key in _ahead_jobs:
		WorkerThreadPool.wait_for_task_completion(_ahead_jobs[key])
	_ahead_jobs.clear()
	for id in _dig_tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_dig_tasks.clear()
	_dig_high = 0


## The picture of one thing from the kit's sheet (or the snow kit's: its snowy picture).
func thing_texture(name: String, frame := 0, snow := false) -> AtlasTexture:
	var key := "%s#%d%s" % [name, frame, "@snow" if snow else ""]
	if not _atlas.has(key):
		var info: Dictionary = Painter.art_info(name, snow) if snow else Painter.art[name]
		var r: Array = info["rect"]
		var w := int(info.get("frame_w", r[2]))
		var t := AtlasTexture.new()
		var sheet := str(info.get("sheet", ""))
		if info.has("piece"):
			t.atlas = _texture_of(sheet)          # (a painted piece: its snowy picture is on the same sheet, version 129)
		else:
			t.atlas = _texture_of("snow/art_things" if snow else (sheet if sheet != "" else "art_things"))
		t.region = Rect2(int(r[0]) + frame * w, r[1], w, r[3])
		_atlas[key] = t
	return _atlas[key]


func _texture_of(sheet: String) -> Texture2D:
	if not _sheet_tex.has(sheet):
		_sheet_tex[sheet] = ImageTexture.create_from_image(Painter.sheets[sheet])
	return _sheet_tex[sheet]


## A thing standing on the land, with its feet at `foot` (pixels on the map). `snow`: its snowy picture.
func stand(name: String, foot: Vector2, flip := false, snow := false) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = thing_texture(name, 0, snow)
	if snow:
		s.set_meta("snow", true)
	s.centered = false
	s.flip_h = flip
	s.offset = foot_offset(name, snow, flip, s.texture.region.size.x)
	s.scale = Vector2(UNIT, UNIT)
	s.position = foot * MAP_UNIT - Vector2(0, SORT_BIAS)
	world.add_child(s)
	return s


## Where a thing's picture sits from its feet (art pixels of the picture, `w` wide): its foot pixel's corner on them.
static func foot_offset(name: String, snow: bool, flip: bool, w: float) -> Vector2:
	var info: Dictionary = Painter.art_info(name, snow) if snow else Painter.art[name]
	var f: Array = info.get("foot_at", info["foot"])
	var fx := float(f[0])
	if flip:
		fx = w - float(info.get("foot_w", Painter.UP)) - fx
	return Vector2(-fx, -float(f[1]) + SORT_BIAS / UNIT)


## The chunks that must be ready now: what the camera sees, and one ring more. (Version 137, Darren: "a big grey
## block appears then the world appears": a whole chunk past the screen's edge, not 0.6 of one, so a walk never
## reaches a chunk before its picture.)
func _wanted() -> Rect2i:
	return wanted_in(rig.view_rect())


## The same for any part of the world on screen (version 141: the loading screen paints the first view's chunks before
## there is a camera, from where the players will stand).
static func wanted_in(on_screen: Rect2) -> Rect2i:
	var view: Rect2 = on_screen.grow(CHUNK * AHEAD)
	var c0 := Vector2i(floori(view.position.x / CHUNK), floori(view.position.y / CHUNK))
	var c1 := Vector2i(floori(view.end.x / CHUNK), floori(view.end.y / CHUNK))
	return Rect2i(c0, c1 - c0 + Vector2i.ONE)


## Makes everything round the camera ready before the first frame is shown.
func prime() -> void:
	var want := _wanted()
	var same = null
	for cy in range(want.position.y, want.end.y):
		for cx in range(want.position.x, want.end.x):
			same = _ensure(cx, cy, same)
	settle()


## Waits for every picture that is on its way, and shows them. (The game never
## calls this while you play; the start does, and the tests.)
func settle() -> void:
	for id in _dig_tasks.keys():
		WorkerThreadPool.wait_for_task_completion(id)
	_dig_tasks.clear()
	_dig_high = 0
	_take_digs()
	# (Until nothing is left to paint: a chunk that changed while its picture was on its way is painted again.)
	for turn in 8:
		if not _dirty.is_empty():
			_renew()
		if _asked.is_empty():
			break
		for key in _asked.keys():
			WorkerThreadPool.wait_for_task_completion(_asked[key])
		_asked.clear()
		_take_painted()


func _process(delta: float) -> void:
	if map == null or rig == null:
		return
	_watch_jump()
	var want := _ask_wanted(ASK_A_FRAME)
	_take_painted()
	_take_digs()
	_tick_veil(delta)
	if not _dirty.is_empty():
		_renew()
	var keep := want.grow(2)
	for key in chunks.keys():
		if not keep.has_point(chunks[key]["at"]) and key < GUEST:
			_drop(key)
	# Tall things fade while somebody stands behind them.
	for t in tall:
		var s: Sprite2D = t[0]
		var hidden := false
		for p in players:
			if is_instance_valid(p) and (t[1] as Rect2).has_point(p.global_position) and p.global_position.y < float(t[2]) - SORT_BIAS - 6.0:
				hidden = true
		s.modulate.a = move_toward(s.modulate.a, 0.4 if hidden else 1.0, delta * 4.0)
	_light(delta)


## Asks for every chunk that must be ready and is not, nearest the screen's middle first: the painting threads take
## them in the order asked (version 137). Gives the chunks wanted.
## Version 142: `most` at a time in one frame past those that are on screen already (a row of new chunks is a whole
## chunk away yet, and standing five chunks' things and boxes in one frame was a hitch of its own).
func _ask_wanted(most := 1 << 30) -> Rect2i:
	var want := _wanted()
	var mid: Vector2 = rig.view_rect().get_center() / CHUNK - Vector2(0.5, 0.5)
	var missing: Array = []
	for cy in range(want.position.y, want.end.y):
		for cx in range(want.position.x, want.end.x):
			if not chunks.has(LandMap.chunk_key(cx, cy)) and not map.elsewhere(cx, cy):
				missing.append(Vector2i(cx, cy))
	missing.sort_custom(func(a: Vector2i, b: Vector2i): return Vector2(a).distance_squared_to(mid) < Vector2(b).distance_squared_to(mid))
	var view: Rect2 = rig.view_rect()
	var same = null                # (one copy of the land's lists for all that are asked now: LandMap.frozen())
	var n := 0
	for at: Vector2i in missing:
		if n >= most and not view.intersects(Rect2(Vector2(at) * CHUNK, Vector2(CHUNK, CHUNK))):
			break
		n += 1
		same = _ensure(at.x, at.y, same)
	return want


## How many chunks on screen have no picture yet.
func unpainted_in_view() -> int:
	var view: Rect2 = rig.view_rect()
	var n := 0
	for cy in range(floori(view.position.y / CHUNK), floori((view.end.y - 1.0) / CHUNK) + 1):
		for cx in range(floori(view.position.x / CHUNK), floori((view.end.x - 1.0) / CHUNK) + 1):
			var c = chunks.get(LandMap.chunk_key(cx, cy))
			var guest: Dictionary = chunks.get(LandMap.chunk_key(cx, cy) + GUEST, {})
			if (c == null or c["sprite"] == null) and not map.elsewhere(cx, cy) or not guest.is_empty() and not guest.has("light"):
				n += 1
	return n


## A jump across the land without a loading screen (getting up at the cave mouth after a fall: version 137, Darren:
## "this happens on spawn ... it take too long to load"): the chunks round the camera are asked at once, and the
## world is covered in the rock's dark until those on screen are painted, then the cover fades (`VEIL_FADE`). The
## HUD stays over it. Never longer than `VEIL_MOST` seconds.
func jumped() -> void:
	if rig == null or map == null:
		return
	_ask_wanted()
	if _veil == null:
		_veil = ColorRect.new()
		_veil.name = "Veil"
		_veil.color = Color8(Painted.BLACK[0], Painted.BLACK[1], Painted.BLACK[2])
		_veil.z_as_relative = false
		_veil.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_veil)
	_veil.visible = true
	_veil.modulate.a = 1.0
	_veil_t = 0.0
	_place_veil()


## Any jump nobody announced (version 145; the test bot had seen bare ground after one for seconds): the view went
## further in one frame than anybody walks, and what it shows now is not painted yet, so it is covered as above.
## Whoever moves the squad may still call `jumped()` itself (a waystone, a fall, the map's jump do): it costs nothing
## more, and the cover is there in the same frame.
func _watch_jump() -> void:
	var mid: Vector2 = rig.view_rect().get_center()
	var far := _saw != Vector2.INF and mid.distance_to(_saw) > JUMP_FAR
	_saw = mid
	if far and not veiled() and unpainted_in_view() > 0:
		jumped()


func veiled() -> bool:
	return _veil != null and _veil.visible


## How much of the land that cover hides now, 0 to 1.
func cover() -> float:
	return _veil.modulate.a if veiled() else 0.0


func _place_veil() -> void:
	var view: Rect2 = rig.view_rect().grow(64.0)
	_veil.position = view.position
	_veil.size = view.size


func _tick_veil(delta: float) -> void:
	if not veiled():
		return
	_veil_t += delta
	_place_veil()
	if _veil.modulate.a >= 1.0 and unpainted_in_view() > 0 and _veil_t < VEIL_MOST:
		return
	_veil.modulate.a = maxf(0.0, _veil.modulate.a - delta / VEIL_FADE)
	if _veil.modulate.a <= 0.0:
		_veil.visible = false


## Stands chunk (cx, cy) and asks for its picture. `same`: a copy of the land taken for another chunk this very
## moment; the copy to hand on to the next is given back.
func _ensure(cx: int, cy: int, same = null):
	var key := LandMap.chunk_key(cx, cy)
	if chunks.has(key):
		return same
	if map.elsewhere(cx, cy):
		return same                    # (another biome's own view draws it: biomes.gd)
	var c := {"at": Vector2i(cx, cy), "sprite": null, "things": [], "by_thing": {}}
	_stand_things(c)
	chunks[key] = c
	if ready_made.has(key):
		# (Painted already, while the loading screen showed: version 141. It is the land as it is now, so it goes up as
		# the newest picture asked for.)
		var made: Array = ready_made[key]
		ready_made.erase(key)
		if not _asked.has(key):
			_asks += 1
			_show(key, made[0], made[1], _asks)
			return same
	if not _asked.has(key):       # (a picture asked for before the chunk was let go is still on its way)
		_asks += 1
		# (Low priority, as the repaints: a high-priority task may take every core and the game's own tick waits. Version
		# 137 gives the low-priority tasks half the cores, `project.godot`'s low_priority_thread_ratio 0.5, not 0.3.)
		var copy = map.frozen(same)
		_asked[key] = WorkerThreadPool.add_task(_paint.bind(key, cx, cy, copy, _asks))
		return copy
	return same


## Another biome's chunk is up: {at, sprite (its shader takes the light's numbers), things (each with its own colour, "base")}. Its sprite shows once its light is there.
func invite(c: Dictionary) -> void:
	var key := LandMap.chunk_key(c["at"].x, c["at"].y) + GUEST
	c.merge({"guest": true, "by_thing": {}, "painted": true})
	(c["sprite"] as CanvasItem).visible = false
	chunks[key] = c
	_dirty[key] = true


func let_go(at: Vector2i) -> void:
	chunks.erase(LandMap.chunk_key(at.x, at.y) + GUEST)


## The key a point (the map's pixels) has its light under: this land's own chunk, or a guest's.
func _key_at(art: Vector2) -> int:
	var key := LandMap.chunk_key(floori(art.x / LandLight.PX), floori(art.y / LandLight.PX))
	return key if chunks.has(key) else key + GUEST


## Stands a chunk's things on it, with the boxes of those that stop you.
func _stand_things(c: Dictionary) -> void:
	var at: Vector2i = c["at"]
	for t in map.things_in(at.x, at.y):
		if map.own_map(int(t["x"]) >> 4, int(t["y"]) >> 4) != null:
			continue              # (another land's, which stands its own: biomes.gd)
		var name := str(t["n"])
		var snow := Painter.snowy_thing(map, t) and (Painter.snow_things.has(name) or Painter.painted_snow.has(name))      # (the stations have no snowy picture)
		# (a painted piece in the snow stops you and stands as it does out of it: version 129)
		var info: Dictionary = Painter.snow_things.get(name, {}) if snow and not (Painted.ON and Painter.painted_snow.has(name)) else Painter.things.get(name, {})
		if info.is_empty() or not info.has("rect"):
			continue              # (a small plant drawn into the ground has no picture of its own: land_grow.gd)
		var foot := Vector2(float(t["x"]), float(t["y"]))
		var s := stand(name, foot, bool(t.get("f", false)), snow)
		s.set_meta("land", name)
		_feet(s, name, foot, bool(t.get("f", false)))
		c["things"].append(s)
		c["by_thing"][LandMap.thing_key(t)] = s
		var r: Array = info["rect"]
		if int(r[3]) >= TALL:
			var f: Array = info["foot"]
			tall.append([s, Rect2((foot - Vector2(float(f[0]), float(f[1])) + Vector2(4, 0)) * MAP_UNIT, Vector2(float(r[2]) - 8.0, float(r[3]) - 10.0) * MAP_UNIT), foot.y * MAP_UNIT])


## The moor's grass in front of a painted tree's, stump's or boulder's foot, or a bank of snow in the snow (version 129,
## Darren: "every object needs to join the world not look like it's stuck ontop"): a picture of its own over the
## thing's picture (painted_land.gd `_make_feet`, one of FEET_N by where it stands), so the thing's art is left as drawn.
func _feet(s: Sprite2D, name: String, foot: Vector2, flip: bool) -> void:
	var pc := str(Painter.art.get(name, {}).get("piece", ""))
	if pc == "" or not Painted.ON:
		return
	var v := Painter.hsh(int(foot.x), int(foot.y), 29) % Painted.FEET_N
	var snow := Snow.snowy_px(map, foot)
	var fx := 0.0
	var wide := 0.0
	var tex: Texture2D
	# (on a way: the way's own earth over its foot where the grass is worn off, painted_land.gd `_on_way`)
	var own := Painted.feet_on_way(map, pc, v, snow, Vector2i((foot * MAP_UNIT / UNIT + Vector2(0.5, 0.5)).floor()), flip)
	if own != null:
		tex = ImageTexture.create_from_image(own)
		fx = float(int(Painted.pieces[pc]["stands_x"]) + Painted.FEET_M)
		wide = float(own.get_width())
	elif Painted.feet_at.has(pc) and Painter.sheets.has("painted_feet"):
		var at: Array = Painted.feet_at[pc]
		var key := "feet:%s#%d%s" % [pc, v, "@snow" if snow else ""]
		if not _atlas.has(key):
			var t := AtlasTexture.new()
			t.atlas = _texture_of("painted_feet")
			t.region = Rect2(int(at[0]) + v * int(at[1]), Painted.FEET_H if snow else 0, int(at[1]), Painted.FEET_H)
			_atlas[key] = t
		tex = _atlas[key]
		fx = float(at[2])
		wide = float(at[1])
	else:
		return
	var f := Sprite2D.new()
	f.name = "Feet"
	f.texture = tex
	f.centered = false
	f.flip_h = flip
	if flip:
		fx = wide - 1.0 - fx
	f.offset = Vector2(-fx, -float(Painted.FEET_UP) + SORT_BIAS / UNIT)
	f.material = GrownFoot.material()
	s.add_child(f)


## The picture of a thing that stands on the land now (null if its chunk is not shown).
func sprite_of(t: Dictionary) -> Sprite2D:
	var key := LandMap.chunk_of(int(t["x"]), int(t["y"]))
	if not chunks.has(key):
		return null
	return chunks[key]["by_thing"].get(LandMap.thing_key(t), null)


## A thing was taken off the land or put on it (a pine felled, its stump left): the things of its chunk are stood
## again, and what stops you there is made again. Nothing is painted.
func things_changed(foot: Vector2) -> void:
	var key := LandMap.chunk_of(floori(foot.x), floori(foot.y))
	if solid != null:
		solid.changed(key)
	_restand(key)


## Waits for every picture on its way, and takes it: called just before the land changes under the painters' feet
## (a hidden room found, version 72). Painting a chunk or two takes a few hundredths of a second.
func hold() -> void:
	for key in _asked.keys():
		WorkerThreadPool.wait_for_task_completion(_asked[key])
	_asked.clear()
	_take_painted()


## A place hidden in the rock was found (version 72): everything in it is on the land again. Its chunks (keys) are
## painted again, with those beside them, and their things stood again.
func room_found(keys: Array, tiles: PackedInt32Array) -> void:
	for i in tiles:
		changed(LandMap.tile(i))
	for key in keys:
		_restand(key)


func _restand(key: int) -> void:
	if not chunks.has(key):
		return
	var c: Dictionary = chunks[key]
	var faded := {}
	for k in c["by_thing"]:
		faded[k] = (c["by_thing"][k] as Sprite2D).modulate.a
	for s in c["things"]:
		tall = tall.filter(func(t): return t[0] != s)
		s.queue_free()
	c["things"] = []
	c["by_thing"] = {}
	_stand_things(c)
	_tint_things(c)
	for k in c["by_thing"]:
		if faded.has(k):
			(c["by_thing"][k] as Sprite2D).modulate.a = faded[k]


## Runs on another thread, from `m`: the land as it was when the picture was asked for (LandMap.frozen(), version
## 133), never the live map, which the game may be changing meanwhile.
func _paint(key: int, cx: int, cy: int, m: LandMap, ask := 0) -> void:
	if _closing:
		return
	var made := paint_one(m, cx, cy) if key < GUEST else [null, LandLight.make(m, cx, cy, [], false)]
	_mutex.lock()
	_painted.append([key, made[0], made[1], ask])
	_mutex.unlock()


## One chunk's picture and its light, [Image, light], from `m`: a copy of the land that is this job's own
## (`LandMap.frozen()`). Runs on a painting thread; it needs no view (the loading screen asks it too: version 141).
static func paint_one(m: LandMap, cx: int, cy: int) -> Array:
	m.hide_buried(cx, cy)         # (ore nobody has dug to is painted as rock: version 133)
	var ore: Array = []
	var img := Painter.paint(m, cx, cy, ore)
	return [img, LandLight.make(m, cx, cy, ore, not img.has_meta("painted"))]


func _take_painted() -> void:
	_mutex.lock()
	var got := _painted
	_painted = []
	_mutex.unlock()
	for pair in got:
		var key: int = pair[0]
		if _asked.has(key):
			WorkerThreadPool.wait_for_task_completion(_asked[key])
			_asked.erase(key)
		_show(key, pair[1], pair[2], int(pair[3]) if pair.size() > 3 else 0)


## A chunk's picture has come from paint job `ask`: it goes up, unless a later job's picture is up already (version
## 140: a dug tile's picture painted ahead can be shown before an older job is done; the older one must not put the
## wall back).
func _show(key: int, img: Image, light: Dictionary, ask: int) -> void:
	if not chunks.has(key):
		return
	var c: Dictionary = chunks[key]
	if ask < int(c.get("ask", 0)):
		return
	c["ask"] = ask
	if c.has("guest"):
		c["sprite"].visible = true
		_lit(c, light)
		return
	if c["sprite"] == null:
		var s := Sprite2D.new()
		s.centered = false
		s.scale = Vector2(UNIT, UNIT)
		s.position = Vector2(c["at"]) * CHUNK
		ground.add_child(s)
		c["sprite"] = s
	(c["sprite"] as Sprite2D).texture = ImageTexture.create_from_image(img)
	c["painted"] = img.has_meta("painted")
	_lit(c, light)
	_unpatch(key, ask)


func _drop(key: int) -> void:
	_unpatch(key, _asks + 1)
	_dig_due.erase(key)
	var c: Dictionary = chunks[key]
	if c["sprite"] != null:
		c["sprite"].queue_free()
	for s in c["things"]:
		tall = tall.filter(func(t): return t[0] != s)
		s.queue_free()
	chunks.erase(key)


## A change about to happen (a rockslide's rock, while its dust falls: version 137): each chunk it touches that is
## shown now is painted as it will be, on a copy of the map with `fills` ([[tile, kind]]) laid in. `show_ahead` puts
## those pictures up the moment the change is made.
## Version 141: these jobs keep to the dig jobs' rule, never filling the pool of threads. Only `dig_cap()` of them
## (with any dig job's) go at high priority, the rest at low: timed in a window at real speed, a slide over a corner of
## four chunks, all four at high priority, gave a dozen frames of 50 to 60 ms in a row on four cores. The dust
## falls for 2.5 s, far longer than the painting takes either way, and `show_ahead` still waits for any not done.
func paint_ahead(fills: Array) -> void:
	var keys := {}
	for f in fills:
		var t: Vector2i = f[0]
		for dj in range(-1, 2):
			for di in range(-1, 2):
				var at := Vector2i(floori(float(t.x + di * 3) / LandMap.CHUNK), floori(float(t.y + dj * 3) / LandMap.CHUNK))
				keys[LandMap.chunk_key(at.x, at.y)] = at
	for key in keys:
		if not chunks.has(key) or _ahead_jobs.has(key):
			continue
		var m = map.frozen()          # (one copy for each painting thread: a painter changes its own copy)
		for f in fills:
			m.fill((f[0] as Vector2i).x, (f[0] as Vector2i).y, int(f[1]))
		_asks += 1
		var high: bool = not AHEAD_CAP or _dig_high + _ahead_high < dig_cap()
		if high:
			_ahead_high += 1
		_ahead_jobs[key] = WorkerThreadPool.add_task(_paint_ahead.bind(key, keys[key].x, keys[key].y, m, _asks), high)


func _paint_ahead(key: int, cx: int, cy: int, m: LandMap, ask: int) -> void:
	if _closing:
		return
	m.hide_buried(cx, cy)
	var ore: Array = []
	var img := Painter.paint(m, cx, cy, ore)
	var light := LandLight.make(m, cx, cy, ore, not img.has_meta("painted"))
	_mutex.lock()
	_ahead_done.append([key, img, light, ask])
	_mutex.unlock()


## The change `paint_ahead` was for has been made: its pictures go up now (waiting for any not done yet). The chunks
## are painted again as usual after (land.changed), for anything else that changed meanwhile.
func show_ahead() -> void:
	for key in _ahead_jobs:
		WorkerThreadPool.wait_for_task_completion(_ahead_jobs[key])
	_ahead_jobs.clear()
	_ahead_high = 0
	_mutex.lock()
	var got := _ahead_done
	_ahead_done = []
	_mutex.unlock()
	for pair in got:
		var key: int = pair[0]
		if not chunks.has(key) or chunks[key]["sprite"] == null:
			continue
		var c: Dictionary = chunks[key]
		(c["sprite"] as Sprite2D).texture = ImageTexture.create_from_image(pair[1])
		c["painted"] = (pair[1] as Image).has_meta("painted")
		_lit(c, pair[2])
		_unpatch(key, int(pair[3]))
		# (Version 140: a picture asked for before the rock came down and still on its way would take the rock off
		# again until the repaint; it is older than this one now.)
		_asks += 1
		c["ask"] = _asks


## The chunks a change at `tile` is painted in: its own, and a neighbour's if the tile is near that edge (a face is
## 64 px tall and a top's rim 62 px deep, so a tile shows up to three tiles away).
static func _chunks_of(tile: Vector2i) -> Dictionary:
	var keys := {}
	for dj in range(-1, 2):
		for di in range(-1, 2):
			var at := Vector2i(floori(float(tile.x + di * 3) / LandMap.CHUNK), floori(float(tile.y + dj * 3) / LandMap.CHUNK))
			keys[LandMap.chunk_key(at.x, at.y)] = at
	return keys


## How many paint-ahead jobs may run at high priority at once: the pool's threads, less those low-priority jobs may
## take (the project's `low_priority_thread_ratio`, worked out as the engine does), less one that is always left for
## the engine's own work. 0 on a machine with too few threads: there they all go at low priority.
static func dig_cap() -> int:
	var threads := pool_threads()
	return maxi(threads - low_threads(threads) - 1, 0)


## The pool's threads (the project's `max_threads`, or one for each core).
static func pool_threads() -> int:
	var threads := int(ProjectSettings.get_setting("threading/worker_pool/max_threads", -1))
	return threads if threads > 0 else OS.get_processor_count()


## The most threads the pool gives to low-priority jobs at once, of `threads`.
static func low_threads(threads: int) -> int:
	var ratio := float(ProjectSettings.get_setting("threading/worker_pool/low_priority_thread_ratio", 0.3))
	return clampi(int(float(threads) * ratio), 1, maxi(threads - 1, 1))


## Somebody is swinging at a tile of rock, or is about to (tools.gd `_dig_soon`; version 140): each chunk it shows in
## is painted as it will be with the tile dug, on a copy of the map, unless that is done or on its way. `before`: the
## rock tiles that will be dug before it (the tile in front of it, when one blow breaks that): the copy has those dug
## too. Nothing is shown until the tile breaks (`dug_now`), and the picture is used only if the land has changed
## there in no other way than by those tiles being dug. The tile's own chunk is always asked for (at high priority
## while `dig_cap()` allows); a neighbouring chunk it shows in only while fewer low-priority jobs of these are out
## than the pool gives threads to, so a quick pickaxe near a chunk's corner cannot pile jobs up: one left out is
## painted the usual way after the break, about half a second late, as every chunk was before this version.
func dig_ahead(tile: Vector2i, before: Array = []) -> void:
	if not DIG_NOW or map == null or _closing or not LandMap.rocky(map.kind(tile.x, tile.y)):
		return
	var dug: Array = []
	for t: Vector2i in before:
		if LandMap.rocky(map.kind(t.x, t.y)) and not dug.has(t) and t != tile:
			dug.append(t)
	dug.append(tile)
	var keys := _chunks_of(tile)
	var own := LandMap.chunk_key(floori(float(tile.x) / LandMap.CHUNK), floori(float(tile.y) / LandMap.CHUNK))
	var order: Array = [own]          # (the tile's own chunk first: its picture is the one the square patch waits for)
	for key in keys:
		if key != own:
			order.append(key)
	var had: Dictionary = _digs.get(tile, {})
	var asked := {}
	for key in order:
		if not chunks.has(key) or chunks[key]["sprite"] == null:
			continue
		var now := int(_changes.get(key, 0))
		if had.has(key) and int(had[key][1]) == now and _still_rock(had[key][2]) == dug:
			asked[key] = had[key]
			continue
		if key != own and _dig_out - _dig_high >= low_threads(pool_threads()) - 1 and not Helper.quick():
			continue              # (no room: the usual repaint paints this one, after the break)
		var m = map.frozen()
		for t: Vector2i in dug:
			m.dig(t.x, t.y)
		_dig_serial += 1
		var high: bool = key == own and _dig_high + _ahead_high < dig_cap()
		var id := WorkerThreadPool.add_task(_paint_dig.bind(tile, key, keys[key].x, keys[key].y, m, _dig_serial), high)
		_dig_tasks[id] = high
		if high:
			_dig_high += 1
		_dig_out += 1
		asked[key] = [id, now, dug.duplicate(), _dig_serial, {}]
		if _dig_ready.has(tile):
			(_dig_ready[tile] as Dictionary).erase(key)
	if asked.is_empty():
		return
	_digs[tile] = asked
	_dig_order.erase(tile)
	_dig_order.append(tile)
	while _dig_order.size() > DIG_AHEAD:
		var old: Vector2i = _dig_order.pop_front()
		_digs.erase(old)
		_dig_ready.erase(old)


## Those of `tiles` that are rock now, in their order.
func _still_rock(tiles: Array) -> Array:
	var out: Array = []
	for t: Vector2i in tiles:
		if LandMap.rocky(map.kind(t.x, t.y)):
			out.append(t)
	return out


func _paint_dig(tile: Vector2i, key: int, cx: int, cy: int, m: LandMap, serial: int) -> void:
	if _closing:
		return
	m.hide_buried(cx, cy)
	var ore: Array = []
	var img := Painter.paint(m, cx, cy, ore)
	var light := LandLight.make(m, cx, cy, ore, not img.has_meta("painted"))
	_mutex.lock()
	_dig_done.append([tile, key, img, light, serial])
	_mutex.unlock()


## The pictures painted ahead that are done: kept until their tile breaks, or put up now if it broke already.
func _take_digs() -> void:
	if _dig_out == 0 and _dig_tasks.is_empty():
		return
	for id in _dig_tasks.keys():
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			if bool(_dig_tasks[id]):
				_dig_high -= 1
			_dig_tasks.erase(id)
	_mutex.lock()
	var got := _dig_done
	_dig_done = []
	_mutex.unlock()
	_dig_out -= got.size()
	for d in got:
		var tile: Vector2i = d[0]
		var key: int = d[1]
		# (the job's number too: a picture asked for the same tile with other tiles dug is not the one waited for)
		if _dig_due.has(key) and _dig_due[key][0] == tile and int(_dig_due[key][2]) == int(d[4]):
			var ask: int = _dig_due[key][1]
			_dig_due.erase(key)
			_show(key, d[2], d[3], ask)
		elif _digs.has(tile) and (_digs[tile] as Dictionary).has(key) and int(_digs[tile][key][3]) == int(d[4]):
			if not _dig_ready.has(tile):
				_dig_ready[tile] = {}
			_dig_ready[tile][key] = [d[2], d[3]]


## A tile was just dug (tools.gd calls `changed` first). Version 140: where its chunks were painted ahead with it
## dug (`dig_ahead`) and nothing else has changed there since, that picture is the chunk's new one: up now if it is
## done, the moment it is done if not, and the chunk is not painted again. Version 137, still the fallback: the dug
## floor laid over the tile at once, in the light that is there, until a picture with the tile dug comes. (Painting
## a chunk takes about half a second; the way is open from the first moment.)
func dug_now(tile: Vector2i) -> void:
	var own := LandMap.chunk_key(floori(float(tile.x) / LandMap.CHUNK), floori(float(tile.y) / LandMap.CHUNK))
	_take_digs()                  # (a picture done since the last frame counts as done)
	var ahead: Dictionary = _digs.get(tile, {})
	var ready: Dictionary = _dig_ready.get(tile, {})
	_digs.erase(tile)
	_dig_ready.erase(tile)
	_dig_order.erase(tile)
	var shown := false
	var due := -1
	for key in ahead:
		# (`changed` has just counted this dig, and counted on the picture's side every dig the picture has too: the
		# two are level only if nothing else has changed there. And every tile it has dug must be dug.)
		if not chunks.has(key) or int(ahead[key][1]) != int(_changes.get(key, 0)) or not _still_rock(ahead[key][2]).is_empty():
			continue
		_asks += 1                # (the picture is what a job asked now would paint)
		_dirty.erase(key)
		if ready.has(key):
			_show(key, ready[key][0], ready[key][1], _asks)
			shown = shown or key == own
		else:
			_dig_due[key] = [tile, _asks, int(ahead[key][3])]
			if key == own:
				due = _asks
	if shown or not chunks.has(own) or chunks[own]["sprite"] == null or not bool(chunks[own].get("painted", false)):
		return
	if Helper.quick():
		# (Version 142, Darren: "ground uder rock just mined takes too long to load, its just blocks for a while": with
		# the land helper a chunk is painted in about a frame, so no block of plain floor is ever laid. A picture that
		# is not here yet is painted this moment, and one still on its way is older than it.)
		_dig_due.erase(own)
		_dirty.erase(own)
		_asks += 1
		var at: Vector2i = chunks[own]["at"]
		var made := paint_one(map.frozen(), at.x, at.y)
		_show(own, made[0], made[1], _asks)
		return
	var tex := Art.texture("highlands/painted/dug_floor.png")
	if tex == null:
		return
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.region_enabled = true
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# (The painter takes the dug floor's pixel for art pixel (x, y) of the land from (x + 37, y + 211): painted_land.gd.)
	var px := Vector2(tile * Painter.T)
	s.region_rect = Rect2(px + Vector2(37, 211), Vector2(Painter.T, Painter.T))
	s.scale = Vector2(UNIT, UNIT)
	s.position = Vector2(tile) * TILE
	s.modulate = light_at(s.position + Vector2(TILE, TILE) * 0.5) if LandLight.on else Color.WHITE
	ground.add_child(s)
	if not _patches.has(own):
		_patches[own] = []
	# (The patch goes with the first picture that has the tile dug: the one painted ahead, or a job asked from now on.)
	(_patches[own] as Array).append([s, due - 1 if due > 0 else _asks])


## A picture laid over tile `tile` until the land under it is next painted (base building: a floor shows
## the moment it is built, as a dug floor does). `s` is placed by whoever made it; it goes with the first picture of
## its chunk asked for from now on.
func patch(tile: Vector2i, s: Node2D) -> void:
	var own := LandMap.chunk_key(floori(float(tile.x) / LandMap.CHUNK), floori(float(tile.y) / LandMap.CHUNK))
	if not chunks.has(own) or chunks[own]["sprite"] == null:
		s.queue_free()
		return
	ground.add_child(s)
	if not _patches.has(own):
		_patches[own] = []
	(_patches[own] as Array).append([s, _asks])


## A chunk's picture has come, from job `ask`: the patches laid before that job was asked for go.
func _unpatch(key: int, ask: int) -> void:
	if not _patches.has(key):
		return
	var keep: Array = []
	for pt in _patches[key]:
		if int(pt[1]) < ask:
			if is_instance_valid(pt[0]):
				(pt[0] as Node).queue_free()
		else:
			keep.append(pt)
	if keep.is_empty():
		_patches.erase(key)
	else:
		_patches[key] = keep


## Something on the map changed (a tile was dug): that chunk is painted again,
## and its neighbours if the tile is near their edge, and what stops you there is
## made again (land_solid.gd, on the next tick). `looks`: only the picture changed.
func changed(tile: Vector2i, looks := false) -> void:
	var keys := _chunks_of(tile)
	var is_dug := map != null and not LandMap.rocky(map.kind(tile.x, tile.y))
	for key in keys:
		_dirty[key] = true
		if chunks.has(key + GUEST):
			_dirty[key + GUEST] = true
		if solid != null and not looks:
			solid.changed(key)
		_changes[key] = int(_changes.get(key, 0)) + 1
		# (Version 140: a picture painted ahead that has this very tile dug is no further behind for it. Once only.)
		for t in _digs:
			var rec = (_digs[t] as Dictionary).get(key)
			if is_dug and rec != null and (rec[2] as Array).has(tile) and not (rec[4] as Dictionary).has(tile):
				rec[4][tile] = true
				rec[1] = int(rec[1]) + 1


func _renew() -> void:
	# While a picture is being painted ahead of a pickaxe (version 140), repaints leave one of the threads that
	# low-priority jobs get: a tile's own chunk painted ahead at low priority (the high place taken) was kept
	# waiting behind its neighbours' repaints, half a second and more with a bronze pickaxe near a chunk's edge.
	# A chunk left out stays to be painted, and is, the moment there is room.
	var room := 1 << 30
	var same = null
	if _dig_out > 0 and not Helper.quick():
		room = maxi(low_threads(pool_threads()) - 1, 1)
	for key in _dirty.keys():
		if _asked.has(key):
			continue              # wait for the picture on its way, then paint again
		if _asked.size() >= room:
			break
		_dirty.erase(key)
		if not chunks.has(key):
			continue
		var at: Vector2i = chunks[key]["at"]
		_asks += 1
		same = map.frozen(same)
		_asked[key] = WorkerThreadPool.add_task(_paint.bind(key, at.x, at.y, same, _asks))


# --- The light (version 68: land_light.gd) ------------------------------------------------------------------------


## A chunk's light has come with its picture: the land is drawn through the light's shader, and its things tinted.
func _lit(c: Dictionary, light: Dictionary) -> void:
	c["light"] = light
	var s: CanvasItem = c["sprite"]
	var mat: ShaderMaterial = s.material
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = LIGHT_SHADER
		s.material = mat
	mat.set_shader_parameter("tiles", ImageTexture.create_from_image(light["tiles"]))
	var glow: Image = light["glow"]
	mat.set_shader_parameter("glow", ImageTexture.create_from_image(glow) if glow != null else _no_glow)
	mat.set_shader_parameter("has_glow", glow != null)
	mat.set_shader_parameter("origin", light["origin"])
	mat.set_shader_parameter("painted", c.get("painted", false))
	mat.set_shader_parameter("night_col", LandLight.NIGHT)
	mat.set_shader_parameter("snow_day", LandLight.SNOW_DAY)
	mat.set_shader_parameter("snow_night", LandLight.SNOW_NIGHT)
	mat.set_shader_parameter("lamp_warm", LandLight.LAMP_WARM)
	mat.set_shader_parameter("fire_warm", LandLight.FIRE_WARM)
	mat.set_shader_parameter("player_reach", LandLight.PLAYER_REACH)
	mat.set_shader_parameter("player_light", LandLight.PLAYER_LIGHT)
	_lamps_of(c)
	_share()
	_shared(c)
	_tint_things(c)


## Which of chunk c's tiles stop light changed (a wall or a door somebody built: build.gd): into its shader.
func stops_changed(c: Dictionary) -> void:
	if c["sprite"] != null and c["sprite"].material != null and c.has("light"):
		(c["sprite"].material as ShaderMaterial).set_shader_parameter("tiles", ImageTexture.create_from_image(c["light"]["tiles"]))
		_tint_things(c)


## The lights reaching chunk c now (the night changes which of them are lit), into its shader.
func _lamps_of(c: Dictionary) -> void:
	var lamps := LandLight.lamps_now(c["light"])
	c["lamps"] = lamps
	if c["sprite"] != null and c["sprite"].material != null:
		var mat: ShaderMaterial = c["sprite"].material
		var n := LandLight.lamp_count(lamps)
		c["lit"] = n
		mat.set_shader_parameter("faint", c["light"].get("faint", Vector4.ZERO))
		_flicker(c, mat)
		mat.set_shader_parameter("lamp_n", n)
		_near_of(c, mat, lamps, n)


## Tells chunk c's shader how bright each of its lights burns now: a flame's own soft flicker (live_light.gd). Only the light
## on the ground: `c["lamps"]`, which everybody's tint goes by, stays steady.
func _flicker(c: Dictionary, mat: ShaderMaterial) -> void:
	var now: PackedVector4Array = c["lamps"].duplicate()
	for k in int(c["lit"]):
		var l := now[k]
		var s := l.w - 2.0 if l.w >= 2.0 else l.w
		now[k].w += s * (LiveLight.flicker(Vector2(l.x, l.y) + c["light"]["origin"]) - 1.0)
	mat.set_shader_parameter("lamps", now)


## The chunk a point (the map's pixels) is in, if its light is there, or {}.
func chunk_at(art: Vector2) -> Dictionary:
	var c: Dictionary = chunks.get(_key_at(art), {})
	return c if c.has("light") and c.has("lamps") else {}


## The lists of which light reaches where (LandLight.near_lists), worked out afresh only when a light came, went or moved:
## not as the evening brightens them.
func _near_of(c: Dictionary, mat: ShaderMaterial, lamps: PackedVector4Array, n: int) -> void:
	var where := PackedVector3Array()
	if n > LandLight.NEAR_FROM:
		for k in n:
			where.append(Vector3(lamps[k].x, lamps[k].y, lamps[k].z))
	if c.get("near_at") == where:
		return
	c["near_at"] = where
	var lists := LandLight.near_lists(lamps, n)
	mat.set_shader_parameter("sorted", not lists.is_empty())
	if not lists.is_empty():
		mat.set_shader_parameter("near", lists)


## The game's own lights (LandLight.extra) changed: every chunk shown takes them at once (events.gd's embers, version 74).
func lights_changed() -> void:
	for key in chunks:
		var c: Dictionary = chunks[key]
		if c["sprite"] != null and c["sprite"].material != null and c.has("light"):
			_lamps_of(c)
			_tint_things(c)


## What every chunk's shader shares: the night, how dark the deep is, where everybody carries their small light.
## Worked out once a frame (`_share`), and a chunk's shader is told only what has changed since it was last told.
var _sky := []            # [night, how dark the deep is, the ring's softness, its steps]
var _sky_n := 0           # how often it has changed
var _walk := []           # [where everybody is, how many]
var _walk_n := 0
var _burning := {}        # player -> (the reach, how bright by now) of what burns in their hand
var _by_hand := {}        # the land's things somebody's carried light is on

func _share() -> void:
	var sky := [LandLight.night if LandLight.on else 0.0, LandLight.deep_col() if LandLight.on else Vector3.ONE,
		clampf(LandLight.RING_SOFT, 0.0, 2.0), float(maxi(LandLight.RING_STEPS, 1))]
	if sky != _sky:
		_sky = sky
		_sky_n += 1
	var carried := PackedVector4Array()
	carried.resize(4)
	var k := 0
	for p in players:
		if k < 4 and is_instance_valid(p) and p.visible:
			var at: Vector2 = p.global_position / MAP_UNIT
			carried[k] = Vector4(at.x, at.y, 0, 0)
			k += 1
	var burning := LandLight.carried.duplicate()
	burning.resize(4)
	var walk := [carried, k if LandLight.on else 0, burning, mini(LandLight.carried.size(), 4) if LandLight.on else 0]
	if walk != _walk:
		_walk = walk
		_walk_n += 1


## Tells chunk c's shader.
func _shared(c: Dictionary) -> void:
	var mat: ShaderMaterial = c["sprite"].material
	var told: Array = c.get("told", [null, 0, 0, 0])
	var new_mat: bool = told[0] != mat
	if new_mat or told[1] != _sky_n:
		mat.set_shader_parameter("night", _sky[0])
		mat.set_shader_parameter("deep_col", _sky[1])
		mat.set_shader_parameter("ring_soft", _sky[2])
		mat.set_shader_parameter("ring_steps", _sky[3])
	if new_mat or told[2] != _walk_n:
		mat.set_shader_parameter("players", _walk[0])
		mat.set_shader_parameter("player_n", _walk[1])
		if new_mat or _walk[3] > 0 or int(told[3]) > 0:
			hand_to(mat)
	if new_mat or told[1] != _sky_n or told[2] != _walk_n:
		c["told"] = [mat, _sky_n, _walk_n, _walk[3]]


## Tells a shader (this land's, or that of something laid over it: den_floor.gd) which lights people carry, and how a pool fades.
func hand_to(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("carried", _walk[2])
	mat.set_shader_parameter("carried_n", _walk[3])


## The torches and lanterns in people's hands: each brightens as it is taken out and dies away as it goes back (BURN
## seconds), at its bearer's feet.
func _burn(delta: float) -> void:
	var now := PackedVector4Array()
	for i in players.size():
		var p = players[i]
		var reach := LandLight.in_hand[i] if i < LandLight.in_hand.size() else 0.0
		var was: Vector2 = _burning.get(i, Vector2.ZERO)      # (reach, strength)
		if not is_instance_valid(p) or not p.visible:
			reach = 0.0
		var s := move_toward(was.y, 1.0 if reach > 0.0 else 0.0, delta / BURN)
		_burning[i] = Vector2(reach if reach > 0.0 else was.x, s)
		if s > 0.0 and is_instance_valid(p):
			var at: Vector2 = p.global_position / MAP_UNIT
			now.append(Vector4(at.x, at.y, _burning[i].x, s))
	now.append_array(LandLight.walking)
	LandLight.carried = now


## What stands about where somebody comes by with a light is tinted as they pass: the land's own things in reach, and what
## has just been left behind. A third of them a frame.
func _tint_by_hand() -> void:
	var near := {}
	for l in LandLight.carried:
		var at := Vector2(l.x, l.y) * MAP_UNIT
		var r := l.z * MAP_UNIT * LandLight.RIM + 32.0
		var box := Rect2(at - Vector2(r, r * 0.8), Vector2(r, r * 0.8) * 2.0)
		for key in chunks:
			var c: Dictionary = chunks[key]
			if not c.has("light") or not Rect2(Vector2(c["at"]) * CHUNK_UNITS, Vector2(CHUNK_UNITS, CHUNK_UNITS)).grow(32.0).intersects(box):
				continue
			for s in c["things"]:
				if is_instance_valid(s) and box.has_point(s.position):
					near[s] = true
	for s in near.keys() + _by_hand.keys():
		if is_instance_valid(s) and (not near.has(s) or posmod(s.get_instance_id() / 2 + _frame, 3) == 0):
			_tint_thing(s)
	_by_hand = near


## How much of a torch's or a lantern's own light there is at a point (world units), 0 to 1: the lamps on the land.
func lamp_at(at: Vector2) -> float:
	var art := at / MAP_UNIT
	var c: Dictionary = chunks.get(_key_at(art), {})
	return LandLight.lamp_share(c["light"], art) if c.has("light") else 0.0


## The light at a point (world units) as a tint. (What a player makes out round them in the dark is on the ground only,
## never on anybody: version 142.)
## `hands` false: without the torches and lanterns people carry.
func light_at(at: Vector2, hands := true) -> Color:
	var art := at / MAP_UNIT
	var c: Dictionary = chunks.get(_key_at(art), {})
	if c.is_empty() or not c.has("light"):
		return LandLight.sample(null, PackedVector4Array(), art)
	return LandLight.sample(c["light"], c["lamps"], art, hands)


## Tints chunk c's things for the light they stand in (a lantern is a light itself: never).
func _tint_things(c: Dictionary) -> void:
	c["night"] = LandLight.night
	if not c.has("light"):
		return
	for s: Node2D in c["things"]:
		if not is_instance_valid(s):
			continue
		_tint_thing(s)


func _tint_thing(s: Node2D) -> void:
	var tint := Color.WHITE if UNLIT.has(str(s.get_meta("land", ""))) or s.get_meta("glows", false) else light_at(s.position + Vector2(0, SORT_BIAS))
	var base: Color = s.get_meta("base", Color.WHITE)
	s.modulate = Color(tint.r * base.r, tint.g * base.g, tint.b * base.b, s.modulate.a)


## Every frame: the day moves on, the shaders hear where everybody is, and those who move take the light they are in.
## (Others standing in the world, such as chests and Pip, every RELIGHT_EVERY frames; the land's own things when the
## night changes.)
func _light(delta: float) -> void:
	_frame += 1
	var night_moved := absf(LandLight.night - _night_shown) > 0.001
	_night_shown = LandLight.night
	var redo := 0
	_burn(delta)
	_share()
	for key in chunks:
		var c: Dictionary = chunks[key]
		if c["sprite"] == null or c["sprite"].material == null or not c.has("light"):      # (a guest's: its light is still being made)
			continue
		if night_moved:
			_lamps_of(c)
		elif int(c.get("lit", 0)) > 0 and _frame % LiveLight.EVERY == 0 and _wanted().has_point(c["at"]):
			_flicker(c, c["sprite"].material)
		_shared(c)
		if redo < 2 and absf(float(c.get("night", 0.0)) - LandLight.night) > 0.001:
			_tint_things(c)
			redo += 1
	if not LandLight.carried.is_empty() or not _by_hand.is_empty():
		_tint_by_hand()
	if world == null:
		return
	var view: Rect2 = rig.view_rect().grow(96.0) if rig != null else Rect2()
	_hear_movers()
	for n in _movers:
		_tint_actor(n, view)
	var every := RELIGHT_EVERY if LandLight.carried.is_empty() else RELIGHT_BY_HAND
	for k in range(posmod(-_frame - 1, every), world.get_child_count(), every):
		var n := world.get_child(k)
		if n is CanvasItem and not (n is CharacterBody2D):
			_tint_actor(n, view)


## Who moves in the world (the players, the foes, the animals): kept as they come and go. Until version 166 every child
## of the world was asked every frame, and each thing a place stands there cost a little of every frame wherever you were.
func _hear_movers() -> void:
	if _heard == world:
		return
	_heard = world
	_movers = world.get_children().filter(func(n): return n is CharacterBody2D)
	world.child_entered_tree.connect(func(n): if n is CharacterBody2D and not _movers.has(n): _movers.append(n))
	world.child_exiting_tree.connect(func(n): _movers.erase(n))


## How far a point is from the nearest player (world units).
func _off(at: Vector2) -> float:
	var least := INF
	for p in players:
		if is_instance_valid(p) and p.visible:
			least = minf(least, at.distance_to(p.global_position))
	return least


func _tint_actor(ci: CanvasItem, view: Rect2) -> void:
	if ci.has_meta("land"):
		return
	if ci.has_meta(GrownFoot.MARK) and (rig == null or view.has_point(ci.global_position)):
		if GrownFoot.light(ci, light_at(ci.global_position + Vector2(0, SORT_BIAS)) if LandLight.on else Color.WHITE):
			return
	for g in SKIP_GROUPS:
		if ci.is_in_group(g):
			ci.self_modulate = Color(1, 1, 1, ci.self_modulate.a)
			return
	var at: Vector2 = (ci as Node2D).global_position if ci is Node2D else Vector2.ZERO
	if rig != null and not view.has_point(at):
		return
	var tint := Color.WHITE if not LandLight.on else (LandLight.actor_tint(light_at(at)) if ci is CharacterBody2D else LandLight.thing_tint(light_at(at), _off(at)))
	if ci.has_meta("shade"):
		tint *= ci.get_meta("shade") as Color      # (what lives in another biome's shade: forest_foe.gd)
	ci.self_modulate = Color(tint.r, tint.g, tint.b, ci.self_modulate.a)
