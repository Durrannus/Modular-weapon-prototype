extends SceneTree
## Checks for how the hammer, the staff and the bow are held (version 82), run in the arena with a scripted player:
## the Art builder's rest poses (art/body/holds.json, agreed by Darren on 28 November: "Finally") in all eight
## facings, the body strips with the lower arms off, both fists on the weapon on whole pixels, the forearms and the
## layer each is on, the face never hidden, and the forearm drawn as the Art builder draws it. Since version 83 also
## which side of a hammer's head is seen: by facing at rest, by the aim in a slam, its side in a side swing. Since
## version 84, the forge spirit at the shoulder away from a resting hammer's or staff's head. Since version 117, the new
## look's bodies drawn from Darren's approved animations (HeldArt): which example and metal, standing, the blow's columns.
##   godot --headless --path . --fixed-fps 60 -s tests/holds.gd

const Player := preload("res://scripts/player.gd")
const Art := preload("res://scripts/art.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const ForgeSpirit := preload("res://scripts/fx/forge_spirit.gd")
const HeldArt := preload("res://scripts/weapon/held_art.gd")
## Version 83: which side of a hammer's or a staff's head is seen at rest, by facing ([view, from the left]).
const HEAD_AT_REST := {"down": ["end", false], "down_right": ["q", false], "right": ["", false], "up_right": ["q", false],
	"up": ["back", false], "up_left": ["q", true], "left": ["", true], "down_left": ["q", true]}
const VIEW_WORDS := {"": "from the side", "q": "at three quarters", "end": "end-on at its face", "back": "end-on from behind"}
const FACINGS := {"down": Vector2(0, 1), "down_right": Vector2(1, 1), "right": Vector2(1, 0), "up_right": Vector2(1, -1),
	"up": Vector2(0, -1), "up_left": Vector2(-1, -1), "left": Vector2(-1, 0), "down_left": Vector2(-1, 1)}
const VIEWS := ["down", "down_right", "right", "up_right", "up"]
## The Art builder's forearm (holds2.py `forearm`, run in Python) for four elbows and fists, in art pixels from the
## feet: "x,y,v" with v 0 the shirt colour, 1 the shade, 2 the outline.
const ARMS_DRAWN := [
	[Vector2i(-4, -12), Vector2i(1, -10), "-4,-13,2;-3,-13,2;-2,-13,2;-5,-12,2;-4,-12,0;-3,-12,0;-2,-12,1;-1,-12,2;0,-12,2;1,-12,2;-5,-11,2;-4,-11,1;-3,-11,0;-2,-11,0;-1,-11,0;0,-11,0;1,-11,1;2,-11,2;-4,-10,2;-3,-10,1;-2,-10,1;-1,-10,1;0,-10,0;1,-10,0;2,-10,1;3,-10,2;-3,-9,2;-2,-9,2;-1,-9,2;0,-9,1;1,-9,1;2,-9,1;3,-9,2;0,-8,2;1,-8,2;2,-8,2"],
	[Vector2i(5, -12), Vector2i(7, -5), "5,-13,2;6,-13,2;4,-12,2;5,-12,0;6,-12,1;7,-12,2;4,-11,2;5,-11,0;6,-11,1;7,-11,2;4,-10,2;5,-10,1;6,-10,0;7,-10,1;8,-10,2;5,-9,2;6,-9,0;7,-9,1;8,-9,2;5,-8,2;6,-8,0;7,-8,1;8,-8,2;5,-7,2;6,-7,0;7,-7,1;8,-7,2;5,-6,2;6,-6,1;7,-6,0;8,-6,1;9,-6,2;6,-5,2;7,-5,0;8,-5,1;9,-5,2;6,-4,2;7,-4,1;8,-4,1;9,-4,2;7,-3,2;8,-3,2"],
	[Vector2i(0, -12), Vector2i(7, -9), "0,-13,2;1,-13,2;2,-13,2;-1,-12,2;0,-12,0;1,-12,0;2,-12,1;3,-12,2;4,-12,2;-1,-11,2;0,-11,1;1,-11,0;2,-11,0;3,-11,0;4,-11,1;5,-11,2;6,-11,2;7,-11,2;0,-10,2;1,-10,1;2,-10,1;3,-10,1;4,-10,0;5,-10,0;6,-10,0;7,-10,1;8,-10,2;1,-9,2;2,-9,2;3,-9,2;4,-9,1;5,-9,1;6,-9,0;7,-9,0;8,-9,1;9,-9,2;4,-8,2;5,-8,2;6,-8,1;7,-8,1;8,-8,1;9,-8,2;6,-7,2;7,-7,2;8,-7,2"],
	[Vector2i(-5, -12), Vector2i(-11, -5), "-5,-13,2;-4,-13,2;-6,-12,2;-5,-12,0;-4,-12,1;-3,-12,2;-7,-11,2;-6,-11,0;-5,-11,0;-4,-11,1;-3,-11,2;-8,-10,2;-7,-10,0;-6,-10,0;-5,-10,1;-4,-10,2;-9,-9,2;-8,-9,0;-7,-9,0;-6,-9,1;-5,-9,2;-10,-8,2;-9,-8,0;-8,-8,0;-7,-8,0;-6,-8,1;-5,-8,2;-10,-7,2;-9,-7,0;-8,-7,0;-7,-7,1;-6,-7,2;-11,-6,2;-10,-6,0;-9,-6,0;-8,-6,1;-7,-6,2;-12,-5,2;-11,-5,0;-10,-5,0;-9,-5,1;-8,-5,2;-12,-4,2;-11,-4,1;-10,-4,1;-9,-4,2;-11,-3,2;-10,-3,2"],
]

var m
var p
var fails := 0


func _init() -> void:
	m = load("res://scripts/main.gd").new()
	root.add_child(m)
	_run()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


func _near(a: Vector2, b: Vector2) -> bool:
	return a.distance_to(b) < 0.01


## On the body's own pixels: whole art pixels from the feet.
func _on_pixels(v: Vector2, unit := 0.0) -> bool:
	var c := (v - Player.FEET) / (unit if unit > 0.0 else Art.PIXEL)
	return absf(c.x - roundf(c.x)) < 0.001 and absf(c.y - roundf(c.y)) < 0.001


func _face(d: String) -> void:
	p._reset_combo()
	p.input.attack_held = false
	p.input.stick_aim = (FACINGS[d] as Vector2).normalized()
	await _frames(25)


func _mirror(v: Vector2, d: String) -> Vector2:
	return Vector2(-v.x, v.y) if d.ends_with("left") else v


func _pt(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func _run() -> void:
	await process_frame
	await _frames(5)
	p = m.player
	p.input.kind = "script"
	# The holds below are the crew's bodies' (kept: art/body/crew_*); the new look's bodies (version 115) have their arms
	# drawn and only take a fist, checked at the end.
	p.character = "crew_a"
	m.spawning = false
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	p.global_position = Vector2(900, 560)
	p.reset_physics_interpolation()
	await _frames(2)

	# --- The numbers and the pictures -------------------------------------------------------------------------------
	var holds: Dictionary = Art.json(Player.HOLDS)
	var poses: Dictionary = holds.get("poses", {})
	for kind in ["hammer", "staff", "bow"]:
		var whole := true
		for v in VIEWS:
			var e: Dictionary = poses.get(kind, {}).get(v, {})
			whole = whole and e.has("angle") and e.has("layer") and (e.has("grip") if kind == "bow" else e.has("fists") and e.has("weapon_hand"))
		_check(whole, "holds.json has the %s's rest pose in all five facings drawn (the left ones mirror them)" % kind)
	_check(holds.get("colours", {}).has("crew_a") and holds.get("colours", {}).has("crew_b"), "and each crew's forearm colours")
	for who in ["crew_a", "crew_b"]:
		var strips: Dictionary = Art.json("body/%s.json" % who).get("strips", {})
		var all := true
		var same := true
		for anim in ["idle", "walk", "dodge"]:
			for f in ["down", "down_right", "right", "left", "up_right", "up"]:
				for suffix in (["_two", "_bow"] if f in ["right", "left"] else ["_two"]):
					var n := "%s_%s%s" % [anim, f, suffix]
					all = all and Art.texture("body/%s_%s.png" % [who, n]) != null and Art.texture("body/%s_%s_glow.png" % [who, n]) != null
					same = same and strips.has(n) and strips[n].get("hand") == strips.get("%s_%s" % [anim, f], {}).get("hand")
		_check(all, "%s: every strip with the lower arms off is there, with its glow (both arms: _two; the near one side on: _bow)" % who)
		_check(same, "%s: and their hand points are the whole body's, so everything held sits where it did" % who)

	# --- The forearm, drawn as the Art builder draws it ---------------------------------------------------------------
	for c in ARMS_DRAWN:
		var want := {}
		for t in (c[2] as String).split(";"):
			var xyv := t.split(",")
			want[Vector2i(int(xyv[0]), int(xyv[1]))] = int(xyv[2])
		_check(Player.forearm_cells(c[0], c[1]) == want, "the forearm from %s to %s is the Art builder's, pixel for pixel (shirt, shade on its lower and right edges, outline)" % [c[0], c[1]])
	var made: Array = Player.forearm_picture("crew_b", Vector2i(-4, -12), Vector2i(1, -10))
	var img: Image = (made[0] as Texture2D).get_image()
	var col: Array = holds["colours"]["crew_b"]["W"]
	_check(made[1] == Vector2i(-5, -13) and img.get_size() == Vector2i(9, 6), "its picture covers just those pixels, from its top left")
	_check(img.get_pixel(1, 1).is_equal_approx(Color8(int(col[0]), int(col[1]), int(col[2]))) and img.get_pixel(0, 0).a == 0.0 and img.get_pixel(0, 1).is_equal_approx(Player.ARM_LINE),
		"in crew_b's shirt colour, with its outline and nothing outside it")

	# --- The hammer and the staff at rest, in all eight facings -----------------------------------------------------------
	for kind in ["hammer", "staff"]:
		m.swap_weapon(0, kind)
		await _frames(3)
		_check(p._weapon_kind() == kind, "a %s is in the hand" % kind)
		for d in FACINGS:
			await _face(d)
			var e: Dictionary = poses[kind][d.replace("left", "right")]
			var hand: Vector2 = p._hand_point()
			var a := float(e["angle"])
			if d.ends_with("left"):
				a = PI - a
			var strip: String = p._body_strip()[0]
			_check(p.facing8 == d and strip.ends_with("_two"), "%s, facing %s: the body without its lower arms (%s)" % [kind, d, strip])
			_check(_near(p.pose_hand, hand + _mirror(_pt(e["weapon_hand"]), d)) and absf(angle_difference(p.pose_angle, a)) < 0.001,
				"%s, facing %s: held as the Art builder posed it" % [kind, d])
			var fists: Array = []
			var where: Array = []
			for f in p.hold_now.get("fists", []):
				fists.append(f["at"])
				where.append(f["on"])
			var want: Array = []
			if str(e["layer"]) != "hidden":
				for f in e["fists"]:
					want.append(hand + _mirror(_pt(f), d))
			var placed := fists.size() == want.size()
			for f in want:
				placed = placed and fists.has(f)
			for f in fists:
				placed = placed and _on_pixels(f)
			_check(placed and p.hold_now.get("own_fists", false), "%s, facing %s: %s on whole pixels, with no fist of the weapon's own" % [kind, d,
				"both fists where they were drawn" if not want.is_empty() else "the fists out of sight (in front of the body, facing away)"])
			var arms: Array = p.hold_now.get("arms", [])
			var want_arms: Array = e.get("forearms", [])
			var joined := arms.size() == want_arms.size()
			for i in mini(arms.size(), want_arms.size()):
				var fa: Dictionary = want_arms[i]
				joined = joined and arms[i]["from"] == hand + _mirror(_pt(fa["from_elbow"]), d) and arms[i]["to"] == hand + _mirror(_pt(e["fists"][int(fa["to_fist"])]), d)
				joined = joined and arms[i]["on"] == ("back" if fa.get("behind_body", false) else "front")
			_check(joined, "%s, facing %s: %d forearm%s from the elbows to the fists, the far one under the body" % [kind, d, want_arms.size(), "" if want_arms.size() == 1 else "s"])
			_check(p.weapon_group.show_behind_parent == (str(e["layer"]) != "front") and p.arms_front.visible and p.arms_back.visible,
				"%s, facing %s: the weapon %s the body (%s)" % [kind, d, "in front of" if str(e["layer"]) == "front" else "under", e["layer"]])
			_check(p.weapon_group.show_behind_parent or not p._hides_face(), "%s, facing %s: it never hides the face" % [kind, d])
		# In a blow the fists stay on the weapon and the face is never hidden.
		for d in ["down", "right", "left", "up"]:
			await _face(d)
			p.input.attack_held = true
			p.input.attack_pressed = true
			await _frames(1)
			p.input.attack_pressed = false
			var on_it := true
			var face := true
			var arms_ok := true
			var seen := 0
			for k in 150:
				await _frames(1)
				if p.current_step < 0 or p.hold_now.is_empty():
					continue
				seen += 1
				var e: Dictionary = poses[kind][d.replace("left", "right")]
				var rest_at: Vector2 = _mirror(_pt(e["weapon_hand"]), d)
				var rest_a := float(e["angle"]) if not d.ends_with("left") else PI - float(e["angle"])
				for i in 2:
					var want: Vector2 = p.pose_hand + (_mirror(_pt(e["fists"][i]), d) - rest_at).rotated(p.pose_angle - rest_a)
					var got: Array = p.hold_now["fists"].map(func(f): return f["at"])
					on_it = on_it and got.any(func(g): return (g as Vector2).distance_to(want) <= Art.PIXEL * 0.75)
				face = face and (p.weapon_group.show_behind_parent or not p._hides_face())
				arms_ok = arms_ok and (p.hold_now["arms"] as Array).size() == 2
			p.input.attack_held = false
			await _frames(60)
			_check(seen > 10 and on_it, "%s, facing %s: through the chain both fists stay where they sit on it (to the nearest pixel)" % [kind, d])
			_check(seen > 10 and arms_ok, "%s, facing %s: with a forearm to each of them" % [kind, d])
			_check(seen > 10 and face, "%s, facing %s: and it never hides the face (raised, or across it, it goes behind)" % [kind, d])

	# --- The head seen from the way you face (version 83) ------------------------------------------------------------
	_check(SwordArt._base("hand_end") == "hand" and SwordArt._base("hand_q") == "hand" and SwordArt._base("forge") == "forge",
		"a head view is the hand's scale for everything but the head")
	for kind in ["hammer", "staff"]:
		for head in SwingBuild.heads_of(kind):
			var book: Dictionary = SwordArt._entry("blades", head)
			var side := SwordArt.blade_size(head, "hand")
			for v in ["q", "end", "back"]:
				var sc: String = "hand_" + str(v)
				var drawn: bool = book.has(sc) and SwordArt.part_texture("blades", head, sc) != null
				var got := SwordArt.head_scale(head, v)
				var fell := "hand_end" if v == "back" and book.has("hand_end") and SwordArt.part_texture("blades", head, "hand_end") != null else "hand"
				_check(got == (sc if drawn else fell), "%s %s seen %s: %s" % [kind, head, VIEW_WORDS[v], got if drawn else "no picture for it, so " + fell])
				if drawn:
					var size := SwordArt.blade_size(head, sc)
					var tex := SwordArt.part_texture("blades", head, sc)
					_check(int(size.x) % 2 == 1 and tex.get_size() == size + Vector2(2, 2) and SwordArt.pad(tex, size) == Vector2.ONE,
						"%s %s %s: an odd width, outlined like the other hand pictures (%s for %s)" % [kind, head, sc, tex.get_size(), size])
				else:
					_check(SwordArt.blade_size(head, sc) == side and SwordArt.pivot(head, SwingBuild.grips_of(kind).keys()[0], sc) == SwordArt.pivot(head, SwingBuild.grips_of(kind).keys()[0], "hand"),
						"%s %s %s: without a picture it is measured as the side" % [kind, head, sc])
	var moved := 0
	for kind in ["hammer", "staff"]:
		m.swap_weapon(0, kind)
		await _frames(3)
		var head: String = p.weapon["blade"]
		for d in FACINGS:
			await _face(d)
			var want: Array = HEAD_AT_REST[d]
			var look: Array = p._head_look()
			var sc: String = SwordArt.head_scale(head, str(want[0]))
			var said := "its head seen %s%s (drawn %s%s)" % [VIEW_WORDS[want[0]], " and mirrored" if want[1] and want[0] == "q" else "", sc, ", mirrored" if look[1] else ""]
			if sc == "hand" and want[0] != "":
				said = "its head drawn from the side, the only picture it has (it reads the same from every side)"
			_check(p._head_view() == want and look[0] == sc and look[1] == (sc == "hand_q" and want[1]), "%s, facing %s: %s" % [kind, d, said])
			# Version 84: the forge spirit never sits on the resting head; it floats at the other shoulder.
			var rest: Vector2 = p.resting_head()
			var spirit = p.spirit
			var away: bool = rest != Vector2.INF and (absf(rest.x) <= ForgeSpirit.HEAD_CLEAR * Art.PIXEL or signf(rest.x) != spirit._side)
			var face: Vector2 = p.face_dir
			var old_side: float = -signf(face.x) if absf(face.x) > ForgeSpirit.TURN else (-signf(p.rest_hand().x) if absf(p.rest_hand().x) > 1.0 else spirit._side)
			if spirit._side != old_side:
				moved += 1
			_check(away, "%s, facing %s: the forge spirit is at the shoulder away from the resting head (%s, the head %s)" % [kind, d,
				"left" if spirit._side < 0.0 else "right", "left" if rest.x < 0.0 else "right"])
	# (Since version 115 the weapon in the hand is the new art, shrunk: its head is clear of the spirit in most rests.)
	_check(moved >= 1, "the head would have been under the spirit in %d of the sixteen rests, so there it moved over" % moved)
	m.swap_weapon(0, "sword")
	await _frames(3)
	var same := true
	for d in FACINGS:
		await _face(d)
		same = same and p.resting_head() == Vector2.INF
	_check(same, "a sword (no resting head) leaves the spirit where it always was")
	# In a blow: a side swing shows the side, a slam goes by the aim.
	m.swap_weapon(0, "hammer")
	await _frames(3)
	var slams := 0
	var swings := 0
	for d in ["down", "down_right", "right", "up"]:
		await _face(d)
		var a := (FACINGS[d] as Vector2).angle()
		var c := absf(cos(a))
		var by_aim := "" if c > Player.HEAD_SIDE_COS else ("q" if c > Player.HEAD_END_COS else ("end" if sin(a) > 0.0 else "back"))
		p.input.attack_held = true
		p.input.attack_pressed = true
		await _frames(1)
		p.input.attack_pressed = false
		var right := true
		for k in 200:
			await _frames(1)
			if p.current_step < 0 or p.settle > 0.5:
				continue
			var slam: bool = str(p._move_info().get("shape", "")) == "impact"
			if slam:
				slams += 1
			else:
				swings += 1
			right = right and p._head_view()[0] == (by_aim if slam else "")
		p.input.attack_held = false
		await _frames(60)
		_check(right, "hammer, facing %s: a side swing shows the head's side, a slam shows it %s" % [d, VIEW_WORDS[by_aim]])
	_check(slams > 10 and swings > 10, "the hammer's chain has both side swings and slams in it (%d and %d frames)" % [swings, slams])
	for kind in ["sword", "bow"]:
		m.swap_weapon(0, kind)
		await _frames(3)
		await _face("down")
		_check(p._head_look() == ["hand", false], "a %s has no head views: drawn as before" % kind)

	# --- The bow at rest ----------------------------------------------------------------------------------------------
	m.swap_weapon(0, "bow")
	await _frames(3)
	for d in FACINGS:
		await _face(d)
		var e: Dictionary = poses["bow"][d.replace("left", "right")]
		var hand: Vector2 = p._hand_point()
		var side_on: bool = d in ["right", "left"]
		var strip: String = p._body_strip()[0]
		_check(strip.ends_with("_bow") == side_on and not strip.ends_with("_two"), "bow, facing %s: %s (%s)" % [d, "the near lower arm off" if side_on else "the whole body, the bow in its own hand", strip])
		_check(_near(p.pose_hand, hand + _mirror(_pt(e["grip"]), d)), "bow, facing %s: the grip where the Art builder put it" % d)
		var arms: Array = p.hold_now.get("arms", [])
		if side_on:
			_check(arms.size() == 1 and arms[0]["on"] == "mid" and arms[0]["to"] == p.pose_hand and not p.weapon_group.show_behind_parent,
				"bow, facing %s: held a little in front on a short forearm, under the bow" % d)
		else:
			var fists: Array = p.hold_now.get("fists", [])
			_check(arms.is_empty() and p.weapon_group.show_behind_parent and fists.size() == 1 and fists[0]["on"] == "front" and fists[0]["at"] == p.pose_hand,
				"bow, facing %s: at the side under the body, the fist over it at the grip" % d)
	# Shooting, the bow comes up in front (behind only facing away), its fist on it again.
	await _face("down")
	p.input.attack_held = true
	p.input.attack_pressed = true
	await _frames(1)
	p.input.attack_pressed = false
	await _frames(8)
	_check(p.current_step >= 0 and not p.weapon_group.show_behind_parent and not p.hold_now.get("own_fists", true), "shooting facing down the bow is in front of you with the fist on it")
	p.input.attack_held = false
	await _frames(60)

	# --- The new look's body (version 117): Darren's approved animations, the weapon drawn into the frames -------------
	# (The sprite thread's hand-off, 7 December: "Pass all approved to prototype builder"; HeldArt, art/body/held/.)
	var unit := {"tin_blade": ["bronze_broadsword", "tin"], "tin_sabre": ["copper_sabre", "tin"], "copper_falchion": ["copper_sabre", "copper"],
		"copper_broadsword": ["bronze_broadsword", "copper"], "tin_maul": ["tin_maul", "tin"], "copper_maul": ["copper_warhammer", "copper"],
		"tin_spiked": ["copper_warhammer", "tin"], "tin_shortbow": ["tin_shortbow", "tin"], "bronze_warbow": ["copper_recurve", "bronze"],
		"copper_flatbow": ["copper_recurve", "copper"], "tin_apprentice": ["tin_crook", "tin"], "bronze_knot": ["copper_orb", "bronze"],
		"iron_sabre": ["copper_sabre", "copper"], "cliffstone_limbs": ["copper_recurve", "bronze"],
		# A rolled found part (version 121) shows its example as it was drawn, whatever its hidden metal: the metal must
		# not show. (Since the hand track, also version 121, the example is only what is drawn when a part has no cells
		# or Player.HAND_PARTS is off; it still gives the frames' times, feet and hit column: tests/hand_parts.gd.)
		"recurve~rare~bronze~0": ["copper_recurve", "copper"], "recurve~common~tin~4": ["copper_recurve", "copper"],
		"longbow~common~copper~0": ["tin_shortbow", "tin"], "greatbow~epic~bronze~0~wind": ["tin_shortbow", "tin"],
		"orb~common~tin~0": ["copper_orb", "copper"], "shard~rare~bronze~0": ["tin_crook", "tin"],
		"greatsword~epic~bronze~0~damage": ["bronze_broadsword", "bronze"], "dagger~common~tin~-3": ["bronze_broadsword", "bronze"],
		"sledge~rare~bronze~0": ["tin_maul", "tin"], "greathaft~common~copper~0": ["tin_maul", "tin"]}
	for id in unit:
		var kind := "sword"
		SwingBuild.know(id)
		for pair in [[SwingBuild.LIMBS, "bow"], [SwingBuild.HEADS, "hammer"], [SwingBuild.STAFF_HEADS, "staff"]]:
			if (pair[0] as Dictionary).has(id):
				kind = pair[1]
		var got := HeldArt.pick({"weapon": kind, "blade": id})
		_check(got == unit[id], "a %s %s is shown as the %s example in %s (%s)" % [kind, id, unit[id][0], unit[id][1], got])
	var ms := [120, 120, 120, 120, 120, 120, 120, 120, 70, 70, 90, 90, 140, 50, 110, 170, 90, 90]
	_check(HeldArt.blow_column(ms, 13, 8, 0.0, 0.3, 0.6) == 8 and HeldArt.blow_column(ms, 13, 8, 0.2999, 0.3, 0.6) == 12
		and HeldArt.blow_column(ms, 13, 8, 0.3, 0.3, 0.6) == 13 and HeldArt.blow_column(ms, 13, 8, 0.5999, 0.3, 0.6) == 15
		and HeldArt.blow_column(ms, 13, 10, 0.0, 0.3, 0.6) == 10, "a blow's columns: readying from its start, the hit column as it lands, the last as it ends")
	var book := HeldArt.book()
	var sheets_ok := true
	var feet_ok := true
	for body in book.get("bodies", {}):
		for item in book["bodies"][body]:
			var info: Dictionary = book["bodies"][body][item]
			for metal in info["sheets"]:
				var tex := Art.texture("body/held/" + str(info["sheets"][metal]))
				sheets_ok = sheets_ok and tex != null and tex.get_width() == int(info["cell"][0]) * int(book["cols"]) and tex.get_height() == int(info["cell"][1]) * 6
				if tex == null:
					continue
				var sheet_img := tex.get_image()
				for r in 3:
					var d: String = ["south", "east", "north"][r]
					var low := -1
					for y in range(int(info["cell"][1]) - 1, -1, -1):
						for x in int(info["cell"][0]):
							if sheet_img.get_pixel(x, r * int(info["cell"][1]) + y).a > 0.0:
								low = y
								break
						if low >= 0:
							break
					# (A staff's foot can reach below the feet.)
					var gap := int(info["feet"][d][1]) - low
					feet_ok = feet_ok and gap <= 4 and (gap >= 3 or str(book["items"][item]["kind"]) == "staff")
	_check(sheets_ok, "every held sheet is six rows of 18 of its canvas")
	_check(feet_ok, "every held sheet stands its feet 3 px over the feet point, as the base bodies do (a staff's foot may reach lower)")
	for who in ["man", "woman"]:
		p.character = who
		for kind in ["sword", "hammer", "staff", "bow"]:
			m.swap_weapon(0, kind)
			await _frames(3)
			var h: Dictionary = p._held()
			_check(not h.is_empty() and str(h.get("kind", "")) == kind, "%s with a %s: drawn from the approved frames (%s, %s)" % [who, kind, h.get("item", "-"), h.get("metal", "-")])
			if h.is_empty():
				continue
			for d in ["down", "right", "left", "up"]:
				await _face(d)
				var b: Dictionary = p._body_now()
				var src: Rect2 = b.get("src", Rect2())
				var cell: Vector2 = h["cell"]
				_check(b.get("anim", "") == "held" and b["tex"] == h["tex"] and int(src.position.y / cell.y) == int(HeldArt.DIRS[d])
					and int(src.position.x / cell.x) < HeldArt.FLOW_STAND and ((b["scale"] as Vector2).x < 0.0) == (d == "left")
					and b["origin"] == h["feet"][HeldArt.dir_name(d)],
					"%s with a %s facing %s: standing, %s" % [who, kind, d, "the right-facing frames mirrored" if d == "left" else "as drawn"])
			# A blow facing right: readying from standing, the approved hit column as it lands, never going back, then
			# the two frames back to standing.
			await _face("right")
			p.input.attack_pressed = true
			await _frames(1)
			p.input.attack_pressed = false
			var cols: Array = []
			var at_hit := -1
			var to_hit := 0
			var was_hit: float = p.hit_time
			var lead: float = p.step_lead
			for i in 160:
				if p.current_step < 0:
					break
				cols.append(int(p._held_frame(h)[1]))
				if was_hit >= 0.0 and p.hit_time < 0.0 and at_hit < 0:
					at_hit = cols[-1]
					to_hit = cols.size() - 1
				was_hit = p.hit_time
				await _frames(1)
			var rising := true
			for i in range(1, cols.size()):
				rising = rising and int(cols[i]) >= int(cols[i - 1])
			var back := int(p._held_frame(h)[1]) if p.return_t > 0.0 else -1
			_check(not cols.is_empty() and int(cols[0]) == HeldArt.FLOW_READY and at_hit == int(h["hit"]) and rising
				and back >= HeldArt.FLOW_BACK, "%s with a %s: the blow from readying, landing on column %d (%s), back to standing" % [who, kind, int(h["hit"]), str(cols)])
			# The wind-up is seen (Darren 7 Dec): every readying and wind-up column shows, its top for three ticks, the blow
			# lands after the lead-in and its own windup, and the whole blow takes as long as the move did before.
			var shown := true
			var top := HeldArt.FLOW_READY
			for c in range(HeldArt.FLOW_READY, int(h["hit"])):
				shown = shown and cols.count(c) >= 1
				if float(h["ms"][c]) > float(h["ms"][top]):
					top = c
			shown = shown and cols.count(top) >= 3     # (the wind-up's longest frame: its top)
			var info: Dictionary = p._move_info()
			var own: float = float(info["windup"]) / p._speed()
			var whole: float = float(info["time"]) / p._speed()
			_check(shown and lead > 0.0 and absf(float(to_hit + 1) / 60.0 - (lead + own)) <= 2.0 / 60.0
				and absf(float(cols.size()) / 60.0 - whole) <= 2.0 / 60.0,
				"%s with a %s: the wind-up is seen (the hit after %d ticks: a lead-in of %.2f s and its own %.2f s; the blow %d ticks, %.2f s as before)" % [who, kind, to_hit + 1, lead, own, cols.size(), whole])
			if kind == "sword" and who == "man":
				var slash: Dictionary = p.MOVES["slash"]
				var keep: float = p.HELD_WINDUP
				var keep_ready: bool = p.step_ready
				var t := float(slash["time"])
				p.hit_time = float(slash["windup"])
				p.step_ready = true
				var fresh: float = p._held_lead(slash, 1.0, t)
				var long: float = p._held_lead(slash, 1.0, 2.0)
				p.step_ready = false
				var chained: float = p._held_lead(slash, 1.0, 2.0)
				p.HELD_WINDUP = 0.0
				var none: float = p._held_lead(slash, 1.0, t)
				p.HELD_WINDUP = 1.0
				p.step_ready = true
				var full: float = p._held_lead(slash, 1.0, 2.0)
				p.HELD_WINDUP = keep
				p.step_ready = keep_ready
				p.hit_time = -1.0
				var cap: float = (t - 0.055) * p.HELD_AFTER_GIVE
				_check(absf(fresh - minf(0.46 * keep - 0.055, cap)) < 0.001 and absf(long - (0.46 * keep - 0.055)) < 0.001
					and absf(chained - (0.32 * keep - 0.055)) < 0.001 and none == 0.0 and absf(full - 0.405) < 0.001,
					"a slash's lead-in: %.3f s from standing (%.3f in a long blow), %.3f s in a chain (no readying), none at 0, %.3f s at the approved time" % [fresh, long, chained, full])
			await _frames(30)
			p.stowed = true
			_check(p._held().is_empty() and p._body_now().get("anim", "") != "held", "%s with the %s on the bar: the body without it" % [who, kind])
			p.stowed = false
			p.tool_dir = Vector2.RIGHT
			_check(p._held().is_empty(), "%s swinging a tool: the tool's own hand, not the %s's frames" % [who, kind])
			p.tool_dir = Vector2.ZERO
			await _frames(2)
	p.character = "crew_a"

	# --- What has no hold -----------------------------------------------------------------------------------------------
	m.swap_weapon(0, "sword")
	await _frames(3)
	await _face("down")
	_check(p.hold_now.is_empty() and not p._body_strip()[0].ends_with("_two") and not p.arms_front.visible, "the sword is held as before: one hand, the whole body, no forearms drawn")
	m.swap_weapon(0, "hammer")
	await _frames(3)
	await _face("down")
	p.tool_dir = Vector2.RIGHT
	await _frames(2)
	_check(p._strip_suffix() == "" and p.hold_now.is_empty() and not p.arms_back.visible, "a tool swinging puts the hammer down: the whole body and the tool's own hand")
	p.tool_dir = Vector2.ZERO
	await _frames(2)
	_check(p._strip_suffix() == "_two" and not p.hold_now.is_empty(), "and then it is in both hands again")
	var tint: Variant = (p.weapon_group.material as ShaderMaterial).get_shader_parameter("ring")
	_check(tint == false, "the weapon gets no dark ring: its pictures carry their own outline, as in the agreed pictures")

	print("RESULT: %s (%d failed)" % ["all passed" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
