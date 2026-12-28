extends SceneTree
## A new world's map starts blank, and the smith tells of the smoke (scripts/highlands/smoke_word.gd).
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_smoke.gd [-- only=new|found|old|two]

const PlayerInput := preload("res://scripts/player_input.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const SmokeWord := preload("res://scripts/highlands/smoke_word.gd")
const Voice := preload("res://scripts/voice.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Save := preload("res://scripts/save.gd")
const WORLD := 424242
const TILE := 32.0
const FIRST_AIM := "Follow the smoke on the horizon."

var fails := 0
var checks := 0
var only := ""


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.substr(5)
	Save.root = "user://scratch_smoke_checks"
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## A game as somebody comes out into it, its arrival card up when the world is new.
func _game(kinds: Array = ["script"], save := {}, arrives := true):
	LandLight.fixed = 0.0
	LandLight.night = 0.0
	var g = Highlands.new()
	for kind in kinds:
		g.inputs.append(PlayerInput.make(kind))
	g.world_seed = WORLD
	g.world_save = save
	g.with_foes = false
	g.with_events = false
	g.welcome = arrives
	root.add_child(g)
	await _frames(8)
	return g


func _end(g) -> void:
	paused = false
	root.remove_child(g)
	g.queue_free()
	await _frames(2)


func _run() -> void:
	await process_frame
	for part in ["new", "found", "old", "two"]:
		if only == "" or only == part:
			await call("_" + part)
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


## Puts away whatever is up (a card, or one line of speech).
func _put_away(g) -> void:
	for k in 4:
		if not g.ui.busy():
			return
		g.ui.advance(true, 1.0)
		await _frames(2)


func _pins(g) -> Array:
	return g.charts.pins().map(func(pin): return pin["id"])


## The smoke is nowhere: on neither map, nor does the whole map widen to where it is.
func _blank(g) -> bool:
	var at: Vector2 = g.folk.smoke_feet() / TILE
	return g.charts.smoke_tile() == Vector2.INF and _pins(g) == ["cave"] and not g.charts.shown_tiles().has_point(at)


func _marked(g) -> bool:
	var at: Vector2 = g.folk.smoke_feet() / TILE
	return g.charts.smoke_tile() == at and _pins(g).has("smoke") and g.charts.shown_tiles().has_point(at)


func _waits(g) -> bool:
	return g.folk.smoke_word.waits()


# --- A new world --------------------------------------------------------------------------------

func _new() -> void:
	var g = await _game()
	var folk = g.folk
	_check(g.ui.card_title != "" and g.ui.busy() and not g.ui.talking(), "a new world opens with the arrival card")
	_check(_waits(g) and _blank(g), "the map has your cave on it and nothing else: %s" % str(_pins(g)))
	_check(folk.aim() == "" and folk.quests().is_empty() and folk.aim_rect().size == Vector2.ZERO, "and there is no goal yet")
	_check(folk.smoking() and folk.smoke.visible, "the smoke stands over the Roost all the same")
	await _frames(120)
	_check(not g.ui.talking(), "he waits while the card is up")
	await _put_away(g)
	g.packs.open(0)
	await _frames(120)
	_check(not g.ui.talking(), "and while a screen is open")
	g.packs.close(0)
	await _frames(20)
	_check(not g.ui.talking(), "not in the same moment")
	await _frames(60)
	_check(g.ui.talking() and g.ui.speaker == folk.SMITH_NAME and g.ui.lines == [Voice.text(SmokeWord.LINE)], "then the smith speaks by himself: \"%s\"" % str(g.ui.lines))
	_check(Voice.speaking(SmokeWord.LINE) and Voice.length(SmokeWord.LINE) > 7.0, "in his own voice")
	_check(_blank(g) and folk.world_data()["folk"]["smoke_told"] == false, "until he is done the map is blank, and whoever leaves now hears him again")
	await _put_away(g)
	_check(not g.ui.busy() and not _waits(g) and _marked(g), "then the smoke is on both maps: %s" % str(_pins(g)))
	_check(not Voice.speaking(), "(the voice stops with the box)")
	_check(g.loot.said == SmokeWord.MARKED, "the screen says so")
	_check(folk.aim() == FIRST_AIM and folk.quests()[0]["id"] == "smoke", "and it is the goal: \"%s\"" % folk.aim())
	await _frames(240)
	_check(not g.ui.busy(), "he says it once")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(folk.world_data()))
	_check(kept["folk"]["smoke_told"] == true, "the world remembers it")
	folk.smoke_word.told = false
	folk.set_world_data(kept)
	_check(not _waits(g) and _marked(g), "and so does its save")
	await _end(g)


# --- Whoever finds it first ---------------------------------------------------------------------

func _found() -> void:
	var g = await _game()
	await _put_away(g)
	g.players[0].get_up(g.folk.cage_feet() + Vector2(0, 60), 1.0)
	await _frames(4)
	_check(g.folk.found.has("roost") and not _waits(g), "somebody who finds the Roost before he has spoken has found it")
	_check(g.charts.smoke_tile() != Vector2.INF and g.folk.aim() == "Clear the roost and break Pip's cage.", "it is on the map, and the goal is what to do there")
	await _frames(200)
	_check(not g.ui.talking(), "and the smith says nothing")
	_check(g.folk.world_data()["folk"]["smoke_told"] == true, "for good")
	await _end(g)
	g = await _game()
	g.folk.pip = 2
	_check(not _waits(g) and g.charts.smoke_tile() == Vector2.INF and g.folk.aim() == "Meet Pip at the cave mouth.", "nor with Pip out of his cage")
	await _end(g)


# --- Worlds from before -------------------------------------------------------------------------

func _old() -> void:
	var g = await _game()
	var data: Dictionary = g.folk.world_data()
	(data["folk"] as Dictionary).erase("smoke_told")
	g.folk.set_world_data(data)
	_check(not _waits(g) and _marked(g) and g.folk.aim() == FIRST_AIM, "a world played before this keeps its mark and its goal")
	g.folk.smoke_word.told = false
	g.folk.set_world_data({"name": "A world from before Pip"})
	_check(not _waits(g) and _marked(g), "so does one from before Pip was in the game")
	g.folk.set_world_data({"folk": {"pip": 0, "found": [], "smoke_told": false}})
	_check(_waits(g) and _blank(g), "one left before the smith had spoken still waits for him")
	await _put_away(g)
	await _frames(80)
	_check(g.ui.talking() and g.ui.lines == [Voice.text(SmokeWord.LINE)], "and he says it then")
	await _end(g)
	g = await _game(["script"], {}, false)
	_check(not _waits(g) and _marked(g), "(a game begun without its arrival, as the checks do, counts as told)")
	await _end(g)


# --- Two at one screen --------------------------------------------------------------------------

func _two() -> void:
	var g = await _game(["kbm", "pad"])
	_check(_blank(g) and g.folk.quests().is_empty(), "two at one screen: blank for both, and no quest in the corner")
	await _put_away(g)
	g.packs.open(1)
	await _frames(120)
	_check(not g.ui.talking(), "he waits for both of them")
	g.packs.close(1)
	await _frames(80)
	_check(g.ui.talking() and g.ui.whose < 0, "and speaks to both")
	await _put_away(g)
	_check(_marked(g) and str(g.folk.quests()[0]["text"]).begins_with("Follow the smoke"), "then both have the mark and the quest")
	await _end(g)
