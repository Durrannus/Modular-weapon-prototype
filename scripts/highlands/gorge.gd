extends Node2D
## Echo Gorge's bells (the Game Bible, Highlands doc, "Places and quests"). Where everything hangs on a land is
## gorge_plan.gd's; this is what happens there.
##
## "The big bell at the entrance plays a short tune; ring the gorge's bells in the same order and the sealed alcove at
## the far end opens. A wrong bell wakes a few Cliff Hounds. The alcove is one of the shuffled unique chest spots, with
## good loot when the unique isn't there. The rock around it can't be dug."
##
## What the Bible does not say, and is Claude's (all of it in the README as Claude's choices):
##   - four bells, each rung once. Nobody needs a musical ear, or the sound on: each bell has its own size and its own
##     sign cut in the stone at its foot, the same four signs are on the great bell's beam, and as the great bell plays
##     each note its sign lights. The bell that has that note stirs and lights with it, wherever it hangs.
##   - the great bell plays as often as you ask it to. A bell rung in its turn stays lit; a wrong one puts them all out.
##   - three hounds lie asleep in the gorge from the start, so you see what a wrong bell will wake. Nothing else but a
##     blow wakes them, day or night. With fewer than two left alive a wrong bell brings others running from out of
##     sight, once in COME_AGAIN seconds at most.
##   - the bells still ring once the alcove is open, and wake nobody.
##   - every sound in the gorge has an echo (the Sounds bus; the music has none).
##   - the world's save keeps the great bell heard. The open alcove is the land's own (a lifted veil: land_map.gd).
##     The bells rung so far are not kept: opened again, the gorge starts from silence.
##
## EVERY PICTURE HERE IS A STAND-IN (art/gorge/, tools/new_art/make_gorge.py), and the bells' voice is made in code.

