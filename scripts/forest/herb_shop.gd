extends "res://scripts/ui/shop.gd"
## The herbalist's shop: Pip's counter (scripts/ui/shop.gd) kept by her. She sells and doesn't buy, and there is nothing to ask her.
## Her prices and what buying does are herbalist.gd's.


func _init() -> void:
	keeper = "Herbalist"
	signs = ["She sells"]


func buys() -> bool:
	return false


func items() -> Array:
	return folk.wares() if folk != null else []


func ask() -> void:
	pass


func prompts() -> Array:
	return super().filter(func(b): return not str(b[0]) in ["q", "pad_y"])


func _bought(item: String, cost: int, why: String) -> void:
	super(item, cost, why)
	if why == "":
		say("Bought for %d coins." % cost)
