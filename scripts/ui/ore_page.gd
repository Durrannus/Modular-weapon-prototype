extends RefCounted
## The forge's ORE KNOWLEDGE page (delver.gd): a Delver with the capstone picks which ore's bonus is at work. One more
## view of the forge's own screen (forge_hall.gd, view "ore"), as its Forge Sparks page is: this holds its rows, what a
## press does and how it looks. At a Field Anvil the screen opens on it, with weapons and runes as its first row.

const Crafted := preload("res://scripts/ui/crafted.gd")
const Sfx := preload("res://scripts/sfx.gd")

const ROW := "Ore Knowledge"         # what the row in the forge's hall is called


static func of(hall):
	return hall.folk.game.get("delver") if hall.folk != null and hall.folk.game != null else null


static func wanted(hall) -> bool:
	var d = of(hall)
	return d != null and d.has(hall.who, "ore_knowledge")


## Is there a bonus to pick, and none picked?
static func to_do(hall) -> bool:
	var d = of(hall)
	return wanted(hall) and str(d.chosen[hall.who]) == "" and not (d.learnt[hall.who] as Array).is_empty()


## The hall's words beside the row: the bonus at work.
static func right(hall) -> String:
	var d = of(hall)
	if not wanted(hall):
		return ""
	var on := str(d.chosen[hall.who])
	if on != "":
		return "%s: %s" % [str(d.row_of(on)["name"]), d.words(on)]
	return "Pick a bonus" if to_do(hall) else "No ore mined yet"


## [{do: "weapons" | "pick" | "unknown", ore, text, right}]
static func rows(hall) -> Array:
	var d = of(hall)
	var out: Array = []
	if hall.at_anvil:
		out.append({"do": "weapons", "ore": "", "text": "Weapons and runes", "right": ""})
	if d == null:
		return out
	for r in d.ORES:
		var id := str(r["id"])
		if id in d.learnt[hall.who]:
			out.append({"do": "pick", "ore": id, "text": "%s: %s" % [str(r["name"]), d.words(id)], "right": "at work" if str(d.chosen[hall.who]) == id else ""})
		else:
			out.append({"do": "unknown", "ore": id, "text": str(r["name"]), "right": "not mined yet"})
	return out


static func press(hall) -> void:
	var list := rows(hall)
	if list.is_empty():
		hall.go_back()
		return
	var r: Dictionary = list[clampi(hall.blank_row, 0, list.size() - 1)]
	if str(r["do"]) == "weapons":
		hall._go_on("weapons_for")
		return
	hall.ask("ore", str(r["ore"]), func(why): _done(hall, str(r["ore"]), str(why)))


## What came of it: "" or why not.
static func _done(hall, ore: String, why: String) -> void:
	if why != "":
		hall._no(why)
		return
	Sfx.play(hall, "anvil", -8.0, 1.25)
	hall.say("%s it is: %s." % [str(of(hall).row_of(ore)["name"]), of(hall).words(ore)])


static func draw(hall) -> void:
	var d = of(hall)
	var list := rows(hall)
	var from: float = hall.sub_page(ROW, "item_%s_ore" % (str(d.chosen[hall.who]) if str(d.chosen[hall.who]) != "" else "tin"),
		"What you have learnt from the ore you mine. One bonus is at work at a time, always, until you pick another.")
	hall.slips(list.size(), clampi(hall.blank_row, 0, maxi(list.size() - 1, 0)), from, hall.TABLET.end.y - 50.0, "blank", func(k: int, r: Rect2, on: bool):
		var done := str(list[k]["right"]) == "at work"
		Crafted.slip_row(hall.root, r, on, str(list[k]["text"]), [[str(list[k]["right"]), Crafted.GOOD if done else Crafted.INK2, "bold" if done else "text"]]))
	var about := ""
	if not list.is_empty():
		match str(list[clampi(hall.blank_row, 0, list.size() - 1)]["do"]):
			"weapons": about = "Change your weapon's parts and runes here, as you would at the forge."
			"unknown": about = "Break one piece of it with your pickaxe and you know it for good."
			_: about = "It uses up no ore, and you may change it here as often as you like."
	hall.foot_words(about)
