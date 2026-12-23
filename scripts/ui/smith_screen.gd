extends "res://scripts/ui/station_screen.gd"
## The smith's screen: a crafting station's own, with reforge.gd's rules behind it. Only the words of a part remade
## are its own.


func _made_words(key: String) -> String:
	var r: Dictionary = stations.recipe(key)
	return "The smith remade your %s in %s." % [str(stations.SwingBuild.part_entry(str(r["from"])).get("name", "part")), r["metal"]]
