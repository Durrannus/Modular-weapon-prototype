extends RefCounted
## THE SMITH'S JOURNAL AND THE ROLE TREES, PLAYED AND PICTURED (version 164, 26 December 2026).
##
## A new character with two points to spend: the goal and the forge's menu while the trees are shut, the old
## watchtower's lectern by day and by night, the journal taken on the controller (Y), the goal again, the journal
## handed to the smith on the controller, his words, and the forge's menu and the trees page once they are open.
## Every step is checked against the game's own state as well as pictured, so it also runs headless (no pictures).
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 -s tests/bot/play.gd -- journal seed=424242 out=..

const LandLight := preload("res://scripts/highlands/land_light.gd")
const Snow := preload("res://scripts/highlands/snow.gd")

var b                            # the bot (play.gd)
var taken: Array = []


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
	b._begin("The smith's journal and the role trees", "Version 164")
	var w = g.watchpost
	var tw = g.levels.trees_wait
	if w == null or not w.ok():
		b._note("this world has no Watchpost: the trees are open from the start (%s)" % ("open" if not tw.shut() else "SHUT"))
		b._end()
		return
	g.levels.level = 2
	await b.pad.frames(10)
	b._note("two points to spend; the trees are %s; the forge's row says: %s" % ["shut" if tw.shut() else "OPEN", tw.why()])
	b._note("the goal says: \"%s\"" % g.folk.aim())
	await _picture("goal_points", "The goal with two points to spend")
	await _hall("forge_shut", "The forge's menu while the smith has no journal")
	if tw.shut():
		var said = g.levels.learn(0, "challenge")
		if said == "":
			b._fail("a perk was learnt while the trees are shut")
		else:
			b._note("learning a perk now is refused: \"%s\"" % said)

	# The lectern, by day and by night.
	var foot: Vector2 = w.lectern_foot()
	b.dbg.heal(0)
	b.dbg.teleport(0, foot + Vector2(0, 70))
	for k in 3:
		await b.process_frame
		g.land.settle()
	await b.pad.frames(60)
	await _picture("lectern_day", "The lectern by day")
	var it := _its("Take the journal")
	b._note("by day: the journal is %s; \"Take the journal\" is %s" % ["on the lectern" if w.journal == "" else w.journal, "there" if not it.is_empty() else "NOT there"])
	LandLight.fixed = 1.0
	await b.pad.frames(90)
	await _picture("lectern_night", "The lectern by night")
	LandLight.fixed = 0.0
	await b.pad.frames(30)

	# Taken on the controller.
	it = _its("Take the journal")
	if it.is_empty():
		b._fail("nothing offers \"Take the journal\" at the lectern")
	else:
		b.dbg.teleport(0, (it["at"] as Vector2) + Vector2(0, 10))
		await b.pad.frames(20)
		await b._clear_cards()
		for tries in 3:
			if w.journal == "taken":
				break
			await b.pad.press(JOY_BUTTON_Y, 4, 30)
			await b.pad.frames(30)
		await _picture("journal_taken", "The journal just taken")
		_step(w.journal == "taken", "Y at the lectern takes the journal (%s)" % w.journal)
	await b._clear_cards()
	b._note("the goal now says: \"%s\"" % g.folk.aim())
	await _hall("forge_carried", "The forge's menu with the journal in the bag")

	# To the smith, and handed in on the controller.
	var give := _its("Give the smith the keeper's journal")
	if give.is_empty():
		b._fail("nothing offers \"Give the smith the keeper's journal\"")
	else:
		b.dbg.teleport(0, (give["at"] as Vector2) + Vector2(0, 10))
		for k in 3:
			await b.process_frame
			g.land.settle()
		await b.pad.frames(30)
		await b._clear_cards()
		for tries in 3:
			if w.journal == "given":
				break
			await b.pad.press(JOY_BUTTON_Y, 4, 30)
			await b.pad.frames(30)
		await b.pad.frames(30)
		await _picture("journal_given", "The smith given his journal")
		_step(w.journal == "given" and not tw.shut(), "Y by the smith hands the journal in, and the trees open (%s, %s)" % [w.journal, "shut" if tw.shut() else "open"])
		for k in 20:
			await b._clear_cards()
			await b.pad.frames(30)
			if tw.news == false and not g.folk.smith_queue.has("smith_journal"):
				break
		await _picture("trees_open_line", "After the smith's words")
	await _hall("forge_open", "The forge's menu with the trees open")
	if not tw.shut():
		g._open_hall(0)
		await b.pad.frames(10)
		g.hall.view = "trees"
		g.hall.root.queue_redraw()
		await b.pad.frames(20)
		await _picture("forge_trees", "The role trees")
		g.hall.close()
		await b.pad.frames(10)
		var said = g.levels.learn(0, "challenge")
		_step(said == "", "a perk can be learnt now (%s)" % (said if said != "" else "learnt"))
	b._end()
	var f := FileAccess.open("%s/journal.json" % b.out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(taken, " "))


func _hall(name: String, title: String) -> void:
	var g = b._game()
	g._open_hall(0)
	await b.pad.frames(20)
	var rows: Array = g.hall.rows()
	b._note("%s: rows %s; Role trees reads \"%s\"" % [title, rows, g.forge_words(0)])
	await _picture(name, title)
	g.hall.close()
	await b.pad.frames(10)


func _step(ok: bool, text: String) -> void:
	if ok:
		b._note(text)
	else:
		b._fail(text)


func _its(text: String) -> Dictionary:
	var g = b._game()
	for it in g.interactables:
		if str(it.get("text", "")).begins_with(text):
			return it
	return {}


func _picture(name: String, title: String) -> void:
	await b._shot(name)
	taken.append({"name": name, "title": title})
