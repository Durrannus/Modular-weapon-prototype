extends SceneTree
## The forge's two paper tags never cut a word or a number (version 166, after Darren's test of 26 December 2026: "smith
## crafting doest tell you the stats of a part"): the right one with every rune of each weapon and every mix of threads
## before it, the left one with every part, rune and thread and every kind of found part.
##
## godot --headless --path . -s tests/forge_words.gd
const S := preload("res://scripts/weapon/swing_build.gd")
const F := preload("res://scripts/ui/swing_forge.gd")
const Crafted := preload("res://scripts/ui/crafted.gd")

var checks := 0
var failed := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	failed += 0 if ok else 1
	print(("ok    " if ok else "FAIL  ") + what)


func _run() -> void:
	await process_frame
	var f = F.new()
	f.build = S.new()
	root.add_child(f)
	await process_frame
	for kind in S.WEAPON_ORDER:
		_right(f, kind)
	_left(f)
	print("the forge's words: %d checks, %d failed" % [checks, failed])
	quit(1 if failed > 0 else 0)


func _right(f, kind: String) -> void:
	f.build.take(kind)
	var stats: Dictionary = f.build.compute()
	var threads: Array = S.FITTINGS.keys().filter(func(id): return S.fits(id, kind) and S.FITTINGS[id]["kind"] == "band")
	var runes: Array = S.FITTINGS.keys().filter(func(id): return S.fits(id, kind) and S.FITTINGS[id]["kind"] == "rune")
	var over: Array = []
	var low := INF
	for r in runes:
		for mask in 1 << threads.size():
			var slots: Array = range(threads.size()).filter(func(k): return mask & (1 << k)).map(func(k): return threads[k]) + [r]
			var res: Dictionary = S.resolve(slots)
			stats["effects"] = res["effects"]
			stats["slot_info"] = res.get("info", {})
			f.build.line = slots
			f.selected = slots.size() - 1
			var got: Dictionary = f.nl_right(stats)
			low = minf(low, F.NL_DOES_END - float(got["stats_at"]))
			if not got["fits"]:
				over.append(slots)
	_check(over.is_empty(), "%s: what each of %d runes does and every number of the weapon stand whole on the right tag, with every mix of %d threads (over: %s)" % [kind, runes.size(), threads.size(), str(over.slice(0, 3))])


func _left(f) -> void:
	var over: Array = []
	var n := 0
	for table in [S.BLADES, S.LIMBS, S.HEADS, S.STAFF_HEADS, S.GRIPS, S.BOW_GRIPS, S.HAFTS, S.SHAFTS, S.POMMELS, S.STRINGS, S.WEIGHTS, S.CAPS, S.ARROWS, S.CRYSTALS, S.FITTINGS]:
		for id in table.keys():
			n += 1
			if not _whole(f, id):
				over.append(id)
	for base in S.BASE_ORDER:
		for effect in S.effects_for(base) + [""]:
			var id := S.found_id(base, "epic" if effect != "" else "rare", "copper", 4, str(effect))
			S.know(id)
			n += 1
			if not _whole(f, id):
				over.append(id)
	_check(n > 300 and over.is_empty(), "what every part, rune and thread says stands whole on the left tag (%d of them; over: %s)" % [n, str(over.slice(0, 5))])


## Does what a part says fit under its name on the left tag, with the line about Alt under a rune's?
func _whole(f, id: String) -> bool:
	var room: float = F.NL_TAG.size.x - 16.0
	var y: float = F.NL_TAG.position.y + 16.0 + 13.0 * Crafted.name_lines(f._name(id), "bold", room, 2).size()
	var high: float = F.NL_TAG.end.y - 4.0 - y
	var way: Array = F.nl_part_way([f._desc(id)] + (["~Hold Alt to preview"] if f._is_rune(id) else []), room, high)
	return float(way[1]) * (way[2] as Array).size() <= high
