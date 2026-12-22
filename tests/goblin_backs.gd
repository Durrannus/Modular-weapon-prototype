extends SceneTree
## The goblins seen from behind (version 89). Darren, 30 November: the goblins' own pictures are the view from the
## front and the side, and a goblin that turns its back on the camera is seen from behind; hounds and the animals are
## drawn as before. Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/goblin_backs.gd
##
## The Art builder's sheet (every goblin strip has its `_back`, the same figure turned round, and no other new view),
## when each kind turns its back and which way round it is then drawn (its weapon on the side it faces, on the very
## pixels the front view stood on), that one walking straight up or down the screen keeps its side, that a blow, a
## fall and Flank's "behind" follow the view, and that hounds are untouched.
##
## Version 115: the new look's goblins (PixelLab, tools/new_art/cut_cast.py) are drawn from the side (facing right,
## mirrored for left), the back and the FRONT, each strip a picture of its own ("views": "four"). Seen going up the
## screen they show their back and coming down it their front, neither mirrored; across the screen their side.
##
## Version 118: Darren's approved attack, hurt and death moves (tools/new_art/cut_goblin_moves.py) fitted to each
## kind's own times (`_moves`): the drawn wind-up ends as the blow lands, the blow plays on through what follows, the
## fall is drawn at the goblin's own size and lies a moment, the elite slinger throws his own boulder, slower.
##
## Version 119: the hounds are Darren's approved PixelLab hounds, drawn by facing (`_hounds`).

