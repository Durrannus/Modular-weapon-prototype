extends SceneTree
## The goblins seen four ways (version 87). Darren's go, 30 November: the goblins face front and back as well as to
## the side, as the players do; hounds and the animals stay side-on. Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/goblin_facings.gd
##
## The Art builder's sheet (every goblin strip has its front and back, with the same frames and timing), which way
## each kind is seen as it turns (front walking down the screen, back walking up, the side mirrored for the left, and
## no flicker on the diagonal), that a fall and Flank's "behind" follow the view, and that hounds stay side-on.

const PlayerInput := preload("res://scripts/player_input.gd")
const Make := preload("res://scripts/foes/make.gd")
const Foe := preload("res://scripts/foes/foe.gd")
const SpriteOnce := preload("res://scripts/fx/sprite_once.gd")
const Art := preload("res://scripts/art.gd")
const HOME := Vector2(640, 560)
## The game's kinds and their elites that are seen four ways, and the name each goes by in the book.
const KINDS := {"goblin": "goblin", "slinger": "slinger", "scrap_brute": "brute", "shaman": "shaman"}
const ELITES := ["slinger", "scrap_brute", "shaman"]

var fails := 0
var checks := 0
var m
var p


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await physics_frame
	_book()
	await _arena_open()
	await _views()
	await _turning()
	await _walking()
	await _falls()
	await _behind()
	await _side_on()
	m.queue_free()
	await _frames(3)
	print("%s  the goblins seen four ways: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- The sheet -------------------------------------------------------------------------------

func _book() -> void:
	var book: Dictionary = Art.json(Foe.BOOK).get("enemies", {})
	var sheet: Texture2D = Art.texture(Foe.SHEET)
	_check(sheet != null, "the enemies' sheet is there")
	var img: Image = sheet.get_image() if sheet != null else null
	var names: Array = KINDS.values()
	for k in ELITES:
		names.append(str(KINDS[k]) + "_elite")
	for name in names:
		var info: Dictionary = book.get(name, {})
		var strips: Dictionary = info.get("strips", {})
		var f: Array = info.get("frame", [0, 0])
		_check(not strips.is_empty() and f.size() == 2, "%s is in the book" % name)
		var sides := 0
		for anim in strips:
			if str(anim).ends_with("_front") or str(anim).ends_with("_back"):
				continue
			sides += 1
			var side: Dictionary = strips[anim]
			for v in ["front", "back"]:
				var it: Dictionary = strips.get("%s_%s" % [anim, v], {})
				_check(not it.is_empty() and int(it.get("frames", 0)) == int(side["frames"]) and float(it.get("fps", 0)) == float(side["fps"]) and it.get("loop", true) == side.get("loop", true),
					"%s %s: it has a %s view, with the side's frames and timing" % [name, anim, v])
				if it.is_empty() or img == null:
					continue
				var box: Array = it["box"]
				_check(int(box[2]) == int(it["frames"]) * int(f[0]) and int(box[3]) == int(f[1]) and int(box[0]) + int(box[2]) <= img.get_width() and int(box[1]) + int(box[3]) <= img.get_height(),
					"%s %s_%s: its strip is on the sheet, one frame wide each" % [name, anim, v])
				var empty := 0
				for n in int(it["frames"]):
					if img.get_region(Rect2i(int(box[0]) + n * int(f[0]), int(box[1]), int(f[0]), int(f[1]))).is_invisible():
						empty += 1
				_check(empty == 0 or anim == "death", "%s %s_%s: every frame is drawn (%d empty)" % [name, anim, v, empty])
		_check(sides >= 7, "%s: all its strips (%d)" % [name, sides])
	for name in ["hound", "hound_elite", "bat"]:
		var strips: Dictionary = book.get(name, {}).get("strips", {})
		var four := false
		for anim in strips:
			four = four or str(anim).ends_with("_front")
		_check(not strips.is_empty() and not four, "%s stays side-on" % name)


# --- In the arena ----------------------------------------------------------------------------

func _arena_open() -> void:
	m = load("res://scripts/main.gd").new()
	m.inputs = [PlayerInput.make("script")]
	root.add_child(m)
	await _frames(3)
	m.spawning = false
	m._set_invincible(true)
	m.clear_enemies()
	if is_instance_valid(m.home_dummy):
		m.home_dummy.queue_free()
	p = m.player
	p.global_position = HOME
	p.reset_physics_interpolation()
	await _frames(2)


func _clear() -> void:
	for e in get_nodes_in_group("foes"):
		e.queue_free()
	await _frames(2)


func _put(kind: String, offset: Vector2, elite := false):
	var e = Make.make(kind, elite)
	e.position = p.global_position + offset
	m.world.add_child(e)
	return e


func _shown(e, facing: Vector2) -> Dictionary:
	e.facing = facing
	e.view_now = "side"
	return e._sprite()


## Every kind, and every elite of one, standing: right, left, down and up.
func _views() -> void:
	var made: Array = []
	for kind in KINDS:
		made.append([kind, false])
	for kind in ELITES:
		made.append([kind, true])
	for pair in made:
		var kind := str(pair[0])
		var e = _put(kind, Vector2(300, 0), bool(pair[1]))
		if "wait" in e:
			e.wait = 99.0
		await _frames(2)
		var label := kind + (" elite" if pair[1] else "")
		var r: Dictionary = _shown(e, Vector2.RIGHT)
		var l: Dictionary = _shown(e, Vector2.LEFT)
		var d: Dictionary = _shown(e, Vector2.DOWN)
		var u: Dictionary = _shown(e, Vector2.UP)
		_check(not r.is_empty() and str(r["shown"]) == str(r["anim"]) and not r["flip"], "%s facing right: its side, as drawn" % label)
		_check(not l.is_empty() and str(l["shown"]) == str(l["anim"]) and l["flip"], "%s facing left: its side, mirrored" % label)
		_check(not d.is_empty() and str(d["shown"]) == str(d["anim"]) + "_front" and not d["flip"], "%s facing down the screen: its front, never mirrored (%s)" % [label, str(d.get("shown"))])
		_check(not u.is_empty() and str(u["shown"]) == str(u["anim"]) + "_back" and not u["flip"], "%s facing up the screen: its back, never mirrored (%s)" % [label, str(u.get("shown"))])
		_check(d.get("tex") != r.get("tex") and u.get("tex") != r.get("tex") and d.get("tex") != u.get("tex"), "%s: three different pictures" % label)
		var drawn: float = e.body_w() / e.art_px()
		_check(drawn > 10.0 and drawn < float(Art.json(Foe.BOOK)["enemies"][e.art_name()]["frame"][0]), "%s: its width for keeping apart is what is drawn (%.0f)" % [label, drawn])
		e.queue_free()
		await _frames(1)


## Turning: it changes view past the diagonal, and does not flicker on it.
func _turning() -> void:
	await _clear()
	var e = _put("goblin", Vector2(300, 0))
	await _frames(2)
	e.facing = Vector2.RIGHT
	e.view_now = "side"
	_check(e.view() == "side", "(side to start)")
	e.facing = Vector2(1.0, 1.1).normalized()
	_check(e.view() == "side", "just past the diagonal it is still seen from the side")
	e.facing = Vector2(1.0, 1.4).normalized()
	_check(e.view() == "front", "well past it, from the front")
	e.facing = Vector2(1.0, 0.9).normalized()
	_check(e.view() == "front", "turning back just past the diagonal, still from the front")
	e.facing = Vector2(1.0, 0.7).normalized()
	_check(e.view() == "side", "well past it, from the side again")
	e.facing = Vector2(-0.2, -1.0).normalized()
	_check(e.view() == "back", "facing up the screen, from behind")
	e.facing = Vector2(0.1, 1.0).normalized()
	_check(e.view() == "front", "and round to the front")
	var flips := 0
	var was: String = e.view()
	for k in 60:
		e.facing = Vector2.from_angle(PI * 0.25 + sin(float(k) * 0.7) * 0.05)
		if e.view() != was:
			flips += 1
			was = e.view()
	_check(flips <= 1, "wobbling on the diagonal it does not flicker (%d changes)" % flips)
	e.queue_free()


## Walking: one coming down the screen at you shows its front, one going up its back, one going across its side.
func _walking() -> void:
	await _clear()
	m._set_invincible(true)
	var e = _put("goblin", Vector2(0, -260))
	await _frames(40)
	var sp: Dictionary = e._sprite()
	_check(str(sp.get("anim", "")) == "move" and str(sp.get("shown", "")) == "move_front", "a goblin coming down the screen at you walks towards you, front on (%s)" % str(sp.get("shown")))
	e.queue_free()
	await _frames(2)
	e = _put("slinger", Vector2(0, 40))
	e.reload = 99.0
	await _frames(30)
	sp = e._sprite()
	_check(str(sp.get("shown", "")).ends_with("_back") or str(sp.get("shown", "")).ends_with("_front"), "a slinger backing off down the screen is seen front or back (%s, facing %s)" % [str(sp.get("shown")), str(e.facing)])
	e.queue_free()
	await _frames(2)
	e = _put("goblin", Vector2(260, 0))
	await _frames(40)
	sp = e._sprite()
	_check(str(sp.get("shown", "")) == "move" and sp.get("flip", false), "one coming across from the right walks side-on, mirrored (%s)" % str(sp.get("shown")))
	e.queue_free()
	await _frames(2)
	# Walking away up the screen (to a spot, as it does about its day).
	e = _put("goblin", Vector2(0, 300))
	await _frames(2)
	e.facing = Vector2.UP
	e.velocity = Vector2.ZERO
	_check(str(_shown(e, Vector2.UP)["shown"]).ends_with("_back"), "one walking away up the screen shows its back")
	e.queue_free()


## A fall goes the way it is seen.
func _falls() -> void:
	await _clear()
	for v in [[Vector2.DOWN, "death_front"], [Vector2.UP, "death_back"], [Vector2.RIGHT, "death"]]:
		var e = _put("goblin", Vector2(300, 0))
		await _frames(2)
		e.facing = v[0]
		e.view_now = "side"
		e.view()
		var want: Texture2D = e._art_tex(str(v[1]))
		var parent: Node = e.get_parent()
		e.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(1)
		var found := false
		for c in parent.get_children():
			if c is SpriteOnce and c.texture == want:
				found = true
				_check(not c.flip, "(not mirrored)")
		_check(found, "a goblin facing %s falls in its %s picture" % [str(v[0]), str(v[1])])
		await _frames(30)


## Flank's "behind" follows the view: from the front its back is up the screen, from behind down.
func _behind() -> void:
	await _clear()
	var e = _put("scrap_brute", Vector2(300, 0))
	await _frames(2)
	var at: Vector2 = e.global_position
	e.facing = Vector2.DOWN
	e.view_now = "side"
	_check(e.behind(at + Vector2(0, -40)) and not e.behind(at + Vector2(0, 40)) and not e.behind(at + Vector2(-40, 0)), "seen from the front, behind it is up the screen")
	e.facing = Vector2.UP
	e.view_now = "side"
	_check(e.behind(at + Vector2(0, 40)) and not e.behind(at + Vector2(0, -40)), "seen from behind, behind it is down the screen")
	e.facing = Vector2.RIGHT
	e.view_now = "side"
	_check(e.behind(at + Vector2(-40, 0)) and not e.behind(at + Vector2(40, 0)), "side-on, as before")
	e.queue_free()


## Hounds stay side-on.
func _side_on() -> void:
	await _clear()
	var h = _put("hound", Vector2(300, 0))
	await _frames(2)
	var d: Dictionary = _shown(h, Vector2.DOWN)
	_check(not d.is_empty() and str(d["shown"]) == str(d["anim"]), "a hound facing down the screen is still drawn side-on")
	h.facing = Vector2.DOWN
	_check(h.behind(h.global_position + Vector2(-40, 0)), "and its back is still to the side")
	h.queue_free()
	await _frames(2)
