extends Node
## THE FORGE ROOM (23 December 2026). The Game Bible (Weapons doc, "The forge and forge spirit"; Darren, 15 December): the
## forge is "a room you go down into, not a door you click", and everything of the forge happens there. The door by the
## cave leads down into it since version 150 (Darren, 23 December: "Replace door"). The lab's switch (`ON` 0) brings back
## the door that opened the forge's screen where you stood.
##
## THE ROOM is the tutorial cave's forge room with its forge awake: its own painted ground, forge, anvil and braziers
## (art/cave/), and the thread rack. You come down the stairs you once went up. What is done where (`SPOTS`):
##   the forge     its own screen (forge_hall.gd): Memory, role trees, blank stones, Sparks, the threads, the Warhorn
##   the anvil     weapons and runes, straight away
##   the trough    spare found parts broken down into Memory (salvage.gd)
##   the stairs    up again
##   the banners   the role trees, once the smith has hung them (banners.gd; behind a lab switch, not drawn yet)
## The threads the squad can use hang on the rack, and THE FIRE IS BRIGHTER WITH EACH (Claude's idea in the Bible).
##
## HOW IT IS MADE. The land never has to know about it. A player who goes down stays where they stood at the door, as far
## as the land is concerned: out of sight, out of every enemy's reach (they leave the group "player") and frozen, so
## nothing of the land is painted, woken or saved any differently. In the room a DOUBLE of them walks: a player of its
## own, with their looks and their weapon, moved by their controls. The room has its own small world (a SubViewport), so
## its walls, lights and darkness are its own.
##
## TWO PLAYERS come and go by themselves. With one down there the screen is shared: the room on that player's side (the
## first player's is the left), the land on the other's, its camera moved over so that player stands in the middle of
## what is left. With everybody down there the room has the whole screen.
##
## ONLINE (version 154) everybody has a screen of their own: whoever goes down has the room on the whole of it, and
## nobody else's screen changes. The room itself (its walls, everybody's doubles, what is used) goes on on every computer,
## the same on each; what is shown, heard and lit up is only this computer's player's (`_seen`).
##
## Claude's choices: which thing in the room does what; the half screen; nobody swings a weapon down there; whoever comes
## up while their partner is more than a screen away comes up beside them; anything that moves the squad (a waystone)
## brings everybody up first.

