extends SceneTree
## The approved audio in the game (version 136): every track, sting and voice loads; the moor's three layers share one
## beat and only change in loudness; which music plays where (tunes.gd); who says what, and that the words fit the
## speech box; the Voices slider. Prints PASS / FAIL lines.
##
##   godot --headless --path . --fixed-fps 60 -s tests/highlands_audio.gd

const PlayerInput := preload("res://scripts/player_input.gd")
const Painter := preload("res://scripts/highlands/land_painter.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const Music := preload("res://scripts/music.gd")
const Voice := preload("res://scripts/voice.gd")
const Tunes := preload("res://scripts/highlands/tunes.gd")
const Folk := preload("res://scripts/highlands/folk.gd")
const Crown := preload("res://scripts/highlands/crown.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Settings := preload("res://scripts/settings.gd")
const SettingsScreen := preload("res://scripts/ui/settings_screen.gd")
const Art := preload("res://scripts/art.gd")
const TILE := 32.0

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


func _wait(until: Callable, most: int) -> int:
	for i in most:
		if until.call():
			return i
		await physics_frame
	return -1


func _run() -> void:
	await physics_frame
	Settings.file = "user://test_audio_settings.cfg"
	_files()
	_words()
	await _moor()
	Painter.load_kit()
	await _places()
	print("%s  audio: %d checks, %d failed" % ["PASS" if fails == 0 else "FAIL", checks, fails])
	quit(1 if fails > 0 else 0)


## Every file is there and loops as the hand-off says.
func _files() -> void:
	for track in Music.LOOP_FROM:
		var s: AudioStreamOggVorbis = Music._load(track)
		_check(s != null and s.loop and is_equal_approx(s.loop_offset, float(Music.LOOP_FROM[track])), "%s loads and loops back to %.2f s" % [track, float(Music.LOOP_FROM[track])])
		_check(Music.VOLUME.has(track), "%s has its loudness" % track)
	for name in Music.STINGS:
		var s: AudioStreamOggVorbis = Music._load(name)
		_check(s != null and not s.loop and s.get_length() > 0.5, "the sting %s loads and plays once" % name)
	# Day, night and fight: whole bars from one start, so they stay in step for good.
	for track in Music.LAYERS:
		var s: AudioStreamOggVorbis = Music._load(track)
		var whole := s.get_length()
		var bar := 4.0 * Music.BEAT
		var off := float(Music.LOOP_FROM[track])
		_check(absf(fposmod(off, bar)) < 0.001 and absf(fposmod(whole - off + 0.0005, bar) - 0.0005) < 0.002, "%s: its loop (%.2f to %.2f s) is whole bars of %.1f s" % [track, off, whole, bar])
	for id in Voice.LINES:
		_check(Voice.length(id) > 0.5, "the voice %s loads (%.1f s)" % [id, Voice.length(id)])
	# The Voices slider (version 136) beside Music and Sounds.
	var rows: Array = SettingsScreen.ROWS["SOUND"]
	_check(rows.any(func(r): return str(r[1]) == "voices") and Settings.DEFAULTS.has("voices"), "Settings has a Voices slider")
	Settings.set_value("voices", 0.5)
	var k := AudioServer.get_bus_index(Settings.bus("Voices"))
	_check(k >= 0 and absf(AudioServer.get_bus_volume_db(k) - linear_to_db(0.5)) < 0.01, "it sets the Voices bus")
	Settings.set_value("voices", 1.0)


## The words: the Bible's, and they fit the speech box.
func _words() -> void:
	_check(Folk.MET_LINES[1] + " " + Folk.MET_LINES[2] == Voice.text("pip_rattlecrown_goal"), "Pip's goal line is the voiced one, over two of the box's lines")
	_check(Folk.MET_VOICES.size() == Folk.MET_LINES.size(), "each of his lines has its voice or none")
	_check(Crown.SAYS["call"].contains("Get 'em, boys!") and Voice.text("rattlecrown_opening").ends_with("Get 'em, boys!"), "\"boys\", as the voice says it")
	_check(Crown.SAYS["fall"].contains(Voice.text("rattlecrown_defeat")) and Crown.SAYS["knee"].contains(Voice.text("rattlecrown_phase4")), "his knee and his fall say what he says")
	var ui = load("res://scripts/cave/cave_ui.gd").new()
	root.add_child(ui)
	var face := Art.texture(Folk.SMITH_FACE)
	var room := 500.0 - 14.0 - float(face.get_width() if face != null else 64) - 10.0 - 16.0
	for id in ["smith_memory", "smith_watchpost", "smith_crown_thread", "smith_smoke"]:
		var parts := Folk.box_lines(Voice.text(id))
		_check(" ".join(parts) == Voice.text(id), "%s: cut for the box without losing a word" % id)
		for line in parts:
			_check((ui._wrap(str(line), room) as Array).size() <= 3, "%s fits the box (\"%s...\")" % [id, str(line).substr(0, 24)])
	ui.queue_free()


## The moor's three layers: the day layer alone by day; the fight comes in within a beat; night crosses over.
func _moor() -> void:
	var m = Music.new()
	root.add_child(m)
	m.play(Music.MOOR, 0.1)
	m.moor_now(false, false)
	await _frames(10)
	_check(m.current == Music.MOOR and m._moor != null and m._moor.stream_count == 3, "the moor plays its three layers together")
	_check(is_equal_approx(float(m.layer_db[0]), float(Music.VOLUME["highlands_day"])) and float(m.layer_db[1]) <= Music.SILENT and float(m.layer_db[2]) <= Music.SILENT, "by day: only the day layer is heard")
	m.moor(false, true)
	var n: int = await _wait(func(): return m.fight, int(Music.BEAT * 60.0) + 6)
	_check(n >= 0, "a fight: the fight layer comes in on the next beat (%d frames)" % n)
	n = await _wait(func(): return is_equal_approx(float(m.layer_db[2]), float(Music.VOLUME["highlands_fight"])), int(Music.FIGHT_IN * 60.0) + 10)
	_check(n >= 0 and is_equal_approx(float(m.layer_db[0]), float(Music.VOLUME["highlands_day"])), "over a beat, with the day layer still under it")
	m.moor(true, false)
	n = await _wait(func(): return not m.fight, int(Music.BEAT * 60.0) + 6)
	_check(n >= 0, "the fight is over: it goes on the next beat")
	n = await _wait(func(): return float(m.layer_db[0]) <= Music.SILENT and is_equal_approx(float(m.layer_db[1]), float(Music.VOLUME["highlands_night"])) and float(m.layer_db[2]) <= Music.SILENT, int(Music.DUSK * 60.0) + 20)
	_check(n >= 0, "dusk: day crosses to night over %d s" % int(Music.DUSK))
	# Under a voice the music goes down, and back up after.
	Voice.say(m, "pip_caged")
	await _frames(20)
	_check(Music.duck_db < -5.0 and Voice.speaking("pip_caged"), "a voice lowers the music (%.1f dB)" % Music.duck_db)
	Voice.stop()
	await _frames(120)
	_check(Music.duck_db > -0.5 and not Voice.speaking(), "and it comes back when the voice stops")
	m.queue_free()
	await _frames(2)


func _game(seed_value: int):
	var g = Highlands.new()
	g.inputs = [PlayerInput.make("script")]
	g.world_seed = seed_value
	g.with_foes = false
	g.welcome = false
	g.with_events = false
	root.add_child(g)
	return g


## Which music where.
func _places() -> void:
	var g = _game(424242)
	await _frames(8)
	var p = g.players[0]
	var t = g.tunes
	_check(t != null and t.place != "", "the Highlands start their music (%s)" % (t.place if t != null else "none"))
	var map = g.map
	var mouth := Vector2(map.mouth) * TILE
	p.global_position = mouth + Vector2(0, 3 * TILE)
	var n: int = await _wait(func(): return t.place == "home" and g.music.current == "base_forge", 200)
	_check(n >= 0, "by the cave mouth: the base and forge track (%s)" % t.place)
	# Out on the moor, by day.
	var out := mouth + Vector2(FoePlan.SAFE + 30.0, 0) * TILE
	for a in 16:
		var at := mouth + Vector2.from_angle(TAU * float(a) / 16.0) * (FoePlan.SAFE + 30.0) * TILE
		if t.place_at(at) == "moor":
			out = at
			break
	p.global_position = out
	n = await _wait(func(): return t.place == "moor" and g.music.current == Music.MOOR, 200)
	_check(n >= 0, "out on the moor: the moor's layers (%s)" % t.place)
	# A place underground.
	var q: Dictionary = map.pockets[int(map.sites["quarry"]["pocket"])]
	p.global_position = Vector2(q["at"]) * TILE
	n = await _wait(func(): return t.place == "underground" and g.music.current == "underground", 200)
	_check(n >= 0, "in the Old Quarry: underground (%s)" % t.place)
	# The Scrapyard's block.
	if map.sites.has("scrapyard") and map.sites["scrapyard"].has("rect"):
		var r: Rect2i = map.sites["scrapyard"]["rect"]
		p.global_position = Rect2(r).get_center() * TILE
		n = await _wait(func(): return t.place == "scrapyard" and g.music.current == "scrapyard", 200)
		_check(n >= 0, "in the Scrapyard: its own music (%s)" % t.place)
	# The smith's line waits for the forge's screen, then he says it with his voice.
	if g.folk != null:
		p.global_position = mouth + Vector2(0, 3 * TILE)
		await _frames(2)
		g.folk.smith_will_say("smith_memory")
		var said: int = await _wait(func(): return g.ui.talking(), 30)
		_check(said >= 0 and g.ui.speaker == Folk.SMITH_NAME and g.ui.lines == Folk.box_lines(Voice.text("smith_memory")) and g.ui.voices.has("smith_memory"), "the smith says his line with his voice")
		_check(g.folk.found.has("said_smith_memory"), "once a world")
		g.ui.lines = []
		g.folk.smith_will_say("smith_memory")
		_check(g.folk.smith_queue.is_empty(), "not again")
	g.queue_free()
	await _frames(3)
