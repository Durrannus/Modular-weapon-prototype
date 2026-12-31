extends "res://scripts/forest/herb_shop.gd"
## The woodcutter's shop: saplings for a wee farm (scripts/highlands/farm.gd). What he asks for them is woodcutter.gd's. (His best
## stock, the rocking chair and what is made of ancient wood, waits until ancient wood can be had.)


func _init() -> void:
	keeper = "Woodcutter"
	signs = ["His trees"]


func items() -> Array:
	return folk.wares() if folk != null else []


func _waits_for(_item: String) -> Dictionary:
	return {}
