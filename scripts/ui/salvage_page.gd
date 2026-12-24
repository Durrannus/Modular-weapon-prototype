extends RefCounted
## The forge's BREAK DOWN SPARE PARTS page (scripts/highlands/salvage.gd has the rules): the found parts the forge keeps
## for you, what each gives in Memory, and what it is still in. One more view of the forge's own screen (forge_hall.gd,
## view "salvage"), drawn as its Forge Sparks page is. The list moves under the cursor when it is longer than the plate.

const Art := preload("res://scripts/art.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const Salvage := preload("res://scripts/highlands/salvage.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")

const ROW := "Break down spare parts"
const SHOWN := 8                     # rows on the plate at once


static func _game(hall):
	return hall.folk.game if hall.folk != null else null


static func rows(hall) -> Array:
	return Salvage.parts(_game(hall), hall.who)


## Is the page part of the forge? It goes with the forge room.
static func wanted(hall) -> bool:
	var g = _game(hall)
	return g != null and "room" in g and g.room != null and g.room.wanted() and not rows(hall).is_empty()


static func right(hall) -> String:
	var n := rows(hall).filter(func(p): return str(p["held"]) == "").size()
	return "1 spare" if n == 1 else "%d spare" % n


static func press(hall) -> void:
	var list := rows(hall)
	if list.is_empty():
		hall.go_back()
		return
	var part: Dictionary = list[clampi(hall.blank_row, 0, list.size() - 1)]
	var ask := Salvage.asks(part) if str(part["held"]) == "" else ""
	if ask != "" and hall.sure != str(part["id"]):
		hall.sure = str(part["id"])
		Sfx.play(hall, "click", -10.0, 0.8)
		hall.say(ask, 6.0)
		return
	hall.sure = ""
	hall.ask("salvage", str(part["id"]), func(why): _done(hall, part, str(why)))


## What came of it: "" or why not.
static func _done(hall, part: Dictionary, why: String) -> void:
	if why != "":
		Sfx.play(hall, "click", -14.0, 0.7)
		hall.say(why, 3.0)
		return
	Sounds.say(hall, "salvage_break")
	hall.say("%s broken down: %d Memory to give." % [part["name"], int(part["memory"])], 5.0)
	var left := rows(hall)
	if left.is_empty():
		hall.view = "hall"
		hall.row = 0
	else:
		hall.blank_row = clampi(hall.blank_row, 0, left.size() - 1)


static func draw(hall, silk: Font, pix: Font) -> void:
	var list := rows(hall)
	var root: Control = hall.root
	var step := 21.0
	var n := mini(list.size(), SHOWN)
	var h := 66.0 + step * float(n) + 40.0
	var r := Rect2(120, floorf((hall.SCREEN.y - 32.0 - h) * 0.5), 400, h)
	if not Art.draw_nine(root, "swing/ui/panel.png", r, 8):
		root.draw_rect(r, hall.PLATE)
	var x := r.position.x + 18.0
	var w := r.size.x - 36.0
	var y := r.position.y
	hall._words(silk, Vector2(x, y + 28.0), "BREAK DOWN SPARE PARTS", 16, hall.AMBER)
	if hall.players.size() > 1:
		hall._words(silk, Vector2(x, y + 28.0), "PLAYER %d" % (hall.who + 1), 8, Art.PLAYER_COLORS[hall.who % Art.PLAYER_COLORS.size()], w, HORIZONTAL_ALIGNMENT_RIGHT)
	hall._words(pix, Vector2(x, y + 46.0), "A part is gone for good. Its Memory is yours to give.", Art.TEXT_SIZE, hall.INK)
	var row := clampi(hall.blank_row, 0, maxi(list.size() - 1, 0))
	var first := clampi(row - int(SHOWN / 2.0), 0, maxi(list.size() - SHOWN, 0))
	var ry := y + 56.0
	for k in n:
		var at := first + k
		var part: Dictionary = list[at]
		var rr := Rect2(x, ry + float(k) * step, w, step - 3.0)
		var on := at == row
		var held := str(part["held"]) != ""
		hall.rects.append([rr, "blank", at, 0])
		if not Plain.row(root, rr, on):
			root.draw_rect(rr, hall.AMBER if on else hall.FAINT, false, 1.0)
		var tx := rr.position.x + 8.0
		if on:
			var arrow := Art.texture("swing/ui/cursor.png")
			if arrow != null:
				root.draw_texture(arrow, Vector2(tx, rr.position.y + 4.0))
			tx += 12.0
		hall._words(silk, Vector2(tx, rr.position.y + 13.0), str(part["name"]).to_upper(), 8, hall.FAINT if held else Rarity.ink_of(str(part["rarity"])))
		var where := "in your %s" % part["held"] if held else ("in %s" % part["preset"] if str(part["preset"]) != "" else "")
		var gives := "" if held else "+%d Memory" % int(part["memory"])
		var gw: float = hall._width(pix, gives, Art.TEXT_SIZE)
		hall._words(pix, Vector2(rr.position.x + 8.0, rr.position.y + 13.0), gives, Art.TEXT_SIZE, hall.AMBER if on else hall.DIM, rr.size.x - 16.0, HORIZONTAL_ALIGNMENT_RIGHT)
		hall._words(pix, Vector2(rr.position.x + 8.0, rr.position.y + 13.0), where, Art.TEXT_SIZE, hall.FAINT if held else hall.EMBER, rr.size.x - 16.0 - (gw + 10.0 if gives != "" else 0.0), HORIZONTAL_ALIGNMENT_RIGHT)
	var ay := ry + float(n) * step + 12.0
	if hall.t < hall.note_until and hall.note != "":
		hall._words(pix, Vector2(x, ay), hall.note, Art.TEXT_SIZE, hall.AMBER)
	elif not list.is_empty():
		var about: Array = hall.lines_of(pix, Rarity.text_of(Rarity.part_thing(str(list[row]["id"]))), Art.TEXT_SIZE, w - 48.0)
		for k in mini(about.size(), 2):
			hall._words(pix, Vector2(x, ay + 12.0 * float(k)), str(about[k]), Art.TEXT_SIZE, hall.DIM)
	if list.size() > SHOWN:
		hall._words(pix, Vector2(x, ay), "%d of %d" % [row + 1, list.size()], Art.TEXT_SIZE, hall.DIM, w, HORIZONTAL_ALIGNMENT_RIGHT)
