extends SceneTree
## Checks for how the hammer, the staff and the bow are held (version 82), run in the arena with a scripted player. Since
## version 83 which side of a hammer's head is seen: by facing at rest, by the aim in a slam, its side in a side swing.
## Since version 84, the forge spirit at the shoulder away from a resting hammer's or staff's head. Since version 117, the
## bodies drawn from Darren's approved animations (HeldArt): which example and metal, standing, the blow's columns. (The
## old bodies' drawn forearms and their checks left on 26 December 2026.)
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


func _face(d: String) -> void:
	p._reset_combo()
	p.input.attack_held = false
	p.input.stick_aim = (FACINGS[d] as Vector2).normalized()
	await _frames(25)


func _run() -> void:
	await process_frame
	await _frames(5)
	p = m.player
	p.input.kind = "script"
	m.spawning = false
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	p.global_position = Vector2(900, 560)
	p.reset_physics_interpolation()
	await _frames(2)

	# --- The numbers --------------------------------------------------------------------------------------------------
	var poses: Dictionary = Art.json(Player.HOLDS).get("poses", {})
	for kind in ["hammer", "staff"]:
		var whole := true
		for v in VIEWS:
			var e: Dictionary = poses.get(kind, {}).get(v, {})
			whole = whole and e.has("angle") and e.has("weapon_hand") and (e.get("fists", []) as Array).size() == 2
		_check(whole, "holds.json says where both fists are on the %s at rest, in all five facings drawn (the left ones mirror them)" % kind)
		m.swap_weapon(0, kind)
		await _frames(3)
		_check(p._weapon_kind() == kind and p._grip_mid() != 0.0 and p.pose_hand.is_finite(), "a %s is in the hand, held between them" % kind)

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

	# --- The new look's body (version 117): Darren's approved animations, the weapon drawn into the frames -------------
	# (The sprite thread's hand-off, 7 December: "Pass all approved to prototype builder"; HeldArt, art/body/held/held.json; the examples' pictures are in tests/pictures/held/.)
	var unit := {"tin_blade": ["bronze_broadsword", "tin"], "tin_sabre": ["copper_sabre", "tin"], "copper_falchion": ["copper_sabre", "copper"],
		"copper_broadsword": ["bronze_broadsword", "copper"], "tin_maul": ["tin_maul", "tin"], "copper_maul": ["copper_warhammer", "copper"],
		"tin_spiked": ["copper_warhammer", "tin"], "tin_shortbow": ["tin_shortbow", "tin"], "bronze_warbow": ["copper_recurve", "bronze"],
		"copper_flatbow": ["copper_recurve", "copper"], "tin_apprentice": ["tin_crook", "tin"], "bronze_knot": ["copper_orb", "bronze"],
		"iron_sabre": ["copper_sabre", "copper"], "cliffstone_limbs": ["copper_recurve", "bronze"],
		# A rolled found part (version 121) shows its example as it was drawn, whatever its hidden metal: the metal must
		# not show. (Since the hand track, also version 121, the example is drawn no more; it still
		# gives the frames' times, feet and hit column: tests/hand_parts.gd.)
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
				var tex := Image.load_from_file("res://tests/pictures/held/" + str(info["sheets"][metal]))
				sheets_ok = sheets_ok and tex != null and tex.get_width() == int(info["cell"][0]) * int(book["cols"]) and tex.get_height() == int(info["cell"][1]) * 6
				if tex == null:
					continue
				for r in 3:
					var d: String = ["south", "east", "north"][r]
					var low := -1
					for y in range(int(info["cell"][1]) - 1, -1, -1):
						for x in int(info["cell"][0]):
							if tex.get_pixel(x, r * int(info["cell"][1]) + y).a > 0.0:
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
				_check(b.get("anim", "") == "held" and b.has("layers") and int(src.position.y / cell.y) == int(HeldArt.DIRS[d])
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
	p.character = "man"

	# --- What has no hold -----------------------------------------------------------------------------------------------
	m.swap_weapon(0, "sword")
	await _frames(3)
	await _face("down")
	_check(p._weapon_kind() == "" and p._grip_mid() == 0.0, "a sword is held in one hand")
	m.swap_weapon(0, "hammer")
	await _frames(3)
	await _face("down")
	p.tool_dir = Vector2.RIGHT
	await _frames(2)
	_check(p._held().is_empty(), "a tool swinging puts the hammer down")
	p.tool_dir = Vector2.ZERO
	await _frames(2)
	_check(not p._held().is_empty(), "and then it is in the hands again")
	var tint: Variant = (p.weapon_group.material as ShaderMaterial).get_shader_parameter("ring")
	_check(tint == false, "the weapon gets no dark ring: its pictures carry their own outline, as in the agreed pictures")

	print("RESULT: %s (%d failed)" % ["all passed" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