const Art := preload("res://scripts/art.gd")
const Cave := preload("res://scripts/cave/cave.gd")
const StripSprite := preload("res://scripts/cave/strip_sprite.gd")
const PlayerScript := preload("res://scripts/player.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Salvage := preload("res://scripts/highlands/salvage.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Net := preload("res://scripts/net/net.gd")
const TILE := 32.0
const SCREEN := Vector2(640, 360)

static var ON := 1.0                 # the lab's switch: 1 = the door by the cave leads down into the room, 0 = the old door
static var FADE := 0.16              # seconds into the dark, and as long out of it
static var FIRE := 0.80              # how bright the forge's light is with no thread restored ...
static var BRIGHTER := 0.11          # ... and how much each thread adds

## The threads that can hang on the rack, in the order of its hooks.
const THREADS := ["twice", "wider", "split", "every_hit", "saved_up", "on_dodge"]
const DARK := Color("#0c0914")
const STAIRS := Vector2(28.5, 4.0)   # their foot, in tiles
const LAND_AT := Vector2(28.5, 5.7)  # where you stand when you have come down
const RACK := Vector2(11.5, 6.8)
const BANNERS := Vector2(31.5, 8.0)  # where you stand at the banners (a place to be going on with: they are not drawn yet)
const VIEW := Rect2(4.5, -5.0, 32.0, 26.5)     # what the room's camera may show, in tiles
const HIGH := 7.7                    # its middle stays up here, so that the rack hangs clear of the health bar ...
const LOW := 6.0                     # ... until somebody is this far below the middle (the empty floor at the far end)

var game
var players: Array = []
var rig

var doubles := {}                    # who is down there: player -> their double
var spots: Array = []                # [{at, radius, lift, words, can, use}]
var view: SubViewport
var room: Node2D                     # everything in the room
var cam: Camera2D
var lights := {}
var layer: CanvasLayer
var shown: TextureRect
var veil: ColorRect
var corner: TextureRect              # a soft dark behind the health bar when the rack comes under it (the room's far end)
var labels: Control
var channels: Node2D
var rack: Node2D
var rings: Node2D                    # what hangs on it
var _data := {}
var _stood := {}                     # player -> where they stand at the door meanwhile
var _stamp := {}                     # player -> the weapon their double holds (Player.weapon_stamp)
var _steps := {}                     # going down or up now: player -> {down, t, done} (at home one at a time)
var _hung: Array = []                # the threads on the rack, as last drawn
var _t := 0.0


func _ready() -> void:
	name = "ForgeRoom"
	# Over the land and the fighting's own effects (layer 1, made before this), under every bar and screen.
	layer = CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	shown = TextureRect.new()
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shown.visible = false
	layer.add_child(shown)
	corner = TextureRect.new()
	corner.texture = _soft_corner()
	corner.position = Vector2(-150, -70)
	corner.size = Vector2(400, 170)
	corner.modulate.a = 0.0
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(corner)
	labels = Control.new()
	labels.size = SCREEN
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.draw.connect(_draw_labels)
	layer.add_child(labels)
	veil = ColorRect.new()
	veil.color = Color(DARK, 0.0)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(veil)


## Is the door by the cave the way down into the room?
static func wanted() -> bool:
	return ON > 0.0


## Is player i down there (or on the stairs)? Then the land leaves them alone.
func holds(i: int) -> bool:
	return doubles.has(i) or _steps.has(i)


func anybody() -> bool:
	return not doubles.is_empty()


## Is everybody down there, so that nothing of the land is seen?
## (Online: is this computer's player?)
func full() -> bool:
	if Net.online():
		return doubles.has(Net.me())
	return not doubles.is_empty() and doubles.size() >= players.size()


## Is player i's half of it shown on this screen? (Online only one's own.)
func _seen(i: int) -> bool:
	return not Net.away(i)


## Where this computer's player hears from while they are down there (highlands.gd `Sfx.ears`), or INF.
func ears() -> Vector2:
	var d = doubles.get(Net.me())
	return d.global_position if is_instance_valid(d) else Vector2.INF


## Where on the screen the room is shown.
func pane() -> Rect2:
	if doubles.is_empty() or Net.online() and not full():
		return Rect2()
	if full():
		return Rect2(Vector2.ZERO, SCREEN)
	return Rect2(0.0 if doubles.has(0) else SCREEN.x * 0.5, 0.0, SCREEN.x * 0.5, SCREEN.y)


## Does the room have the right of the screen, where the small map and the goal are? They hide meanwhile.
func over_map() -> bool:
	return pane().end.x >= SCREEN.x


# --- Down and up ------------------------------------------------------------------------------

func enter(i: int) -> void:
	if holds(i) or not Net.online() and not _steps.is_empty() or i < 0 or i >= players.size():
		return
	if room == null:
		_build()
	_go(i, true)


func leave(i: int) -> void:
	if doubles.has(i) and (_steps.is_empty() or Net.online() and not _steps.has(i)):
		_go(i, false)


func _go(i: int, down: bool) -> void:
	_steps[i] = {"down": down, "t": 0.0, "done": false}
	if not _seen(i):
		return
	# What goes dark is what is about to change: that player's side, or the whole screen when the room gets it or gives it up.
	var after := doubles.size() + (1 if down else -1)
	var r := Rect2(0.0 if i == 0 else SCREEN.x * 0.5, 0.0, SCREEN.x * 0.5, SCREEN.y)
	if full() or after >= players.size() or Net.online():
		r = Rect2(Vector2.ZERO, SCREEN)
	veil.position = r.position
	veil.size = r.size
	Sounds.say(self, "stairs_down" if down else "stairs_up")


## It is dark: they are down there now, or up again.
func _switch(i: int, down: bool) -> void:
	var p = players[i]
	if down:
		_stood[i] = p.global_position
		p.visible = false
		p.remove_from_group("player")
		p.walk_vel = Vector2.ZERO
		p.hurt_vel = Vector2.ZERO
		_make_double(i)
	else:
		_put_back(i)
	_lay_out()


## The double goes, and the player stands at the door again.
func _put_back(i: int) -> void:
	var p = players[i]
	var d = doubles.get(i)
	doubles.erase(i)
	if is_instance_valid(d):
		d.queue_free()
	if not is_instance_valid(p):
		return
	p.visible = true
	p.add_to_group("player")
	p.need_release = true
	p.face_dir = Vector2.DOWN
	# (Their partner may have walked on: two on one screen are never more than a screen apart, so they come up beside them.)
	# (Online nobody shares a screen: they stand where they stood.)
	for k in players.size():
		var q = players[k]
		if Net.online() or k == i or holds(k) or not is_instance_valid(q) or q.is_down:
			continue
		if rig != null and rig.leash(p, p.global_position) != p.global_position:
			p.global_position = q.global_position
			p.reset_physics_interpolation()


## Everybody comes up at once, with no fade (the squad is being moved, or the game closes the room).
func clear() -> void:
	_steps = {}
	veil.color.a = 0.0
	for i in doubles.keys():
		_put_back(i)
	_lay_out()


## The room's part of the screen, and the land's camera for whoever is still up there.
func _lay_out() -> void:
	var r := pane()
	shown.visible = r.has_area()
	if not shown.visible:
		corner.modulate.a = 0.0
	if view != null:
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if r.has_area() else SubViewport.UPDATE_DISABLED
		# (Whoever is down there walks on every computer, shown on this one or not.)
		room.process_mode = Node.PROCESS_MODE_INHERIT if anybody() else Node.PROCESS_MODE_DISABLED
	if r.has_area():
		shown.position = r.position
		shown.size = r.size
		_fit()
		_look(true)
	if rig != null and not Net.online():
		var up: Array = []
		for i in players.size():
			if not doubles.has(i):
				up.append(players[i])
		rig.targets = up if not up.is_empty() else players.duplicate()
		var split := r.has_area() and not full()
		rig.shift = Vector2((-0.25 if r.position.x <= 0.0 else 0.25) * rig.VIEW.x, 0.0) if split else Vector2.ZERO
	# (Nobody sees the land while everybody is down here: it is not drawn.)
	for n in [game.world, game.land]:
		n.visible = not full()
	if "charts" in game and game.charts != null and game.charts.corner != null:
		game.charts.corner.visible = game.charts._corner_shown()


## The room is drawn at the window's own size, one of its dots to one of the land's.
func _fit() -> void:
	var k := maxf(1.0, roundf(get_viewport().get_stretch_transform().get_scale().x))
	var r := pane()
	var want := Vector2i(r.size * k)
	if view.size != want:
		view.size = want
		view.size_2d_override = Vector2i(r.size)


## A player of the room's own, with player i's looks, weapon and controls.
func _make_double(i: int) -> void:
	var p = players[i]
	var d = PlayerScript.new()
	d.input = PlayerInput.make("script")
	d.index = p.index
	d.character = p.character
	d.look = p.look
	d.show_marker = p.show_marker
	d.quiver_on_hud = true
	d.unhurt = true
	d.fx_parent = room
	d.with_spirit = p.with_spirit
	d.position = LAND_AT * TILE + Vector2((float(i) - 0.5) * 44.0 if players.size() > 1 else 0.0, 0.0)
	d.spawn_point = d.position
	room.get_node("World").add_child(d)
	d.remove_from_group("player")      # (nothing of the land looks for it)
	d.face_dir = Vector2.DOWN
	doubles[i] = d
	_stamp[i] = -1
	_follow(i)


## The double has what the player has: their weapon and what they wear.
func _follow(i: int) -> void:
	var p = players[i]
	var d = doubles[i]
	d.worn_look = p.worn_look
	if is_instance_valid(d.spirit) and is_instance_valid(p.spirit):
		d.spirit.on_hud = p.spirit.on_hud      # (where the spirit hovers by the bar, there is not a second one at their shoulder)
	if int(_stamp[i]) != p.weapon_stamp:
		_stamp[i] = p.weapon_stamp
		d.set_weapon(p.weapon)


# --- Every tick -------------------------------------------------------------------------------

## `busy`: a card or a line of speech has the controls.
func tick(delta: float, busy: bool) -> void:
	_t += delta
	var a := 0.0
	for i in _steps.keys():
		var s: Dictionary = _steps[i]
		s["t"] = float(s["t"]) + delta
		if not bool(s["done"]) and float(s["t"]) >= FADE:
			s["done"] = true
			_switch(i, bool(s["down"]))
		if float(s["t"]) >= FADE * 2.0:
			_steps.erase(i)
		elif _seen(i):
			a = clampf(1.0 - absf(float(s["t"]) - FADE) / maxf(FADE, 0.01), 0.0, 1.0)
	veil.color.a = a
	if doubles.is_empty():
		return
	for i in doubles.keys():
		var p = players[i]
		if not is_instance_valid(p) or p.is_down or p.global_position.distance_to(_stood[i]) > TILE * 1.5:
			if not Net.online():
				clear()                 # (somebody moved the squad: everybody is up again)
				return
			_steps.erase(i)             # (online only whoever it is was moved)
			_put_back(i)
			_lay_out()
	for i in doubles:
		var p = players[i]
		var d = doubles[i]
		p.invuln = maxf(p.invuln, 0.2)
		_follow(i)
		var still: bool = busy or _steps.has(i) or Net.online() and (game.ui.busy_for(i) or game.is_forging(i))
		d.frozen = still
		d.input.move = Vector2.ZERO if still else p.input.move
		d.input.stick_aim = Vector2.ZERO if still else p.input.stick_aim
		d.input.using_pad = p.input.using_pad
		# (A on a controller uses what you stand at, as everywhere, and is the dodge anywhere else.)
		d.input.dash_pressed = p.input.dash_pressed and not still and not (p.input.using_pad and spot_of(i) >= 0)
	_threads()
	if not shown.visible:
		return
	Sounds.hum(self, "forge_fire_loop", 1.0)
	_fit()
	_look(false)
	labels.queue_redraw()


## What player i's double stands at: a place in `spots`, or -1.
func spot_of(i: int) -> int:
	if not doubles.has(i):
		return -1
	var best := -1
	var far := INF
	for k in spots.size():
		var s: Dictionary = spots[k]
		var d: float = doubles[i].global_position.distance_to(s["at"])
		if d < float(s["radius"]) and d < far and bool(s["can"].call(i)):
			best = k
			far = d
	return best


## The prompts over what can be used, in the game's own list (cave_ui.gd): the first player at a thing has its prompt.
## True if somebody used something. `card_up`: for each player, was this press the one that put a card away?
func interact(prompts: Array, card_up: Array) -> bool:
	var had := {}
	var used := false
	for i in doubles.keys():
		if not doubles.has(i) or _steps.has(i):
			continue
		var k := spot_of(i)
		if k < 0:
			continue
		var s: Dictionary = spots[k]
		var pad: bool = players[i].input.using_pad
		if not had.has(k) and _seen(i):
			had[k] = true
			prompts.append({"at": _on_land(s["at"] - Vector2(0, float(s["lift"]))), "text": str(s["words"].call(i)), "pad": pad, "side": 0})
		if not bool(card_up[i]) and (players[i].input.interact_pressed or (pad and players[i].input.dash_pressed)):
			Net.doing = i
			s["use"].call(i)
			Net.doing = -1
			used = true
			if not Net.online():
				break
	return used


## A point of the room on the screen.
func on_screen(at: Vector2) -> Vector2:
	return (at - cam.global_position) * Art.ZOOM + pane().get_center()


## The point of the LAND that is on the screen where this point of the room is: the prompts are placed by the land's camera.
func _on_land(at: Vector2) -> Vector2:
	return rig.camera.get_screen_center_position() + (on_screen(at) - SCREEN * 0.5) / Art.ZOOM


## The room's camera: on the middle of whoever is down there, and never past the room's edges.
func _look(now: bool) -> void:
	var mid := Vector2.ZERO
	var mine: Array = _shown()
	for d in mine:
		mid += d.global_position
	mid /= maxf(float(mine.size()), 1.0)
	mid.y = minf(mid.y - 40.0, maxf(HIGH * TILE, mid.y - LOW * TILE))
	var half := pane().size * 0.5 / Art.ZOOM
	var box := Rect2(VIEW.position * TILE, VIEW.size * TILE)
	for axis in 2:
		if box.size[axis] <= half[axis] * 2.0:
			mid[axis] = box.get_center()[axis]
		else:
			mid[axis] = clampf(mid[axis], box.position[axis] + half[axis], box.end[axis] - half[axis])
	cam.global_position = mid if now else cam.global_position.lerp(mid, 1.0 - exp(-rig.FOLLOW * get_physics_process_delta_time()))
	if now:
		cam.reset_physics_interpolation()
	# (One player on the whole screen has the bar in the open; two have it on a plate.)
	corner.modulate.a = clampf((cam.global_position.y / TILE - HIGH) / 1.5, 0.0, 1.0) if shown.visible and (players.size() == 1 or Net.online()) else 0.0


## The doubles this screen is about: everybody down there, or online this computer's player's own.
func _shown() -> Array:
	return ([doubles[Net.me()]] if doubles.has(Net.me()) else []) if Net.online() else doubles.values()


## Online: what both computers must agree on (highlands.gd `net_state`).
func net_state() -> Array:
	var out: Array = [_steps.keys(), doubles.keys()]
	for i in doubles:
		out.append(doubles[i].global_position)
	return out


## Dark in the middle, fading to nothing all round.
func _soft_corner() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 0.8, 1.0])
	g.colors = PackedColorArray([Color(DARK, 0.94), Color(DARK, 0.86), Color(DARK, 0.35), Color(DARK, 0.0)])
	var out := GradientTexture2D.new()
	out.gradient = g
	out.fill = GradientTexture2D.FILL_RADIAL
	out.fill_from = Vector2(0.5, 0.5)
	out.fill_to = Vector2(1.0, 0.5)
	out.width = 200
	out.height = 85
	return out


