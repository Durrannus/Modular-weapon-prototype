extends SceneTree
## SAVES FROM 159 AND 170 OPEN IN 172 WITH NOTHING LOST (seats come late, one Blank stone). The saves in
## `tests/fixtures/saves_from_159/` and `saves_from_170/` were written by those versions' own code (29 December 2026,
## one character and its world each): a rare bronze dagger with four runes and the Twice thread (grip 1 + head 2 +
## the trophy seat then, three seats now), an epic bow put away with four, two passive blanks and an active blank in
## the bag. Never write them anew. Each is copied to a folder of this check's own and opened in the Highlands.
const PlayerInput := preload("res://scripts/player_input.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Save := preload("res://scripts/save.gd")

var checks := 0
var fails := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL " + what)


func _frames(n: int) -> void:
	for k in n:
		await physics_frame


func _run() -> void:
	await physics_frame
	Painter.load_kit()
	for v in ["159", "170"]:
		await _open(v)
	print("%s  old_saves_172: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


## Copies one version's saves into user://test_old_saves/<v> (emptied first).
func _copy(v: String) -> String:
	var to := "user://test_old_saves/" + v
	for sub in [Save.CHARACTERS, Save.WORLDS]:
		DirAccess.make_dir_recursive_absolute("%s/%s" % [to, sub])
		var old := DirAccess.open("%s/%s" % [to, sub])
		for f in old.get_files():
			old.remove(f)
		var from := "res://tests/fixtures/saves_from_%s/%s" % [v, sub]
		for f in DirAccess.get_files_at(from):
			if f.ends_with(".json"):
				DirAccess.copy_absolute("%s/%s" % [from, f], "%s/%s/%s" % [to, sub, f])
	return to


func _open(v: String) -> void:
	Save.root = _copy(v)
	var cid: String = Save.ids(Save.CHARACTERS)[-1]
	var wid: String = Save.ids(Save.WORLDS)[-1]
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.characters = [Save.read(Save.CHARACTERS, cid)]
	g.world_save = Save.read(Save.WORLDS, wid)
	g.with_foes = false
	g.with_events = false
	root.add_child(g)
	for k in 900:
		await physics_frame
		if g.players.size() > 0 and g.loot != null and g.tools != null:
			break
	await _frames(30)
	var b = g.builds[0]
	var at := " (saved by %s)" % v
	_check(str(b.blade).begins_with("dagger~rare~bronze"), "the rare blade is still in the hand" + at)
	_check(b.line == ["leap", "", "weak_point"], "its line fits three seats; the first rune and the trophy seat's stay: %s%s" % [b.line, at])
	_check(b.unseated == ["shockwave", "twice"], "the passive came out with its thread, and waits to be told: %s%s" % [b.unseated, at])
	var bow: Array = b.stowed.get("bow", [])
	_check(bow.size() == 5 and bow[3] == ["volley", "snipe", "ricochet", "steady_aim"], "the epic bow put away keeps its four (2 + 1 + the trophy seat)" + at)
	for id in ["leap", "shockwave", "weak_point", "volley", "snipe", "ricochet", "steady_aim"]:
		_check(g.owned[0] is Array and id in g.owned[0], "the character still has %s%s" % [id, at])
	var bag = g.tools.bag_of(0)
	_check(bag.count("blank_stone") == 3 and bag.count("passive_blank") == 0 and bag.count("active_blank") == 0, "the three old blanks are three Blank stones: %d%s" % [bag.count("blank_stone"), at])
	g.hall.open(0)
	await _frames(5)
	_check(b.unseated.is_empty(), "the forge tells it, once" + at)
	g.hall.close()
	await _frames(3)
	_check(g.save_now(true), "it saves again" + at)
	var back := JSON.stringify(Save.read(Save.CHARACTERS, cid))
	_check(not back.contains("passive_blank") and not back.contains("active_blank") and back.contains("blank_stone"), "the saved character holds only Blank stones" + at)
	_check(back.contains("weak_point") and back.contains("shockwave") and back.contains("snipe"), "and every rune" + at)
	g.queue_free()
	await _frames(3)
