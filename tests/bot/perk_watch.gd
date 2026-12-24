## The role trees measured (Darren, 23 December 2026: perks are small bonuses, never one-blow kills late on). Used by
## play.gd's fights (duels, the boss simulator) and by wyrm_duel.gd.
##
## BOT_PERKS="punish,flank" (or "tree:striker", every perk of a tree in its order; "tree:striker:3", the first three):
## player one learns them and the squad's level is raised so all of them are awake. Ids the game does not know are
## said once and left out. `give` does nothing when they are already given.
##
## `Blows` counts every blow that lands, from the damage numbers enemies put up: how many, how many crit, the biggest,
## crits a minute (how often perks that start on a crit, Hot Streak and Achilles Heel, would start).

const Perks := preload("res://scripts/highlands/perks.gd")

static var _said := {}


static func wanted() -> Array:
	var want: Array = []
	for one in OS.get_environment("BOT_PERKS").split(",", false):
		var bits := one.split(":")
		if bits[0] == "tree" and bits.size() >= 2:
			var all: Array = Perks.TREE.get(bits[1], [])
			want.append_array(all.slice(0, int(bits[2]) if bits.size() >= 3 else all.size()))
		else:
			want.append(one)
	return want


## Gives player one BOT_PERKS; the perks given now ([] when nothing changed or nothing was asked).
static func give(g) -> Array:
	if not OS.has_environment("BOT_PERKS") or g == null or g.get("levels") == null:
		return []
	var lv = g.levels
	var ok: Array = []
	for id in wanted():
		if Perks.known(str(id)):
			ok.append(str(id))
		elif not _said.has(str(id)):
			_said[str(id)] = true
			print("BOT    THE GAME HAS NO PERK " + str(id))
	while lv.perks.size() < 1:
		lv.perks.append([])
	if lv.perks[0] == ok and int(lv.level) >= ok.size():
		return []
	lv.perks[0] = ok
	lv.level = maxi(int(lv.level), ok.size())
	print("BOT    player one has the perks %s (squad level %d); awake: %s" % [", ".join(ok), lv.level, ", ".join(lv.awake(0))])
	return ok


class Blows:
	const NUMBER := preload("res://scripts/fx/damage_number.gd")
	var tree: SceneTree
	var n := 0
	var crits := 0
	var biggest := 0.0
	var big_crit := 0.0
	var from := 0

	func _init(t: SceneTree) -> void:
		tree = t
		from = Engine.get_physics_frames()
		tree.node_added.connect(_added)

	func _added(node: Node) -> void:
		if node.get_script() != NUMBER or node.word:
			return
		var txt := str(node.text).trim_suffix("!")
		if not txt.is_valid_float() or float(txt) <= 0.0:
			return
		n += 1
		biggest = maxf(biggest, float(txt))
		if node.crit:
			crits += 1
			big_crit = maxf(big_crit, float(txt))

	func stop() -> Dictionary:
		if tree.node_added.is_connected(_added):
			tree.node_added.disconnect(_added)
		var s := float(Engine.get_physics_frames() - from) / float(Engine.physics_ticks_per_second)
		return {"n": n, "crits": crits, "crit_share": float(crits) / float(maxi(n, 1)), "biggest": biggest,
			"biggest_crit": big_crit, "crits_a_minute": float(crits) * 60.0 / maxf(s, 0.01), "seconds": s}
