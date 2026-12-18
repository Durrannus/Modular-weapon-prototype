extends RefCounted
## BATCH 7, THE SAME PICTURES IN EVERY VERSION (Darren, 17 December 2026: "screenshot comparison between versions";
## 18 December: "Go").
##
## The bot takes the same set of pictures in any version of the game, so two versions can be laid side by side and
## whatever changed shows up, wanted or not (tests/bot/pics.py compares two sets and makes the page).
## Everything that could make two runs differ is held still: the same world (its seed), daylight held (night has its
## own picture), no land events, no falling snow, the enemies and animals hidden while the land is pictured, the
## land painted whole before each picture, and every picture taken a fixed number of frames after arriving.
## What still moves between two runs of the SAME version (the player's breathing, a flame, the cage swaying) is
## found by taking the set twice and is left out of the comparison.
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 -s tests/bot/play.gd -- pics seed=424242 out=..
##   tests/bot/pics.sh --old <commit> [--new <commit>]      (both versions, the noise run and the page)
##
## Written for the bot's own run of version 133 and for older versions (it only uses what version 130 already had).

const Nav := preload("res://scripts/highlands/nav.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const Look := preload("res://tests/bot/look.gd")

const WAIT := 60                 # frames between the land being painted and the picture
const PLACES := ["quarry", "watchpost", "roost", "den", "cairns", "gorge", "fault", "scrapyard"]
const NAMES := {"mouth": "The cave mouth", "quarry": "The Old Quarry", "watchpost": "The Watchpost",
	"roost": "The Slinger Roost (Pip's cage)", "den": "The Hound Den (snow)", "cairns": "The Cairns", "gorge": "The Gorge",
	"fault": "The Fault", "scrapyard": "The Scrapyard", "tin": "The nearest tin face", "copper": "The nearest copper face",
	"night": "The cave mouth at night"}

var b                            # the bot (play.gd)
var lk: Look
var taken: Array = []            # [{name, title, section, at}] in the order taken


func _init(bot) -> void:
	b = bot


func run() -> void:
	var g = b._game()
	if g.get("events") != null and g.events != null:
		g.events.on = false
	Snow.FALL = 0
	LandLight.fixed = 0.0
	await b._clear_cards()
	await b.pad.frames(30)

	# The screens, from the cave mouth (batch 4's tour of them: each opened on the controller and pictured).
	b._begin("The screens, pictured", "Menus and controller")
	lk = Look.new(b)
	await _picture("hud_mouth", "The cave mouth as you arrive", "The land")
	await lk.pause_menu()
	_took("menu_pause", "Pause menu", "Screens")
	await lk.inventory()
	_took("menu_inventory", "Inventory", "Screens")
	_took("menu_character", "Character page", "Screens")
	await lk.map()
	_took("menu_map", "Whole map", "Screens")
	await lk.forge()
	_took("menu_forge", "Forge", "Screens")
	for k in ["smelter", "workbench", "anvil"]:
		await lk.station(k)
		_took("menu_" + k, k.capitalize(), "Screens")
	await b._close_screens()
	b._end()

	# The land: each named place, then the nearest ore faces, then the cave mouth at night.
	b._begin("The land, pictured place by place", "The land")
	var home: Vector2 = b._player().spawn_point
	await _at("mouth", home)
	for p in PLACES:
		var at := _near_place(p)
		if at == Vector2.INF:
			b._note("this world has no %s" % p)
			continue
		await _at(p, at)
	for k in [LandMap.TIN, LandMap.COPPER]:
		var at := _ore_face(k, home)
		if at == Vector2.INF:
			b._note("no %s face found" % LandMap.NAMES[k])
			continue
		await _at(LandMap.NAMES[k], at)
	LandLight.fixed = 1.0
	await _at("night", home)
	LandLight.fixed = 0.0
	b._end()
	_write()


## Takes player 0 to `at`, paints the land round it whole, hides the enemies and animals, waits WAIT frames, and
## takes the picture "land_<name>".
func _at(name: String, at: Vector2) -> void:
	var g = b._game()
	b.dbg.heal(0)
	b.dbg.teleport(0, at)
	for k in 3:
		await b.process_frame
		g.land.settle()
	_hide_life()
	await b.pad.frames(WAIT)
	_hide_life()
	await _picture("land_" + name, NAMES.get(name, name), "Places" if name != "night" else "The land")


func _picture(name: String, title: String, section: String) -> void:
	await b._shot(name)
	_took(name, title, section)


func _took(name: String, title: String, section: String) -> void:
	if not FileAccess.file_exists("%s/%s.png" % [b.out, name]):
		b._note("no picture \"%s\" (the screen did not open?)" % name)
		return
	var p = b._player()
	taken.append({"name": name, "title": title, "section": section, "at": [p.global_position.x, p.global_position.y]})
	b._note("pictured %s" % title)


## The land's enemies and animals out of the picture (they walk about differently each run).
func _hide_life() -> void:
	var g = b._game()
	for e in g.foes.all():
		if is_instance_valid(e):
			e.visible = false


## Open ground nearest a named place's middle (batch 4's way of finding it).
func _near_place(name: String) -> Vector2:
	var g = b._game()
	var s = g.map.sites.get(name)
	if s == null:
		return Vector2.INF
	var nav = g.foes.nav
	var t := Vector2i((s["at"] as Vector2).round())
	for r in range(0, 10):
		for k in 16:
			var a := float(k) * TAU / 16.0
			var tt := t + Vector2i(roundi(cos(a) * r), roundi(sin(a) * r))
			if nav.is_free(tt):
				return Nav.middle_of(tt)
	return Vector2.INF


## Open ground beside the ore face of `kind` nearest the cave mouth (as the crow flies).
func _ore_face(kind: int, from: Vector2) -> Vector2:
	var g = b._game()
	var m = g.map
	var nav = g.foes.nav
	var c := Nav.tile_of(from)
	for r in range(1, 220):
		for j in range(-r, r + 1):
			for i in range(-r, r + 1):
				if maxi(absi(i), absi(j)) != r:
					continue
				var t := c + Vector2i(i, j)
				if m.kind(t.x, t.y) != kind:
					continue
				for d: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
					var s := t + d
					if nav.is_free(s) and m.kind(s.x, s.y) != LandMap.WATER:
						return Nav.middle_of(s)
	return Vector2.INF


func _write() -> void:
	var f := FileAccess.open(b.out + "/pics.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"seed": b.seed_value, "pictures": taken}, "\t"))
	f.close()