const Art := preload("res://scripts/art.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const PaintedLand := preload("res://scripts/highlands/painted_land.gd")
const Settings := preload("res://scripts/settings.gd")
const Music := preload("res://scripts/music.gd")
const Sfx := preload("res://scripts/sfx.gd")

const PX := Art.NEW_PX               # world units to one of the pictures' pixels
const TILE := 32.0
const SORT_BIAS := 14.0              # as land_view.gd: players sort by their middle, things by their feet
const REACH := 44.0                  # how near a bell you stand to ring it
const NOTES := [2.0, 1.682, 1.335, 1.0]      # each size of bell against the lowest, the smallest first (a G chord: D G B D)
const LOWEST := 293.7                # the biggest wall bell's note (hertz)
const RATE := 22050
const HOUNDS := 3
const BUSY := 1.0                    # seconds a bell just rung is left to ring

static var NOTE_GAP := 0.85          # seconds between two notes of the great bell's tune
static var ECHO := 0.34              # how loud the gorge gives a sound back, as a share of it (0: no echo)
static var ECHO_AFTER := 0.36        # and how long after (seconds)
static var COME_AGAIN := 40.0        # seconds before a wrong bell can bring new hounds again

const SAYS := {
	"first": "An old bell taller than you. Four signs are cut in its beam.",
	"tune": "Four notes. The gorge gives them back.",
	"wrong": "The wrong bell. The gorge falls silent, and something wakes.",
	"wrong_quiet": "The wrong bell. The gorge falls silent.",
	"open": "The bells answer together. Stone grinds in the gorge wall.",
	"slab": "A great stone with a bell cut in it. No pickaxe marks it.",
}


## A node that draws what it is told to.
class Piece extends Node2D:
	var draws := Callable()
	func _draw() -> void:
		if draws.is_valid():
			draws.call(self)


## One bell and what it hangs on.
class Bell:
	var tile := Vector2i.ZERO
	var side := -1                   # the rock is on its left (-1) or its right (1)
	var size := 0
	var note := 1.0
	var foot := Vector2.ZERO         # where its post stands (world units)
	var node: Piece
	var lights: Piece                # its lit sign: never dimmed by the dark
	var t := 99.0                    # seconds since it was rung
	var hard := 1.0                  # how hard
	var frame := 2                   # which of its five pictures
	var lit := 0.0                   # how much its sign glows
	var held := false                # rung in its turn: it stays lit


var game                             # the Highlands scene
var map: LandMap
var world: Node2D                    # the y-sorted layer everything stands in
var players: Array = []
var plan := {}
var sheet: Texture2D
var book := {}
var body: StaticBody2D               # what stops you: the posts and the great frame
var bells: Array = []                # [Bell], as the plan numbers them
var great: Bell
var slab: Piece
var group := -1                      # the hounds' number in the enemies' plan
var heard := false                   # somebody has had the great bell play
var rung: Array = []                 # the bells rung in their turn so far
var tune_t := -1.0                   # seconds into the great bell's tune, or -1
var tune_k := 0                      # its next note
var open_t := -1.0                   # seconds since the last bell was rung right, or -1
var echo := 0.0                      # how much of the echo is heard now (0 to 1)
var _come := 0.0                     # seconds until new hounds may come
var _told := false
var _look := 0.0
var _delay: AudioEffectDelay
static var _voice: AudioStreamWAV


func ok() -> bool:
	return not plan.is_empty() and bool(plan.get("ok", false))


func is_open() -> bool:
	return ok() and map.opened.has(int(plan["alcove"]["veil"]))


func setup(plan_: Dictionary) -> void:
	plan = plan_
	if not ok():
		return
	book = Art.json("gorge/gorge.json")
	sheet = Art.texture("gorge/gorge.png")
	body = StaticBody2D.new()
	body.collision_layer = 4         # as the land's rock (land_view.gd)
	body.collision_mask = 0
	add_child(body)
	_make_great()
	for k in (plan["bells"] as Array).size():
		_make_bell(k)
	_make_slab()
	_make_hounds()


func _foes():
	return game.foes if game != null and "foes" in game else null


# --- What stands there ---------------------------------------------------------------------------------------

func _put(n: CanvasItem, name: String, at: Vector2, tint := Color.WHITE) -> void:
	var e: Dictionary = (book.get("pieces", {}) as Dictionary).get(name, {})
	if sheet == null or e.is_empty():
		return
	var b: Array = e["box"]
	Art.saw(n, Rect2(at - Vector2(e["foot"][0], e["foot"][1]) * PX, Vector2(b[2], b[3]) * PX))
	n.draw_texture_rect_region(sheet, Rect2(at - Vector2(e["foot"][0], e["foot"][1]) * PX, Vector2(b[2], b[3]) * PX), Rect2(b[0], b[1], b[2], b[3]), tint)


## A place in piece `name`'s picture, from where its foot stands (world units).
func _in(name: String, p: Array) -> Vector2:
	var f: Array = book["pieces"][name]["foot"]
	return Vector2(float(p[0]) - float(f[0]), float(p[1]) - float(f[1])) * PX


func sign_of(size: int) -> String:
	return str((book.get("order", ["", "", "", ""]) as Array)[size])


func _make_great() -> void:
	great = Bell.new()
	great.tile = plan["great"]
	great.note = 1.0
	great.foot = Vector2(float(great.tile.x) + 0.5, float(great.tile.y) + 0.75) * TILE
	var hang := _in("great", book["great"]["hang"]) + Vector2(0, SORT_BIAS)
	great.node = _piece(great.foot, func(n: Piece) -> void:
		_oval(n, Vector2(0, SORT_BIAS - 1.0), Vector2(46, 7), Color(0.03, 0.03, 0.05, 0.28))
		_put(n, "great", Vector2(0, SORT_BIAS))
		_put(n, "great_bell_%d" % great.frame, hang))
	_grow_in(great.node, "great", great.foot)
	great.lights = _piece(great.foot + Vector2(0, 0.2), func(n: Piece) -> void:
		for b: Bell in bells:
			var a := maxf(b.lit if tune_t >= 0.0 or not b.held else 0.0, 1.0 if b.held else 0.0)
			if a > 0.02:
				_put(n, "lit_" + sign_of(b.size), _in("great", book["great"]["signs"][b.size]) + Vector2(0, SORT_BIAS - 0.2), Color(1, 1, 1, a)))
	great.lights.add_to_group("unlit")
	# The frame stops you all along (nobody walks through the bell), and what finds a way by the tiles goes round it.
	_solid(great.foot + Vector2(-37, -10), Vector2(74, 11))
	for i in range(-1, 2):
		_block(great.tile + Vector2i(i, 0))
	_use(great.foot + Vector2(0, 6), REACH + 22.0, 86.0, "Listen to the great bell", func(_i): return tune_t < 0.0 and open_t < 0.0 and great.t > BUSY,
			func(i): play_tune(i), func(_i): return "Ring the great bell" if is_open() else "Listen to the great bell")


func _make_bell(k: int) -> void:
	var row: Dictionary = plan["bells"][k]
	var b := Bell.new()
	b.tile = row["tile"]
	b.side = int(row["side"])
	b.size = clampi(int(row["size"]), 0, NOTES.size() - 1)
	b.note = float(NOTES[b.size])
	b.foot = Vector2(float(b.tile.x) * TILE + (11.0 if b.side < 0 else TILE - 11.0), (float(b.tile.y) + 0.72) * TILE)
	var post := "post" if b.side < 0 else "post_r"
	var sign_ := "sign_" if b.side < 0 else "sign_r_"
	var hang := _in(post, book[post]["hang"]) + Vector2(0, SORT_BIAS)
	var mark := _in(post, book[post]["sign"]) + Vector2(0, SORT_BIAS)
	b.node = _piece(b.foot, func(n: Piece) -> void:
		_oval(n, Vector2(-4.0 * float(b.side), SORT_BIAS - 1.0), Vector2(20, 5), Color(0.03, 0.03, 0.05, 0.28))
		_put(n, post, Vector2(0, SORT_BIAS))
		_put(n, sign_ + sign_of(b.size), mark)
		_put(n, "bell_%d_%d" % [b.size, b.frame], hang))
	_grow_in(b.node, post, b.foot)
	b.lights = _piece(b.foot + Vector2(0, 0.2), func(n: Piece) -> void:
		var a := 1.0 if b.held else b.lit
		if a > 0.02:
			_put(n, "lit_" + sign_of(b.size), mark - Vector2(PX, PX + 0.2), Color(1, 1, 1, a)))
	b.lights.add_to_group("unlit")
	_solid(b.foot + Vector2(-9.0 if b.side < 0 else -15.0, -8), Vector2(24, 9))
	_block(b.tile)
	bells.append(b)
	_use(b.foot + Vector2(-8.0 * float(b.side), 4), REACH, 62.0, "Ring the bell", func(_i): return b.t > BUSY and open_t < 0.0, func(i): ring(k, i))


func _make_slab() -> void:
	slab = _piece(door_at(), func(n: Piece) -> void: _put(n, "slab_open" if is_open() else "slab", Vector2(0, SORT_BIAS)))
	_use(door_at() + Vector2(0, 10), REACH, 62.0, "Look at the stone", func(_i): return not is_open() and open_t < 0.0, func(_i): _tell(SAYS["slab"]))


func door_at() -> Vector2:
	return (plan["alcove"]["mark"] as Vector2) * 2.0


func _piece(foot: Vector2, draws: Callable) -> Piece:
	var n := Piece.new()
	n.position = foot - Vector2(0, SORT_BIAS)
	n.draws = draws
	world.add_child(n)
	return n


func _use(at: Vector2, radius: float, lift: float, text: String, can: Callable, use: Callable, words := Callable()) -> void:
	if game == null or not ("interactables" in game):
		return
	var it := {"at": at, "radius": radius, "lift": lift, "text": text, "can": can, "use": use}
	if words.is_valid():
		it["words"] = words
	game.interactables.append(it)


func _solid(at: Vector2, size: Vector2) -> void:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	shape.position = at + size * 0.5
	body.add_child(shape)


func _block(tile: Vector2i) -> void:
	if _foes() != null and _foes().nav != null:
		_foes().nav.block(tile)


func _oval(n: CanvasItem, at: Vector2, half: Vector2, col: Color) -> void:
	for y in range(int(-half.y / PX), int(half.y / PX) + 1):
		var w := half.x * sqrt(maxf(0.0, 1.0 - pow(float(y) * PX / half.y, 2.0)))
		n.draw_rect(Rect2(at + Vector2(-w, float(y) * PX).snapped(Vector2(PX, PX)), Vector2(w * 2.0, PX)), col)


## The moor's grass over a piece's foot, as over a tree's or a boulder's (painted_land.gd `feet_for`): it stands in the
## ground, not on it.
func _grow_in(n: Piece, name: String, foot: Vector2) -> void:
	if not PaintedLand.ON or sheet == null:
		return
	var img := sheet.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	var b: Array = book["pieces"][name]["box"]
	var o: Array = book["pieces"][name]["foot"]
	img = img.get_region(Rect2i(b[0], b[1], b[2], b[3]))
	img.convert(Image.FORMAT_RGBA8)
	var f := PaintedLand.feet_for(img, Vector2i(o[0], o[1]), (int(foot.x) * 7 + int(foot.y) * 13) & 0xffff)
	if f.is_empty():
		return
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(f["img"])
	s.centered = false
	s.scale = Vector2(PX, PX)
	s.position = Vector2(-float(f["fx"]), -float(f["fy"])) * PX + Vector2(0, SORT_BIAS)
	n.add_child(s)


# --- The bells' voice --------------------------------------------------------------------------------------------

## A bell struck: its hum, its note and the partials over it, each dying at its own pace, the high ones first. Made once.
static func voice() -> AudioStreamWAV:
	if _voice != null:
		return _voice
	var n := int(RATE * 2.6)
	var data := PackedByteArray()
	data.resize(n * 2)
	# [against the note, how loud, how fast it dies]
	var parts := [[0.5, 0.30, 1.0], [1.0, 0.42, 1.5], [1.19, 0.20, 2.2], [1.5, 0.12, 2.6], [2.0, 0.26, 3.0], [2.67, 0.10, 5.0], [4.02, 0.07, 8.0]]
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for p in parts:
			v += sin(TAU * LOWEST * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]))
		v *= minf(t * 400.0, 1.0) * minf((2.6 - t) * 5.0, 1.0)
		data.encode_s16(i * 2, int(clampf(v * 0.8, -1.0, 1.0) * 32000.0))
	_voice = AudioStreamWAV.new()
	_voice.format = AudioStreamWAV.FORMAT_16_BITS
	_voice.mix_rate = RATE
	_voice.data = data
	return _voice


