extends RefCounted
## The forge's FORGE SPARKS page (forge_sparks.gd): hand in the Spark you carry, and choose a lasting boost for each
## that has been handed in here. It is one more view of the forge's own screen (forge_hall.gd, view "sparks"), drawn as
## its blank stones are, on the stone tablet: this holds its rows, what a press does and how it looks, and the screen keeps the buttons.

const Crafted := preload("res://scripts/ui/crafted.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")

const ROW := "Forge Sparks"          # what the row in the forge's hall is called


## The world's Sparks, or null in a game without them.
static func of(hall):
	return hall.folk.game.sparks if hall.folk != null and hall.folk.game != null and "sparks" in hall.folk.game else null


## Is there something to see to about Sparks for whoever has the screen? (Carrying one of another world's, the row is there
## too, and says so.)
static func wanted(hall) -> bool:
	var s = of(hall)
	return s != null and (s.at_forge(hall.who) or s.carried(hall.who) > 0)


## The hall's words beside the row.
static func right(hall) -> String:
	var s = of(hall)
	if s == null:
		return ""
	var n: int = s.picks(hall.who)
	if n > 0:
		return "A boost to choose" if n == 1 else "%d boosts to choose" % n
	return "%d to hand in" % s.to_hand(hall.who) if s.to_hand(hall.who) > 0 else "Another world's"


## [{do: "choose" | "hand_in", what, text, right, has}]
static func rows(hall) -> Array:
	var s = of(hall)
	var out: Array = []
	if s == null:
		return out
	if s.picks(hall.who) > 0:
		for what in s.offers():
			var w: Array = s.worth(hall.who, what)
			out.append({"do": "choose", "what": what, "text": str(s.NAMES[what]), "right": str(w[0]), "has": str(w[1])})
	if s.to_hand(hall.who) > 0:
		out.append({"do": "hand_in", "what": "", "text": "Hand in a Forge Spark", "right": "a boost for %s" % ("everybody" if hall.players.size() > 1 else "good"), "has": ""})
	if out.is_empty() and s.carried(hall.who) > 0:
		out.append({"do": "keep", "what": "", "text": "Keep it for its own world" if s.carried(hall.who) == 1 else "Keep them for their own world", "right": "", "has": ""})
	return out


## The row the cursor is on is pressed.
static func press(hall) -> void:
	var s = of(hall)
	var list := rows(hall)
	if s == null or list.is_empty():
		hall.go_back()
		return
	var r: Dictionary = list[clampi(hall.blank_row, 0, list.size() - 1)]
	if str(r["do"]) == "keep":
		hall.go_back()
		return
	hall.ask("spark" if str(r["do"]) == "hand_in" else "boost", str(r["what"]), func(why): _done(hall, r, str(why)))


## What came of it: "" or why not.
static func _done(hall, r: Dictionary, why: String) -> void:
	var s = of(hall)
	if why != "":
		Sounds.play(hall, "ui_no", "click", -14.0, 0.7)
		hall.say(why, 2.5)
		return
	Sfx.play(hall, "anvil", -8.0, 1.1 if str(r["do"]) == "hand_in" else 1.25)
	if str(r["do"]) == "hand_in":
		hall.say("The forge burns brighter. %s a lasting boost to choose." % ("Everyone has" if hall.players.size() > 1 else "You have"), 6.0)
		hall.blank_row = 0
	else:
		hall.say("%s: yours for as long as this forge burns." % str(s.NAMES[r["what"]]), 6.0)
	var left := rows(hall)
	if left.is_empty():
		hall.view = "hall"
		hall.row = clampi(hall.rows().find("Weapons and runes"), 0, hall.rows().size() - 1)
	else:
		hall.blank_row = clampi(hall.blank_row, 0, left.size() - 1)


static func _tell(hall) -> String:
	var s = of(hall)
	var n: int = s.picks(hall.who)
	var c: int = s.carried(hall.who)
	var given: String = "Handed in here so far: %d." % s.given if s.given > 0 else "None has been handed in here yet."
	if n > 0:
		return "Choose what this forge makes of you: %s. %s" % ["one boost" if n == 1 else "%d boosts" % n, given]
	if s.to_hand(hall.who) <= 0 and c > 0:
		return "%s for another world's forge. %s" % ["The Spark you carry burns" if c == 1 else "The %d Sparks you carry burn" % c, given]
	return "You carry %s. %s" % ["one" if c == 1 else str(c), given]


const ABOUT := {
	"health": "You have more health, whatever you wear.",
	"mana": "Your mana bar holds more, whatever weapon you carry.",
	"arrows": "A bow's quiver holds a tenth more, and never less than one arrow more. A big quiver gains more than a small one.",
	"lasting": "The potions you drink work for longer.",
}


static func draw(hall) -> void:
	var list := rows(hall)
	var from: float = hall.sub_page("Forge Sparks", "item_forge_spark", _tell(hall))
	hall.slips(list.size(), clampi(hall.blank_row, 0, maxi(list.size() - 1, 0)), from, hall.TABLET.end.y - 50.0, "blank", func(k: int, r: Rect2, on: bool):
		Crafted.slip_row(hall.root, r, on, str(list[k]["text"]), [[str(list[k]["right"]), Crafted.INK2]]))
	var about := ""
	if not list.is_empty():
		var on_row: Dictionary = list[clampi(hall.blank_row, 0, list.size() - 1)]
		if str(on_row["do"]) == "hand_in":
			about = "The forge takes it, and %s one more boost: health, mana%s. It stays with this world's forge." % ["every player chooses" if hall.players.size() > 1 else "you choose",
				", arrows or how long potions last" if of(hall).potions() else " or arrows"]
		elif str(on_row["do"]) == "keep":
			about = "A forge burns only as many Sparks as its own world's rock has given up, and this one has burned all of those."
		else:
			about = str(ABOUT[on_row["what"]])
			if str(on_row["has"]) != "":
				about += " So far %s." % str(on_row["has"])
	hall.foot_words(about)
