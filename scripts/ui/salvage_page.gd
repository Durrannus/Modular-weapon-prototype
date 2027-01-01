extends RefCounted
## The forge's BREAK DOWN SPARE PARTS page (scripts/highlands/salvage.gd has the rules): the found parts the forge keeps
## for you, what each gives in Memory, and what it is still in. One more view of the forge's own screen (forge_hall.gd,
## view "salvage"), on its stone tablet as its Forge Sparks page is. The list scrolls when it is longer than the tablet.

const Crafted := preload("res://scripts/ui/crafted.gd")
const Rarity := preload("res://scripts/highlands/rarity.gd")
const Salvage := preload("res://scripts/highlands/salvage.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")

const ROW := "Break down spare parts"


static func _game(hall):
	return hall.folk.game if hall.folk != null else null


static func rows(hall) -> Array:
	return Salvage.parts(_game(hall), hall.who)


## Has the forge's screen a row for it? Whenever there is a part to break down. (Until version 162 it went with the forge
## room, whose trough opened it too; the room is switched off since version 163 and the page stays.)
static func wanted(hall) -> bool:
	return not rows(hall).is_empty()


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
		Sounds.play(hall, "ui_choose", "click", -10.0, 0.8)
		hall.say(ask.replace("Press again", "Press %s again" % ("A" if Crafted.on_pad(hall.players, hall.who) else "E")), 6.0)
		return
	hall.sure = ""
	hall.ask("salvage", str(part["id"]), func(why): _done(hall, part, str(why)))


## What came of it: "" or why not.
static func _done(hall, part: Dictionary, why: String) -> void:
	if why != "":
		Sounds.play(hall, "ui_no", "click", -14.0, 0.7)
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


static func draw(hall) -> void:
	var list := rows(hall)
	var from: float = hall.sub_page("Break down spare parts", "", "A part is gone for good. Its Memory is yours to give.") - 8.0
	var row := clampi(hall.blank_row, 0, maxi(list.size() - 1, 0))
	hall.slips(list.size(), row, from, hall.TABLET.end.y - 40.0, "blank", func(k: int, r: Rect2, on: bool):
		var part: Dictionary = list[k]
		var held := str(part["held"]) != ""
		var where := "in your %s" % part["held"] if held else ("in %s" % part["preset"] if str(part["preset"]) != "" else "")
		Crafted.slip_row(hall.root, r, on, str(part["name"]), [["" if held else "+%d Memory" % int(part["memory"]), Crafted.GOOD], [where, Crafted.INK2 if held else Crafted.BAD]],
				Crafted.INK2 if held else Crafted.PAPER.get(str(part["rarity"]), Crafted.INK), held))
	var news: bool = hall.t < hall.note_until and hall.note != ""
	hall.foot_words("" if list.is_empty() else Rarity.text_of(Rarity.part_thing(str(list[row]["id"]))), 2, hall.IN_W - 48.0)
	if list.size() > 1 and not news:
		Crafted.ink(hall.root, Vector2(hall.IN_X, hall.TABLET.end.y - 22.0), "%d of %d" % [row + 1, list.size()], "text", Crafted.PALE2, HORIZONTAL_ALIGNMENT_RIGHT, hall.IN_W)
