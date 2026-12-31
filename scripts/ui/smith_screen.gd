extends "res://scripts/ui/station_screen.gd"
## The smith's screen: a crafting station's own, with reforge.gd's rules behind it. Only the words of a part remade
## are its own, and what each slip's part is made from (version 161: with a tin and a copper broadsword in the forge,
## "Bronze Broadsword" stood there twice).


## (He is no station: he stands at no step, and nothing of his burns.)
func step_here() -> int:
	return 1


func keys() -> Array:
	return stations.keys_for(kind, who, page_key())


func first_page() -> int:
	return maxi(pages().find_custom(func(p): return not stations.keys_for(kind, who, str(p)).is_empty()), 0)


func unseen() -> int:
	return 0


func needs_for(key: String) -> Dictionary:
	return stations.needs_of(key)


func lent_of(key: String) -> Dictionary:
	return stations.from_chests(who, key)


func why_not(key: String) -> String:
	return stations.why_not(who, key)


func _made_words(key: String) -> String:
	var r: Dictionary = stations.recipe(key)
	return "The smith remade your %s in %s." % [str(stations.SwingBuild.part_entry(str(r["from"])).get("name", "part")), r["metal"]]


func slip_under(key: String) -> String:
	return "from %s" % stations.metal_from(key)