# --- The threads and the fire ------------------------------------------------------------------

## The threads somebody playing can use here, in the rack's order (a game where everything is to be had: all of them).
func threads() -> Array:
	var out: Array = []
	for id in THREADS:
		if (game.owned as Array).any(func(o): return not (o is Array) or id in o):
			out.append(id)
	return out


## A new thread hangs on the rack, and the fire is brighter for it.
func _threads() -> void:
	var now := threads()
	if now == _hung:
		return
	_hung = now
	rack.queue_redraw()
	rings.queue_redraw()
	_burn(0.8)


func fire() -> float:
	return FIRE + BRIGHTER * float(_hung.size())


func _burn(seconds: float) -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(lights["forge"], "energy", fire(), seconds)
	tw.tween_property(lights["circle"], "energy", 0.25 + 0.05 * float(_hung.size()), seconds)
	tw.tween_property(channels, "modulate:a", minf(0.45 + 0.1 * float(_hung.size()), 1.0), seconds)
	tw.tween_property(lights["rack"], "energy", minf(0.12 * float(_hung.size()), 0.6), seconds)
	for k in 2:                          # the braziers by the stairs catch with the third thread and the fifth
		var lit := _hung.size() >= 3 + 2 * k
		_show(lights["prop%d" % (2 + k)], "brazier_lit" if lit else "brazier_unlit")
		tw.tween_property(lights["brazier%d" % (2 + k)], "energy", 0.7 if lit else 0.0, seconds)


