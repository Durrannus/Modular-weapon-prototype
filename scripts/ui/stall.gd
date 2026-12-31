extends "res://scripts/ui/shop.gd"
## A goblin trader's stall (highlands/goblin_split.gd): Pip's counter (shop.gd) kept by him. He sells, and buys hides and meat.
## One screen for them all; whose it is now is `folk` (highlands/goblin_trade.gd). His prices and what buying does are its.
##
## A thing he keeps for those he is glad of lies there from the start, greyed out, with its goal on the shared card: the face
## of the gang he wants beaten, and how many of how many.

const Camp := preload("res://scripts/highlands/goblin_camp.gd")
const ICONS := {"goblin_mark": "cache_map"}
const GANGS := {"brute": "Red goblins", "shaman": "Blue goblins"}
const FACES := {"brute": "face_red", "shaman": "face_blue"}

var split


func _init() -> void:
	keeper = "Goblin trader"
	nothing = "He buys hides, gut and meat. You have none."


## Player i stands at that camp's stall; `first` turned to what he buys. (Online this runs on every computer: what he says is worked out on all.)
func open_at(goods, i: int, first := false) -> void:
	if is_open or Net.away(i):
		goods.greeting(i)
		return
	folk = goods
	open(i)
	selling = first


func buys() -> bool:
	return true


func offers() -> Array:
	return folk.offers(who)


func pays(item: String) -> int:
	return folk.pays(item)


func items() -> Array:
	return offers() if selling else folk.wares()


func ask() -> void:
	pass


func prompts() -> Array:
	var out: Array = super().filter(func(b): return not str(b[0]) in ["q", "pad_y"])
	for b in out:
		if str(b[0]) == "pad_x":
			b[1] = "see his things" if selling else "sell to him"
	return out


func confirm() -> void:
	var sold := items()
	if sold.is_empty():
		return
	row = clampi(row, 0, sold.size() - 1)
	var item := str(sold[row])
	var cost := pays(item) if selling else int(folk.price(item))
	Net.act(split, "sell" if selling else "buy", who, [folk.number(), item], func(why): _dealt(item, cost, str(why)))


## What came of it ("" it is done, else why not).
func _dealt(item: String, cost: int, why: String) -> void:
	if why != "":
		Sfx.play(self, "click", -14.0, 0.7)
		say(why, NOTE_TIME, true)
		return
	Sfx.play(self, "pickup", -8.0, 0.9 if selling else 1.1)
	if selling:
		say("+%d" % cost)
	elif item == folk.KEG:
		say("It stands beside the stall.", 4.0)
	elif item == folk.MARK:
		say("He scratches it on your map.", 4.0)
	else:
		say("Bought for %d coins." % cost)
	row = clampi(row, 0, maxi(items().size() - 1, 0))


func locked(item: String) -> bool:
	return not selling and folk.locked(item)


func can_pay(item: String) -> bool:
	return not locked(item) and super(item)


## The goal's count is its price until it is reached.
func price_words(item: String) -> String:
	if locked(item):
		return "%d / %d" % split.goal(folk.camp)
	return super(item)


func gift_of(item: String) -> String:
	return "goal" if locked(item) else ""


func carries(item: String) -> int:
	return int(folk.tools.bag_of(who).count(item)) if selling else super(item)


## The goal: who he wants beaten, and how many of how many.
func _draw_gift(_gift: String, at: Vector2, w: float) -> void:
	var leans := str(folk.camp.get("leans", ""))
	var against: Array = [split.other(leans)] if leans != "" else ["brute", "shaman"]
	var x := at.x
	for side in against:
		var its: Dictionary = Camp.things().get(FACES[side], {})
		if not its.is_empty():
			var cell := Vector2(its["cell"][0], its["cell"][1])
			Camp.draw_thing(root, its, 0, 0, Vector2(x, at.y + 2.0) + Vector2(its["foot"][0], its["foot"][1]), 1.0)
			x += cell.x + 6.0
	var n: Array = split.goal(folk.camp)
	x = maxf(x, at.x + 40.0)
	if leans != "":
		Crafted.ink(root, Vector2(x, at.y + 5.0), str(GANGS[against[0]]), "text")
	Crafted.ink(root, Vector2(x, at.y + (20.0 if leans != "" else 12.0)), "%d / %d" % n, "bold", Crafted.GOOD if n[0] >= n[1] else Crafted.INK)
	if n[0] >= n[1]:
		Crafted.tick(root, Vector2(at.x + w - 14.0, at.y + 20.0))
	Crafted.ink(root, Vector2(at.x, at.y + 48.0), "Then %d coins" % int(folk.price(str(items()[row]))), "text", Crafted.INK2)


func draw_ware(item: String, r: Rect2, tint := Color.WHITE) -> void:
	if item == folk.KEG:
		var book: Dictionary = Art.json("quarry/quarry.json").get("pieces", {}).get("keg", {})
		var tex := Art.texture("quarry/quarry.png")
		if tex != null and not book.is_empty():
			var b: Array = book["box"]
			var size := Vector2(b[2], b[3])
			root.draw_texture_rect_region(tex, Rect2((r.get_center() - size * 0.5).floor(), size), Rect2(b[0], b[1], b[2], b[3]), tint)
		return
	super(str(ICONS.get(item, item)), r, tint)
