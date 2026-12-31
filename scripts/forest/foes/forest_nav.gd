extends "res://scripts/highlands/nav.gd"
## The way round for Hollowoak Forest's enemies: the Highlands' own (scripts/highlands/nav.gd), told that a forest is shut by
## its trees as well as by rock and water. A tile under close trees, thorns, a trunk or ancient roots counts as rock.

const Forest := preload("res://scripts/forest/forest_map.gd")

var looks = null                     # forest_looks.gd, for how deep the shade is where one of them stands (a look only)


func _kinds() -> PackedByteArray:
	var out := map.kinds.duplicate()
	for y in range(region.position.y, region.end.y):
		var row := Forest.key(0, y)
		for x in range(region.position.x, region.end.x):
			if map.thick[row + x] != Forest.CLEAR:
				out[row + x] = Forest.ROCK
	return out
