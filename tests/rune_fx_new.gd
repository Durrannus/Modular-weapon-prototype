extends SceneTree
## THE NEW RUNE EFFECTS (scripts/fx/fx_new.gd, art/fx_new/): every strip in the table is there and is as wide as it says; a crack, the
## player's or the rival's, is never drawn without what splits the floor; without the folder everything plays today's pictures; the
## other runes ask for today's; and no rule reads any of it (the same fight comes out the same with and without).
##   godot --headless --path . --fixed-fps 60 -s tests/rune_fx_new.gd

const Art := preload("res://scripts/art.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")
const FxNew := preload("res://scripts/fx/fx_new.gd")
const RuneFx := preload("res://scripts/fx/rune_fx.gd")
const SpriteOnce := preload("res://scripts/fx/sprite_once.gd")
const Runes := preload("res://scripts/foes/goblin_runes.gd")
const Rival := preload("res://scripts/foes/memory_goblin.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const Sim := preload("res://scripts/sim.gd")

## The eight that are new, each on its weapon, and the strips they may ask for.
const EIGHT := {"shockwave": "sword", "shards": "sword", "arrow_rain": "bow", "quake": "hammer", "aftershock": "hammer", "hook": "hammer",
	"overflow": "staff", "lance": "staff"}
const STEMS := ["shockwave_wave", "shards_", "rain_", "quake_", "aftershock_", "hook_", "chain_link", "overflow_", "lance_"]
const BASE := {"sword": ["iron_broadsword", "wrapped_grip", "plain_pommel", ""], "bow": ["iron_shortbow", "wrapped_bow_grip", "plain_string", "iron_arrows"],
	"hammer": ["iron_maul", "bound_haft", "plain_weight", ""], "staff": ["iron_apprentice", "carved_shaft", "plain_cap", "iron_crystal"]}
const BOOKS := ["swing/bow/bow.json", "swing/hammer/hammer.json", "swing/staff/staff.json", "swing/swing_path.json"]
const COL := Color(1.0, 0.5, 0.2)

var fails := 0
var checks := 0
var m
var p
var home := Vector2.ZERO
var made: Array = []
var strips := {}   # the new strips: picture -> name
var seen := {}   # the effects on screen in this fight (`_look`)


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await physics_frame
	_strips()
	_others()
	await _arena()
	await _cracks()
	await _todays()
	await _fights()
	print("The new rune effects: %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _arena() -> void:
	m = load("res://scripts/main.gd").new()
	root.add_child(m)
	await _frames(5)
	p = m.players[0]
	p.input.kind = "script"
	m.spawning = false
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	p.unhurt = true
	home = Vector2(900, 560)


# --- The pictures ------------------------------------------------------------------------------------------------------------

func _strips() -> void:
	var table := FxNew.table()
	_check(table.size() == 25, "there are 25 new strips (%d)" % table.size())
	var wrong: Array = []
	for name in table:
		var e: Dictionary = table[name]
		var tex := FxNew.texture(name)
		if tex == null or tex.get_width() != int(e["frames"]) * int(e["frame"][0]) or tex.get_height() != int(e["frame"][1]):
			wrong.append(name)
	for name in table:
		strips[FxNew.texture(name)] = name
	_check(wrong.is_empty(), "each is there, as wide as its frames and as high as one %s" % str(wrong))
	var files := Array(DirAccess.get_files_at("res://art/fx_new")).filter(func(f): return str(f).ends_with(".png"))
	_check(files.all(func(f): return table.has(str(f).get_basename())), "and none lies there that nothing asks for")
	_check(table.keys().all(func(n): return STEMS.any(func(s): return str(n).begins_with(s))), "all of them are the eight runes' own")
	_check(table.values().filter(func(e): return e["crack"]).size() == 4, "four of them are cracks")
	_check(table.values().filter(func(e): return e["crack"]).all(func(e): return e["ground"] and e["normal"]), "  which lie on the ground")


## Every strip today's runes have: an old name asks for its old file, unless it is one of the eight's.
func _others() -> void:
	var other := 0
	var wrong: Array = []
	for book in BOOKS:
		var fx: Dictionary = Art.json(book).get("fx", {})
		for name in fx:
			if FxNew.has(name):
				continue
			other += 1
			var info := BowArt.fx(name)
			if str(info.get("folder", "")) == FxNew.FOLDER or FxNew.size_of(name) != 1.0 or FxNew.on_ground(name) or FxNew.px(name) != Art.PIXEL:
				wrong.append(name)
			if FxNew.blends_normal(str(info.get("folder", "swing/fx")), name) != Art.blends_normal(str(info.get("folder", "swing/fx")), name):
				wrong.append(name)
	_check(other > 40 and wrong.is_empty(), "the other runes' %d strips are today's %s" % [other, str(wrong)])
	for name in ["hammer_hit", "leap_strike", "pierce_hit", "orbit_orb", "orbit_hit", "momentum_ring", "steady_ring", "snipe_charge", "chain_arc",
			"whirlwind_spin", "spectre_appear", "nova_ring", "arrow_hit", "bolt_hit", "hit_spark"]:
		if FxNew.has(name):
			_check(false, "%s was sent back: it stays today's" % name)


# --- A crack is a split in the floor -------------------------------------------------------------------------------------------

func _all(from: Node, out: Array) -> Array:
	for c in from.get_children():
		if c is RuneFx and c.kind == "crack" or c is SpriteOnce and c.texture != null:
			out.append(c)
		_all(c, out)
	return out


## The cracks in the world now: [all, those drawn with the shader, those on the ground].
func _count() -> Array:
	var was := FxNew.on
	FxNew.on = true   # (to know its own by)
	var maps := FxNew.table().keys().filter(func(n): return FxNew.is_crack(n)).map(func(n): return FxNew.texture(n))
	var these := _all(m, []).filter(func(c): return not c.is_queued_for_deletion() and (c is RuneFx or c.texture in maps))
	var mat := FxNew.crack_material("quake_crack")
	FxNew.on = was
	return [these.size(), these.filter(func(c): return c.material is ShaderMaterial and c.material.shader == mat.shader).size(),
		these.filter(func(c): return c.z_index == FxNew.GROUND_Z and c.get_parent() == p.get_parent()).size()]


func _cracks() -> void:
	p._quake(1.0, 0.0, COL, home, Vector2.RIGHT)
	_check(_count() == [1, 1, 1], "your Quake splits the floor, under everybody %s" % str(_count()))
	await _frames(70)
	p.ghost_fx = true
	p._quake(1.0, 0.0, COL, home, Vector2.LEFT)
	p._rumble(home, 1.0, 0.0, COL)
	p.ghost_fx = false
	var ghosts := _count()
	_check(ghosts[0] >= 2 and ghosts[0] == ghosts[1] and ghosts[0] == ghosts[2], "so do a ghost's Quake and Aftershock: the crack wins over the ghost's colour %s" % str(ghosts))
	await _frames(40)
	var burst := _count()
	_check(burst[0] >= 1 and burst[0] == burst[1] and burst[0] == burst[2], "and Aftershock's burst %s" % str(burst))
	var parts := _all(m, []).filter(func(c): return c is SpriteOnce and c.mate != null)
	_check(parts.size() == 2 and parts.all(func(c): return c.t == c.mate.t and c.size == c.mate.size), "its flash and its dust play in step with it (%d)" % parts.size())
	await _frames(90)
	_check(_all(m, []).is_empty(), "nothing of them is left behind")
	# It begins in a point, ahead of the middle of the feet, and joins its first section with an end of the same height.
	var tip: int = FxNew.of("quake_crack_end")["tips"][0]
	var ends := FxNew.texture("quake_crack_end").get_image()
	var first := FxNew.texture("quake_crack").get_image()
	var point := 0
	var same := true
	for f in range(2, FxNew.FRAMES):
		for y in int(FxNew.of("quake_crack_end")["frame"][1]):
			for x in int(FxNew.of("quake_crack_end")["frame"][0]):
				var c := ends.get_pixel(f * 72 + x, y)
				if c.a > 0.02 and c.b8 >= 64:
					point = maxi(point, x + 1)
			var a := ends.get_pixel(f * 72, y)
			var b := first.get_pixel((FxNew.FRAMES + f) * 48, y)
			same = same and (a.b8 >= 64 and a.a > 0.02) == (b.b8 >= 64 and b.a > 0.02)
	_check(point > 0 and point < tip + FxNew.TOE, "a crack begins in a point ahead of the feet (%d of %d)" % [point, tip + int(FxNew.TOE)])
	_check(same, "  and its tip is as wide as the section it joins")
	var w = Rival.new()
	w.position = home + Vector2(60, 0)
	p.get_parent().add_child(w)
	await _frames(1)
	w.rune = "quake"
	w.facing = Vector2.LEFT
	w._quake()
	w.set_physics_process(false)   # (or he fights on, and does it again)
	_check(_count() == [1, 1, 1], "your rival's Quake splits it too %s" % str(_count()))
	await _frames(80)
	w.queue_free()
	var bare := RuneFx.new()
	bare.kind = "crack"
	p.get_parent().add_child(bare)
	_check(FxNew.lies_split(bare), "whoever makes a crack by hand gets what splits the floor")
	bare.material = null
	_check(not FxNew.draw_rune(bare), "  and without it the map isn't drawn: today's picture is")
	bare.queue_free()
	await _frames(2)


# --- Without the folder -------------------------------------------------------------------------------------------------------

func _todays() -> void:
	_check(FxNew._made({}).is_empty(), "with no table there are no new strips")
	FxNew.on = false
	var names := FxNew.table().keys().filter(func(n): return not BowArt.fx(n).is_empty())
	_check(names.size() > 12 and names.all(func(n): return str(BowArt.fx(n).get("folder", "")) != FxNew.FOLDER and BowArt.fx_texture(n) != null), "then each has today's picture (%d)" % names.size())
	p._quake(1.0, 0.0, COL, home, Vector2.RIGHT)
	p._rumble(home, 1.0, 0.0, COL)
	var c := _count()
	_check(c[0] == 1 and c[1] == 0 and c[2] == 0, "and Quake's crack is today's %s" % str(c))
	await _frames(120)
	FxNew.on = true


# --- No rule reads it ---------------------------------------------------------------------------------------------------------

func _slime(at: Vector2) -> void:
	var e = EnemyScript.new()
	e.kind = "slime"
	e.position = at
	m.world.add_child(e)
	e.max_hp = 5000.0
	e.hp = 5000.0
	e.contact_damage = 0.0
	e.speed = 0.0
	made.append(e)


func _fight(rune: String) -> Array:
	made.clear()
	m.queue_free()
	await _frames(2)
	await _arena()   # (a new one for each fight: a hero carries a little over from the last, such as how near their next stun is)
	var b: Array = BASE[EIGHT[rune]]
	m.build.set_data([b[0], b[1], b[2], [rune, "", "", ""], b[3]])
	m.build.changed.emit()
	p.velocity = Vector2.ZERO
	p._reset_combo()
	await _frames(40)
	p.global_position = home
	p.ability_charge = [1.0, 1.0, 1.0]
	p.ability_wait = [0.0, 0.0, 0.0]
	p.mana = p.mana_cap()
	Sim.seed_with(77)
	for k in 3:
		_slime(home + Vector2(60 + 30 * k, -24 + 24 * k))
	await _frames(1)
	var out: Array = []
	p.input.stick_aim = Vector2.RIGHT
	for i in 260:
		p.input.attack_held = i > 90 and i < 230
		p.input.attack_pressed = i > 90 and i < 230 and i % 20 == 0
		p.input.ability_pressed[0] = i == 5
		p.input.ability_held[0] = i >= 5 and i < 60
		await physics_frame
		_look(m)
		if is_instance_valid(p.lance_fx) and FxNew.px("lance_end") != Art.PIXEL:
			seen["the beam"] = true
		out.append([p.global_position, p.mana, Sim.rng.state, made.map(func(e): return [e.hp, e.global_position, e.stun_time])])
	p.input.ability_held[0] = false
	return out


## Notes which of the new strips are on screen, in an effect or carried by an arrow or a bolt.
func _look(from: Node) -> void:
	for c in from.get_children():
		if c is SpriteOnce and c.texture in strips:
			seen[strips[c.texture]] = true
		elif c is RuneFx and c.kind in ["crack", "chain", "wave"]:
			seen[c.kind] = true
		elif "halo" in c and c.halo != "":
			seen[c.halo] = true
		_look(c)


func _fights() -> void:
	for rune in EIGHT:
		seen.clear()
		var new: Array = await _fight(rune)
		var shown := seen.keys()
		FxNew.on = false
		var old: Array = await _fight(rune)
		FxNew.on = true
		_check(not shown.is_empty(), "%s plays its new pictures %s" % [rune, str(shown)])
		var apart := -1
		for i in new.size():
			if new[i] != old[i]:
				apart = i
				break
		var hurt: float = new[-1][3].reduce(func(a, e): return a + 5000.0 - e[0], 0.0)
		_check(apart < 0 and hurt > 0.0, "%s: the same fight with the new pictures and with today's (%.0f health lost)%s" % [rune, hurt, "" if apart < 0 else ", apart at tick %d" % apart])
