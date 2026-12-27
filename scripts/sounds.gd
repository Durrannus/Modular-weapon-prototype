extends RefCounted
## The game's recorded sounds (23 December 2026, Darren: "U can do sounds yes", then "You pick and I'll change if needed
## when testing"): voices without words, the Shale Wyrm, and the newer places. They are the sound thread's
## (/mnt/project-files/audio/sounds-v1/, read only), copied as they are into art/sounds/ and loaded at run time like the
## music (art/ is not imported). What has no recording yet is still made in code: scripts/sfx.gd.
##
##   Sounds.say(self, "keg_blast")            once
##   Sounds.foe(self, "hurt")                 an enemy's own voice, by its kind
##   Sounds.hum(self, "fuse_loop", 1.0)       a loop: asked for again each tick, it fades away once nobody asks
##
## TO SWAP A SOUND, change its line in BOOK: "files" are its takes (one is picked at random each time, never the same
## twice running), "db" how much louder or quieter than it was made (0: as it was levelled). The lab's Sounds page has
## them all, with a button to hear each.
##
## Sound is local to each computer: nothing here touches the game state, no rule may ask it anything, and the take is
## picked with randi(), never Sim, so it is safe online.

const Net := preload("res://scripts/net/net.gd")
const Settings := preload("res://scripts/settings.gd")
const Sfx := preload("res://scripts/sfx.gd")

const DIR := "res://art/sounds/"

