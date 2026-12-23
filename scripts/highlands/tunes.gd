extends RefCounted
## Which music the Highlands play (version 136, Darren: "put what we have in for now"; the music thread's hand-off,
## /mnt/project-files/audio/game-handoff-v1/HANDOFF.md, says where each track plays). Asked every tick by highlands.gd.
##   - Rattlecrown's fight: his phases 1 to 3 from the moment he calls his champions ("Get 'em, boys!"; his opening
##     line is heard over the Scrapyard's music, lowered under his voice), his red phase 4 track from his knee. No
##     victory music (Darren, 17 December): the music fades and he says his last words, then the Scrapyard's returns.
##   - Inside the Scrapyard's block: the Scrapyard.
##   - Home, the safe hills round the cave mouth (FoePlan.SAFE tiles, where nothing lives): the base and forge track.
##   - The Old Quarry, the Hound Den and the Fault (their open places, a little wider): underground.
##   - Everywhere else, the moor: day or night (from the land's light), and the fight layer on the beat while
##     something is after a player near them.
## Claude's choices: where each place starts and ends (below), that a fight away from the moor keeps its place's own
## music (only the moor's tracks share the fight layer's beat), how long each change takes, and the opening line over
## the Scrapyard's music. The tutorial cave keeps its own two tracks (cave.gd).

const Music := preload("res://scripts/music.gd")
const Voice := preload("res://scripts/voice.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")

const TILE := 32.0
## Home is the safe hills; you leave them this many tiles further out than you come in (so the edge never flickers).
const HOME_EDGE := 4.0
## A place's open ground, made this much wider and this many tiles more, is its music's.
const PLACE_GROW := 1.25
const PLACE_MORE := 6.0
const UNDERGROUND := ["quarry", "den", "fault"]
## Something hunting within this many tiles of a player is a fight; it is over this long after the last of that.
const FIGHT_NEAR := 16.0
const FIGHT_AFTER := 4.0
## A new place's music waits this long (walking along an edge changes nothing); fades take these.
const AREA_HOLD := 1.5
const AREA_FADE := 3.0
const BOSS_FADE := 1.0
const RED_FADE := 1.5
## After he falls: quiet while he speaks, and this long after.
const HUSH_AFTER := 2.0

var game                    # highlands.gd
var music                   # its Music node
var place := ""             # what is playing: "moor", "home", "underground", "scrapyard", "boss", "red", "hush"
var _held := ""             # a new place waiting AREA_HOLD
var _held_t := 0.0
var _fight_t := 99.0        # seconds since something was after a player
var _home := false
var _hush := 0.0            # seconds of quiet left after his fall
var _was_phase := 0


func _init(g, m) -> void:
	game = g
	music = m


## The first music when the world opens: straight in, no waiting.
func start() -> void:
	place = _where()
	_home = place == "home"
	_play(place, 4.0)


func tick(delta: float) -> void:
	if music == null:
		return
	_fight_t = 0.0 if _hunted() else _fight_t + delta
	var crown = game.crown if "crown" in game else null
	var phase: int = crown.phase() if crown != null else 0
	if phase == 0 and _was_phase >= 2 and crown != null and crown.stage == "won":
		_hush = Voice.length("rattlecrown_defeat") + HUSH_AFTER
	_was_phase = phase
	if _hush > 0.0:
		_hush -= delta
		_go("hush")
		return
	var want := _where()
	if want in ["boss", "red", "wyrm"] or place in ["boss", "red", "hush", "wyrm"]:
		_go(want)
	elif want != place:
		if want != _held:
			_held = want
			_held_t = 0.0
		_held_t += delta
		if _held_t >= AREA_HOLD:
			_go(want)
	else:
		_held = ""
	if place == "moor":
		music.moor(LandLight.dark(), _fight_t < FIGHT_AFTER)


## Where the music should be now.
func _where() -> String:
	var crown = game.crown if "crown" in game else null
	if crown != null and crown.fighting():
		if crown.phase() >= 4:
			return "red"
		if crown.called_out or crown.stage != "call":
			return "boss"
	if "deep" in game and game.deep != null and game.deep.fighting():
		return "wyrm"
	var at := _centre()
	if at == Vector2.INF:
		return place if place != "" else "moor"
	var w := place_at(at, _home)
	_home = w == "home"
	return w


## Whose music a place in the world is (world units), leaving the Rattlecrown fight aside. `was_home`: home reaches
## HOME_EDGE further for whoever is already there.
func place_at(at: Vector2, was_home := false) -> String:
	var map = game.map
	if map == null:
		return "moor"
	var t := at / TILE
	if map.sites.has("scrapyard") and map.sites["scrapyard"].has("rect"):
		var r: Rect2i = map.sites["scrapyard"]["rect"]
		if Rect2(r).has_point(t):
			return "scrapyard"
	var home_d: float = t.distance_to(Vector2(map.mouth))
	if home_d < FoePlan.SAFE + (HOME_EDGE if was_home else 0.0):
		return "home"
	for name in UNDERGROUND:
		if not map.sites.has(name):
			continue
		var k := int(map.sites[name].get("pocket", -1))
		if k < 0 or k >= map.pockets.size():
			continue
		var pk: Dictionary = map.pockets[k]
		var rx := float(pk.get("rx", 8.0)) * PLACE_GROW + PLACE_MORE
		var ry := float(pk.get("ry", 8.0)) * PLACE_GROW + PLACE_MORE
		var d: Vector2 = t - Vector2(pk["at"])
		if (d.x * d.x) / (rx * rx) + (d.y * d.y) / (ry * ry) <= 1.0:
			return "underground"
	return "moor"


## The middle of the players who are up (INF with nobody).
func _centre() -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for p in game.players:
		if is_instance_valid(p) and not p.is_down:
			sum += p.global_position
			n += 1
	return sum / float(n) if n > 0 else Vector2.INF


## Is anything (not timid) after the players, near one of them?
func _hunted() -> bool:
	var foes = game.foes if "foes" in game else null
	if foes == null:
		return false
	var reach := FIGHT_NEAR * TILE
	for k in foes.packs:
		var pack = foes.packs[k]
		if not pack.hunting():
			continue
		for e in pack.living():
			if e.get("timid") == true:
				continue
			for p in game.players:
				if is_instance_valid(p) and not p.is_down and e.global_position.distance_to(p.global_position) < reach:
					return true
	return false


func _go(want: String) -> void:
	if want == place:
		return
	var fade := AREA_FADE
	if want in ["boss", "wyrm"]:
		fade = BOSS_FADE
	elif want == "red":
		fade = RED_FADE
	elif want == "hush":
		fade = 1.5
	place = want
	_held = ""
	_play(want, fade)


func _play(what: String, fade: float) -> void:
	match what:
		"hush":
			music.stop(fade)
		"moor":
			var was: bool = music.current == Music.MOOR
			music.play(Music.MOOR, fade)
			if not was:
				music.moor_now(LandLight.dark(), _fight_t < FIGHT_AFTER)
		"home":
			music.play("base_forge", fade)
		"underground":
			music.play("underground", fade)
		"scrapyard":
			music.play("scrapyard", fade)
		"boss":
			music.play("rattlecrown_p1-3", fade)
		"red":
			music.play("rattlecrown_p4_red", fade)
		"wyrm":
			music.play("cave_boss", fade)          # (the old cave guardian's: the Shale Wyrm has none of its own yet)
