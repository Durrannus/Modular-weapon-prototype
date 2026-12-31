extends SceneTree
## Checks of the small picture of the very weapon in your hand, slot 1 of the bar (scripts/weapon/bar_weapon.gd, version 177).
## Every head with every handle and end piece there is (found and unique ones too) stays inside the slot, has hard edges and
## an unbroken line of ink round it; another part is another picture; a crystal and a string show; making one is quick.
## That a swap changes it in the game, and that two players each see their own, is in tests/highlands_tools.gd.
##   godot --headless --path . --fixed-fps 60 -s tests/bar_weapon.gd

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const BarWeapon := preload("res://scripts/weapon/bar_weapon.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")

var fails := 0
var checks := 0
var slowest := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", what])


func _init() -> void:
	var found := {"head": [], "grip": [], "pommel": []}
	for base in SwingBuild.BASE_ORDER:
		var part := str(SwingBuild.BASES[base].get("part", ""))
		for r in SwingBuild.RARITIES:
			if found.has(part):
				found[part].append([str(SwingBuild.BASES[base].get("weapon", "")), SwingBuild.found_id(str(base), str(r), str(SwingBuild.FOUND_METALS[r][-1]), 0, str(SwingBuild.effects_for(str(base))[0]) if str(r) == "epic" else "")])
	_kind("sword", SwingBuild.BLADES.keys(), SwingBuild.GRIPS.keys(), SwingBuild.POMMELS.keys(), [""], found)
	_kind("hammer", SwingBuild.HEADS.keys(), SwingBuild.HAFTS.keys(), SwingBuild.WEIGHTS.keys(), [""], found)
	_kind("staff", SwingBuild.STAFF_HEADS.keys(), SwingBuild.SHAFTS.keys(), SwingBuild.CAPS.keys(), SwingBuild.CRYSTALS.keys(), found)
	_kind("bow", SwingBuild.LIMBS.keys(), SwingBuild.BOW_GRIPS.keys(), SwingBuild.STRINGS.keys(), [""], found)
	_check(SwingBuild.UNIQUE_PARTS.all(func(id): return SwingBuild.BLADES.has(id) or SwingBuild.HEADS.has(id) or SwingBuild.LIMBS.has(id) or SwingBuild.CRYSTALS.has(id)), "(the four unique parts were among them)")
	_check(slowest < 80000, "the slowest took %.1f ms, once for each set of parts" % (slowest / 1000.0))
	_check(BarWeapon.of({}) == null and BarWeapon.of({"weapon": "sword", "blade": "no_such", "grip": "wooden_grip"}) == null, "a weapon with no picture gives none, and the bar draws its old one")
	print("the weapon on the bar: %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


## Every head on the first handle, then every handle, end piece and crystal on the first head and on the longest.
func _kind(kind: String, heads: Array, grips: Array, ends: Array, shots: Array, found: Dictionary) -> void:
	for f in found["head"]:
		if f[0] == kind:
			heads.append(f[1])
	for f in found["grip"]:
		if f[0] == kind:
			grips.append(f[1])
	var bad: Array = []
	var seen := {}
	var most := Vector2.ZERO
	var longest := ""
	var reach := 0.0
	var builds: Array = []
	for h in heads:
		builds.append([h, grips[0], ends[0], shots[0]])
	for h in [heads[0], heads[-1]]:
		for g in grips:
			builds.append([h, g, ends[-1], shots[-1]])
		for e in ends:
			builds.append([h, grips[-1], e, shots[0]])
		for s in shots:
			builds.append([h, grips[0], ends[0], s])
	for b in builds:
		var began := Time.get_ticks_usec()
		var tex := BarWeapon.of({"weapon": kind, "blade": b[0], "grip": b[1], "pommel": b[2], "arrows": b[3]})
		slowest = maxi(slowest, Time.get_ticks_usec() - began)
		if tex == null:
			bad.append([b, "no picture"])
			continue
		var img := tex.get_image()
		most = most.max(Vector2(img.get_size()))
		seen[img.get_data().hex_encode()] = true
		var why := _wrong(img, kind)
		if why != "":
			bad.append([b, why])
	_check(bad.is_empty(), "%s: %d put together, each inside %d by %d, sharp, with a line of ink round it (the biggest %s)%s" % [kind, builds.size(), BarWeapon.BOX, BarWeapon.BOX, most, "" if bad.is_empty() else " NOT: " + str(bad.slice(0, 6))])
	_check(seen.size() * 3 >= builds.size(), "and other parts make another picture (%d different ones)" % seen.size())


func _wrong(img: Image, kind: String) -> String:
	var w := img.get_width()
	var h := img.get_height()
	if w > BarWeapon.BOX or h > BarWeapon.BOX:
		return "too big: %s" % img.get_size()
	if maxi(w, h) < 24:
		return "too small: %s" % img.get_size()
	var open := 0
	var dots := 0
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a == 0.0:
				continue
			if c.a < 1.0:
				return "a soft edge"
			if c.r + c.g + c.b < 0.18:
				continue
			dots += 1
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + (d as Vector2i)
				if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or img.get_pixelv(q).a == 0.0:
					open += 1
					break
	if dots < 40:
		return "only %d dots of colour" % dots
	return "the line of ink is broken at %d dots" % open if open > (40 if kind == "bow" else 0) else ""      # (a bow's string has none)
