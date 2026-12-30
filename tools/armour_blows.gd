extends SceneTree
## How many of each boss blow a whole set of armour stands, from full health, through the player's own take_damage
## (what the game does to a hit, with nothing else on: no perks, day, no potion). Rattlecrown's blows as he is and in
## his red form; the Shale Wyrm's head, breach, ring and gob. A line a set, then a table.
##   godot --headless --path . --fixed-fps 60 -s tools/armour_blows.gd
## (Armour for version 173, 30 December 2026: "How does copper armour stack against bronze?")

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Debug := preload("res://tests/bot/debug.gd")
const Save := preload("res://scripts/save.gd")
const Crown := preload("res://scripts/foes/rattlecrown.gd")
const Wyrm := preload("res://scripts/foes/wyrm.gd")
const Armour := preload("res://scripts/highlands/armour.gd")

const SETS := {"none": [], "scrap": ["scrap_helm", "scrap_jerkin", "scrap_boots"], "tin": ["tin_helm", "tin_mail", "tin_boots"],
	"copper": ["copper_helm", "copper_mail", "copper_boots"], "bronze": ["bronze_sword_helm", "bronze_cuirass", "bronze_legplates"],
	"bronze, guard helm": ["bronze_guard_helm", "bronze_cuirass", "bronze_legplates"]}


func _init() -> void:
	Save.root = "user://scratch_armour_blows%d" % OS.get_process_id()
	_run()


func _run() -> void:
	await process_frame
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = 424242
	g.with_foes = false
	g.with_events = false
	g.welcome = false
	root.add_child(g)
	for k in 10:
		await physics_frame
	var p = g.players[0]
	var dbg = Debug.new(g)
	# [name, amount, a share of your whole health]
	var blows := [["his hammer", float(Crown.SMASH_HURT), false], ["his spin, a touch", float(Crown.SPIN_HURT), false],
		["his throw", float(Crown.THROW_SHARE), true], ["a ring", float(Crown.RING_SHARE), true], ["falling scrap", float(Crown.SCRAP_HURT), false]]
	var red: Array = blows.map(func(b): return ["red: " + str(b[0]), float(b[1]) * float(Crown.RED_HURT), b[2]])
	blows.append_array(red)
	blows.append_array([["the Wyrm's head", float(Wyrm.TOUCH), true], ["the Wyrm's breach", float(Wyrm.BREACH), true],
		["a ring of the Wyrm", float(Wyrm.BODY_TOUCH), true], ["a gob of acid", float(Wyrm.BLOB_HURT), false]])
	var table := {}
	for named in SETS:
		for slot in ["head", "body", "legs"]:
			g.gear.take_off(0, slot)
		for id in SETS[named]:
			dbg.give(0, id)
			g.gear.put_on(0, id)
		var row := {}
		for b in blows:
			p.hp = p.max_hp
			var n := 0
			var first := 0.0
			while not p.is_down and n < 100:
				p.invuln = 0.0
				p.unhurt = false
				var was: float = p.hp
				p.take_damage(p.max_hp * float(b[1]) if b[2] else float(b[1]), Vector2.INF, null)
				if n == 0:
					first = was - p.hp
				n += 1
				if p.is_down or p.hp <= 0.0 or p.hp > was:      # (alone, a fall puts you straight back up whole)
					break
			row[b[0]] = [n, first]
			p.is_down = false
			p.hp = p.max_hp
			await physics_frame
		table[named] = row
		print("%-20s defence %3d, %2d%% less" % [named, int(g.gear.defence(0)), Armour.less(int(g.gear.defence(0)))])
	print("")
	var head := "%-24s" % "blow (one hit, hits to fall)"
	for named in SETS:
		head += " | %-18s" % named
	print(head)
	for b in blows:
		var line := "%-24s" % b[0]
		for named in SETS:
			var c: Array = table[named][b[0]]
			line += " | %5.1f, %3d        " % [c[1], c[0]]
		print(line)
	quit()
