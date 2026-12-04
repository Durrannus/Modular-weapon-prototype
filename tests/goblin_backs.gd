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

const PlayerInput := preload("res://scripts/player_input.gd")
const Make := preload("res://scripts/foes/make.gd")
const Foe := preload("res://scripts/foes/foe.gd")
const SpriteOnce := preload("res://scripts/fx/sprite_once.gd")
const Art := preload("res://scripts/art.gd")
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
			for v in ["", "_back", "_front"]:
				var it: Dictionary = strips.get(anim + v, {})
				_check(not it.is_empty() and int(it.get("frames", 0)) == int(side["frames"]) and float(it.get("fps", 0)) == float(side["fps"]) and it.get("loop", true) == side.get("loop", true),
					"%s %s%s: it is there, with the side's frames and timing" % [name, anim, v])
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
		# For keeping apart, its width is the frame's as before (the frames did not change).
		var f: Array = Art.json(Foe.BOOK)["enemies"][e.art_name()]["frame"]
		_check(is_equal_approx(e.body_w(), float(f[0]) * e.art_px() * 0.8), "%s: the room it keeps is as before" % label)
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
		e.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
		await _frames(1)
		var found := false
		for c in parent.get_children():
			if c is SpriteOnce and c.texture == want:
				found = true
				_check(c.flip == bool(v[2]), "a goblin facing %s falls the way round it stood" % str(v[0]))
		_check(found, "a goblin facing %s falls in its %s picture" % [str(v[0]), str(v[1])])
		await _frames(30)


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


## Hounds are untouched: one view, and they turn to a side at once.
func _hounds() -> void:
	await _clear()
	var h = _put("hound", Vector2(300, 0))
	await _frames(2)
	_check(not h.turns(), "a hound is not a kind that turns its back")
	h.facing = Vector2.UP
	var u: Dictionary = h._sprite()
	_check(not u.is_empty() and str(u["shown"]) == str(u["anim"]), "a hound facing up the screen is drawn as before")
	h.facing = Vector2(-0.01, -1.0).normalized()
	_check(bool(h._sprite()["flip"]), "and it turns to a side at once, as before")
	_check(h.behind(h.global_position + Vector2(40, 0)), "its back is to the side")
	h.queue_free()
	await _frames(2)
