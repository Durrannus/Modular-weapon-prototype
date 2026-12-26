extends RefCounted
## WHAT A WEAPON PART WOULD DO TO YOUR WEAPON, IN NUMBERS: for the cards of the anvil, the workbench and the smith
## (version 166. Darren, 26 December: "smith crafting doest tell you the stats of a part").
##
## The numbers are the forge's own (swing_forge.gd: the same names, the same rounding), of the weapon it would go on, as it
## would be with the part on it; beside each what it changes against the part it takes the place of. At the anvil that is
## the part on your weapon of that kind now, at the smith the old part he remakes (Claude's: on your weapon either way, so
## a bow's limbs are counted with your own arrows).

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwingForge := preload("res://scripts/ui/swing_forge.gd")

## The numbers always said of a part, whether it changes them or not; every number it does change is said as well.
const ALWAYS := {"head": ["damage", "speed"], "shot": ["damage"], "grip": ["slots"], "butt": ["crit"]}


## Player's `build` with the part `id` on its weapon of that kind: {against: the name of the part it takes the place of,
## same: it is that very part, old: it is remade, rows: [[name, number, change, a gain], ...]}. `from`: what it is remade from.
## {} for what is no part of a weapon.
static func of(build, id: String, from := "") -> Dictionary:
	var sort := sort_of(id)
	if build == null or sort.is_empty():
		return {}
	var b := SwingBuild.new()
	b.set_data(weapon_of(build, sort[1]))
	if from != "":
		SwingForge._fit_part(b, from)
	var was := on(b, sort[0])
	var now := SwingForge.stat_values(b.compute())
	SwingForge._fit_part(b, id)
	var stats := b.compute()
	var then := SwingForge.stat_values(stats)
	var rows: Array = []
	for row in SwingForge.stat_rows(stats):
		var key := str(row[0])
		var d := float(then[key]) - float(now[key])
		var change := SwingForge.delta_text(key, d)
		if change != "" or key in ALWAYS[sort[0]]:
			var name: String = SwingForge.NL_STAT_NAMES.get(key, key)
			rows.append([name, SwingForge.stat_text(key, then[key]).trim_prefix(name + " "), change, d > 0.0])
	return {"against": str(SwingBuild.part_entry(was).get("name", "")), "same": was == id, "old": from != "", "rows": rows}


## What sort of part it is and for which weapon: ["head", "sword"], or [].
static func sort_of(id: String) -> Array:
	SwingBuild.know(id)
	for kind in SwingBuild.WEAPON_ORDER:
		for pair in [["head", SwingBuild.heads_of(kind)], ["grip", SwingBuild.grips_of(kind)], ["butt", SwingBuild.butts_of(kind)], ["shot", SwingBuild.shots_of(kind)]]:
			if (pair[1] as Dictionary).has(id):
				return [pair[0], kind]
	return []


## The weapon of that kind a player has, in the hand or put away (the plain wooden one if they never held one).
static func weapon_of(build, kind: String) -> Array:
	return build.get_data() if build.weapon() == kind else build.stowed.get(kind, SwingBuild.STARTERS[kind])


static func on(b, sort: String) -> String:
	return str({"head": b.blade, "grip": b.grip, "butt": b.pommel, "shot": b.arrows}[sort])