func _sound(at: Vector2, note: float, loud := 0.0) -> void:
	if not is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.stream = voice()
	p.bus = Settings.bus("Sounds")
	p.pitch_scale = note
	p.volume_db = -9.0 + loud - clampf((_nearest(at) - 160.0) / 700.0, 0.0, 1.0) * 14.0
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _nearest(at: Vector2) -> float:
	var best := INF
	for p in players:
		if is_instance_valid(p):
			best = minf(best, p.global_position.distance_to(at))
	return best


## The echo: a delay on the Sounds bus, in while somebody is in the gorge and fading over a few tiles as they leave.
func _tick_echo(delta: float) -> void:
	var want := 0.0
	for p in players:
		if is_instance_valid(p):
			var t: Vector2 = p.global_position / TILE
			for at: Vector2 in plan["line"]:
				want = maxf(want, clampf((13.0 - t.distance_to(at)) / 5.0, 0.0, 1.0))
	echo = move_toward(echo, want, delta * 0.8)
	var on := echo > 0.0 and ECHO > 0.0
	var k := AudioServer.get_bus_index(Settings.bus("Sounds"))
	if on and _delay == null:
		_delay = AudioEffectDelay.new()
		_delay.dry = 1.0
		_delay.feedback_active = false
		AudioServer.add_bus_effect(k, _delay)
	if _delay == null:
		return
	_delay.tap1_active = on
	_delay.tap2_active = on
	if on:
		_delay.tap1_delay_ms = ECHO_AFTER * 1000.0
		_delay.tap2_delay_ms = minf(ECHO_AFTER * 2000.0, 1400.0)
		_delay.tap1_level_db = linear_to_db(maxf(ECHO * echo, 0.001))
		_delay.tap2_level_db = linear_to_db(maxf(ECHO * ECHO * echo, 0.001))