func _draw_rack() -> void:
	var info: Dictionary = Art.json("cave/thread_rack.json")
	var tex := Art.texture("cave/thread_rack.png")
	if tex == null:
		return
	var feet := Vector2(info["feet"][0], info["feet"][1])
	rack.draw_texture_rect(tex, Rect2(Vector2(0, StripSprite.SORT_BIAS) - feet * Art.PIXEL, tex.get_size() * Art.PIXEL), false)


func _draw_rings() -> void:
	var info: Dictionary = Art.json("cave/thread_rack.json")
	var feet := Vector2(info["feet"][0], info["feet"][1])
	var up := Vector2(0, StripSprite.SORT_BIAS)
	for k in _hung.size():
		var ring := Art.texture("spirit/threads/%s_icon.png" % _hung[k])
		if ring == null:
			continue
		var h: Array = info["hooks"][THREADS.find(_hung[k])]
		var at := Vector2(h[0], h[1]) - Vector2(floorf(ring.get_width() * 0.5), 1.0)
		rings.draw_texture_rect(ring, Rect2(up + (at - feet) * Art.PIXEL, ring.get_size() * Art.PIXEL), false)


## Under the feet of whoever stands at the rack: the names of what hangs there, in the game's small words.
func _draw_labels() -> void:
	if doubles.is_empty() or _hung.is_empty() or (game.has_method("_covered") and game._covered()):
		return
	var by: Array = _shown().filter(func(d): return d.global_position.distance_to(RACK * TILE + Vector2(0, 16)) < 96.0)
	if by.is_empty():
		return
	var f := Art.font(Art.TEXT)
	var at := on_screen(Vector2(RACK.x * TILE, by[0].global_position.y + 50.0)).round()
	var names: Array = _hung.map(func(id): return str(SwingBuild.FITTINGS[id]["name"]))
	var rows: Array = [", ".join(names.slice(0, 3)), ", ".join(names.slice(3))]
	for k in rows.size():
		var w := ceilf(f.get_string_size(rows[k], HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x)
		var from := Vector2(clampf(at.x - floorf(w * 0.5), pane().position.x + 6.0, pane().end.x - w - 6.0), at.y + 12.0 * float(k))
		labels.draw_string(f, from + Vector2(1, 1), rows[k], HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, Color(0.06, 0.04, 0.11, 0.9))
		labels.draw_string(f, from, rows[k], HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, Color("#f0c070"))


# --- What the room is made of -------------------------------------------------------------------

func _build() -> void:
	_data = Art.json("cave/cave.json")
	view = SubViewport.new()
	view.world_2d = World2D.new()
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.snap_2d_transforms_to_pixel = true
	view.size_2d_override_stretch = true
	view.handle_input_locally = false
	view.gui_disable_input = true
	add_child(view)
	shown.texture = view.get_texture()
	room = Node2D.new()
	view.add_child(room)
	cam = Camera2D.new()
	cam.zoom = Vector2(Art.ZOOM, Art.ZOOM)
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	room.add_child(cam)
	cam.make_current()
	var dark := CanvasModulate.new()
	var amb: Array = _data.get("lighting", {}).get("ambient", [0.31, 0.35, 0.53])
	dark.color = Color(amb[0], amb[1], amb[2]) * Cave.AMBIENT_LIFT
	dark.color.a = 1.0
	room.add_child(dark)
	var ground := Node2D.new()
	ground.z_index = -10
	ground.draw.connect(_draw_ground.bind(ground))
	room.add_child(ground)
	var world := Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	room.add_child(world)
	_walls(world)
	_things(world)
	spots = [
		{"at": Cave.FORGE_AT * TILE + Vector2(0, 26), "radius": 74.0, "lift": 40.0, "words": func(i): return game.forge_words(i).replace("Go down to the forge", "The forge"),
			"can": func(_i): return true, "use": func(i): game._open_hall(i)},
		{"at": Vector2(22.9, 9.5) * TILE + Vector2(0, 6), "radius": 52.0, "lift": 44.0, "words": func(_i): return "Weapons and runes",
			"can": func(_i): return true, "use": _to_anvil},
		{"at": Vector2(18.1, 9.6) * TILE + Vector2(0, 6), "radius": 52.0, "lift": 40.0, "words": func(_i): return "Break down spare parts",
			"can": func(i): return Salvage.any(game, i), "use": func(i): game._open_hall(i, "salvage")},
		{"at": STAIRS * TILE + Vector2(0, 14), "radius": 44.0, "lift": 96.0, "words": func(_i): return "Go up", "can": func(_i): return true, "use": leave},
		{"at": BANNERS * TILE, "radius": 46.0, "lift": 40.0, "words": func(_i): return "Role trees",
			"can": func(_i): return game.levels != null and game.levels.banners.hang(), "use": func(i): game._open_hall(i, "trees")},
	]


## The anvil: the parts carried in are the forge's, and its screen of weapons and runes opens.
func _to_anvil(i: int) -> void:
	game.loot.keep_parts(i)
	game._open_weapons(i)


func _draw_ground(n: Node2D) -> void:
	n.draw_rect(Rect2(-4000, -4000, 10000, 10000), Color("#19142a"))
	var tex := Art.texture("cave/cave_ground.png")
	if tex == null:
		return
	# The forge room's part of the cave's one picture, down to the hall that led to it: that way is shut.
	var g: Array = _data.get("ground", {}).get("draw_at_map_px", [-64, -176])
	var rows := 22 * 16 - int(g[1])
	var part := Rect2(0, 0, tex.get_width(), mini(rows, tex.get_height()))
	n.draw_texture_rect_region(tex, Rect2(Vector2(g[0], g[1]) * Art.PIXEL, part.size * Art.PIXEL), part)
	# (The next room's wall tops stand beside the hall in the same rows: they are not to be seen from here.)
	var hall: Rect2i = Cave.HALLS[2]
	n.draw_rect(Rect2(-4000, 20.4 * TILE, 4000.0 + (hall.position.x - 1) * TILE, 2000), Color("#19142a"))
	n.draw_rect(Rect2((hall.end.x + 1) * TILE, 20.4 * TILE, 4000, 2000), Color("#19142a"))


func _is_floor(x: int, y: int) -> bool:
	var r: Rect2i = Cave.ROOMS[3]
	if not r.has_point(Vector2i(x, y)):
		return false
	for b in Cave.BUMPS:
		if (b as Rect2i).has_point(Vector2i(x, y)):
			return false
	var dx := mini(x - r.position.x, r.end.x - 1 - x)
	var dy := mini(y - r.position.y, r.end.y - 1 - y)
	return dx + dy >= 3


## The rock round the floor, a box for each run of tiles.
func _walls(world: Node2D) -> void:
	var r: Rect2i = (Cave.ROOMS[3] as Rect2i).grow(1)
	for y in range(r.position.y, r.end.y):
		var x := r.position.x
		while x < r.end.x:
			if _is_floor(x, y):
				x += 1
				continue
			var x0 := x
			while x < r.end.x and not _is_floor(x, y):
				x += 1
			_solid(world, Vector2((x0 + x) * 0.5, y + 0.5) * TILE, Vector2(x - x0, 1) * TILE)


func _solid(world: Node2D, center: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	body.position = center
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	world.add_child(body)


func _prop(world: Node2D, name: String, tile: Vector2, solid := Vector2.ZERO, flat := false) -> Node2D:
	var s := StripSprite.new()
	var o: Array = _data.get("props", {}).get(name, {}).get("origin_feet", [0, 0])
	s.origin = Vector2(o[0], o[1])
	_show(s, name)
	s.position = tile * TILE - Vector2(0, StripSprite.SORT_BIAS)
	if flat:
		s.z_index = -1
	world.add_child(s)
	if solid != Vector2.ZERO:
		_solid(world, tile * TILE - Vector2(0, solid.y * 0.5), solid)
	return s


func _show(s: Node2D, name: String) -> void:
	var info: Dictionary = _data.get("props", {}).get(name, {})
	s.show_strip("cave/%s.png" % name, int(info.get("frames", 1)), float(info.get("fps", 6)))


## One of the art's own stepped lights, at a point in map pixels (cave.gd `_lamp`).
func _lamp(at: Vector2, radius: int, col: Color, energy: float, key: String) -> void:
	var l := PointLight2D.new()
	l.texture = Art.stepped_light(radius)
	l.texture_scale = Art.PIXEL
	if l.texture == null:
		l.texture = Art.light_texture()
		l.texture_scale = float(radius) / 50.0
	l.color = col
	l.energy = energy
	l.position = at.round() * Art.PIXEL
	room.add_child(l)
	lights[key] = l


func _prop_lamp(name: String, tile: Vector2, radius: int, col: Color, energy: float, key: String) -> void:
	var info: Dictionary = _data.get("props", {}).get(name, {})
	var o: Array = info.get("origin_feet", [0, 0])
	var l: Array = info.get("light_px", o)
	_lamp(tile * 16.0 + Vector2(l[0], l[1]) - Vector2(o[0], o[1]), radius, col, energy, key)


## The room's things, where the cave has them (cave.gd `_make_props`), with the forge awake.
func _things(world: Node2D) -> void:
	_prop(world, "forge_awake", Cave.FORGE_AT, Vector2(326, 92))
	_prop_lamp("forge_awake", Cave.FORGE_AT, 240, Cave.WARM, 0.0, "forge")
	_lamp(Cave.GUARDIAN_AT * 16.0 - Vector2(0, 6), 64, Cave.WARM, 0.0, "circle")
	_prop(world, "bellows", Vector2(17.12, 6.9))
	_prop(world, "coal_heap_lit", Vector2(24.5, 6.9))
	_prop(world, "trough", Vector2(18.1, 9.6), Vector2(38, 14))
	_prop(world, "anvil", Vector2(22.9, 9.5), Vector2(34, 14))
	_prop(world, "ingots", Vector2(23.9, 10.0), Vector2.ZERO, true)
	var at := [Vector2(15.75, 8.19), Vector2(25.25, 8.19), Vector2(26.38, 5.31), Vector2(30.62, 5.31)]
	for k in at.size():
		lights["prop%d" % k] = _prop(world, "brazier_lit" if k < 2 else "brazier_unlit", at[k], Vector2(22, 14))
		_lamp((at[k] as Vector2) * 16.0 - Vector2(0, 28), 96 if k < 2 else 64, Cave.WARM, 0.7 if k < 2 else 0.0, "brazier%d" % k)
	for side in [-1.0, 1.0]:             # (too narrow to walk through, as in the cave)
		_solid(world, (Cave.FORGE_AT + Vector2(side * 4.75, 0.42)) * TILE, Vector2(26, 30))
	_prop(world, "stairs_up", STAIRS)
	_prop_lamp("stairs_up", STAIRS, 128, Cave.DAY, 0.8, "stairs")
	_prop(world, "stalagmite_large", Vector2(8.62, 17.38), Vector2(30, 16))
	_prop(world, "stalagmite_small", Vector2(32.5, 17.81), Vector2(20, 12))
	for m in [Vector2(7.62, 13.62), Vector2(33.19, 8.62)]:
		var name := "mushrooms_%d" % (int(m.x * 7.0 + m.y * 3.0) % 2)
		_prop(world, name, m, Vector2.ZERO, true)
		_prop_lamp(name, m, 48, Cave.TEAL, 0.55, name + str(m.x))
	_prop(world, "gate_closed", Vector2(Cave.CENTRE_X, 21.9))
	rack = Node2D.new()
	rack.position = RACK * TILE - Vector2(0, StripSprite.SORT_BIAS)
	rack.draw.connect(_draw_rack)
	world.add_child(rack)
	rings = Node2D.new()
	rings.self_modulate = Color(1.5, 1.45, 1.35)      # (the threads have a warmth of their own: they are seen across the room)
	rings.draw.connect(_draw_rings)
	rack.add_child(rings)
	_lamp(RACK * 16.0 - Vector2(0, 40), 64, Cave.WARM, 0.0, "rack")
	for side in [-1.0, 1.0]:
		_solid(world, (RACK * TILE) + Vector2(side * 92.0, -8), Vector2(34, 16))
	_solid(world, (RACK * TILE) + Vector2(0, -14), Vector2(180, 8))
	# The channels in the floor with metal running in them: the cave's own picture, laid over the ground.
	var info: Dictionary = _data.get("ground", {}).get("awake", {})
	var from: Array = info.get("draw_at_map_px", [96, -110])
	channels = StripSprite.new()
	channels.show_strip("cave/%s" % info.get("file", "forge_floor_awake.png"), int(info.get("frames", 8)), float(info.get("fps", 8)))
	channels.position = Vector2(from[0], from[1]) * Art.PIXEL - Vector2(0, StripSprite.SORT_BIAS)
	channels.z_index = -9
	channels.material = Art.unshaded()
	channels.modulate.a = 0.45
	room.add_child(channels)
	_hung = threads()
	lights["forge"].energy = fire()
	_burn(0.05)
