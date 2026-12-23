extends SceneTree
## The new opening of the tutorial cave (scripts/cave/boat_intro.gd), on since Darren has seen it: the old one
## plays with the lab's switch on. The boat plays for one player and for more, with its words and sounds inside its
## shots, skips on the second press like the old one, and leads into the same first card.
##   godot --headless --path . --fixed-fps 60 -s tests/cave_opening.gd

const Boat := preload("res://scripts/cave/boat_intro.gd")
const CaveUI := preload("res://scripts/cave/cave_ui.gd")
const Lab := preload("res://scripts/lab.gd")
const Art := preload("res://scripts/art.gd")
const Sounds := preload("res://scripts/cave/boat_sound.gd")

var failed := 0


func _check(what: String, ok: bool, more := "") -> void:
	print("%s  %s%s" % ["PASS" if ok else "FAIL", what, "" if more == "" else "  (" + more + ")"])
	if not ok:
		failed += 1


class Page:
	extends Node2D
	var film: RefCounted
	var t := 0.0
	var drawn := 0

	func _draw() -> void:
		film.draw(self, t)
		drawn += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_check("The new opening is the one that plays", Boat.OLD == 0.0 and Boat.film([]) != null)
	Lab.start()
	var rows := Lab.rows.filter(func(r): return str(r["id"]) == "boat_intro:OLD")
	_check("The old one's switch is in the lab, off", rows.size() == 1 and float(Lab.defaults["boat_intro:OLD"]) == 0.0)
	_check("Its pictures are here", Boat.ready())
	# (The picture bobs, the tide goes up and down: the water still reaches the bottom of the screen.)
	var art := func(n: String) -> Texture2D: return Art.texture("cutscene/boat/%s.png" % n)
	var far: float = art.call("sea_far").get_height() / 8.0
	_check("The sea reaches the bottom of the screen at its highest", 118.0 - 3.0 + far >= Boat.H and 268.0 - 4.0 + art.call("surf").get_height() >= Boat.H)

	# Its words and its sounds.
	var info := Boat.info()
	var fps := float(info["fps"])
	_check("About half a minute", absf(int(info["frames"]) / fps - 32.0) < 3.0, "%.1f s" % (int(info["frames"]) / fps))
	var words_ok := true
	for c in info["captions"]:
		var a := Boat.shot(int(c["from"]) / fps)
		var b := Boat.shot(int(c["to"]) / fps)
		words_ok = words_ok and a[0] == b[0] and int(c["to"]) - int(c["from"]) > fps * 2.0
	_check("Every caption stays inside its shot, long enough to read", words_ok)
	_sounds()

	# Drawn from end to end for one to four players (an error stops the suite: run.sh fails on it).
	for who in [["man"], ["woman", "man"], ["man", "woman", "man"], ["woman", "woman", "man", "man"]]:
		var page := Page.new()
		page.film = Boat.new(who)
		root.add_child(page)
		var t := 0.0
		while t < Boat.END + 0.5:
			page.t = t
			page.queue_redraw()
			await process_frame
			t += 0.25
		_check("Drawn from beginning to end for %d" % who.size(), page.drawn > 120 and page.film.who.size() == who.size())
		page.queue_free()
	_check("Never more than four in the boat, never nobody", Boat.new(["man", "man", "man", "man", "man"]).who.size() == 4 and Boat.new([]).who.size() == 1)

	# In the cave: the old one while it is off, the boat while it is on, the same card after either.
	for on in [0.0, 1.0]:
		Boat.OLD = 1.0 - on
		var cave: Node = load("res://scripts/cave/cave.gd").new()
		root.add_child(cave)
		for k in 20:
			await process_frame
			if cave.ui != null and cave.ui.cutting():
				break
		var ui = cave.ui
		_check("The cave opens with %s" % ("the boat" if on > 0.0 else "the old opening"), ui.cutting() and (ui.cut_film != null) == (on > 0.0)
			and int(ui.cut["frames"]) == (int(info["frames"]) if on > 0.0 else 278))
		var noise = ui._cut_sound
		_check("%s" % ("With its own sounds, not the old storm" if on > 0.0 else "With the old storm under it"), is_instance_valid(noise) == (on > 0.0) and is_instance_valid(ui._cut_bed) == (on <= 0.0))
		if on > 0.0:
			_check("The player's own body is in it", str(ui.cut_film.who[0]) == str(cave.players[0].character), str(ui.cut_film.who))
		for k in 60:
			await process_frame
		ui._advance_cut(true, 0.016)
		_check("One press only asks", ui.cutting() and ui.cut_skip > 0.0)
		ui._advance_cut(true, 0.016)
		_check("The second skips it, into the first card", not ui.cutting() and ui.cut_film == null and ui.card_title == "Shipwrecked", str(ui.get("card_title")))
		_check("The card's picture is the same boat's, or the old ship's", ui.card_picture == (Boat.CARD if on > 0.0 else "cave/ui/card_intro.png") and Art.texture(ui.card_picture) != null, ui.card_picture)
		if on > 0.0:
			_check("The sounds die away, they are not cut", is_instance_valid(noise) and noise.get_children().any(func(p): return p.playing and p.volume_linear > 0.5))
			var by := Time.get_ticks_msec()
			while is_instance_valid(noise) and Time.get_ticks_msec() - by < 20000:
				await process_frame
			_check("And are gone soon after", not is_instance_valid(noise))
		cave.queue_free()
		await process_frame
	Boat.OLD = 0.0
	print("%d failed" % failed)
	quit(1 if failed > 0 else 0)


## Its sounds: every file here, in order of time, each where its shot is, the loops fading out before the film moves on.
func _sounds() -> void:
	var before := -1.0
	var ok := true
	for c in Sounds.CUES:
		ok = ok and float(c[0]) >= before and float(c[0]) < Boat.END and Sounds._load(c[1], c[5]) != null
		before = float(c[0])
	_check("Every sound is here, in order", ok and Sounds.CUES.size() == 14)
	var by := {}
	for c in Sounds.CUES:
		by[c[1]] = c
	_check("The hull strikes when the boat does", absf(float(by["hull_crash"][0]) + 0.02 - (Boat.REEF + Boat.STRIKE)) < 0.05)
	_check("The rocks are heard when they fall", absf(float(by["rockfall"][0]) - (Boat.BEACH + Boat.FALLS)) < 0.1)
	_check("The near thunder cracks on the first flash", absf(float(by["thunder_near"][0]) + 0.19 - (Boat.STORM + Boat.FLASHES[0])) < 0.05)
	_check("The calm sea has faded by the time of the storm", Sounds.loudness(by["sea_calm_loop"], 16.5) == 0.0 and Sounds.loudness(by["sea_calm_loop"], 10.0) == 1.0)
	_check("The hull's strike is 2 dB under its file, so all of it together stays under full loudness", is_equal_approx(Sounds.loudness(by["hull_crash"], 22.3), db_to_linear(-2.0)))
	_check("The storm has faded on the beach", Sounds.loudness(by["storm_loop"], 23.7) == 0.0 and Sounds.loudness(by["storm_loop"], 20.0) == 1.0)
	var node: Node = Sounds.new()
	root.add_child(node)
	node.tick(16.0)
	_check("The music is on the Music slider, the sounds on the Sounds slider", node.playing["music_opening"].bus == &"Music" and node.playing["storm_loop"].bus == &"Sounds")
	node.queue_free()