func _exit_tree() -> void:
	if _delay != null:
		var k := AudioServer.get_bus_index(Settings.bus("Sounds"))
		for e in range(AudioServer.get_bus_effect_count(k) - 1, -1, -1):
			if AudioServer.get_bus_effect(k, e) == _delay:
				AudioServer.remove_bus_effect(k, e)
		_delay = null


# --- The puzzle ------------------------------------------------------------------------------------------------

func _swing(b: Bell, hard := 1.0) -> void:
	b.t = 0.0
	b.hard = hard


## The great bell plays its tune, for anybody who asks. (Once the alcove is open it only rings.)
func play_tune(_i := 0) -> bool:
	if not ok() or tune_t >= 0.0 or open_t >= 0.0:
		return false
	if is_open():
		_swing(great)
		_sound(great.foot, 0.5, 2.0)
		return true
	tune_t = 0.0
	tune_k = 0
	Music.duck(-9.0, NOTE_GAP * float(notes()) + 1.4, "bells")
	if not heard:
		heard = true
		_save()
	return true


func notes() -> int:
	return (plan["tune"] as Array).size()


func _tick_tune(delta: float) -> void:
	if tune_t < 0.0:
		return
	tune_t += delta
	var tune: Array = plan["tune"]
	if tune_k < tune.size():
		if tune_t >= 0.25 + NOTE_GAP * float(tune_k):
			var b: Bell = bells[int(tune[tune_k])]
			tune_k += 1
			_swing(great, 0.8)
			_sound(great.foot, b.note, 1.0)
			b.lit = 1.0
			_swing(b, 0.45)          # (the bell that has this note stirs with it)
	elif tune_t >= 0.25 + NOTE_GAP * float(tune.size()) + 0.5:
		tune_t = -1.0
		_tell(SAYS["tune"])