const PlayerInput := preload("res://scripts/player_input.gd")
const Make := preload("res://scripts/foes/make.gd")
const Foe := preload("res://scripts/foes/foe.gd")
const SpriteOnce := preload("res://scripts/fx/sprite_once.gd")
const Art := preload("res://scripts/art.gd")
const Rock := preload("res://scripts/foes/rock.gd")
const Slinger := preload("res://scripts/foes/slinger.gd")
const Hound := preload("res://scripts/foes/hound.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const HOME := Vector2(640, 560)
## The game's kinds that turn their backs, and the name each goes by in the book.
const KINDS := {"goblin": "goblin", "slinger": "slinger", "scrap_brute": "brute", "shaman": "shaman"}
const ELITES := ["slinger", "scrap_brute", "shaman"]
## Each kind's blow, as its book names it.
const BLOWS := {"goblin": ["windup", "chop"], "slinger": ["windup", "throw"], "scrap_brute": ["windup", "swing"], "shaman": ["cast"]}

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
	await _blows()
	await _falls()
	await _moves()
	await _behind()
	await _hounds()
	m.queue_free()
	await _frames(3)
	print("%s  the goblins seen from behind: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


# --- The sheet -------------------------------------------------------------------------------

func _names() -> Array:
	var names: Array = KINDS.values()
	for k in ELITES:
		names.append(str(KINDS[k]) + "_elite")
	return names


func _book() -> void:
	var book: Dictionary = Art.json(Foe.BOOK).get("enemies", {})
	for name in _names():
		var info: Dictionary = book.get(name, {})
		var strips: Dictionary = info.get("strips", {})
		var f: Array = info.get("frame", [0, 0])
		_check(not strips.is_empty() and f.size() == 2, "%s is in the book" % name)
		_check(str(info.get("views", "")) == "four", "%s is drawn from the side, the back and the front" % name)
		var plain := 0
		for anim in strips:
			if str(anim).ends_with("_back") or str(anim).ends_with("_front"):
				var of := str(anim).trim_suffix("_back").trim_suffix("_front")
				_check(strips.has(of), "%s %s: it is another view of a strip it has" % [name, anim])
				continue
			plain += 1
			var side: Dictionary = strips[anim]
			var length := float(side["frames"]) / float(side["fps"])
			for v in ["", "_back", "_front"]:
				var it: Dictionary = strips.get(anim + v, {})
				# Version 118: a drawn move may have more or fewer frames in one view than another (each frame with
				# its own time, "ms"); every view still lasts as long as the side's (foe.gd _fit plays them by share).
				var same: bool = not it.is_empty() and it.get("loop", true) == side.get("loop", true)
				if same and int(it.get("frames", 0)) != int(side["frames"]):
					same = it.has("ms") and side.has("ms")
				if same:
					same = absf(float(it["frames"]) / float(it["fps"]) - length) < 0.002
				_check(same, "%s %s%s: it is there, as long as the side's (%d frames)" % [name, anim, v, int(it.get("frames", 0))])
				var ms: Array = it.get("ms", [])
				if not ms.is_empty():
					var total := 0.0
					for m in ms:
						total += float(m)
					_check(ms.size() == int(it["frames"]) and absf(total / 1000.0 - float(it["frames"]) / float(it["fps"])) < 0.002,
						"%s %s%s: a time for each frame, adding up to its length" % [name, anim, v])
				if it.is_empty():
					continue
				var tex: Texture2D = Art.texture(str(it.get("file", "")))
				var fits := tex != null and tex.get_width() == int(it["frames"]) * int(f[0]) and tex.get_height() == int(f[1])
				_check(fits, "%s %s%s: its picture is one frame wide each" % [name, anim, v])
				if not fits:
					continue
				var img := tex.get_image()
				if img.is_compressed():
					img.decompress()
				var empty := 0
				for n in int(it["frames"]):
					if img.get_region(Rect2i(n * int(f[0]), 0, int(f[0]), int(f[1]))).is_invisible():
						empty += 1
				_check(empty == 0, "%s %s%s: every frame is drawn (%d empty)" % [name, anim, v, empty])
		_check(plain >= 8, "%s: all its strips (%d)" % [name, plain])
	for name in ["hound", "hound_elite", "bat", "ward", "ward_big"]:
		var strips: Dictionary = book.get(name, {}).get("strips", {})
		var turned := false
		for anim in strips:
			turned = turned or str(anim).ends_with("_back") or str(anim).ends_with("_front")
		_check(not strips.is_empty() and not turned, "%s has the one view, as before" % name)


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
	for e in m.world.get_children():
		if e is Foe:
			e.queue_free()
	await _frames(2)


func _put(kind: String, offset: Vector2, elite := false):
	var e = Make.make(kind, elite)
	e.position = p.global_position + offset
	m.world.add_child(e)
	return e


## What it shows facing this way, from a fresh start (facing right, from the front).
func _seen(e, facing: Vector2) -> Dictionary:
	e.back_now = false
	e.front_now = false
	e.left_now = false
	e.facing = facing.normalized()
	return e._sprite()


## Where the first frame of what it shows lands, about its feet: the drawn pixels as "x,y" keys (art pixels).
func _cover(sp: Dictionary) -> Dictionary:
	var out := {}
	var tex: Texture2D = sp.get("tex")
	if tex == null:
		return out
	var img := tex.get_image()
	if img == null:
		return out
	if img.is_compressed():
		img.decompress()
	var fw := img.get_width() / maxi(int(sp["frames"]), 1)
	var o: Vector2 = sp["origin"]
	for y in img.get_height():
		for x in fw:
			if img.get_pixel(x, y).a > 0.0:
				var at := (o.x - 1.0 - float(x)) if sp["flip"] else (float(x) - o.x)
				out["%d,%d" % [int(at), int(float(y) - o.y)]] = true
	return out


## The lowest drawn row of the first frame of one of its strips, about its feet (art pixels).
func _stand_low(e, anim: String) -> int:
	var info: Dictionary = e._art_info()
	var tex: Texture2D = e._art_tex(anim)
	if tex == null:
		return 999
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var f: Array = info["frame"]
	var used := img.get_region(Rect2i(0, 0, int(f[0]), int(f[1]))).get_used_rect()
	return used.end.y - 1 - int(info["origin_feet"][1])


func _same(a: Dictionary, b: Dictionary) -> int:
	var off := 0
	for k in a:
		if not b.has(k):
			off += 1
	for k in b:
		if not a.has(k):
			off += 1
	return off


## The lowest row of what is drawn (its feet), as the x's it covers.
func _foot_row(cover: Dictionary) -> Array:
	var low := -999
	for k in cover:
		low = maxi(low, int(str(k).split(",")[1]))
	var xs: Array = []
	for k in cover:
		var at: PackedStringArray = str(k).split(",")
		if int(at[1]) == low:
			xs.append(int(at[0]))
	xs.sort()
	return [low, xs]


## Every kind, and every elite of one: which strip it shows facing each way, and which way round.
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
		_check(e.turns(), "%s is a kind that turns its back" % label)
		var r: Dictionary = _seen(e, Vector2(1, 0))
		var l: Dictionary = _seen(e, Vector2(-1, 0))
		var dr: Dictionary = _seen(e, Vector2(1, 1))
		var dl: Dictionary = _seen(e, Vector2(-1, 1))
		var ur: Dictionary = _seen(e, Vector2(1, -1))
		var ul: Dictionary = _seen(e, Vector2(-1, -1))
		var u: Dictionary = _seen(e, Vector2(0, -1))
		var d: Dictionary = _seen(e, Vector2(0, 1))
		var anim := str(r.get("anim", ""))
		_check(not r.is_empty() and str(r["shown"]) == anim and not r["flip"], "%s facing right: its side, as drawn" % label)
		_check(not l.is_empty() and str(l["shown"]) == anim and l["flip"], "%s facing left: its side, mirrored" % label)
		_check(str(dr.get("shown")) == anim + "_front" and str(dl.get("shown")) == anim + "_front" and str(d.get("shown")) == anim + "_front" and not dr["flip"] and not dl["flip"] and not d["flip"],
			"%s facing down the screen: its front, never mirrored (%s, %s, %s)" % [label, str(dr.get("shown")), str(dl.get("shown")), str(d.get("shown"))])
		_check(str(ur.get("shown")) == anim + "_back" and str(ul.get("shown")) == anim + "_back" and str(u.get("shown")) == anim + "_back" and not ur["flip"] and not ul["flip"] and not u["flip"],
			"%s facing up the screen: its back, never mirrored (%s, %s, %s)" % [label, str(ur.get("shown")), str(ul.get("shown")), str(u.get("shown"))])
		_check(ur.get("tex") != r.get("tex") and d.get("tex") != r.get("tex") and d.get("tex") != ur.get("tex") and ur.get("tex") != null and d.get("tex") != null, "%s: its side, back and front are three pictures" % label)
		var side_r := _cover(r)
		var side_l := _cover(l)
		var back := _cover(u)
		var front := _cover(d)
		_check(side_r.size() > 100 and back.size() > 100 and front.size() > 100, "(%s: its pictures can be read, %d, %d and %d pixels)" % [label, side_r.size(), back.size(), front.size()])
		# Its feet stay on the ground when it turns: standing, every view's lowest row is within a pixel of the others'.
		var lows: Array = []
		for v in ["", "_back", "_front"]:
			lows.append(_stand_low(e, "idle" + v))
		_check(lows.max() - lows.min() <= 1, "%s: standing, its feet stay where they are when it turns (%s)" % [label, str(lows)])
		# The side picture has its weapon on one side: facing left must not be the same picture as facing right.
		_check(_same(side_r, side_l) > 20, "(%s: its side is not the same both ways round)" % label)
		# For keeping apart, its width is its standing frame's, as before (version 118's frames grew round the drawn
		# moves: a raised club, a body lying down; "stand_w" is the width it had standing).
		var info: Dictionary = Art.json(Foe.BOOK)["enemies"][e.art_name()]
		var f: Array = info["frame"]
		_check(int(info.get("stand_w", 0)) > 0 and int(info["stand_w"]) <= int(f[0]) and is_equal_approx(e.body_w(), float(info["stand_w"]) * e.art_px() * 0.8),
			"%s: the room it keeps is its standing frame's, as before" % label)
		e.queue_free()
		await _frames(1)


## Turning: it turns its back facing well up the screen and round again facing well off it, with no flicker between;
## and it only changes side when it clearly faces the other one.
func _turning() -> void:
	await _clear()
	var e = _put("goblin", Vector2(300, 0))
	await _frames(2)
	_seen(e, Vector2.RIGHT)
	_check(not e.back_now and not e.left_now, "(from the side, facing right, to start)")
	e.facing = Vector2.from_angle(deg_to_rad(-15.0))
	e._sprite()
	_check(not e.back_now, "facing a little up the screen it is still seen from the side")
	e.facing = Vector2.from_angle(deg_to_rad(-30.0))
	e._sprite()
	_check(e.back_now, "facing well up the screen it turns its back")
	e.facing = Vector2.from_angle(deg_to_rad(-15.0))
	e._sprite()
	_check(e.back_now, "turning a little back down, still its back")
	e.facing = Vector2.from_angle(deg_to_rad(-5.0))
	e._sprite()
	_check(not e.back_now, "facing across the screen, from the side again")
	var changes := 0
	var was: bool = e.back_now
	for k in 80:
		e.facing = Vector2.from_angle(deg_to_rad(-17.0) + sin(float(k) * 0.7) * 0.06)
		e._sprite()
		if e.back_now != was:
			changes += 1
			was = e.back_now
	_check(changes <= 1, "wobbling on that slant it does not flicker (%d changes)" % changes)
	# The same coming down the screen, with its front (version 115).
	_seen(e, Vector2.RIGHT)
	e.facing = Vector2.from_angle(deg_to_rad(15.0))
	e._sprite()
	_check(not e.front_now, "facing a little down the screen it is still seen from the side")
	e.facing = Vector2.from_angle(deg_to_rad(30.0))
	e._sprite()
	_check(e.front_now, "facing well down the screen it shows its front")
	e.facing = Vector2.from_angle(deg_to_rad(15.0))
	e._sprite()
	_check(e.front_now, "turning a little back across, still its front")
	e.facing = Vector2.from_angle(deg_to_rad(5.0))
	e._sprite()
	_check(not e.front_now, "facing across the screen, its side again")
	# Straight up or down the screen with a little drift: it keeps its side.
	for way in [Vector2.UP, Vector2.DOWN]:
		for start in [Vector2.RIGHT, Vector2.LEFT]:
			_seen(e, start)
			e.facing = start
			e._sprite()
			var side: bool = e.left_now
			var flips := 0
			var mirrored: bool = e._sprite()["flip"]
			for k in 80:
				e.facing = Vector2(sin(float(k) * 1.3) * 0.12, way.y).normalized()
				var sp: Dictionary = e._sprite()
				if e.left_now != side:
					flips += 1
					side = e.left_now
				if k > 0 and bool(sp["flip"]) != mirrored:
					flips += 1
				mirrored = bool(sp["flip"])
			_check(flips == 0, "walking straight %s the screen from facing %s, it keeps its side (%d flips)" % ["up" if way.y < 0.0 else "down", "left" if start.x < 0.0 else "right", flips])
	_seen(e, Vector2.RIGHT)
	e.facing = Vector2(-0.2, -1.0).normalized()
	e._sprite()
	_check(not e.left_now, "facing a little to the left it has not turned to that side")
	e.facing = Vector2(-0.5, -1.0).normalized()
	e._sprite()
	_check(e.left_now, "facing clearly to the left it has")
	e.queue_free()


## Walking: one coming down the screen at you shows its front, one going up the screen its back, one across its side.
func _walking() -> void:
	await _clear()
	m._set_invincible(true)
	var e = _put("goblin", Vector2(20, -260))
	await _frames(40)
	var sp: Dictionary = e._sprite()
	_check(str(sp.get("anim", "")) == "move" and str(sp.get("shown", "")) == "move_front", "a goblin coming down the screen at you walks front on (%s)" % str(sp.get("shown")))
	e.queue_free()
	await _frames(2)
	e = _put("goblin", Vector2(-20, 260))
	await _frames(40)
	sp = e._sprite()
	_check(str(sp.get("anim", "")) == "move" and str(sp.get("shown", "")) == "move_back", "one going up the screen at you shows its back (%s)" % str(sp.get("shown")))
	e.queue_free()
	await _frames(2)
	e = _put("goblin", Vector2(260, 0))
	await _frames(40)
	sp = e._sprite()
	_check(str(sp.get("shown", "")) == "move" and sp.get("flip", false), "one coming across from the right walks side on, mirrored (%s)" % str(sp.get("shown")))
	e.queue_free()
	await _frames(2)


## A blow goes at its target: from below you a goblin strikes in its back view.
func _blows() -> void:
	await _clear()
	m._set_invincible(true)
	for kind in BLOWS:
		for side in [1.0, -1.0]:
			# It stands below the player and to one side, so the player is up the screen and to the other.
			var e = _put(kind, Vector2(-side * 34.0, 60.0))
			var seen := {}
			for k in 420:
				await physics_frame
				if not is_instance_valid(e):
					break
				var sp: Dictionary = e._sprite()
				if str(sp.get("anim", "")) in BLOWS[kind] and not seen.has(sp["anim"]):
					seen[sp["anim"]] = [str(sp.get("shown")), bool(sp.get("flip")), e.facing]
				if seen.size() == (BLOWS[kind] as Array).size():
					break
			_check(seen.size() == (BLOWS[kind] as Array).size(), "%s below you, you to its %s: it strikes (%s)" % [kind, "right" if side > 0.0 else "left", str(seen.keys())])
			for anim in seen:
				var it: Array = seen[anim]
				if (it[2] as Vector2).y < -Foe.BACK_ON and absf((it[2] as Vector2).x) > Foe.SIDE_DEAD:
					_check(str(it[0]) == str(anim) + "_back" and not bool(it[1]),
						"%s %s at you up the screen and to its %s: its back view (%s, mirrored %s)" % [kind, anim, "right" if side > 0.0 else "left", str(it[0]), str(it[1])])
			if is_instance_valid(e):
				e.queue_free()
			await _frames(3)


## A fall goes the way it is seen.
func _falls() -> void:
	await _clear()
	for v in [[Vector2(0.3, -1.0), "death_back", false], [Vector2(-0.3, -1.0), "death_back", false], [Vector2(1.0, 0.2), "death", false], [Vector2(-1.0, 0.2), "death", true], [Vector2(0.3, 1.0), "death_front", false]]:
		var e = _put("goblin", Vector2(300, 0))
		await _frames(2)
		_seen(e, v[0])
		var want: Texture2D = e._art_tex(str(v[1]))
		var parent: Node = e.get_parent()
		var before := parent.get_children()      # (the last one's body may still lie there: version 118's falls last longer)
		e.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(1)
		var found := false
		for c in parent.get_children():
			if c is SpriteOnce and c.texture == want and not before.has(c):
				found = true
				_check(c.flip == bool(v[2]), "a goblin facing %s falls the way round it stood" % str(v[0]))
		_check(found, "a goblin facing %s falls in its %s picture" % [str(v[0]), str(v[1])])
		await _frames(30)


## Version 118's approved moves, fitted to the game's own times.
func _moves() -> void:
	await _clear()
	# A strip may give each frame its own time.
	var st := {"frames": 3, "fps": 10.0, "ms": [100, 50, 150]}
	_check(Art.strip_frame(st, 0.0) == 0 and Art.strip_frame(st, 0.12) == 1 and Art.strip_frame(st, 0.16) == 2 and Art.strip_frame(st, 9.0) == 2,
		"a strip with a time for each frame shows each for its own time, then stays on its last")
	_check(Art.strip_frame(st, 0.31, true) == 0, "a looping one goes round")
	_check(Art.strip_frame({"frames": 4, "fps": 8.0}, 0.3) == 2 and Art.strip_frame({"frames": 4, "fps": 8.0}, 0.9, true) == 7,
		"one without shows fps frames a second, as before")
	# Each wind-up is drawn up to the blow: its last frame shows just before the blow, the blow's first as it lands.
	var cases := [["goblin", false, "windup", "chop", "WINDUP"], ["slinger", false, "windup", "throw", "WINDUP"],
		["slinger", true, "windup", "throw", "ELITE_WINDUP"], ["scrap_brute", false, "windup", "swing", "WINDUP"],
		["scrap_brute", true, "windup", "swing", "WINDUP"], ["shaman", false, "cast", "", "CAST_TIME"], ["shaman", true, "cast", "", "CAST_TIME"]]
	for c in cases:
		var e = _put(str(c[0]), Vector2(0, 220), bool(c[1]))
		await _frames(2)
		var label := "%s%s" % [c[0], " elite" if c[1] else ""]
		var wind: float = e.get(str(c[4]))
		for face in [Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			_seen(e, face)
			e.hit_anim = 99.0
			e.startled = 0.0
			e.mode = str(c[2])
			e.mode_t = wind
			var first: Dictionary = e._sprite()
			e.mode_t = wind * 0.01
			var last: Dictionary = e._sprite()
			_check(str(first.get("anim")) == str(c[2]) and int(first.get("frame", -1)) == 0 and int(last.get("frame", -1)) == int(last.get("frames", 0)) - 1 and int(last["frames"]) >= 4,
				"%s facing %s: its drawn wind-up runs from its first frame to its last over the wind-up (%d of %d)" % [label, str(face), int(last.get("frame", -1)), int(last.get("frames", 0))])
			if str(c[3]) != "":
				e.mode = str(c[3])
				e.mode_t = {"chop": e.get("CHOP_TIME"), "throw": e.get("THROW_TIME"), "swing": e.get("SWING_TIME")}[str(c[3])]
				var blow: Dictionary = e._sprite()
				_check(str(blow.get("anim")) == str(c[3]) and int(blow.get("frame", -1)) == 0, "%s facing %s: the blow's first frame as it lands" % [label, str(face)])
		# What comes after the blow goes on from it.
		_seen(e, Vector2.RIGHT)
		if str(c[0]) == "goblin":
			e.mode = "rest"
			e.mode_t = e.REST * 0.5
			var rest: Dictionary = e._sprite()
			e.mode_t = 0.01
			var end: Dictionary = e._sprite()
			_check(str(rest.get("anim")) == "chop" and int(rest["frame"]) > 0 and int(end["frame"]) == int(end["frames"]) - 1,
				"a goblin's stab plays on through its rest and stays drawn back (%d, %d)" % [int(rest.get("frame", -1)), int(end.get("frame", -1))])
		elif str(c[0]) == "scrap_brute":
			e.mode = "open"
			e.after_swing = true
			var open: Dictionary = e._sprite()
			_check(str(open.get("anim")) == "swing" and int(open["frame"]) == int(open["frames"]) - 1, "%s: Open after a swing, it stays as the swing ended, the club down" % label)
			e.after_swing = false
			_check(str(e._sprite().get("anim")) == "open", "%s: Open after a bash, as before" % label)
			e.mode = "windup"
			e.mode_t = 0.2
			e.hit_anim = 0.0
			_check(str(e._sprite().get("anim")) == "windup", "%s: a hit does not hide its wind-up" % label)
			e.hit_anim = 99.0
		elif str(c[0]) == "shaman":
			e.mode = "move"
			e.velocity = Vector2.ZERO
			e.cast_done_at = e.anim_time - 0.01
			var rel: Dictionary = e._sprite()
			_check(str(rel.get("anim")) == "release" and int(rel["frame"]) == 0, "%s: as the bat comes, the staff points (the drawn cast's end)" % label)
			e.cast_done_at = e.anim_time - 1.0
			_check(str(e._sprite().get("anim")) == "idle", "%s: then it stands as before" % label)
		e.mode = "idle"
		e.queue_free()
		await _frames(2)
	# The fall is drawn at the goblin's own size, each frame for its own time, and its body lies a moment.
	for elite in [false, true]:
		var e = _put("scrap_brute", Vector2(300, 0), elite)
		await _frames(2)
		var px: float = e.art_px()
		var parent: Node = e.get_parent()
		var before := parent.get_children()
		e.take_hit(99999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(1)
		var fall = null
		for c in parent.get_children():
			if c is SpriteOnce and not before.has(c) and c.frames == 8:
				fall = c
		_check(fall != null and is_equal_approx(fall.size * Art.PIXEL, px) and fall.ms.size() == 8 and fall.hold > 0.0,
			"a brute%s falls at its own size (%.2f world units a pixel), its fall drawn in eight frames, then lies a moment" % [" elite" if elite else "", px])
	# The elite slinger heaves his own boulder, slower than a pebble, from his hands.
	var s = _put("slinger", Vector2(0, 160), true)
	await _frames(2)
	s.target = p
	s._throw()
	var rock = null
	for c in s.get_parent().get_children():
		if c is Rock and c.kind == "rock":
			rock = c
	_check(not Foe.shot("big_rock").is_empty(), "the elite slinger's boulder is in the book")
	# Version 140: it turns in 16 small steps, as fast as its four quarter turns did (4 frames at 6 a second).
	var boulder: Dictionary = Foe.shot("big_rock")
	var strip: Texture2D = boulder.get("tex")
	var frames := int(boulder.get("frames", 0))
	_check(frames == 16 and strip != null and strip.get_width() == frames * strip.get_height()
		and is_equal_approx(float(frames) / float(boulder.get("fps", 1)), 4.0 / 6.0),
		"it turns in %d small steps, once round in %.2f s as before" % [frames, float(frames) / float(boulder.get("fps", 1))])
	_check(rock != null and is_equal_approx(rock.px, s.art_px()) and rock.lift > 30.0 and rock.flight == Slinger.ELITE_FLIGHT and Slinger.ELITE_FLIGHT > Slinger.FLIGHT * 2.0,
		"he throws it at his own size from over his head, slower than a pebble (%.2f s against %.2f)" % [Slinger.ELITE_FLIGHT, Slinger.FLIGHT])
	if rock != null:
		rock.queue_free()
	s.queue_free()
	await _frames(2)


## Flank's "behind" follows the view: seen from behind, its back is down the screen.
func _behind() -> void:
	await _clear()
	var e = _put("scrap_brute", Vector2(300, 0))
	await _frames(2)
	var at: Vector2 = e.global_position
	_seen(e, Vector2.UP)
	_check(e.behind(at + Vector2(0, 40)) and not e.behind(at + Vector2(0, -40)), "seen from behind, behind it is down the screen")
	_seen(e, Vector2.RIGHT)
	_check(e.behind(at + Vector2(-40, 0)) and not e.behind(at + Vector2(40, 0)), "facing right, behind it is to the left, as before")
	_seen(e, Vector2.LEFT)
	_check(e.behind(at + Vector2(40, 0)) and not e.behind(at + Vector2(-40, 0)), "facing left, to the right, as before")
	_seen(e, Vector2.DOWN)
	_check(e.behind(at + Vector2(0, -40)) and not e.behind(at + Vector2(0, 40)), "seen from the front (version 115), behind it is up the screen")
	e.queue_free()


## Version 119: Darren's approved hounds (tools/new_art/cut_hounds.py), drawn by facing: standing and walking in all
## eight facings, the rest from the front, the side (mirrored for the left; a slant shows the side) and behind; drawn
## running the way it runs, never the way a blow knocks it; the attack cut into its crouch, lunge and landing, each over
## the hound's own time; asleep it lies down, sleeps and gets up, and startled awake it jumps up; it falls the way it is
## seen, at its own size; the leader is drawn as drawn and howls; Flank's "behind" is away from the way it is drawn.
func _hounds() -> void:
	await _clear()
	var book: Dictionary = Art.json(Foe.BOOK).get("enemies", {})
	for name in ["hound", "hound_elite", "scrap_hound"]:
		var e: Dictionary = book.get(name, {})
		var bad := []
		var anims := ["idle", "move", "crouch", "lunge", "land", "hit", "death", "liedown", "sleep", "wake"]
		if name == "hound_elite":
			anims.append("howl")
		for anim in anims:
			var views: Array = Hound.VIEW8 if anim in ["idle", "move"] else ["", "_s", "_n"]
			for v in views:
				var st: Dictionary = e.get("strips", {}).get(anim + v, {})
				var tex: Texture2D = Art.texture(str(st["file"])) if st.has("file") else null
				if tex == null or tex.get_width() != int(e["frame"][0]) * int(st["frames"]) or tex.get_height() != int(e["frame"][1]):
					bad.append(anim + v)
		_check(e.get("views", "") == "eight" and is_equal_approx(float(e.get("px", 0.0)), 0.8) and bad.is_empty(), "%s: every strip from every side it is drawn from, the right size %s" % [name, bad])
	_check(bool(book["hound_elite"].get("drawn_big", false)) and float(book["hound_elite"].get("drawn_share", 0.0)) > 1.0, "the leader is drawn bigger than the snow hound by the art thread, and the game draws it as drawn")

	var h = _put("hound", Vector2(300, 0))
	await _frames(2)
	h.set_physics_process(false)
	h.velocity = Vector2.ZERO
	h.knock = Vector2.ZERO
	h.hit_anim = 99.0
	h._set_mode("idle")
	_check(not h.turns(), "a hound is not a kind that turns its back the goblins' way")
	var wrong := []
	for i in 8:
		h.view8 = -1
		h.facing = Vector2.from_angle(float(i) * PI / 4.0)
		h._look8()
		var sp: Dictionary = h._sprite()
		if str(sp.get("shown", "")) != "idle" + str(Hound.VIEW8[i]) or bool(sp.get("flip", true)):
			wrong.append(i)
	_check(wrong.is_empty(), "standing, it is drawn in each of its eight facings, none mirrored %s" % [wrong])
	h.view8 = -1
	h.facing = Vector2.RIGHT
	h._look8()
	h.facing = Vector2.from_angle(PI / 8.0 + 0.1)
	h._look8()
	var kept: bool = h.view8 == 0
	h.facing = Vector2.from_angle(PI / 4.0)
	h._look8()
	_check(kept and h.view8 == 1, "a little past the edge of an eighth it keeps its facing; further, it turns")
	h.facing = Vector2.UP
	h.velocity = Vector2(150, 0)
	h._look8()
	var sp2: Dictionary = h._sprite()
	_check(str(sp2["shown"]) == "move" and not bool(sp2["flip"]), "circling you (facing you, running across), it is drawn running the way it goes")
	h.knock = Vector2(-500, 0)
	h.velocity = Vector2(150, 0) + h.knock
	h._look8()
	_check(h.view8 == 0, "a blow knocking it back does not turn it round")
	h.knock = Vector2.ZERO
	h.velocity = Vector2.ZERO

	# The attack: crouch, lunge and landing, each over the hound's own time, from each side.
	h._set_mode("crouch", Hound.CROUCH_TIME)
	var ok := true
	for c in [[Vector2.LEFT, "crouch", true], [Vector2(-1, 1), "crouch", true], [Vector2(1, -1), "crouch", false], [Vector2.DOWN, "crouch_s", false], [Vector2.UP, "crouch_n", false]]:
		h.view8 = -1
		h.facing = (c[0] as Vector2).normalized()
		h._look8()
		var cs: Dictionary = h._sprite()
		ok = ok and str(cs["shown"]) == c[1] and bool(cs["flip"]) == c[2]
	_check(ok, "its crouch is seen from the side (mirrored for the left, the side for a slant), the front or behind")
	h.view8 = -1
	h.facing = Vector2.RIGHT
	h._look8()
	var first: int = h._sprite()["frame"]
	h.mode_t = 0.001
	var last: int = h._sprite()["frame"]
	_check(first == 0 and last == int(book["hound"]["strips"]["crouch"]["frames"]) - 1, "the drawn crouch plays over the crouch's own time (%d to %d)" % [first, last])
	h._set_mode("lunge")
	h.lunge_left = Hound.LUNGE_DIST
	var ls: Dictionary = h._sprite()
	h.lunge_left = 1.0
	var le: Dictionary = h._sprite()
	_check(str(ls["anim"]) == "lunge" and int(ls["frame"]) == 0 and int(le["frame"]) == int(book["hound"]["strips"]["lunge"]["frames"]) - 1, "the lunge over the leap")
	h._recover(Hound.RECOVER_TIME)
	var land: Dictionary = h._sprite()
	h.mode_t = Hound.RECOVER_TIME - Hound.LAND_TIME - 0.05
	_check(str(land["anim"]) == "land" and int(land["frame"]) == 0 and str(h._sprite()["anim"]) == "idle", "it lands as it gathers itself, then stands")
	h._set_mode("idle")

	# Asleep: it lies down, sleeps, gets up; startled awake it jumps up.
	var pk = Pack.new()
	pk.members = [h]
	h.pack = pk
	h._set_life("sleep", 10.0)
	var down: String = h._sprite()["anim"]
	h.life_t = 10.0 - h._length("liedown") - 0.2
	var asleep: String = h._sprite()["anim"]
	h.life_t = 0.3
	var up: String = h._sprite()["anim"]
	_check(down == "liedown" and asleep == "sleep" and up == "wake", "asleep it lies down, sleeps and gets up at the end (%s, %s, %s)" % [down, asleep, up])
	h.life_t = 5.0
	h.noticed(false)
	_check(h.startled > 0.0 and str(h._sprite()["anim"]) == "wake", "woken by you, it jumps up")
	h.startled = 0.0
	h.pack = null

	# It falls the way it is seen, at its own size, and lies a moment.
	h.view8 = -1
	h.facing = Vector2.DOWN
	h._look8()
	_check(h.behind(h.global_position + Vector2(0, -40)) and not h.behind(h.global_position + Vector2(0, 40)), "facing down the screen, behind it is up the screen")
	var before := {}
	for c in m.world.get_children():
		before[c] = true
	var px: float = h.art_px()
	h._die()
	await _frames(1)
	var fall = null
	for c in m.world.get_children():
		if c is SpriteOnce and not before.has(c):
			fall = c
	var ds: Dictionary = book["hound"]["strips"]["death_s"]
	_check(fall != null and fall.texture == Art.texture(str(ds["file"])) and is_equal_approx(fall.size, px / Art.PIXEL) and fall.hold > 0.0 and fall.ms.size() == int(ds["frames"]), "it falls the way it is seen (from the front), at its own size, and lies a moment")
	if fall != null:
		fall.queue_free()

	# The leader: drawn as drawn, its reach the elite's; it howls from the side, the front or behind.
	var ld = _put("hound", Vector2(300, 0), true)
	await _frames(2)
	ld.set_physics_process(false)
	ld.velocity = Vector2.ZERO
	ld.hit_anim = 99.0
	_check(ld.art_name() == "hound_elite" and is_equal_approx(ld.art_scale, 1.0) and ld.radius > 11.0 * 1.4, "the leader is drawn as drawn (%.2f), its reach the elite's" % ld.art_scale)
	ld._set_mode("howl", Hound.HOWL_TIME)
	ld.view8 = -1
	ld.facing = Vector2.DOWN
	ld._look8()
	var hs: Dictionary = ld._sprite()
	ld.mode_t = 0.001
	_check(str(hs["shown"]) == "howl_s" and int(hs["frame"]) == 0 and int(ld._sprite()["frame"]) == int(book["hound_elite"]["strips"]["howl"]["frames"]) - 1, "it howls (from the front), over the howl's own time")
	ld.queue_free()
	var wd = _put("scrap_hound", Vector2(300, 0))
	await _frames(2)
	_check(wd.art_name() == "scrap_hound" and str(wd._art_info().get("views", "")) == "eight" and not wd._sprite().is_empty(), "the war dog is drawn from its own pictures")
	wd.queue_free()
	await _frames(2)
