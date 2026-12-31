extends "res://scripts/ui/shop.gd"
## The herbalist's shop: Pip's counter (scripts/ui/shop.gd) kept by her. She sells and doesn't buy, and there is nothing to ask her.
## Two tabs: her plants, and the seeds her favours open (herbalist.gd `FAVOURS`). A seed that waits for a favour shows on its card
## what the favour is, with how much of it is done and a tick, as Pip's bronze shows his rug. The woodcutter's is this one with
## his own goods (wood_shop.gd). What things cost and what buying does are their keepers' to say.


func _init() -> void:
	keeper = "Herbalist"
	signs = ["Her plants", "Her seeds"]


func buys() -> bool:
	return false


func pages() -> Array:
	return signs


func turn_words() -> String:
	return "see her plants" if page == 1 else "see her seeds"


func items() -> Array:
	return (folk.seeds() if page == 1 else folk.wares()) if folk != null else []


func ask() -> void:
	pass


func prompts() -> Array:
	return super().filter(func(b): return not str(b[0]) in ["q", "pad_y"])


# --- What a seed waits for --------------------------------------------------------------------------------------------

func _waits_for(item: String) -> Dictionary:
	return folk.waits_for(item) if folk != null else {}


func locked(item: String) -> bool:
	return not _waits_for(item).is_empty()


func gift_needs(_gift: String) -> Array:
	return [folk.wanted()]


func made_at(_gift: String) -> String:
	return "Grown from seed"


func price_things(item: String) -> Array:
	return [[folk.wanted()[0], folk.wanted()[2]]] if locked(item) else []


func _bought(item: String, cost: int, why: String) -> void:
	super(item, cost, why)
	if why == "":
		say("Bought for %d coins." % cost)


## Player i buys one of `wares` from whoever keeps the shop: "" it is theirs, else why not. (On both computers, on the same tick.)
static func sell(folk_, i: int, item: String, wares: Array) -> String:
	if i < 0 or i >= folk_.loot.purses.size() or not item in wares:
		return "That isn't for sale."
	var cost: int = folk_.price(item)
	var purse = folk_.loot.purses[i]
	if int(purse.coins) < cost:
		return "That is %d coins. You have %d." % [cost, int(purse.coins)]
	if folk_.tools.bag_of(i).room(item) < 1:
		return "Your inventory is full."
	purse.coins = int(purse.coins) - cost
	folk_.tools.bag_of(i).add(item, 1)
	return ""