## Player i rings bell k.
func ring(k: int, _i := 0) -> bool:
	if not ok() or k < 0 or k >= bells.size() or open_t >= 0.0:
		return false
	var b: Bell = bells[k]
	_swing(b)
	_sound(b.foot, b.note)
	b.lit = 1.0
	if is_open() or b.held:
		return true                  # (a bell already rung in its turn only rings)
	if int(plan["tune"][rung.size()]) == k:
		b.held = true
		rung.append(k)
		if rung.size() == notes():
			open_t = 0.0
		return true
	rung.clear()
	for o: Bell in bells:
		o.held = false
	_sound(b.foot, b.note * 0.94, -3.0)      # (a sour second note under it)
	_tell(SAYS["wrong"] if _wake() else SAYS["wrong_quiet"])
	return true


## The last bell rung right: they all answer, then the stone gives.
func _tick_open(delta: float) -> void:
	if open_t < 0.0:
		return
	var was := open_t
	open_t += delta
	if was < 1.0 and open_t >= 1.0:
		Music.duck(-9.0, 3.0, "bells")
		_swing(great)
		_sound(great.foot, 0.5, 2.0)
		for b: Bell in bells:
			_swing(b)
			_sound(b.foot, b.note, -4.0)
	if was < 2.2 and open_t >= 2.2:
		game.find_room(int(plan["alcove"]["veil"]))
		Sfx.play(game, "gate", -6.0, 0.8)
		_tell(SAYS["open"])
		slab.queue_redraw()
		_save()
	if open_t >= 4.0:
		open_t = -1.0
		rung.clear()
		for b: Bell in bells:
			b.held = false


# --- The hounds ------------------------------------------------------------------------------------------------

## They have a group of their own, at the end of the enemies' plan (what every other group is numbered stays as it was).
func _make_hounds() -> void:
	var foes = _foes()
	if foes == null:
		return
	var members: Array = []
	for k in HOUNDS:
		members.append(["hound", false])
	group = foes.plan.size()
	foes.plan.append({"id": group, "pocket": -1, "home": Vector2(plan["sleepers"]) + Vector2(0.5, 0.5), "r": 2.4, "members": members,
		"what": "hounds", "site": "gorge_hounds", "left": true})


## They sleep on until a wrong bell or a blow (`left`: the pack does not look round, pack.gd).
func _tick_hounds() -> void:
	var foes = _foes()
	if foes == null or group < 0:
		return
	var pack = foes.packs.get(group)
	if pack == null or pack.alert:
		return
	for e in pack.living():
		if str(e.life) != "sleep" and e.global_position.distance_to(e.home) < 40.0:
			e._set_life("sleep", 600.0)
		elif str(e.life) == "sleep" and e.life_t < 60.0:
			e.life_t += 500.0        # (it goes on sleeping, and does not lie down again)
			e._life_len += 500.0


