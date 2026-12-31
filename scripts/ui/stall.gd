extends "res://scripts/ui/shop.gd"
## A stall of the goblins' market (highlands/goblin_market.gd): Pip's counter (shop.gd) kept by whoever's it is, `folk`
## (highlands/goblin_trade.gd). His prices and what buying does are its. One screen for them all: most only sell, the hide buyer
## only buys, the peddler swaps.

const ICONS := {"goblin_mark": "cache_map"}
const HORN_PICTURE := "split/horn.png"
const EMPTY := {"barrel": "The barrel is empty. There is something else in it tomorrow.", "trinkets": "Sold for today. He has another tomorrow.", "maps": "He knows of no place you haven't seen."}

const NOTHING := "He buys hides, gut and meat. You have none."

var split


func _init() -> void:
	keeper = "Goblin trader"


## Player i stands at that trader's stall. (Online this runs on every computer: what he says is worked out on all.)
func open_at(goods, i: int) -> void:
	if is_open or Net.away(i):
		goods.greeting(i)
		return
	folk = goods
	open(i)
	signs = ["He buys"] if selling else (["He swaps"] if goods.id == "peddler" else ["He sells"])
	nothing = NOTHING if selling else str(EMPTY.get(goods.id, "He has nothing today."))


## (Each has one tab only: nothing to turn.)
func buys() -> bool:
	return false


func turned() -> bool:
	return folk != null and folk.id == "hides"


func turn() -> void:
	pass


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
		if b[1] == "buy" and folk.id == "peddler":
			b[1] = "swap"
	return out


func confirm() -> void:
	var sold := items()
	if sold.is_empty():
		return
	row = clampi(row, 0, sold.size() - 1)
	var item := str(sold[row])
	var cost := pays(item) if selling else int(folk.price(item))
	Net.act(split, "sell" if selling else "buy", who, [folk.id, item], func(why): _dealt(item, cost, str(why)))


## What came of it ("" it is done, else why not).
func _dealt(item: String, cost: int, why: String) -> void:
	if why != "":
		Sfx.play(self, "click", -14.0, 0.7)
		say(why, NOTE_TIME, true)
		return
	Sfx.play(self, "pickup", -8.0, 0.9 if selling else 1.1)
	if selling:
		say("+%d" % cost)
	elif item == folk.HORN:
		say("Blow it at the gate behind you.", 4.0)
	elif item == folk.KEG:
		say("It stands beside the stall.", 4.0)
	elif item == folk.MARK:
		say("He scratches it on your map.", 4.0)
	elif cost > 0:
		say("Bought for %d coins." % cost)
	else:
		say("Swapped.")
	row = clampi(row, 0, maxi(items().size() - 1, 0))


## What the peddler wants for it, as a price in things.
func price_things(item: String) -> Array:
	if selling or folk.takes(item).is_empty():
		return []
	var need: Dictionary = folk.takes(item)
	return need.keys().map(func(m): return [str(m), int(need[m])])


func price_words(item: String) -> String:
	var need: Dictionary = {} if selling else folk.takes(item)
	if need.is_empty():
		return super(item)
	return ", ".join(need.keys().map(func(m): return "%d %s" % [int(need[m]), Bag.name_of(m).to_lower()]))


func can_pay(item: String) -> bool:
	if selling or folk.takes(item).is_empty():
		return super(item)
	var need: Dictionary = folk.takes(item)
	return need.keys().all(func(m): return folk.tools.bag_of(who).count(m) >= int(need[m]))


## (The horn is the squad's, one for the world.)
func have_it(item: String) -> bool:
	return bool(folk.game.crown.horn) if item == folk.HORN else super(item)


func name_of(item: String) -> String:
	var n: int = 1 if selling else folk.count(item)
	return super(item) + (" x%d" % n if n > 1 else "")


func carries(item: String) -> int:
	if item in [folk.KEG, folk.MARK, folk.HORN]:
		return -1
	return int(folk.tools.bag_of(who).count(item)) if selling else super(item)


func draw_ware(item: String, r: Rect2, tint := Color.WHITE) -> void:
	if item == folk.HORN:
		var horn := Art.texture(HORN_PICTURE)
		if horn != null:
			root.draw_texture(horn, (r.get_center() - horn.get_size() * 0.5).floor(), tint)
		return
	if item == folk.KEG:
		var book: Dictionary = Art.json("quarry/quarry.json").get("pieces", {}).get("keg", {})
		var tex := Art.texture("quarry/quarry.png")
		if tex != null and not book.is_empty():
			var b: Array = book["box"]
			var size := (Vector2(b[2], b[3]) * minf(1.0, (r.size.y - 6.0) / float(b[3]))).round()
			root.draw_texture_rect_region(tex, Rect2((r.get_center() - Vector2(0, 2) - size * 0.5).floor(), size), Rect2(b[0], b[1], b[2], b[3]), tint)
		return
	super(str(ICONS.get(item, item)), r, tint)