## name: {db, crowd (whom it shares its room with: CROWDS, or "" for itself), group and name (the lab's), files}
static var BOOK := {
	# --- Goblins
	"goblin_warrior_notice": {"db": 0.0, "crowd": "spot", "group": "Goblins", "name": "Goblin warrior spots you",
		"files": ["voices/goblin_warrior_notice_1", "voices/goblin_warrior_notice_2", "voices/goblin_warrior_notice_3"]},
	"goblin_warrior_attack": {"db": 0.0, "crowd": "attack", "group": "Goblins", "name": "Goblin warrior chops",
		"files": ["voices/goblin_warrior_attack_1", "voices/goblin_warrior_attack_2", "voices/goblin_warrior_attack_3"]},
	"goblin_warrior_hurt": {"db": 0.0, "crowd": "hurt", "group": "Goblins", "name": "Goblin warrior is hit",
		"files": ["voices/goblin_warrior_hurt_1", "voices/goblin_warrior_hurt_2"]},
	"goblin_warrior_die": {"db": 0.0, "crowd": "die", "group": "Goblins", "name": "Goblin warrior dies",
		"files": ["voices/goblin_warrior_die"]},
	"slinger_notice": {"db": 0.0, "crowd": "spot", "group": "Goblins", "name": "Slinger spots you",
		"files": ["voices/slinger_notice_1", "voices/slinger_notice_2", "voices/slinger_notice_3"]},
	"slinger_attack": {"db": 0.0, "crowd": "attack", "group": "Goblins", "name": "Slinger throws",
		"files": ["voices/slinger_attack_1", "voices/slinger_attack_2", "voices/slinger_attack_3"]},
	"slinger_hurt": {"db": 0.0, "crowd": "hurt", "group": "Goblins", "name": "Slinger is hit",
		"files": ["voices/slinger_hurt_1", "voices/slinger_hurt_2"]},
	"slinger_die": {"db": 0.0, "crowd": "die", "group": "Goblins", "name": "Slinger dies",
		"files": ["voices/slinger_die"]},
	"brute_notice": {"db": 0.0, "crowd": "spot", "group": "Goblins", "name": "Scrap Brute spots you",
		"files": ["voices/brute_notice_1", "voices/brute_notice_2"]},
	"brute_attack": {"db": 0.0, "crowd": "attack", "group": "Goblins", "name": "Scrap Brute swings",
		"files": ["voices/brute_attack_1", "voices/brute_attack_2", "voices/brute_attack_3"]},
	"brute_hurt": {"db": 0.0, "crowd": "hurt", "group": "Goblins", "name": "Scrap Brute is hit",
		"files": ["voices/brute_hurt_1", "voices/brute_hurt_2", "voices/brute_hurt_3"]},
	"brute_die": {"db": 0.0, "crowd": "die", "group": "Goblins", "name": "Scrap Brute dies",
		"files": ["voices/brute_die"]},
	"shaman_notice": {"db": 0.0, "crowd": "spot", "group": "Goblins", "name": "Shaman spots you",
		"files": ["voices/shaman_notice_1", "voices/shaman_notice_2"]},
	"shaman_cast": {"db": 0.0, "crowd": "attack", "group": "Goblins", "name": "Shaman casts",
		"files": ["voices/shaman_cast_1", "voices/shaman_cast_2", "voices/shaman_cast_3"]},
	"shaman_hurt": {"db": 0.0, "crowd": "hurt", "group": "Goblins", "name": "Shaman is hit",
		"files": ["voices/shaman_hurt_1", "voices/shaman_hurt_2", "voices/shaman_hurt_3"]},
	"shaman_die": {"db": 0.0, "crowd": "die", "group": "Goblins", "name": "Shaman dies",
		"files": ["voices/shaman_die"]},
	# --- Hounds
	"hound_notice": {"db": 0.0, "crowd": "spot", "group": "Hounds", "name": "Hound spots you",
		"files": ["voices/hound_notice_1", "voices/hound_notice_2"]},
	"hound_bite": {"db": 0.0, "crowd": "attack", "group": "Hounds", "name": "Hound lunges",
		"files": ["voices/hound_bite_1", "voices/hound_bite_2"]},
	"hound_hurt": {"db": 0.0, "crowd": "hurt", "group": "Hounds", "name": "Hound is hit",
		"files": ["voices/hound_hurt_1", "voices/hound_hurt_2", "voices/hound_hurt_3"]},
	"hound_die": {"db": 0.0, "crowd": "die", "group": "Hounds", "name": "Hound dies",
		"files": ["voices/hound_die"]},
	"hound_howl": {"db": 0.0, "crowd": "", "group": "Hounds", "name": "Hound howls",
		"files": ["voices/hound_howl"]},
	"wardog_bark": {"db": 0.0, "crowd": "spot", "group": "Hounds", "name": "War dog barks",
		"files": ["voices/wardog_bark_1", "voices/wardog_bark_2"]},
	# --- The players
	"man_attack": {"db": 0.0, "crowd": "", "group": "The players", "name": "Man swings",
		"files": ["voices/man_attack_1", "voices/man_attack_2", "voices/man_attack_3"]},
	"man_hurt": {"db": 0.0, "crowd": "", "group": "The players", "name": "Man is hurt",
		"files": ["voices/man_hurt_1", "voices/man_hurt_2", "voices/man_hurt_3"]},
	"man_dodge": {"db": 0.0, "crowd": "", "group": "The players", "name": "Man dodges",
		"files": ["voices/man_dodge_1", "voices/man_dodge_2", "voices/man_dodge_3"]},
	"man_down": {"db": 0.0, "crowd": "", "group": "The players", "name": "Man is knocked out",
		"files": ["voices/man_down"]},
	"woman_attack": {"db": 0.0, "crowd": "", "group": "The players", "name": "Woman swings",
		"files": ["voices/woman_attack_1", "voices/woman_attack_2", "voices/woman_attack_3"]},
	"woman_hurt": {"db": 0.0, "crowd": "", "group": "The players", "name": "Woman is hurt",
		"files": ["voices/woman_hurt_1", "voices/woman_hurt_2", "voices/woman_hurt_3"]},
	"woman_dodge": {"db": 0.0, "crowd": "", "group": "The players", "name": "Woman dodges",
		"files": ["voices/woman_dodge_1", "voices/woman_dodge_2", "voices/woman_dodge_3"]},
	"woman_down": {"db": 0.0, "crowd": "", "group": "The players", "name": "Woman is knocked out",
		"files": ["voices/woman_down"]},
	# --- Nib
	"nib_yip": {"db": 0.0, "crowd": "", "group": "Nib", "name": "Nib yips",
		"files": ["voices/nib_yip_1", "voices/nib_yip_2", "voices/nib_yip_3"]},
	"nib_beg": {"db": 0.0, "crowd": "", "group": "Nib", "name": "Nib begs",
		"files": ["voices/nib_beg"]},
	"nib_found": {"db": 0.0, "crowd": "", "group": "Nib", "name": "Nib finds a cache",
		"files": ["voices/nib_found"]},
	"nib_dig": {"db": 0.0, "crowd": "", "group": "Nib", "name": "Nib digs",
		"files": ["voices/nib_dig"]},
	# --- The keeper's ghost
	"ghost_whisper": {"db": 0.0, "crowd": "", "group": "The keeper's ghost", "name": "The keeper's ghost",
		"files": ["voices/ghost_whisper_1", "voices/ghost_whisper_2", "voices/ghost_whisper_3"]},
	# --- The forge guardian
	"guardian_wake": {"db": 0.0, "crowd": "", "group": "The forge guardian", "name": "Forge guardian wakes",
		"files": ["voices/guardian_wake"]},
	"guardian_effort": {"db": 0.0, "crowd": "", "group": "The forge guardian", "name": "Forge guardian heaves",
		"files": ["voices/guardian_effort_1", "voices/guardian_effort_2"]},
	"guardian_hurt": {"db": 0.0, "crowd": "", "group": "The forge guardian", "name": "Forge guardian is hit",
		"files": ["voices/guardian_hurt_1", "voices/guardian_hurt_2"]},
	"guardian_fall": {"db": 0.0, "crowd": "", "group": "The forge guardian", "name": "Forge guardian falls",
		"files": ["voices/guardian_fall"]},
	# --- The Shale Wyrm
	"wyrm_roar": {"db": 0.0, "crowd": "", "group": "The Shale Wyrm", "name": "Wyrm roars",
		"files": ["wyrm/wyrm_roar_1", "wyrm/wyrm_roar_2"]},
	"wyrm_spit": {"db": 0.0, "crowd": "", "group": "The Shale Wyrm", "name": "Wyrm spits",
		"files": ["wyrm/wyrm_spit_1", "wyrm/wyrm_spit_2", "wyrm/wyrm_spit_3"]},
	"wyrm_burst": {"db": 0.0, "crowd": "", "group": "The Shale Wyrm", "name": "Wyrm breaks through",
		"files": ["wyrm/wyrm_burst_1", "wyrm/wyrm_burst_2"]},
	"wyrm_dive": {"db": 0.0, "crowd": "", "group": "The Shale Wyrm", "name": "Wyrm goes under",
		"files": ["wyrm/wyrm_dive_1", "wyrm/wyrm_dive_2"]},
	"wyrm_die": {"db": -1.0, "crowd": "", "group": "The Shale Wyrm", "name": "Wyrm dies",
		"files": ["wyrm/wyrm_die"]},
	"acid_splash": {"db": 0.0, "crowd": "", "group": "The Shale Wyrm", "name": "Acid lands",
		"files": ["wyrm/acid_splash_1", "wyrm/acid_splash_2"]},
	# --- Out on the land
	"mite_gnaw": {"db": 0.0, "crowd": "", "group": "Out on the land", "name": "Ore Mites gnaw",
		"files": ["places/mite_gnaw_1", "places/mite_gnaw_2", "places/mite_gnaw_3"]},
	"mite_snap": {"db": 0.0, "crowd": "", "group": "Out on the land", "name": "Ore Mite snaps",
		"files": ["places/mite_snap_1", "places/mite_snap_2", "places/mite_snap_3"]},
	"stream_loop": {"db": 0.0, "crowd": "", "group": "Out on the land", "name": "A little stream",
		"files": ["places/stream_loop"]},
	"waterfall_loop": {"db": 0.0, "crowd": "", "group": "Out on the land", "name": "A small waterfall",
		"files": ["places/waterfall_loop"]},
	"bell": {"db": 0.0, "crowd": "", "group": "Out on the land", "name": "Echo Gorge's bells",
		"files": ["places/bell"]},
	"fuse_loop": {"db": 0.0, "crowd": "", "group": "Out on the land", "name": "A keg's fuse",
		"files": ["places/fuse_loop"]},
	"keg_blast": {"db": -2.0, "crowd": "", "group": "Out on the land", "name": "A keg blows",
		"files": ["places/keg_blast_1", "places/keg_blast_2"]},
	"bundle_undo": {"db": 0.0, "crowd": "", "group": "Out on the land", "name": "Undoing a bundle",
		"files": ["places/bundle_undo"]},
	"dowsing_hum_loop": {"db": 0.0, "crowd": "", "group": "Out on the land", "name": "The Dowsing Rod's hum",
		"files": ["places/dowsing_hum_loop"]},
	"light_rise": {"db": 0.0, "crowd": "", "group": "Out on the land", "name": "Follow the light",
		"files": ["places/light_rise"]},
	# --- The forge and the cave
	"stairs_down": {"db": 0.0, "crowd": "", "group": "The forge and the cave", "name": "Down the stairs",
		"files": ["places/stairs_down"]},
	"stairs_up": {"db": 0.0, "crowd": "", "group": "The forge and the cave", "name": "Up the stairs",
		"files": ["places/stairs_up"]},
	"forge_fire_loop": {"db": 0.0, "crowd": "", "group": "The forge and the cave", "name": "The forge room's fire",
		"files": ["places/forge_fire_loop"]},
	"salvage_break": {"db": 0.0, "crowd": "", "group": "The forge and the cave", "name": "Breaking a part down",
		"files": ["places/salvage_break"]},
	"posts_rise": {"db": 0.0, "crowd": "", "group": "The forge and the cave", "name": "The posts rise",
		"files": ["places/posts_rise"]},
	"chain_dark": {"db": 0.0, "crowd": "", "group": "The forge and the cave", "name": "A chain goes dark",
		"files": ["places/chain_dark"]},
	"chain_snap": {"db": 0.0, "crowd": "", "group": "The forge and the cave", "name": "A chain snaps",
		"files": ["places/chain_snap_1", "places/chain_snap_2"]},
	# --- Weapons and potions
	"focus_full": {"db": 0.0, "crowd": "", "group": "Weapons and potions", "name": "Focus is full (sword)",
		"files": ["places/focus_full"]},
	"force_full": {"db": 0.0, "crowd": "", "group": "Weapons and potions", "name": "Force is full (hammer)",
		"files": ["places/force_full"]},
	"hammer_stun": {"db": 0.0, "crowd": "", "group": "Weapons and potions", "name": "The hammer's stun",
		"files": ["places/hammer_stun_1", "places/hammer_stun_2", "places/hammer_stun_3"]},
	"brew": {"db": 0.0, "crowd": "", "group": "Weapons and potions", "name": "Brewing",
		"files": ["places/brew"]},
	"drink": {"db": 0.0, "crowd": "", "group": "Weapons and potions", "name": "Drinking a potion",
		"files": ["places/drink"]},
	"bottle_fill": {"db": 0.0, "crowd": "", "group": "Weapons and potions", "name": "Filling a bottle",
		"files": ["places/bottle_fill"]},
}