## A wrong bell: whoever sleeps here is up, and with hardly anybody left others come running. False: nobody woke.
func _wake() -> bool:
	var foes = _foes()
	if foes == null or group < 0:
		return false
	var pack = foes.packs.get(group)
	if pack == null:
		pack = foes._wake(group)
	var up: Array = pack.living()
	if up.size() < 2 and _come <= 0.0:
		_come = COME_AGAIN
		for k in HOUNDS:
			if up.any(func(e): return int(e.get_meta("member", -1)) == k):
				continue
			var at := _out_of_sight(k)
			if at == Vector2.INF:
				continue
			if foes.fallen.has(group):
				foes.fallen[group].erase(k)
			foes._put(pack, group, k, at)
			pack.members.back().home = pack.home
	if pack.living().is_empty():
		return false
	pack.wake()
	return true


## Ground in or near the gorge that nobody can see, from where a hound can run to it.
func _out_of_sight(salt: int) -> Vector2:
	var foes = _foes()
	var from: Vector2 = bells[0].foot
	var best := INF
	var out := Vector2.INF
	var near = null
	for p in players:
		if is_instance_valid(p) and (near == null or p.global_position.distance_to(foes.packs[group].home) < near.global_position.distance_to(foes.packs[group].home)):
			near = p
	if near != null:
		from = near.global_position
	for at: Vector2 in plan["line"]:
		for i in range(-2, 3):
			var t := Vector2i(floori(at.x) + i, floori(at.y))
			var spot := (Vector2(t) + Vector2(0.5, 0.5)) * TILE
			if not foes.nav.is_free(t) or players.any(func(p): return is_instance_valid(p) and absf(p.global_position.x - spot.x) < 660.0 and absf(p.global_position.y - spot.y) < 400.0):
				continue
			var steps: int = foes.nav.steps(spot, from)
			if steps < 0:
				continue
			var s := absf(float(steps) - 17.0 - 2.0 * float(salt))
			if s < best:
				best = s
				out = spot
	return out


# --- Each tick, and the save ------------------------------------------------------------------------------------

func _tick_bell(b: Bell, delta: float) -> void:
	b.t += delta
	var a := b.hard * exp(-b.t * 1.1) * sin(b.t * 7.5)
	var f := 2
	if absf(a) > 0.55:
		f = 4 if a > 0.0 else 0
	elif absf(a) > 0.14:
		f = 3 if a > 0.0 else 1
	if f != b.frame:
		b.frame = f
		b.node.queue_redraw()


func tick(delta: float) -> void:
	if not ok():
		return
	_come = maxf(_come - delta, 0.0)
	_look -= delta
	if _look <= 0.0:
		_look = 0.1
		_tick_echo(0.1)
		_tick_hounds()
		if not _told and not heard and not is_open() and _nearest(great.foot) < 4.5 * TILE:
			_told = true
			_tell(SAYS["first"])
	_tick_tune(delta)
	_tick_open(delta)
	_tick_bell(great, delta)
	for b: Bell in bells:
		_tick_bell(b, delta)
		var was := b.lit
		b.lit = maxf(b.lit - delta * 1.25, 0.0)
		if was != b.lit or b.held:
			b.lights.queue_redraw()
			great.lights.queue_redraw()


func _tell(text: String) -> void:
	if game != null and "loot" in game and game.loot != null:
		game.loot.say(text, 4.5)


func _save() -> void:
	if game != null and game.has_method("save_now"):
		game.save_now()


func world_data() -> Dictionary:
	return {"gorge": {"heard": heard}} if ok() else {}


func set_world_data(d) -> void:
	if ok() and d is Dictionary and (d as Dictionary).get("gorge") is Dictionary:
		heard = d["gorge"].get("heard") is bool and bool(d["gorge"]["heard"])
		slab.queue_redraw()


## Online: what must be the same on both computers (README, "Playing online"; asked by the Highlands' own `net_state`).
func net_state() -> Array:
	return [heard, rung.duplicate(), tune_t, tune_k, open_t, _come]
