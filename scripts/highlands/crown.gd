extends Node
## Rattlecrown's fight, and the way to it: the Scrapyard gate and the Rusted Warhorn, the Throne Room, the fight's
## four phases, what beating him gives, and what the world save keeps. Version 122: the approved PixelLab dungeon
## and the Game Bible's fight of 8 to 14 December. The painted rooms, their gates, levers and puzzles are yard.gd's
## (this owns it); where the dungeon stands on the land is crown_plan.gd's; Rattlecrown on his feet is
## scripts/foes/rattlecrown.gd; his rings, falling scrap and burst are scripts/foes/crown_fx.gd.
##
## The rules, from the Game Bible:
##   - The Rusted Warhorn is made at the forge from the three elites' pieces. Blown at the Scrapyard gate, it opens
##     it for good. For another fight it is made again.
##   - RATTLECROWN'S DOOR, the gate in the Throne Room's bottom wall, opens when the three levers are pulled
##     (yard.gd). The fight begins when the squad walks in (Darren, 14 December): the gate slams shut behind them.
##   - PHASE 1. He sits. The Elite Scrap Brute sits in a spiked chair, the Elite Pebble Slinger on a crate, the white
##     pack-leader hound sleeps chained to a spike. "Get 'em, boys!": they get up (the hound snaps its chain) and
##     fight as they do anywhere. He stays seated, shouting now and then. All three down: phase 2.
##   - PHASES 2 to 4: he leaps down and fights (rattlecrown.gd). At phase 3 he calls a goblin wave in through the two
##     side doors (four goblins, two slingers and a shaman, the same however many play, each with a little more
##     health for each extra player); once it is cleared he calls one more a little later, only once.
##   - Nobody standing in the room for a few seconds calls the fight off: he sits back down.
##   - Beaten: the gate opens, the horn cracks, and his hoard's bars lift. HIS REWARDS (version 124; Darren, 14
##     December: "No seat, one thread but that can drop off him when he does as the animation lands it on ground",
##     "Whoever picks it up has to take back to forge", "Then it unlocks for everyone at forge"): nobody's spirit
##     gains a seat. The first time he is beaten in a world his gold rings stay where his fall leaves them, as the
##     TWICE THREAD lying on the ground (`twice_out`, `_drop_thread`; never again in that world). The hoard is one lot
##     for the squad as in version 120, the first with ONE active blank stone. Both are carried to the forge and
##     handed in for everybody (loot.gd, "Carried to the forge").
##   - THE SPIKE TRAPS in his floor are quicker (Darren: "so slow there's never a chance of being hit"): a flicker
##     of half a second, then up fast and only briefly. Since version 126 EVERY one fires only under whoever stands
##     on it, after that flicker (Darren, 15 December: "spike traps dont constantly go off only when u stand on them
##     after small delay"); before, the small patches and the row inside the door fired by themselves, column after
##     column (`ROLLING`, now empty; the rolling code is kept for whoever wants a patch to roll again).
##
## Claude's (nobody has confirmed): the spikes' times (their pictures are the art thread's since
## version 124) and their tips flickering as the warning; the fight starts when the first player is two and
## a half tiles inside the door; the elites' pictures grow to the game's elite size as they stand up; the wave's
## second call comes eight seconds after the first is cleared; the lab starts the fight with nobody's horn.

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Voice := preload("res://scripts/voice.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const CrownPlan := preload("res://scripts/highlands/crown_plan.gd")
const Loot := preload("res://scripts/highlands/loot.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const Make := preload("res://scripts/foes/make.gd")
const Foe := preload("res://scripts/foes/foe.gd")
const Hound := preload("res://scripts/foes/hound.gd")
const Rattlecrown := preload("res://scripts/foes/rattlecrown.gd")
const Yard := preload("res://scripts/highlands/yard.gd")
const Fx := preload("res://scripts/foes/crown_fx.gd")
const SpriteOnce := preload("res://scripts/fx/sprite_once.gd")

const UNIT := Art.PIXEL
const TILE := 16.0 * UNIT
const PX := 0.8                    # one of the dungeon picture's pixels, in world units
const SORT_BIAS := 14.0            # as the land's things: players sort by their middle, things by their feet
const REACH := 76.0                # how near the gate you stand to use it (world units)
const SEEN := 12.0 * TILE          # the way in has been found once somebody has come this near its mouth
const WON_TIME := 2.4
const HOARD_REACH := 72.0          # how near his hoard's bars you stand to open it
const HOARD_OUT := 0.3             # what it holds comes out this long after the lid starts up (as the land's chests)
const HOARD_CARD := 1.6            # and the card says what the first one held this long after
const HOARD_TIP := "Rattlecrown is beaten. His hoard stands open, right of the throne."
const ELITES := ["scrap_brute", "slinger", "hound"]
const TIP_W := 200.0               # the tip line is no wider than this: it stays between the corners' bars and the quests
const IN_DEEP := 2.5 * TILE        # the fight begins once somebody is this far inside his door
const SHOUT_EVERY := 7.0           # phase 1: he shouts from the throne this often
const WAVE := ["goblin", "slinger", "goblin", "goblin", "slinger", "goblin", "shaman"]
const WAVE_GAP := 0.45             # seconds between one of the wave coming through a door and the next
const WAVE_AGAIN := 8.0            # the second wave is called this long after the first is cleared
const ROLLING := []                # which of the book's trap patches fire by themselves, column after column: none (version 126, Darren; 2, 3 and 4 before)
const ROLL_STEP := 0.16            # seconds from one column to the next

const HORN_WAIT := 0.9             # the horn sounds this long before the bars go up: whoever lives behind them has heard it
const GATE_NEAR := 84.0            # the bars never come down with somebody this near them (world units)
const GATE_LINE := 10.0            # how far below the gate's foot its doorway ends: who stands beyond it is clear of the bars, and outside
const GATE_WATCH := 900.0          # the Gatehouse is manned once a player who can open the gate is this near it (the screen's corner is 590 off)
const GATE_LATE := 10.0 * TILE     # a friend this near outside is waited for
static var GATE_STAYS := 0.6       # the gateway clear for this long, and they come down
static var GATE_WAITS := 5.0       # ... or this long while a friend is still outside, near
static var RESET_AFTER := 5.0      # nobody standing in the room for this long: the fight is called off
static var SPIKES := 8.0           # what a spike trap does to whoever is on it
static var SPIKE_WARN := 0.5       # it flickers this long before the spikes come up
static var SPIKE_UP := 0.35        # they stay up this long
static var SPIKE_REST := 0.5       # and it cannot be set off again for this long after they go down
static var SPIKE_ROLL := 2.6       # the rolling patches fire this often
static var WAVE_HP := 0.25         # each of the wave has this much more health for each player after the first
static var MEND_TIN := 3
static var MEND_COPPER := 3
static var FIRST_MEMORY := 150
static var FIRST_COINS := 15
static var FIRST_BARS := 4         # of tin, and of copper
static var AGAIN_MEMORY := 40
static var AGAIN_COINS := 6
static var AGAIN_BARS := 2

## What the tip line says as the fight goes on (his own lines are the Bible's), and as each attack begins. Since version
## 136 he speaks them too (scripts/voice.gd: the opening, the war cry, the knee, the fall; "lads" is now the Bible's
## and the voice's "boys"), and his last words come before the hoard's tip, with no victory music (Darren, 17 December).
const SAYS := {
	"open": "\"Hrrm... Pip sent you, did he? After my crown? Heh. That little rat can't have it, and neither can you.\"",
	"call": "\"Get 'em, boys!\" His three champions come first.",
	"foot": "His champions are down. Rattlecrown leaps into the room.",
	"wave": "\"Boys, get in here!\" Nothing hurts him while he shouts.",
	"knee": "\"Enough of this! Where's my crown?\"",
	"fall": "\"No... not my crown... Pip, you little rat...\"",
	"crown": "He wears the crown. Every attack now comes twice.",
}
const TIPS := {
	"spin": "The spin: keep clear, then strike while he is dizzy.",
	"grab": "The grab: step aside from his dive.",
	"pound": "Ground pound: stand in the gaps of each ring.",
}
const TIPS_TWICE := {
	"spin": "The spin, twice as long: strike when he is dizzy.",
	"grab": "The grab, twice: he comes straight back for another.",
	"pound": "Ground pound: the rings come in pairs, and turn.",
}

var game                           # the Highlands scene
var map: LandMap
var world: Node2D                  # the y-sorted layer everything stands in
var players: Array = []
var tools                          # tools.gd: the bags
var loot                           # loot.gd: the purses, and a line for everyone
var foes                           # foes.gd: the way-finding
var folk                           # folk.gd: Pip and the pieces
var plan := {}                     # crown_plan.gd's
var yard: Yard                     # the painted rooms
var book := {}                     # the dungeon's book (art/scrapyard/new/dungeon.json)
var group_of := {}                 # a room's name -> its group in the enemies' plan

var horn := false                  # the squad holds the made Warhorn
var gate_open := false             # the horn has opened the Scrapyard gate in this world: from then on anybody may raise it
var gate_up := false               # its bars are up right now (22 December: it comes down again behind whoever goes through)
var gate_in := -1.0                # seconds until they go up, after the horn (under 0: not waiting)
var gate_clear := 0.0              # seconds nobody has stood in the gateway while they are up
var gate_wall: StaticBody2D        # what no enemy ever crosses, in the gateway: it stops nobody else
var beaten := 0                    # how many times he has been beaten in this world
var found := false                 # somebody has been to the mouth of the way in
var stage := "wait"                # wait, call (his line; the elites get up), elites, leap, fight, won
var stage_t := 0.0
var empty_t := 0.0                 # seconds nobody has stood in the room during a fight
var clock := 0.0
var first_win := false
var hoard := ""                    # what his hoard's chest holds, unopened: "" nothing, "first" (the first kill's), "again"
var shut_in := false               # his door has shut behind the squad (a fight is on)
var card_in := 0.0                 # seconds until the card says what the first hoard held
var twice_out := false             # this world's one Twice thread has dropped (or was given the old way, before version 124)
var thread_in := 0.0               # seconds until it does: his rings are still rolling
var thread_at := Vector2.INF       # ... and where they come to rest (world)
var tip_left := 0.0
var tip_next := ""                 # the tip that follows the one showing, and in how long
var tip_next_in := 0.0

var body: StaticBody2D
var seated: Piece                  # Rattlecrown on his throne
var seat_move := "seat_idle"
var seat_t := 0.0
var shout_in := 0.0
var seats := {}                    # brute, slinger, hound: Piece
var chain: Node2D                  # the hound's chain
var chain_cut := false
var skull: Sprite2D                # the floor skull without its rings (shown while he wears them)
var chest: Sprite2D                # the hoard's chest, open
var bars: Sprite2D                 # the hoard's bars, lifting or up
var bars_mouth: Sprite2D           # the hoard's gate without its bars, laid under them while they are up (version 126)
var bars_t := -1.0                 # seconds since they started up (under 0: not moving)
var bars_up := false
var doors: Array = []              # the two side doors, open (Sprite2D)
var doors_t := 0.0                 # seconds they still stand open
var floor: Fx.Floor                # what the pound's rings are drawn inside
var traps: Array = []              # every spike trap (Trap)
var trap_at := {}                  # tile -> its Trap
var court: Pack                    # the three elites of phase 1, and the wave
var elites: Array = []
var wave: Array = []               # the wave's goblins still to come: [kind, seconds until, which door]
var wave_out: Array = []           # and those who came
var waves := 0                     # how many waves he has called this fight
var again_in := -1.0               # seconds until he calls the second (under 0: not counting)
var boss = null
var last_seen := Vector2.INF       # his feet when he was last on them this fight (his last words keep off him too)


## A spike trap: one tile of the painted floor's holes. Since version 124 its spikes are the art thread's own (Darren
## approved them on 14 December 2026: approved_spike_traps/, one tile's four spikes drawn down, tips, half and up),
## cut by tools/new_art/cut_scrapyard.py into the book's "spikes". The times are still the game's. The tips flicker
## as the warning (Claude's: versions 122 and 123 flickered a red tick of the code's own).
class Trap extends Node2D:
	const RISE := 0.07             # seconds the spikes take to come up, and to go down
	var tile := Vector2i.ZERO
	var state := "down"            # down, warn, rise, up, lower
	var t := 0.0
	var rest := 0.0
	var hit := {}
	var roll := -1.0               # 0 or more: it fires by itself, this long into each round
	var rows: Array = []           # its two pairs of spikes (Spikes): the back holes' and the front holes'

	func go(to: String) -> void:
		state = to
		t = 0.0
		_show()

	func step(delta: float) -> void:
		t += delta
		_show()

	## Which of the four drawn frames shows now: 0 down, 1 tips, 2 half, 3 up.
	func frame() -> int:
		match state:
			"warn":
				return 1 if int(t * 14.0) % 2 == 0 else 0
			"rise":
				return 2 if t < RISE * 0.5 else 3
			"up":
				return 3
			"lower":
				return 2 if t < RISE * 0.5 else 1
		return 0

	func _show() -> void:
		var f := frame()
		for r in rows:
			r.show_frame(f)


## One pair of a trap tile's spikes (the two back holes, or the two front ones): its rows of the tile's frame, standing
## in the world at its holes' own row, so that it is sorted with whoever walks round it: in front of somebody
## standing behind those holes, behind somebody standing before them.
class Spikes extends Node2D:
	var tex: Texture2D
	var cell := Vector2(40, 64)    # one frame of the strip
	var from := 0                  # the frame's rows this pair is: from, up to (not with) `to`
	var to := 64
	var lift := 0.0                # row `from` from this node, in the picture's pixels (under 0: above it)
	var px := 0.8
	var frame := 0

	func show_frame(f: int) -> void:
		if f != frame:
			frame = f
			queue_redraw()

	func _draw() -> void:
		if tex == null:
			return
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(px, px))
		draw_texture_rect_region(tex, Rect2(0.0, lift, cell.x, float(to - from)), Rect2(float(frame) * cell.x, float(from), cell.x, float(to - from)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One frame of a strip standing in the world (Rattlecrown on his throne, an elite on its seat, the hound): drawn as
## Art.draw_strip draws, sorted with whoever walks round it by this node's own place.
class Piece extends Node2D:
	var tex: Texture2D
	var frames := 1
	var frame := 0
	var origin := Vector2.ZERO     # the point of a frame that goes on `anchor`
	var anchor := Vector2.ZERO     # from this node (world units)
	var flip := false
	var px := 0.8
	var breathe := 0.0             # over 0: the top of the picture sinks a pixel every this many seconds
	var clock := 0.0

	func show_frame(f: int) -> void:
		if f != frame:
			frame = f
			queue_redraw()

	func _process(delta: float) -> void:
		if breathe > 0.0 and visible:
			var was := int(clock / breathe)
			clock += delta
			if int(clock / breathe) != was:
				queue_redraw()

	func _draw() -> void:
		if tex == null:
			return
		if breathe <= 0.0 or frame != 0 or int(clock / breathe) % 2 == 0:
			Art.draw_strip(self, tex, frames, frame, anchor, origin, flip, Color.WHITE, px)
			return
		# Breathing out: everything above the lap a pixel lower, the legs still.
		var fw := float(tex.get_width()) / float(maxi(frames, 1))
		var high := float(tex.get_height())
		var lap := floorf(high * 0.62)
		draw_set_transform(anchor, 0.0, Vector2(px, px))
		draw_texture_rect_region(tex, Rect2(-origin + Vector2(0, 1), Vector2(fw, lap - 1.0)), Rect2(float(frame) * fw, 0.0, fw, lap - 1.0))
		draw_texture_rect_region(tex, Rect2(-origin + Vector2(0, lap), Vector2(fw, high - lap)), Rect2(float(frame) * fw, lap, fw, high - lap))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ready() -> void:
	body = StaticBody2D.new()
	body.collision_layer = 4       # as the land's rock (land_view.gd)
	body.collision_mask = 0
	add_child(body)


func ok() -> bool:
	return bool(plan.get("ok", false))


## A place of the dungeon's picture (its pixels) in the world.
func at(px: Vector2) -> Vector2:
	return CrownPlan.world_at(plan, px)


func _v(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


## The foot of the Scrapyard gate (world units).
func gate_feet() -> Vector2:
	return yard.gate_feet("main") if yard != null else (plan["gate_foot"] as Vector2) * UNIT


## His own door's foot, in the Throne Room's bottom wall.
func inner_feet() -> Vector2:
	return yard.gate_feet("throne")


## Where the lab stands the squad to start the fight: well inside his door.
func blow_spot() -> Vector2:
	return inner_feet() + Vector2(0, -5.0 * TILE)


func hoard_feet() -> Vector2:
	return at(_v(book["throne"]["hoard"]))


func yard_rect() -> Rect2:
	var r: Rect2i = plan["yard"]
	return Rect2(Vector2(r.position) * TILE, Vector2(r.size) * TILE)


func room_rect() -> Rect2:
	var r: Rect2i = plan["room"]
	return Rect2(Vector2(r.position) * TILE, Vector2(r.size) * TILE)


## The ground in front of the gate, where the way in meets the land.
func mouth() -> Vector2:
	return (Vector2(plan["meet"]) + Vector2(0.5, 0.5)) * TILE


func side_word() -> String:
	return str(plan.get("compass", "east"))


# --- Setting it up -------------------------------------------------------------------------------

func setup(plan_: Dictionary) -> void:
	plan = plan_
	if not ok():
		return
	book = CrownPlan.book()
	if foes != null:
		for gi in foes.plan.size():
			if (foes.plan[gi] as Dictionary).has("room"):
				group_of[str(foes.plan[gi]["room"])] = gi
	yard = Yard.new()
	add_child(yard)
	yard.setup(self, plan)
	var its: Array = game.interactables if game != null and "interactables" in game else []
	its.append({"at": gate_feet() + Vector2(0, 22), "radius": REACH, "lift": 112.0, "text": "The Scrapyard gate",
		"words": func(_i): return gate_words(), "can": func(_i): return not gate_up and gate_in < 0.0, "use": func(i): use_gate(i)})
	its.append({"at": inner_feet() + Vector2(0, 22), "radius": REACH, "lift": 112.0, "text": "Rattlecrown's door",
		"words": func(_i): return "Blow the Rusted Warhorn" if horn else "Rattlecrown's door: only the Rusted Warhorn opens it",
		"can": func(_i): return emptied, "use": func(_i): _call_him()})
	_stand_gate_wall()
	var th: Dictionary = book["throne"]
	var rc: Dictionary = Art.json(Rattlecrown.RC_BOOK)
	# Rattlecrown on his throne: his seated frames go with their corner on the book's `seat`, lit as the art lit him.
	seated = Piece.new()
	var seat := _v(th["seat"])
	seated.position = at(seat + Vector2(98, 150)) - Vector2(0, SORT_BIAS)
	seated.anchor = at(seat) - seated.position
	var light: Array = th.get("seat_light", [1, 1, 1])
	seated.modulate = Color(float(light[0]), float(light[1]), float(light[2]))
	seated.add_to_group("unlit")
	world.add_child(seated)
	_seat_play("seat_idle")
	# The three elites' seats.
	var st: Dictionary = book["seats"]
	for name in ["brute", "slinger"]:
		var s: Dictionary = st[name]
		var p := Piece.new()
		var foot := _v(s["at"]) + _v(s["feet"])
		p.tex = Art.texture(str(s["file"]))
		p.frames = int(s["frames"])
		p.origin = _v(s["feet"])
		p.position = at(foot) - Vector2(0, SORT_BIAS)
		p.anchor = Vector2(0, SORT_BIAS)
		p.breathe = float(s.get("breathe", 400)) / 1000.0
		p.add_to_group("unlit")
		world.add_child(p)
		seats[name] = p
	var h: Dictionary = st["hound"]
	var hb: Dictionary = Art.json("foes/enemies.json").get("enemies", {}).get("hound_elite", {})
	var hp := Piece.new()
	var hfoot := _v(h["at"]) + _v(h["feet"])
	hp.origin = _v(hb.get("origin_feet", [42, 75]))
	hp.position = at(hfoot) - Vector2(0, SORT_BIAS)
	hp.anchor = Vector2(0, SORT_BIAS)
	hp.flip = true
	hp.add_to_group("unlit")
	world.add_child(hp)
	seats["hound"] = hp
	chain = Node2D.new()
	chain.position = at(_v(h["foot"])) - Vector2(0, SORT_BIAS + 2.0)
	chain.add_to_group("unlit")
	world.add_child(chain)
	chain.draw.connect(_draw_chain)
	# The floor skull without its rings, the hoard's chest open, its bars lifting, the side doors open: each laid
	# over the painted floor when it is so.
	skull = _flat(th["skull_bare"])
	chest = _flat(th["chest_open"])
	# (Version 126, Darren: "hoard chest gate doesnt open when hes been beat". The shut bars are painted into the floor
	# picture and the lifting frames are clear between the bars, so over the floor alone they never looked open: the
	# gate's mouth without bars goes under them first. `tools/new_art/cut_scrapyard.py` `hoard_mouth`.)
	bars_mouth = _flat(th["bars_mouth"]) if th.has("bars_mouth") else null
	bars = _flat(th["bars_open"])
	doors = [_flat(th["door_left"]), _flat(th["door_right"])]
	its.append({"at": hoard_feet() + Vector2(0, 10), "radius": HOARD_REACH, "lift": 104.0, "text": "Open Rattlecrown's hoard",
		"can": func(_i): return hoard != "" and not fighting(), "use": func(i): open_hoard(i)})
	# What the pound's rings are drawn inside: the room's floor, without what stands on it.
	var room: Array = book["rooms"]["room"]
	var whole := Rect2(float(room[0]) * 40.0, float(room[1]) * 40.0, float(room[2]) * 40.0, float(room[3]) * 40.0)
	var holes: Array = []
	for b: Rect2 in yard.blocks:
		if b.intersects(whole):
			holes.append(b)
	floor = Fx.Floor.new()
	for r: Rect2 in Fx.Floor.cut(whole, holes):
		floor.rects.append(Rect2(at(r.position), r.size * PX))
	world.add_child(floor)
	# The spike traps.
	var patches: Array = book.get("traps", [])
	for k in patches.size():
		var patch: Array = patches[k]
		for ty in range(int(patch[1]), int(patch[1]) + int(patch[3])):
			for tx in range(int(patch[0]), int(patch[0]) + int(patch[2])):
				var tr := Trap.new()
				tr.tile = (plan["corner"] as Vector2i) + Vector2i(tx, ty)
				tr.position = Vector2(tr.tile) * TILE
				tr.add_to_group("unlit")          # (like the painted floor they rise out of: never dimmed by the light)
				if ROLLING.has(k):
					tr.roll = float(tx - int(patch[0])) * ROLL_STEP + float(k) * 0.4
				world.add_child(tr)
				_stand_spikes(tr)
				traps.append(tr)
				trap_at[tr.tile] = tr
	if game != null and "ui" in game and game.ui != null:
		game.ui.hint_w = TIP_W
	_show(true)


## A picture laid over the painted floor, hidden until it is so: `info` is {file, x, y}.
func _flat(info: Dictionary) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.texture(str(info["file"]))
	s.centered = false
	s.scale = Vector2(PX, PX)
	s.position = at(Vector2(float(info["x"]), float(info["y"])))
	s.z_index = -8
	s.visible = false
	s.add_to_group("unlit")
	world.add_child(s)
	return s


func _seat_play(move: String) -> void:
	var s: Dictionary = Art.json(Rattlecrown.RC_BOOK).get("strips", {}).get(move, {})
	if s.is_empty():
		return
	seat_move = move
	seat_t = 0.0
	seated.tex = Art.texture(str(s["file"]))
	seated.frames = int(s["frames"])
	seated.origin = _v(s["origin"])
	seated.frame = -1
	seated.show_frame(0)


## The seated strip's frame now; true once a strip that does not loop has ended.
func _seat_step(delta: float) -> bool:
	var s: Dictionary = Art.json(Rattlecrown.RC_BOOK).get("strips", {}).get(seat_move, {})
	if s.is_empty():
		return true
	seat_t += delta
	var ms: Array = s.get("ms", [])
	var total := 0.0
	for m in ms:
		total += float(m)
	var loops := seat_move == "seat_idle"
	seated.show_frame(Art.frame_at(ms, seat_t, loops))
	return not loops and seat_t * 1000.0 >= total


## The hound's chain: from its ring, along the floor, up to the collar; a stub once it has snapped.
func _draw_chain() -> void:
	var h: Dictionary = book["seats"]["hound"]
	var hound: Piece = seats.get("hound")
	if hound == null or (not hound.visible and not chain_cut):
		return
	var ring := _v(h["ring"])
	var foot := _v(h["foot"])
	var pts: Array = [ring, foot]
	if chain_cut:
		pts = [ring, ring + (foot - ring) * 0.7]
	else:
		var c: Array = h["collar"]["sleep"]
		if hound.has_meta("waking"):
			var w: Array = h["collar"]["wake"]
			c = w[clampi(hound.frame, 0, w.size() - 1)]
		var corner := _v(h["at"])
		pts.append(Vector2(corner.x + float(h["canvas"]) - 1.0 - float(c[0]), corner.y + float(c[1])))
	var base := _v(h["foot"])
	chain.draw_set_transform(Vector2(0, SORT_BIAS + 2.0), 0.0, Vector2(PX, PX))
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1] - base
		var b: Vector2 = pts[i] - base
		var n := maxi(int(a.distance_to(b) / 5.0), 1)
		for k in n + 1:
			var p := a.lerp(b, float(k) / float(n)).floor()
			chain.draw_rect(Rect2(p.x - 1.0, p.y - 1.0, 3.0, 3.0), Color("#2a2420"))
			chain.draw_rect(Rect2(p.x, p.y - 1.0, 1.0, 1.0) if k % 2 == 0 else Rect2(p.x - 1.0, p.y, 1.0, 1.0), Color("#8a8478"))
	chain.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A seat as it stands: 0 seated, up to 1 standing (the elites' pictures grow to the game's elite size on the way).
func _seat_look(name: String, k: float) -> void:
	var p: Piece = seats[name]
	if name == "hound":
		var hb: Dictionary = Art.json("foes/enemies.json").get("enemies", {}).get("hound_elite", {})
		var strip: Dictionary = hb.get("strips", {}).get("wake_s" if k > 0.0 else "sleep_s", {})
		p.tex = Art.texture(str(strip.get("file", "")))
		p.frames = int(strip.get("frames", 1))
		if k > 0.0:
			p.set_meta("waking", true)
			p.show_frame(mini(int(k * float(p.frames)), p.frames - 1))
		else:
			p.remove_meta("waking")
			p.show_frame(int(clock * float(strip.get("fps", 5.5))) % maxi(p.frames, 1))
		p.queue_redraw()
		chain.queue_redraw()
		return
	var big: float = {"brute": 1.5 / 1.26, "slinger": 1.5 / 1.043}[name]
	p.show_frame(mini(int(k * float(p.frames)), p.frames - 1))
	p.px = PX * lerpf(1.0, big, k)
	p.anchor = Vector2(0, SORT_BIAS + _seat_out(name) * PX * k)
	p.queue_redraw()


## Everything as the state has it, at once.
func _show(at_once := false) -> void:
	if not ok() or yard == null:
		return
	yard.set_gate("main", gate_up, at_once, false)
	var door_open: bool = (yard.all_pulled() or lab_door) and not shut_in and not emptied
	yard.set_gate("throne", door_open, at_once, false)
	var home: bool = stage == "wait" and (beaten == 0 or horn)
	seated.visible = home or stage in ["call", "elites", "leap"]
	for name in seats:
		(seats[name] as Piece).visible = home or stage == "call"
		if home:
			_seat_look(name, 0.0)
	if home:
		chain_cut = false
	chain.queue_redraw()
	skull.visible = boss != null and is_instance_valid(boss) and bool(boss.skull_bare)
	bars_up = (beaten > 0 or hoard != "") and not shut_in
	bars.visible = bars_up
	if bars_mouth != null:
		bars_mouth.visible = bars_up
	if at_once or not bars_up:
		bars_t = -1.0
		bars.texture = Art.texture(str(book["throne"]["bars_open"]["file"]))
	chest.visible = beaten > 0 and hoard == "" and not horn and not shut_in


## Can the horn be made right now? (Somebody carries all three pieces, and there is no horn yet.)
func can_mend() -> bool:
	return ok() and not horn and folk != null and folk.pieces() >= 3


## How many of a bar the whole squad carries.
func squad(item: String) -> int:
	var n := 0
	if tools != null:
		for i in players.size():
			n += int(tools.bag_of(i).count(item))
	return n


## Player i makes the horn at the forge: the three pieces (one of the squad carries all three), joined with the squad's
## bars (their own first). Every player's pieces go into it. "" if it was made; otherwise why not.
func mend(i: int) -> String:
	if horn:
		return "The squad has the horn already."
	if not can_mend():
		return "It wants all three pieces. %s %d." % ["You have" if players.size() < 2 else "The most any of you has is", folk.pieces() if folk != null else 0]
	if squad("tin_bar") < int(MEND_TIN) or squad("copper_bar") < int(MEND_COPPER):
		return "The bronze wants %d tin bars and %d copper bars. %s %d and %d." % [int(MEND_TIN), int(MEND_COPPER),
			"You have" if players.size() < 2 else "The squad has", squad("tin_bar"), squad("copper_bar")]
	var order: Array = [i]
	for k in players.size():
		if k != i:
			order.append(k)
	for pair in [["tin_bar", int(MEND_TIN)], ["copper_bar", int(MEND_COPPER)]]:
		var need := int(pair[1])
		for k in order:
			var bag = tools.bag_of(k)
			var n := mini(int(bag.count(str(pair[0]))), need)
			if n > 0:
				bag.take(str(pair[0]), n)
				need -= n
	# The pieces are in the horn now: everybody's.
	for k in players.size():
		for name in Loot.KEPT:
			tools.bag_of(k).take(str(name), tools.bag_of(k).count(str(name)))
	horn = true
	_show()
	loot.say("Quest done: Make the Horn")
	Sfx.play(game, "anvil", -8.0, 1.1)
	Sfx.play(game, "pickup", -9.0, 0.9)
	if game != null:
		game.save_now()
	return ""


## The world's one Twice thread comes to lie at (or near) `where`: his rings, for whoever picks them up.
func _drop_thread(where: Vector2) -> void:
	thread_in = 0.0
	if twice_out or loot == null or loot.drops == null:
		return
	twice_out = true
	loot.drops.drop(Loot.THREAD, 1, where, false, where)
	loot.say("His rings lie where they fell")
	Sfx.play(game, "pickup", -10.0, 0.7)
	keep()


## What the card says when the first hoard is opened. (Stand-in words: the story is Darren's to write.)
func won_text() -> String:
	return "One Blank stone lies in front of the hoard. Carry it to the forge and hand it in: it upgrades this world's forge, and every player may then choose a new rune for their weapon here.\n\nHis gold rings were never a crown: they are a thread of the old forge, Twice. Carry them to the forge too: with them, everyone in this world can thread Twice.\n\nThe Rusted Warhorn cracked as he fell. For another fight, take its three pieces from the elites again and bring them to the forge."


func _near(at: Vector2, far: float) -> bool:
	for p in players:
		if is_instance_valid(p) and p.global_position.distance_to(at) < far:
			return true
	return false


# --- The rooms' rules (yard.gd asks) -----------------------------------------------------------

## Is every one of a group of the enemies' plan down? (Or has it made peace: goblin_split.gd.)
func beaten_all(g: int) -> bool:
	if foes == null or g < 0 or g >= foes.plan.size() or str(foes.plan[g].get("side", "")) == "trade":
		return true
	return (foes.fallen.get(g, {}) as Dictionary).size() >= (foes.plan[g]["members"] as Array).size()


## The world remembers what has just changed (a gate opened, a lever pulled, the crate broken).
func keep() -> void:
	if game != null and game.has_method("save_now"):
		game.save_now()


## A lever was pulled: with the third, his door opens.
func on_lever() -> void:
	_show()
	keep()


func gate_words() -> String:
	if gate_open:
		return "Raise the Scrapyard gate"
	return "Blow the Rusted Warhorn" if horn else "The Scrapyard gate: only the Rusted Warhorn opens it"


## What no enemy crosses (Darren, 22 December: "door shuts behind them so enemies don't come out"): a body in the
## gateway on the enemies' own layer, which players and shots do not touch. It stands there whether the bars are up or
## down, so nothing of the Scrapyard's comes out and nothing of the moor's comes in.
func _stand_gate_wall() -> void:
	gate_wall = StaticBody2D.new()
	gate_wall.collision_layer = 2
	gate_wall.collision_mask = 0
	var block: Array = book["gates"]["main"]["block"]
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(float(block[2]) - float(block[0]), float(block[3]) - float(block[1])) * PX      # (the bars' own ground, so they reach whoever stands in the doorway)
	shape.shape = box
	shape.position = at(Vector2(float(block[0]) + float(block[2]), float(block[1]) + float(block[3])) * 0.5)
	gate_wall.add_child(shape)
	add_child(gate_wall)
	if foes != null:
		foes.within = foes.yard
		foes.within.end.y = gate_feet().y + GATE_LINE


## Has somebody hit the Gatehouse from outside, with nobody in there for it to fight? (The Overseer, 23 December: a bow or
## a staff could shoot them from in front of the open gate, and they never come out.) The bars come down on it at once,
## and stop the shots, and whoever was hit is whole again behind them: raising it for one shot after another wears nobody
## down. Never on anybody in the doorway.
func _shot_at() -> bool:
	var pack = foes.packs.get(int(group_of.get("gatehouse", -1))) if foes != null else null
	if pack == null or not pack.poked:
		return false
	pack.poked = false
	if not gate_up or players.any(func(p): return is_instance_valid(p) and foes.within.has_point(p.global_position)):
		return false
	for e in pack.living():
		e.hp = e.max_hp
		e.threat.wipe()
	return true


## The bars come down behind whoever went through, and never on anybody: once nobody has stood in the gateway for
## GATE_STAYS seconds (GATE_WAITS while a friend is still on their way to it). From then on "Raise the Scrapyard gate"
## opens it from either side, without the horn: whoever fell and comes back, a friend who joins late and a world loaded
## with somebody inside all get through.
func _tick_gate(delta: float) -> void:
	if peace():
		# (They have made peace: the bars stay up, and whoever comes sees them in there.)
		if foes != null:
			foes.gate_watch = _near(gate_feet(), GATE_WATCH)
		if not gate_up:
			gate_open = true
			_raise()
		return
	if foes != null:
		foes.gate_watch = not gate_up and (horn or gate_open) and _near(gate_feet(), GATE_WATCH)
	if gate_in >= 0.0:
		gate_in -= delta
		if gate_in < 0.0:
			_raise()
		return
	var shot := _shot_at()             # (asked with the bars down too: a blow from before they fell is forgotten)
	if not gate_up:
		return
	if shot:
		gate_up = false
		_show()
		return
	if _near(gate_feet(), GATE_NEAR):
		gate_clear = 0.0
		return
	gate_clear += delta
	var late := false
	var foot := gate_feet()
	for p in players:
		if is_instance_valid(p) and not p.is_down and p.global_position.y > foot.y and p.global_position.distance_to(foot) < GATE_LATE:
			late = true
	if gate_clear >= (float(GATE_WAITS) if late else float(GATE_STAYS)):
		gate_up = false
		_show()


func _raise() -> void:
	gate_in = -1.0
	gate_clear = 0.0
	gate_up = true
	_show()


## Somebody uses the gate: with the horn, it opens; once it has, anybody raises it again.
func use_gate(_i: int) -> bool:
	if gate_up or gate_in >= 0.0 or not ok():
		return false
	if gate_open:
		_raise()
		return true
	if not horn:
		# (The prompt over the gate already says what it wants: no second line on top of it.)
		Sfx.play(game, "click", -8.0, 0.6)
		return false
	gate_open = true
	gate_in = HORN_WAIT
	_blare()
	loot.say("The Scrapyard gate is open")
	keep()
	return true


## Have the Scrapyard's own made peace with everybody (goblin_split.gd)?
func peace() -> bool:
	return game != null and "split" in game and game.split != null and game.split.on


## His door shuts for good once nothing of his is left in there: the hoard is empty, his rings are picked up, and nobody is inside.
func _tick_door() -> void:
	if emptied or not peace() or not stage in ["wait", "won"] or beaten == 0 or hoard != "" or horn or thread_in > 0.0 or standing_in_room() > 0 \
			or loot == null or loot.thread_about() == "ground":
		return
	emptied = true
	lab_door = false
	_show()
	keep()


## The horn is blown at his door: he is back on his throne, and it opens.
func _call_him() -> void:
	if not horn:
		Sfx.play(game, "click", -8.0, 0.6)
		return
	emptied = false
	_blare()
	_show()
	keep()


## The horn's voice: a stand-in made of the game's own sounds, until it has one.
func _blare() -> void:
	Sfx.play(game, "warn", -4.0, 0.35)
	Sfx.play(game, "rumble", -14.0, 1.3)


# --- The fight --------------------------------------------------------------------------------

const OPEN_TIME := 8.8             # his opening line is spoken this long before he calls his champions (3.4 before version 136: where "Get 'em, boys!" begins in the voiced line)
const GET_UP := 0.9                # they take this long to stand (the art's nine frames)
const SEAT_OUT := {"brute": 28.0}  # how far a champion steps clear of its seat as it stands, where the book's `forward` says less (the picture's pixels: the brute's chair is solid)
## His champion brute's blows and bash, against a land elite brute's (version 130, the test bot's boss simulator: in
## version 128 it did 37% of all the damage of the fight and no fair run got past phase 1).
static var CHAMPION_HIT := 0.65
const SEAT_KIND := {"brute": "scrap_brute", "slinger": "slinger", "hound": "hound"}
const BARS_STEP := 0.09            # seconds a frame of the hoard's bars lifting

var emptied := false               # beaten, and nothing of his left in there: his door is shut until a new horn is blown at it (goblin_split.gd)
var lab_door := false              # the lab started a fight with the levers unpulled: his door stands open afterwards (this visit only)
var called_out := false            # phase 1: "Get 'em, boys!" has been shouted
var landed := false                # the leap has landed
var again_asked := false           # the wave's second call has been asked of him


func fighting() -> bool:
	return stage in ["call", "elites", "leap", "fight"]


## 0 no fight, 1 he watches from the throne, then his own phases 2 to 4.
func phase() -> int:
	match stage:
		"call", "elites", "leap":
			return 1
		"fight":
			return int(boss.stage) if boss != null and is_instance_valid(boss) else 2
	return 0


func _living() -> int:
	var n := 0
	for p in players:
		if is_instance_valid(p):
			n += 1
	return maxi(n, 1)


## Is somebody on their feet well inside his door?
func _deep_in() -> bool:
	var r := room_rect()
	var line := inner_feet().y - IN_DEEP
	for p in players:
		if is_instance_valid(p) and not p.is_down and r.has_point(p.global_position) and p.global_position.y < line:
			return true
	return false


## Whoever is on their feet in his doorway, or just outside it, is brought in before it shuts: nobody is left on
## the wrong side of the gate, or under it. (Claude's: within nine tiles of the door.)
func _bring_in() -> void:
	var r := room_rect()
	var door := inner_feet()
	var k := 0
	for p in players:
		if not is_instance_valid(p) or p.is_down:
			continue
		if r.grow(-4.0).has_point(p.global_position) and p.global_position.y < door.y - 44.0:
			continue
		if p.global_position.distance_to(door) > 9.0 * TILE:
			continue
		p.global_position = door + Vector2((float(k % 2) * 2.0 - 1.0) * 22.0 * float(1 + k / 2), -64.0)
		p.reset_physics_interpolation()
		k += 1


## The fight begins: his door shuts behind the squad, he says his piece, then calls his champions. Since version 122
## it begins by itself when the squad walks in (tick); the lab calls this too. False if it cannot (one is on).
func start() -> bool:
	if stage != "wait" or not ok():
		return false
	if not yard.all_pulled():
		lab_door = true
	emptied = false
	stage = "call"
	stage_t = 0.0
	empty_t = 0.0
	called_out = false
	landed = false
	again_asked = false
	waves = 0
	again_in = -1.0
	wave = []
	wave_out = []
	elites = []
	chain_cut = false
	shut_in = true
	_bring_in()
	_seat_place(0.0)
	_seat_play("seat_idle")
	for name in seats:
		_seat_look(name, 0.0)
	_show()
	last_seen = Vector2.INF
	_aside(true)
	_tip(SAYS["open"])
	Voice.say(game, "rattlecrown_opening")
	return true


## How long his last words take (version 136): the hoard's tip comes after them.
static func fall_time() -> float:
	return maxf(Voice.length("rattlecrown_defeat"), 3.0)


## His words, and the tips, stand at the side of the screen while he fights, whichever side he is not under, until the
## last of them is said (Darren, 22 December: they covered him in the top middle).
func _aside(on: bool) -> void:
	if game == null or not ("ui" in game) or game.ui == null:
		return
	game.ui.hint_aside = on
	game.ui.hint_clear = _his_box if on else Callable()


## What he takes up of the world as he is drawn: on his throne, on his feet, or lying where he fell.
func _his_box() -> Rect2:
	var feet := at(_v(book["throne"]["seat"]))
	if boss != null and is_instance_valid(boss):
		last_seen = boss.global_position + boss._feet()
		feet = last_seen
	elif last_seen != Vector2.INF:
		feet = last_seen
	return Rect2(feet - Vector2(76, 132), Vector2(152, 146))


func _tip(words: String) -> void:
	tip_next = ""
	tip_next_in = 0.0
	if words == HOARD_TIP or (words == "" and not fighting()):
		_aside(false)
	if game != null and "ui" in game and game.ui != null:
		game.ui.hint = words


## Where he sits, `down` of the picture's pixels lower (the leap).
func _seat_place(down: float) -> void:
	var seat := _v(book["throne"]["seat"])
	seated.position = at(seat + Vector2(98, 150.0 + down)) - Vector2(0, SORT_BIAS)
	seated.anchor = at(seat + Vector2(0, down)) - seated.position
	seated.queue_redraw()


func _seat_out(name: String) -> float:
	return maxf(float((book["seats"][name] as Dictionary).get("forward", 0)), float(SEAT_OUT.get(name, 0.0)))


## Where a champion stands once it is up (world units).
func _seat_foot(name: String) -> Vector2:
	var s: Dictionary = book["seats"][name]
	if name == "hound":
		return at(_v(s["at"]) + _v(s["feet"]))
	return at(_v(s["at"]) + _v(s["feet"]) + Vector2(0, _seat_out(name)))


func _court() -> Pack:
	if court == null:
		court = Pack.new()
		court.id = -1
		court.nav = foes.nav if foes != null else null
		court.home = room_rect().get_center()
		court.reach = room_rect().size.x * 0.5
		court.howls = int(Hound.HOWL_MOST) - 1      # the white hound howls only once in here
	court.alert = true
	return court


## The three champions are on their feet: the real ones stand where their pictures stood.
func _send_elites() -> void:
	var pack := _court()
	elites = []
	for name in ["brute", "slinger", "hound"]:
		(seats[name] as Piece).visible = false
		var e = Make.make(str(SEAT_KIND[name]), true)
		if e == null:
			continue
		var spot := _seat_foot(name)
		e.pack = pack
		e.nav = pack.nav
		e.summoned = true          # his own: they leave no loot, and no piece of the horn
		e.for_boss = true
		if name == "brute":
			e.hit_share = CHAMPION_HIT
		e.home = spot
		e.position = spot
		e.facing = Vector2.DOWN
		world.add_child(e)
		e.global_position = spot - e._feet()
		e.reset_physics_interpolation()
		pack.members.append(e)
		elites.append(e)
	chain_cut = true
	chain.queue_redraw()


## Whatever is left of his court runs: what answered the hound's howl, a wave's last goblins.
func _scatter() -> void:
	if court == null:
		return
	for e in court.members:
		if is_instance_valid(e) and not e.dead:
			Foe.play_shot(e, "pebble_puff", e.global_position)
			e.queue_free()
	court.members.clear()


func _shake(much: float) -> void:
	for p in players:
		if is_instance_valid(p) and p.rig != null:
			p.rig.add_shake(much)
			break


## A strip of his book played once on the floor (the dust of his landing).
func _once(name: String, where: Vector2) -> void:
	var s: Dictionary = Art.json(Rattlecrown.RC_BOOK).get("strips", {}).get(name, {})
	if s.is_empty():
		return
	var total := 0.0
	for m in s.get("ms", []):
		total += float(m)
	var fx := SpriteOnce.new()
	fx.texture = Art.texture(str(s["file"]))
	fx.frames = int(s["frames"])
	fx.ms = s.get("ms", [])
	fx.fps = float(fx.frames) / maxf(total / 1000.0, 0.05)
	fx.origin = _v(s["origin"])
	fx.size = PX / Art.PIXEL
	fx.add_to_group("unlit")
	world.add_child(fx)
	fx.global_position = where
	fx.z_index = 0


## He has landed: Rattlecrown himself stands where the leap's last frame stood.
func _stand_boss() -> void:
	seated.visible = false
	boss = Rattlecrown.new()
	boss.add_to_group("unlit")           # the boss is never dimmed by the light (version 68)
	boss.team = _living()
	boss.nav = foes.nav if foes != null else null
	boss.room = room_rect()
	boss.floor = floor
	var th: Dictionary = book["throne"]
	var land := at(_v(th["land"]))
	boss.skull_at = at(_v(th["seat"]) - _v(Art.json(Rattlecrown.RC_BOOK).get("throne_seat", [59, 105])) + Vector2(224, 343))
	boss.home = land
	boss.position = land
	boss.facing = Vector2.DOWN
	boss.show_bar = false          # his health is the bar at the top of the screen
	world.add_child(boss)
	boss.global_position = land - boss._feet()
	boss.reset_physics_interpolation()
	boss.attack_started.connect(_on_attack)
	boss.crown_put_on.connect(_on_crown)
	boss.called.connect(_on_called)
	boss.kneeling.connect(func():
		_tip(SAYS["knee"])
		Voice.say(game, "rattlecrown_phase4"))
	boss.skull_changed.connect(_on_skull)
	boss.died.connect(_on_boss_died)
	if game != null and "ui" in game and game.ui != null:
		game.ui.boss = boss
		game.ui.boss_shown = 1.0


func _on_attack(kind: String, twice: bool) -> void:
	_tip(str((TIPS_TWICE if twice else TIPS).get(kind, "")))


func _on_crown() -> void:
	_tip(SAYS["crown"])
	Sfx.play(game, "forged", -10.0, 0.7)


func _on_skull(bare: bool) -> void:
	skull.visible = bare


## "Boys, get in here!": the wave comes in through the two side doors, one after another.
func _on_called() -> void:
	waves += 1
	again_asked = false
	for k in WAVE.size():
		wave.append([str(WAVE[k]), 0.7 + float(k) * WAVE_GAP, k % 2])
	doors_t = 0.7 + float(WAVE.size()) * WAVE_GAP + 0.8
	for d: Sprite2D in doors:
		d.visible = true
	Sfx.play(game, "gate", -9.0, 1.2)
	_tip(SAYS["wave"])
	Voice.say(game, "rattlecrown_warcry")


func _send_wave(kind: String, door: int) -> void:
	var e = Make.make(kind, false)
	if e == null:
		return
	var pack := _court()
	var spots: Array = book["throne"]["doors"]
	var from := at(_v(spots[clampi(door, 0, spots.size() - 1)]) + Vector2(0, 26))
	e.pack = pack
	e.nav = pack.nav
	e.summoned = true              # called in: they leave no loot
	e.for_boss = true              # (and have the health his fight was made with: foe.gd CALLED_HP)
	e.home = room_rect().get_center()
	e.position = from
	e.facing = Vector2.DOWN
	world.add_child(e)
	var more := float(_living() - 1) * float(WAVE_HP)
	if more > 0.0:
		e.max_hp *= 1.0 + more
		e.hp = e.max_hp
	pack.members.append(e)
	wave_out.append(e)
	Foe.play_shot(e, "pebble_puff", from)


func _on_boss_died(e) -> void:
	if foes != null:
		foes.credit(e)      # (the killing blow's kill runes; Kill Rush)
	# The first time in a world, his rings stay where his fall leaves them: the Twice thread (version 124).
	if not twice_out and e != null and e.has_method("rings_at"):
		thread_at = e.rings_at()
		thread_in = maxf(float(e.rings_after()), 0.05)
	_won()


## He is beaten: his door opens, the bars of his hoard go up, and the world remembers.
func _won() -> void:
	first_win = beaten == 0
	beaten += 1
	horn = false                   # the horn cracks again: another fight wants the three pieces again
	# (A first hoard that was never opened is still the first one.)
	hoard = "first" if first_win or hoard == "first" else "again"
	stage = "won"
	stage_t = 0.0
	boss = null
	wave = []
	_scatter()
	_clear_shots()
	if game != null and "ui" in game and game.ui != null:
		game.ui.boss = null
	var was_up := bars_up
	shut_in = false
	_show()
	if not was_up:
		bars_t = 0.0
		bars.texture = Art.texture(str(book["throne"]["bars_rise"][0]["file"]))
		Sfx.play(game, "gate", -8.0, 0.9)
	# His last words first (version 136), then the hoard.
	_tip(SAYS["fall"])
	Voice.say(game, "rattlecrown_defeat")
	tip_next = HOARD_TIP
	tip_next_in = fall_time()
	tip_left = 12.0 + tip_next_in
	loot.say("Quest done: Blow the Horn" if first_win else "Rattlecrown is beaten again")
	Sfx.play(game, "forged", -7.0, 1.0)
	keep()


## Somebody opens his hoard. It is ONE hoard, the squad's, since version 120 (the Bible, 9 December: "one shared
## hoard, not one per player"): its coins and bars go to whoever opened it, and the first hoard's ONE active blank
## stone lies on the ground in front of the bars in its beam, for whoever picks it up and carries it to the forge
## (loot.gd `hand_in_stone`). Memory is still everybody's. Since version 124 it gives no Twice and no seat: the
## thread is his rings, on the ground where he fell (`_drop_thread`), and nobody's spirit gains a seat.
## False if there is nothing in it, or a fight is on.
func open_hoard(_by := -1) -> bool:
	if hoard == "" or fighting() or not ok():
		return false
	var first := hoard == "first"
	hoard = ""
	var c: Dictionary = book["throne"]["chest_open"]
	var from := at(Vector2(float(c["x"]) + float(c["w"]) * 0.5, float(c["y"]) + float(c["h"]) - 8.0))
	var who: int = _by if _by >= 0 and _by < players.size() and is_instance_valid(players[_by]) else loot.nearest(hoard_feet())
	if who >= 0:
		loot.give(who, "coins", loot._lucky(who, int(FIRST_COINS) if first else int(AGAIN_COINS)), from, HOARD_OUT, true)
		loot.give(who, "tin_bar", int(FIRST_BARS) if first else int(AGAIN_BARS), from, HOARD_OUT + 0.05, true)
		loot.give(who, "copper_bar", int(FIRST_BARS) if first else int(AGAIN_BARS), from, HOARD_OUT + 0.1, true)
	if first:
		loot.drops.drop("blank_stone", 1, hoard_feet() + Vector2(0, 34), false, from)
	for i in players.size():
		if not is_instance_valid(players[i]):
			continue
		loot.give(i, "memory", int(FIRST_MEMORY) if first else int(AGAIN_MEMORY), from, HOARD_OUT + 0.25, true)
	if first:
		card_in = HOARD_CARD
	tip_left = 0.0
	if game != null and "ui" in game and game.ui != null and str(game.ui.hint) == HOARD_TIP:
		_tip("")
	_show()
	Sfx.play(game, "click", -7.0, 0.7)
	Sfx.play(game, "thud", -12.0, 1.3)
	keep()
	return true


## The fight is called off: he sits back down with all his health, his champions with him, and his door opens.
func reset() -> void:
	if court != null:
		for e in court.members:
			if is_instance_valid(e):
				e.queue_free()
		court.members.clear()
	for e in elites + wave_out:
		if is_instance_valid(e):
			e.queue_free()
	elites = []
	wave = []
	wave_out = []
	if boss != null and is_instance_valid(boss):
		boss.drop_all()
		boss.queue_free()
	boss = null
	_clear_shots()
	var was := fighting()
	stage = "wait"
	stage_t = 0.0
	empty_t = 0.0
	doors_t = 0.0
	for d: Sprite2D in doors:
		d.visible = false
	if game != null and "ui" in game and game.ui != null:
		game.ui.boss = null
	_tip("")
	shut_in = false
	_seat_place(0.0)
	_seat_play("seat_idle")
	_show()
	if was and loot != null:
		loot.say("Rattlecrown sits back down")


func _clear_shots() -> void:
	for s in get_tree().get_nodes_in_group("crown_shots"):
		if is_instance_valid(s):
			s.queue_free()


## Is anybody in the Throne Room or its doorway? The HUD's backings are stronger then (Art.shade), so the bars and
## the belt read over the painted floor.
func busy_view() -> bool:
	var r := room_rect().grow(TILE * 2.0)
	for p in players:
		if is_instance_valid(p) and r.has_point(p.global_position):
			return true
	return false


func _exit_tree() -> void:
	Art.busy_ground = false


## How many of the squad are on their feet in the room (its doorway counts).
func standing_in_room() -> int:
	var r := room_rect().grow(TILE)
	var n := 0
	for p in players:
		if is_instance_valid(p) and not p.is_down and r.has_point(p.global_position):
			n += 1
	return n


# --- Once a tick -----------------------------------------------------------------------------

func tick(delta: float) -> void:
	if not ok() or yard == null:
		Art.busy_ground = false
		return
	clock += delta
	Art.busy_ground = busy_view()
	yard.tick(delta)
	_tick_gate(delta)
	_tick_door()
	var ended: bool = seated.visible and _seat_step(delta)
	if ended and seat_move == "seat_shout":
		_seat_play("seat_idle")
	if (seats["hound"] as Piece).visible and stage != "call":
		_seat_look("hound", 0.0)
	# The hoard's bars lift, the side doors shut again, and what the first hoard held is told.
	if bars_t >= 0.0:
		bars_t += delta
		var rise: Array = book["throne"]["bars_rise"]
		var k := int(bars_t / BARS_STEP)
		if k >= rise.size():
			bars_t = -1.0
			bars.texture = Art.texture(str(book["throne"]["bars_open"]["file"]))
		else:
			bars.texture = Art.texture(str(rise[k]["file"]))
	if doors_t > 0.0:
		doors_t -= delta
		if doors_t <= 0.0:
			for d: Sprite2D in doors:
				d.visible = false
			Sfx.play(game, "gate", -11.0, 0.8)
	# His rings come to rest: the Twice thread lies there. (A world where he was beaten and the thread never dropped,
	# as one saved in the moment between, or before version 124 with its first hoard unopened, finds it by the hoard.)
	if thread_in > 0.0:
		thread_in -= delta
		if thread_in <= 0.0:
			_drop_thread(thread_at if thread_at != Vector2.INF else hoard_feet() + Vector2(-44, 34))
	elif beaten > 0 and not twice_out and not fighting():
		_drop_thread(hoard_feet() + Vector2(-44, 34))
	if card_in > 0.0:
		card_in = maxf(card_in - delta, 0.001)
		if card_in <= 0.001 and game != null and "ui" in game and game.ui != null and not game.ui.busy():
			card_in = 0.0
			game.ui.card("Rattlecrown's hoard", won_text())
	if tip_next_in > 0.0:
		tip_next_in -= delta
		if tip_next_in <= 0.0 and tip_next != "":
			_tip(tip_next)
	if tip_left > 0.0:
		tip_left -= delta
		if tip_left <= 0.0 and game != null and "ui" in game and game.ui != null and str(game.ui.hint) == HOARD_TIP:
			_tip("")
	if not found and _near(mouth(), SEEN):
		found = true
	_tick_traps(delta)
	match stage:
		"wait":
			# The squad walks in on him: the fight begins (Darren, 14 December).
			if horn and _deep_in():
				start()
		"call":
			stage_t += delta
			if not called_out:
				if stage_t >= OPEN_TIME:
					called_out = true
					stage_t = 0.0
					_seat_play("seat_shout")
					_tip(SAYS["call"])
					_blare()
			else:
				var k := clampf(stage_t / GET_UP, 0.0, 1.0)
				for name in seats:
					_seat_look(name, maxf(k, 0.001))
				if k >= 0.5 and not chain_cut:
					chain_cut = true                # the hound snaps its chain
					chain.queue_redraw()
					Sfx.play(game, "click", -6.0, 1.7)
				if stage_t >= GET_UP:
					_send_elites()
					stage = "elites"
					shout_in = SHOUT_EVERY
		"elites":
			shout_in -= delta
			if shout_in <= 0.0:
				shout_in = SHOUT_EVERY
				_seat_play("seat_shout")
				Sfx.play(game, "warn", -14.0, 0.5)
			if elites.all(func(e): return not is_instance_valid(e) or e.dead):
				_scatter()
				stage = "leap"
				stage_t = 0.0
				landed = false
				_seat_play("leap")
				_tip(SAYS["foot"])
		"leap":
			# The leap's frames are drawn on his seat's canvas, which comes down as he does.
			var s: Dictionary = Art.json(Rattlecrown.RC_BOOK).get("strips", {}).get("leap", {})
			var moves: Array = s.get("moves", [4, 7])
			var k := clampf(float(seated.frame - int(moves[0])) / maxf(float(int(moves[1]) - int(moves[0])), 1.0), 0.0, 1.0)
			_seat_place(float(s.get("drop", 84)) * k)
			if not landed and seated.frame >= int(s.get("lands", 7)):
				landed = true
				_once("dust", at(_v(book["throne"]["land"])))
				Sfx.play(game, "slam", -6.0, 0.7)
				_shake(4.0)
			if ended or seat_move != "leap":
				stage = "fight"
				_stand_boss()
		"fight":
			for w in wave.duplicate():
				w[1] = float(w[1]) - delta
				if float(w[1]) <= 0.0:
					wave.erase(w)
					_send_wave(str(w[0]), int(w[2]))
			# The first wave is cleared: a little later he calls one more, only once.
			if waves == 1 and wave.is_empty() and not again_asked and again_in < 0.0 and not wave_out.is_empty() \
					and wave_out.all(func(e): return not is_instance_valid(e) or e.dead):
				again_in = WAVE_AGAIN
			if again_in >= 0.0:
				again_in -= delta
				if again_in < 0.0:
					again_asked = true
					if boss != null and is_instance_valid(boss):
						boss.call_again()
		"won":
			stage_t += delta
			if stage_t >= WON_TIME:
				stage = "wait"
				_show()
	if fighting():
		if standing_in_room() > 0:
			empty_t = 0.0
		else:
			empty_t += delta
			if empty_t >= float(RESET_AFTER):
				reset()


## The tile a player stands on (their feet, a little below their middle).
func tile_under(p) -> Vector2i:
	var feet: Vector2 = p.global_position + Vector2(0, 8)
	return Vector2i(floori(feet.x / TILE), floori(feet.y / TILE))


## A trap's two pairs of spikes, each a picture of its own in the world at its holes' row (see Spikes). The book's
## "spikes": the strip, a frame's size, where a frame lies from its tile's top-left ("off"), the row that parts the
## back pair from the front pair ("split") and the two pairs' hole rows from the tile's top ("rows").
func _stand_spikes(tr: Trap) -> void:
	var sp: Dictionary = book.get("spikes", {})
	var tex: Texture2D = Art.texture(str(sp["file"])) if sp.has("file") else null
	if tex == null:
		return
	var split := int(sp["split"])
	var off := _v(sp["off"])
	for k in 2:
		var row := Spikes.new()
		row.tex = tex
		row.cell = Vector2(float(sp["w"]), float(sp["h"]))
		row.from = 0 if k == 0 else split
		row.to = split if k == 0 else int(sp["h"])
		row.px = PX
		var hole := float(sp["rows"][k]) + 1.0          # (the row under the holes: what stands on it is in front)
		row.lift = off.y + float(row.from) - hole
		row.position = tr.position + Vector2(off.x, hole) * PX
		row.add_to_group("unlit")
		world.add_child(row)
		tr.rows.append(row)


## The spike traps. Each fires under whoever stands on it: a flicker (`SPIKE_WARN`), then up fast, hurting whoever is
## on it, and down again. (A patch named in `ROLLING` would fire by itself, column after column, while anybody is in
## the room: none is since version 126.)
func _tick_traps(delta: float) -> void:
	var on := {}                   # tile -> the players standing on it
	var anyone := false
	var r := room_rect().grow(TILE)
	for p in players:
		if is_instance_valid(p) and not p.is_down and str(p.carried) == "":
			anyone = anyone or r.has_point(p.global_position)
			var tile := tile_under(p)
			if trap_at.has(tile):
				if not on.has(tile):
					on[tile] = []
				(on[tile] as Array).append(p)
	var sounded := false
	for tr: Trap in traps:
		var due: bool = tr.roll >= 0.0 and anyone and fposmod(clock - tr.roll, float(SPIKE_ROLL)) < delta
		if tr.state == "down" and tr.rest <= 0.0 and not due and not on.has(tr.tile):
			continue                   # most of them, most of the time
		tr.step(delta)
		match tr.state:
			"down":
				tr.rest -= delta
				if due or (tr.roll < 0.0 and tr.rest <= 0.0 and on.has(tr.tile)):
					tr.go("warn")
					if tr.roll < 0.0:
						Sfx.play(tr, "click", -9.0, 1.6)
			"warn":
				if tr.t >= float(SPIKE_WARN):
					tr.hit = {}
					tr.go("rise")
					if not sounded:
						sounded = true
						Sfx.play(tr, "cleave", -11.0 if tr.roll < 0.0 else -17.0, 1.3)
			"rise", "up":
				for p in on.get(tr.tile, []):
					if not tr.hit.has(int(p.index)) and p.invuln <= 0.0:
						tr.hit[int(p.index)] = true
						p.take_damage(float(SPIKES), tr.global_position + Vector2(TILE, TILE) * 0.5, null)
				if tr.state == "rise" and tr.t >= Trap.RISE:
					tr.go("up")
				elif tr.state == "up" and tr.t >= float(SPIKE_UP):
					tr.go("lower")
			"lower":
				if tr.t >= Trap.RISE:
					tr.go("down")
					tr.rest = float(SPIKE_REST)


# --- For the quests' corner (folk.gd draws it) ---------------------------------------------------

## The quest the horn gives right now: {id, name, text}, or {} when there is none. `pieces`: how many of the three
## the squad has.
func quest(pieces: int) -> Dictionary:
	if not ok():
		return {}
	if fighting():
		return {"id": "horn", "name": "Blow the Horn", "text": "Beat Rattlecrown, the Scrap King."}
	if hoard != "":
		return {"id": "hoard", "name": "The King's Hoard", "text": "Open the hoard in the back wall of the Throne Room, right of the throne."}
	# His rings, until they are handed in (version 124; the name is a stand-in).
	var thread: String = loot.thread_about() if loot != null else ""
	if thread == "ground":
		return {"id": "twice", "name": "The Twice Thread", "text": "Pick up Rattlecrown's rings where he fell."}
	if thread == "carried":
		return {"id": "twice", "name": "The Twice Thread", "text": "Hand Rattlecrown's rings in at the forge: it can thread Twice from then on."}
	if horn:
		var text := "Blow the Rusted Warhorn at the Scrapyard gate, far to the %s in the outer ring." % side_word()
		if gate_open:
			var pulled: int = yard.pulled.size() if yard != null else 0
			text = "Beat each room of the Scrapyard to open the next, and pull the three levers that open Rattlecrown's door: %d of 3." % pulled
			if yard != null and yard.all_pulled():
				text = "Blow the Rusted Warhorn at Rattlecrown's door." if emptied else "Rattlecrown's door is open. Walk in on him."
		return {"id": "horn", "name": "Blow the Horn", "text": text}
	if pieces >= 3:
		return {"id": "mend", "name": "Make the Horn", "text": "Take the three pieces to the forge. It joins them for %d tin bars and %d copper bars." % [int(MEND_TIN), int(MEND_COPPER)]}
	if beaten > 0:
		return {}                  # he has been beaten: another fight is yours to choose
	return {"id": "crown", "name": "The Scrap Crown", "text": "Take the Rusted Warhorn's pieces from the three elites: %d of 3." % pieces}


## Where the quest's mark at the screen's edge points (world units), or INF when it points nowhere: to the ground in
## front of the Scrapyard gate until somebody has been there, then to the gate; once the three levers are pulled, to
## his door; and to his hoard while it waits to be opened. (Inside the Scrapyard it points nowhere: the rooms lead on.)
func sign_target() -> Vector2:
	if not ok() or fighting():
		return Vector2.INF
	if hoard != "":
		return hoard_feet() + Vector2(0, -16)
	if not horn or stage != "wait":
		return Vector2.INF
	if gate_open:
		if not _anyone_inside():
			return gate_feet() + Vector2(0, -30)      # (back at the gate, which came down behind the squad)
		return inner_feet() + Vector2(0, -30) if yard != null and yard.all_pulled() else Vector2.INF
	return gate_feet() + Vector2(0, -30) if found else mouth()


func _anyone_inside() -> bool:
	var r := yard_rect()
	for p in players:
		if is_instance_valid(p) and r.has_point(p.global_position):
			return true
	return false


# --- What is saved (with the world) ---------------------------------------------------------

func world_data() -> Dictionary:
	return {"crown": {"horn": horn, "gate": gate_open, "beaten": beaten, "found": found, "hoard": hoard, "twice": twice_out, "emptied": emptied,
		"yard": yard.data() if yard != null else {}}}


func set_world_data(d) -> void:
	var c = (d as Dictionary).get("crown") if d is Dictionary else null
	horn = false
	gate_open = false
	gate_up = false                # (a world is always loaded with the bars down: they are raised from either side)
	gate_in = -1.0
	gate_clear = 0.0
	beaten = 0
	found = false
	hoard = ""
	emptied = c is Dictionary and c.get("emptied") is bool and c["emptied"]
	if c is Dictionary:
		horn = c.get("horn") is bool and bool(c["horn"])
		gate_open = c.get("gate") is bool and bool(c["gate"])
		if c.get("beaten") is int or c.get("beaten") is float:
			beaten = maxi(int(c["beaten"]), 0)
		found = c.get("found") is bool and bool(c["found"])
		if c.get("hoard") is String and str(c["hoard"]) in ["first", "again"]:
			hoard = str(c["hoard"])
	# The world's one Twice thread (version 124). A world saved before then gave Twice when the first hoard was
	# opened: if it has been, the thread is out; if he was beaten and it still waits, the thread is owed (`tick`).
	twice_out = bool(c["twice"]) if c is Dictionary and c.get("twice") is bool else (beaten > 0 and hoard != "first")
	thread_in = 0.0
	thread_at = Vector2.INF
	stage = "wait"
	shut_in = false
	lab_door = false
	card_in = 0.0
	if yard != null:
		yard.set_data(c.get("yard") if c is Dictionary else null)
	_show(true)
