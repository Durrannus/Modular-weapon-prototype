extends SceneTree
## The new opening of the tutorial cave (scripts/cave/boat_intro.gd), switched off until Darren has seen it: the old one
## still plays; with the switch on the boat plays, for one player and for more, with its words and sounds inside its
## shots, skips on the second press like the old one, and leads into the same first card.
##   godot --headless --path . --fixed-fps 60 -s tests/cave_opening.gd

const Boat := preload("res://scripts/cave/boat_intro.gd")
const CaveUI := preload("res://scripts/cave/cave_ui.gd")
const Lab := preload("res://scripts/lab.gd")
const Art := preload("res://scripts/art.gd")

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
	_check("The new opening is switched off", Boat.ON == 0.0 and Boat.film([]) == null)
	Lab.start()
	var rows := Lab.rows.filter(func(r): return str(r["id"]) == "boat_intro:ON")
	_check("Its switch is in the lab, off", rows.size() == 1 and float(Lab.defaults["boat_intro:ON"]) == 0.0)
	_check("Its pictures are here", Boat.ready())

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
	var last := -1
	var cues_ok := true
	for c in info["cues"]:
		cues_ok = cues_ok and CaveUI.CUT_SOUNDS.has(str(c["sound"])) and int(c["frame"]) >= last and int(c["frame"]) < int(info["frames"])
		last = int(c["frame"])
	_check("Every sound is one we have, in order", cues_ok)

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
		Boat.ON = on
		var cave: Node = load("res://scripts/cave/cave.gd").new()
		root.add_child(cave)
		for k in 20:
			await process_frame
			if cave.ui != null and cave.ui.cutting():
				break
		var ui = cave.ui
		_check("The cave opens with %s" % ("the boat" if on > 0.0 else "the old opening"), ui.cutting() and (ui.cut_film != null) == (on > 0.0)
			and int(ui.cut["frames"]) == (int(info["frames"]) if on > 0.0 else 278))
		if on > 0.0:
			_check("The player's own body is in it", str(ui.cut_film.who[0]) == str(cave.players[0].character), str(ui.cut_film.who))
		for k in 60:
			await process_frame
		ui._advance_cut(true, 0.016)
		_check("One press only asks", ui.cutting() and ui.cut_skip > 0.0)
		ui._advance_cut(true, 0.016)
		_check("The second skips it, into the first card", not ui.cutting() and ui.cut_film == null and ui.card_title == "Shipwrecked", str(ui.get("card_title")))
		cave.queue_free()
		await process_frame
	Boat.ON = 0.0
	print("%d failed" % failed)
	quit(1 if failed > 0 else 0)