## How many may sound at once, and the seconds before the next may start, so five goblins are not a noise. Those of one
## crowd count together; a sound with no crowd counts alone, by ALONE unless it has a line of its own here.
const CROWDS := {
	"spot": [2, 0.5], "attack": [3, 0.1], "hurt": [2, 0.3], "die": [3, 0.1],
	"man_attack": [1, 0.5], "woman_attack": [1, 0.5], "guardian_hurt": [1, 1.5], "acid_splash": [3, 0.05], "bell": [6, 0.0],
	"mite_gnaw": [2, 0.4],
}
const ALONE := [2, 0.08]

## Which voice an enemy has, by its `kind`. One that is not here has none (the moor's animals, the bats, Rattlecrown).
const FOES := {"goblin": "goblin_warrior", "slinger": "slinger", "scrap_brute": "brute", "shaman": "shaman", "hound": "hound", "scrap_hound": "hound"}
## Where a kind says something of its own instead.
const OWN := {"scrap_hound_notice": "wardog_bark"}
const ELITE_PITCH := 0.9         # an elite is bigger, and sounds it

const FADE := 0.5                # seconds a loop takes to come and to go
const WOBBLE := 0.04             # each time a little higher or lower

## Where this computer's players hear from (highlands.gd, each tick); empty: everything is on the one screen (the cave,
## the arena). What is farther than the screen shows is quieter, and past Sfx.HEARD_END not heard at all.
static var ears: Array = []
static var ON := true            # a check can switch them off

