extends SceneTree
## A WORLD THAT IS BEING PLAYED KEEPS ITS LAND (version 175). A save holds only what was changed, so the land under it must
## be made the same by every later version, in every form there has been (WorldGen.FORMS). In version 169 it was not: the
## carved stones moved the trees and boulders of the worlds that 167 and 168 had made, and nothing here said so.
##   godot --headless --path . --fixed-fps 60 -s tests/saving_lands.gd [-- ref]
## Each world below is made twice over: as the generator makes it, with its chests and camps ("made"), and as it stands when
## somebody opens it to play, with everything a later version cuts into it ("opened"). Both are held to saving_lands_ref.json.
## With "ref" the file is written again. "made" may only change with WorldGen.GEN, or with a form of its own for new worlds;
## "opened" also when a version means to put something new into the worlds people have (it must keep clear of what they dug
## and built, and the README says so).

const Highlands := preload("res://scripts/highlands/highlands.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const WorldGen := preload("res://scripts/highlands/world_gen.gd")
const WholeLand := preload("res://scripts/highlands/whole_land.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Save := preload("res://scripts/save.gd")

const REF := "res://tests/saving_lands_ref.json"
## [the land's form, the world's number, the layout its save says (a form 1 save says none, and starts looking at the first)]: up to 166; from 167 (its first layout had no room for a place) and
## another; from 171.
const WORLDS := [[1, 424242, 0], [2, 300167, 1], [2, 424242, 0], [3, 424242, 0], [3, 300173, 0]]

var fails := 0
var checks := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _mark(what) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(what if what is PackedByteArray else str(what).to_utf8_buffer())
	return ctx.finish().hex_encode().left(12)


## The Highlands' own ground, as big as all the land was in version 175: the room round it (LandMap.LOW) is no part of theirs.
func _own(kinds: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	for y in LandMap.SIZE:
		out.append_array(kinds.slice(LandMap.key(0, y), LandMap.key(0, y) + LandMap.SIZE))
	return out


func _made(w: Array) -> Dictionary:
	var plans := WholeLand.make(w[1], w[0], w[2])
	return {"rock": _mark(_own(plans["map"].kinds)), "things": _mark(plans["map"].things), "chests": _mark(plans["chests"]), "camps": _mark(plans["groups"])}


func _opened(w: Array) -> Dictionary:
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_save = {"seed": w[1], "form": w[0], "lay": w[2], "land": WorldGen.GEN, "dug": []}
	g.with_foes = false
	g.with_events = false
	root.add_child(g)
	var out := {"rock": _mark(_own(g.map.kinds)), "things": _mark(g.map.things), "chests": _mark(g.chest_plan.map(func(c): return c.get("tile")))}
	_check(not g.new_world and not g.relaid and g.map.form == w[0] and g.map_lay >= w[2], "(world %d of form %d, layout %d, opens as one that was played)" % [w[1], w[0], w[2]])
	g.queue_free()
	for i in 3:
		await process_frame
	return out


func _run() -> void:
	await process_frame
	Save.root = "user://test_saving_lands"
	var now := {}
	for w in WORLDS:
		now["form %d, world %d, layout %d" % w] = {"made": _made(w), "opened": await _opened(w)}
	if "ref" in OS.get_cmdline_user_args():
		var f := FileAccess.open(REF, FileAccess.WRITE)
		f.store_string(JSON.stringify({"gen": WorldGen.GEN, "worlds": now}, "\t") + "\n")
		f.close()
		print("wrote " + REF)
	var ref = JSON.parse_string(FileAccess.get_file_as_string(REF))
	_check(ref is Dictionary and int(ref.get("gen", 0)) == WorldGen.GEN and ref["worlds"].size() == WORLDS.size(), "the lands on file are this making of the land (GEN %d)" % WorldGen.GEN)
	_check(WorldGen.FORMS.keys().all(func(form): return WORLDS.any(func(w): return w[0] == form)), "a world of every form there is is looked at (a new form in WorldGen.FORMS: add one)")
	for name in now:
		for how in now[name]:
			var was: Dictionary = ref["worlds"].get(name, {}).get(how, {})
			var moved: Array = now[name][how].keys().filter(func(k): return was.get(k, "") != now[name][how][k])
			_check(moved.is_empty(), "%s: %s as it always was%s" % [name, how, "" if moved.is_empty() else ". CHANGED: %s. Everybody's worlds of this form change with it: see the top of this test" % [moved]])
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)
