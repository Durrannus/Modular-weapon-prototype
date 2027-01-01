extends SceneTree
## The recorded sounds (scripts/sounds.gd): every file is there, every name the code asks for is in the book and the
## other way round; the takes change; a crowd is not a noise; far off is quieter; loops come and go; the game's own dice
## are left alone; and in the game itself: the streams, an enemy's voice, a player's, the lab's page.
## Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/sounds.gd

const PlayerInput := preload("res://scripts/player_input.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Make := preload("res://scripts/foes/make.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sim := preload("res://scripts/sim.gd")
const Net := preload("res://scripts/net/net.gd")
const Lab := preload("res://scripts/lab.gd")
const LabScreen := preload("res://scripts/ui/lab_screen.gd")
const Music := preload("res://scripts/music.gd")

class Thing extends Node2D:
	var kind := "goblin"
	var elite := false
	var character := "man"

var fails := 0
var checks := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await physics_frame
	_files()
	_names()
	await _crowds()
	await _far()
	await _loops()
	await _lab()
	Painter.load_kit()
	await _game()
	print("%s  sounds: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


func _files() -> void:
	var used := {}
	for name in Sounds.BOOK:
		var e: Dictionary = Sounds.BOOK[name]
		for k in e["files"].size():
			var s: AudioStreamOggVorbis = Sounds.stream(name, k)
			_check(s != null and s.get_length() > (0.03 if str(e["files"][k]).begins_with("everyday/") else 0.2) and s.loop == Sounds.is_loop(name), "%s: take %d loads" % [name, k + 1])
			used[str(e["files"][k]) + ".ogg"] = true
		_check(float(e["db"]) <= 0.0 and str(e["name"]) != "" and str(e["group"]) != "", "%s has its loudness, name and group" % name)
	for dir in ["voices", "wyrm", "places", "everyday"]:
		for f in DirAccess.get_files_at("res://art/sounds/" + dir):
			_check(not f.ends_with(".ogg") or used.has(dir + "/" + f), "%s/%s is in the book" % [dir, f])
	_check(Music._load("shale_wyrm") != null, "the Wyrm has its own music")


## Every name asked for is in the book, and every one in the book is asked for somewhere.
func _names() -> void:
	var asked := {}
	var find := RegEx.create_from_string("Sounds\\.(?:say|hum|hush|stream|level)\\(([^\\n]*)")
	var word := RegEx.create_from_string("\"([a-z]+(?:_[a-z]+)*)\"")
	var moment := RegEx.create_from_string("(?:Sounds\\.(?:play|mix)\\([\\w.]+|Blows\\.shot\\(self, e), ([^,]+),")      # (what follows is the sound made in code)
	var file := RegEx.create_from_string("\"((?:step|hit|hammer|swing|make|build)_[a-z]+)\"")      # (names kept in a table)
	for path in _scripts("res://scripts"):
		if path.ends_with("/sounds.gd"):
			continue
		for m in find.search_all(FileAccess.get_file_as_string(path)):
			for w in word.search_all(m.get_string(1)):
				if w.get_string(1) in ["sword", "at"]:
					continue
				_check(Sounds.BOOK.has(w.get_string(1)), "%s asks for %s, which is in the book" % [path.get_file(), w.get_string(1)])
				asked[w.get_string(1)] = true
		for m in moment.search_all(FileAccess.get_file_as_string(path)):
			for w in word.search_all(m.get_string(1)):
				if not w.get_string(1) in ["wood", "mote", "open"] or m.get_string(1).begins_with(w.get_string()):
					_check(Sounds.BOOK.has(w.get_string(1)), "%s asks for %s, which is in the book" % [path.get_file(), w.get_string(1)])
					asked[w.get_string(1)] = true
		if path.get_file() in ["footsteps.gd", "blow_sounds.gd", "station_screen.gd"]:
			for m in file.search_all(FileAccess.get_file_as_string(path)):
				_check(Sounds.BOOK.has(m.get_string(1)), "%s names %s, which is in the book" % [path.get_file(), m.get_string(1)])
				asked[m.get_string(1)] = true
	for kind in Sounds.FOES:
		for what in {"hound": ["notice", "bite", "hurt", "die", "howl"], "scrap_hound": ["notice", "bite", "hurt", "die"], "shaman": ["notice", "cast", "hurt", "die"]}.get(kind, ["notice", "attack", "hurt", "die"]):
			var name := str(Sounds.OWN.get(kind + "_" + what, str(Sounds.FOES[kind]) + "_" + what))
			_check(Sounds.BOOK.has(name), "a %s has its %s" % [kind, what])
			asked[name] = true
	for what in ["flesh", "stone"]:
		asked["hit_" + what] = true      # (put together: blow_sounds.gd)
	for who in ["man", "woman"]:
		for what in ["attack", "hurt", "dodge", "down"]:
			_check(Sounds.BOOK.has(who + "_" + what), "the %s has a sound for %s" % [who, what])
			asked[who + "_" + what] = true
	for name in Sounds.BOOK:
		_check(asked.has(name), "%s is played somewhere" % name)


func _scripts(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir + "/" + d))
	return out


func _sounding(crowd: String) -> int:
	return (Sounds._on.get(crowd, []) as Array).filter(func(p): return is_instance_valid(p) and p.playing).size()


func _crowds() -> void:
	var last := -1
	var twice := false
	for i in 60:
		var k := Sounds.take("goblin_warrior_attack")
		twice = twice or k == last
		last = k
	_check(not twice, "never the same take twice running")
	Sim.seed_with(5)
	var dice: int = Sim.rng.state
	var gang: Array = []
	for i in 5:
		var t := Thing.new()
		root.add_child(t)
		t.global_position = Vector2(100 + i * 20, 100)
		gang.append(t)
	for t in gang:
		Sounds.foe(t, "hurt")
	_check(_sounding("hurt") == 1, "five goblins hit by one blow: one cry (%d)" % _sounding("hurt"))
	await _frames(25)
	for t in gang:
		Sounds.foe(t, "hurt")
	_check(_sounding("hurt") <= 2, "and never more than two at once (%d)" % _sounding("hurt"))
	Sounds.foe(gang[0], "die")
	_check(_sounding("die") == 1, "a death is still heard among them")
	_check(Sim.rng.state == dice, "the game's own dice were not touched")
	gang[0].kind = "boar"
	_check(not Sounds.foe(gang[0], "die"), "a boar has none, and keeps the old sound")
	Net.theirs = true
	_check(Sounds.say(gang[1], "keg_blast") == null, "the other player's screen makes no sound here")
	Net.theirs = false
	Sounds.ON = false
	_check(Sounds.say(gang[1], "keg_blast") == null, "switched off, nothing plays")
	Sounds.ON = true
	var howl := Sounds.say(gang[1], "hound_howl")
	Sounds.hush("hound_howl")
	await create_timer(0.4).timeout
	_check(not is_instance_valid(howl) or howl.is_queued_for_deletion(), "a howl can be cut off")
	for t in gang:
		t.queue_free()


func _far() -> void:
	var t := Thing.new()
	root.add_child(t)
	t.global_position = Vector2(1000, 0)
	_check(Sounds.far(t.global_position) == 0.0, "in the cave everything is on the one screen")
	Sounds.ears = [Vector2(1000, 100), Vector2(9000, 0)]
	_check(Sounds.far(t.global_position) == 0.0, "near one of the players it is as loud as it is")
	Sounds.ears = [Vector2(1000, 624)]
	_check(is_equal_approx(Sounds.far(t.global_position), Sfx.QUIETER * 0.5), "off the screen it is quieter")
	Sounds.ears = [Vector2(1000, 900)]
	_check(Sounds.say(t, "wyrm_roar") == null, "and far off it is not heard")
	_check(is_equal_approx(Sounds.nearness(Vector2(1000, 850), 100.0), 0.5), "a loop by how near it is")
	Sounds.ears = []
	t.queue_free()
	await _frames(1)


func _loops() -> void:
	var t := Thing.new()
	root.add_child(t)
	for i in 45:
		Sounds.hum(t, "fuse_loop", 0.3)
		Sounds.hum(t, "fuse_loop", 0.8)
		await physics_frame
	var h = Sounds._hums.get("fuse_loop")
	_check(is_instance_valid(h) and h.playing and is_equal_approx(h.share, 0.8), "a loop comes in, as loud as the loudest asks")
	_check(root.get_children().filter(func(n): return n is Sounds.Hum).size() == 1, "one of it, however many ask")
	t.queue_free()
	await _frames(50)
	_check(not is_instance_valid(h), "nobody asks any more: it has faded away")


func _lab() -> void:
	Lab.setup()
	var rows := Lab.rows.filter(func(r): return str(r["id"]).begins_with("sounds:BOOK/"))
	_check(rows.size() == Sounds.BOOK.size(), "the lab lists every sound")
	var id := "sounds:BOOK/keg_blast/db"
	Lab.set_value(id, 3.0, false)
	_check(Sounds.level("keg_blast") == 3.0 and Lab.words(id, 3.0) == "+3 dB" and is_equal_approx(Lab.typed(id, "-4 dB"), -4.0), "and turns one up")
	_check(Lab.summary().contains("A keg blows: -2 dB -> +3 dB"), "and says so in its line")
	Lab.reset(id)
	var s = LabScreen.new()
	root.add_child(s)
	await _frames(2)
	s.open()
	s._show_page("Sounds")
	await _frames(2)
	var plays: Array = s._list.find_children("*", "Button", true, false).filter(func(b): return b.text == "PLAY")
	_check(plays.size() == Sounds.BOOK.size(), "each with a button to hear it (%d)" % plays.size())
	(plays[1] as Button).pressed.emit()
	_check(s._hint.text.begins_with("Goblin warrior chops, take"), "which says what it plays (%s)" % s._hint.text)
	var wide := 0.0
	for r in s._rows.values():
		var l: Label = r["name"]
		wide = maxf(wide, l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x - l.custom_minimum_size.x)
	_check(wide <= 0.0, "and every name fits beside it (%.0f)" % wide)
	s.close()
	s.queue_free()
	await _frames(2)


func _game() -> void:
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = 424242
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	await _frames(5)
	var p = g.players[0]
	_check(Sounds.ears.size() == 1 and (Sounds.ears[0] as Vector2).distance_to(p.global_position) < 40.0, "the land is heard from where the player stands")
	_check(not is_instance_valid(Sounds._hums.get("waterfall_loop")), "no fall is heard at the cave mouth")
	_check(not g.streams.streams.is_empty(), "this land has a stream")
	p.global_position = g.streams.streams[0].foot + Vector2(0, 90)
	p.unhurt = false
	await _frames(45)
	var fall = Sounds._hums.get("waterfall_loop")
	_check(is_instance_valid(fall) and fall.share > 0.5 and is_instance_valid(Sounds._hums.get("stream_loop")), "beside a fall you hear it, and its stream")
	paused = true
	await _frames(45)
	_check(not is_instance_valid(fall), "and not while the game is paused")
	paused = false
	var e = Make.make("goblin", false)
	p.get_parent().add_child(e)
	e.global_position = p.global_position + Vector2(40, 0)
	await _frames(20)
	Sounds._on.clear()
	Sounds._next.clear()
	e.take_hit(1.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	_check(_sounding("hurt") == 1, "a goblin that is hit cries out")
	e.take_hit(9999.0, Vector2.RIGHT, 0.0, false, Color.WHITE)
	_check(_sounding("die") == 1, "and has a death of his own")
	p.invuln = 0.0
	var who := "woman" if p.character == "woman" else "man"
	p.take_damage(1.0, p.global_position + Vector2(20, 0))
	_check(_sounding(who + "_hurt") == 1, "a player that is hurt is heard")
	p.invuln = 0.0
	p.take_damage(9999.0, p.global_position + Vector2(20, 0))
	_check(_sounding(who + "_down") == 1, "and falls with another")
	g.queue_free()
	await _frames(50)
	_check(Sounds.ears.is_empty() and not is_instance_valid(Sounds._hums.get("waterfall_loop")), "leaving the land leaves nothing sounding")