static var _streams := {}
static var _on := {}             # crowd -> the players sounding now
static var _next := {}           # crowd -> the tick from which another may start
static var _last := {}           # name -> the take played last
static var _hums := {}           # name -> its Hum
static var _tried: AudioStreamPlayer = null


## Plays it once. `from` is who makes it (with a place of its own if it is on the land); `place` says where instead.
## Null when it is not to be heard: too far, too many already, or pressed by the other player on their own screen.
static func say(from: Node, name: String, pitch := 1.0, db := 0.0, place := Vector2.INF) -> AudioStreamPlayer:
	if not ON or not BOOK.has(name) or not is_instance_valid(from) or not from.is_inside_tree() or Net.theirs:
		return null
	if place == Vector2.INF:
		place = Sfx.at
		if from is Node2D and (from as Node2D).global_position != Vector2.ZERO:
			place = (from as Node2D).global_position
	var less := far(place)
	if less == INF:
		return null
	var crowd := str(BOOK[name]["crowd"]) if str(BOOK[name]["crowd"]) != "" else name
	var rule: Array = CROWDS.get(crowd, ALONE)
	var now := Engine.get_physics_frames()
	var with: Array = _on.get(crowd, []).filter(func(p): return is_instance_valid(p) and p.playing)
	_on[crowd] = with
	if with.size() >= int(rule[0]) or now < int(_next.get(crowd, 0)):
		return null
	var s := stream(name, take(name))
	if s == null:
		return null
	_next[crowd] = now + ceili(float(rule[1]) * Engine.physics_ticks_per_second)
	var p := _player(from, s)
	p.volume_db = level(name) + db - less
	p.pitch_scale = pitch * randf_range(1.0 - WOBBLE, 1.0 + WOBBLE)
	p.set_meta("sound", name)
	with.append(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p


## An enemy's voice: `what` is "notice", "attack", "cast", "hurt" or "die". False for a kind that has none.
static func foe(from: Node, what: String) -> bool:
	var kind := str(from.get("kind"))
	if not FOES.has(kind):
		return false
	say(from, str(OWN.get(kind + "_" + what, str(FOES[kind]) + "_" + what)), ELITE_PITCH if from.get("elite") == true else 1.0)
	return true


## The voice of a player's body (a body without its own has the man's).
static func body(p: Node, what: String) -> void:
	say(p, ("woman_" if str(p.get("character")) == "woman" else "man_") + what)


## A blow swung by a player: the chain's last always has the voice in it, the others about one in three.
static func swung(p: Node, last: bool) -> void:
	if last or randi() % 3 == 0:
		body(p, "attack")


## Stops it early, softly (a howl cut off).
static func hush(name: String) -> void:
	var crowd := str(BOOK[name]["crowd"]) if str(BOOK[name]["crowd"]) != "" else name
	for p in _on.get(crowd, []):
		if is_instance_valid(p) and p.playing and str(p.get_meta("sound", "")) == name:
			var t: Tween = p.create_tween()
			t.tween_property(p, "volume_db", -50.0, 0.15)
			t.tween_callback(p.queue_free)


## Keeps a loop going, `share` (0 to 1) of its loudness. Ask every tick; it comes in over FADE and goes the same way when
## nobody has asked for a moment (they left, the game is paused, the title is up). One of each, however many ask: the
## loudest has it.
static func hum(from: Node, name: String, share: float) -> void:
	if not ON or share <= 0.0 or not is_instance_valid(from) or not from.is_inside_tree():
		return
	var h = _hums.get(name)
	if not is_instance_valid(h):
		var s := stream(name)
		if s == null:
			return
		h = Hum.new()
		h.sound = name
		h.stream = s
		h.bus = Settings.bus("Sounds")
		h.volume_db = -60.0
		h.process_mode = Node.PROCESS_MODE_ALWAYS
		_hums[name] = h
		from.get_tree().root.add_child(h)
		h.play()
	h.ask(clampf(share, 0.0, 1.0), level(name))


## How loud a loop is heard that lies `reach` world units off at the most: 1 beside it, 0 there.
static func nearness(place: Vector2, reach: float) -> float:
	return clampf(1.0 - near(place) / reach, 0.0, 1.0)


## How far the nearest of this computer's players is from there (0 where everything is on the one screen).
static func near(place: Vector2) -> float:
	var best := INF
	for e in ears:
		best = minf(best, place.distance_to(e))
	return 0.0 if best == INF else best


## How many decibels less something there is heard with (INF: not at all).
static func far(place: Vector2) -> float:
	if ears.is_empty() or place == Vector2.INF:
		return 0.0
	var d := near(place)
	return INF if d > Sfx.HEARD_END else Sfx.QUIETER * clampf((d - Sfx.HEARD_FULL) / (Sfx.HEARD_END - Sfx.HEARD_FULL), 0.0, 1.0)


static func level(name: String) -> float:
	return float(BOOK[name]["db"])


## Which take is next: any but the last one.
static func take(name: String) -> int:
	var n: int = BOOK[name]["files"].size()
	var k := randi() % n
	if n > 1 and k == int(_last.get(name, -1)):
		k = (k + 1 + randi() % (n - 1)) % n
	_last[name] = k
	return k


static func is_loop(name: String) -> bool:
	return name.ends_with("_loop")


## One take of a sound (null when its file is missing).
static func stream(name: String, k := 0) -> AudioStream:
	var file := str(BOOK[name]["files"][k])
	if _streams.has(file):
		return _streams[file]
	var path := DIR + file + ".ogg"
	var s: AudioStreamOggVorbis = null
	if FileAccess.file_exists(path):
		s = AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
		s.loop = is_loop(name)
	_streams[file] = s
	return s


## The lab's Play button: its takes one after another, whatever else is going on. Says which one it was.
static func try_out(from: Node, name: String) -> String:
	if is_instance_valid(_tried):
		_tried.queue_free()
	var n: int = BOOK[name]["files"].size()
	var k := (int(_last.get(name, -1)) + 1) % n
	_last[name] = k
	var s := stream(name, k)
	if s == null:
		return "%s: its file is missing." % BOOK[name]["name"]
	_tried = _player(from, s)
	_tried.volume_db = level(name)
	_tried.finished.connect(_tried.queue_free)
	_tried.play()
	if is_loop(name):
		from.get_tree().create_timer(4.0).timeout.connect(_tried.queue_free)
	return "%s, take %d of %d." % [BOOK[name]["name"], k + 1, n] if n > 1 else "%s." % BOOK[name]["name"]


static func _player(from: Node, s: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = Settings.bus("Sounds")
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	from.get_tree().root.add_child(p)
	return p


## A loop that is going (Sounds.hum).
class Hum extends AudioStreamPlayer:
	const GONE := 6                  # ticks without anybody asking
	var sound := ""
	var share := 0.0
	var _want := 0.0
	var _asked := 0
	var _db := 0.0

	func ask(much: float, loud: float) -> void:
		_db = loud
		var now := Engine.get_physics_frames()
		_want = maxf(_want, much) if now == _asked else much
		_asked = now

	func _process(delta: float) -> void:
		if Engine.get_physics_frames() - _asked > GONE:
			_want = 0.0
		share = move_toward(share, _want, delta / FADE)
		volume_db = _db + linear_to_db(maxf(share, 0.001))
		if share <= 0.0 and _want <= 0.0:
			queue_free()
