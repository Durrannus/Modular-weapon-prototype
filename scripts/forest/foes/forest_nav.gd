extends "res://scripts/highlands/nav.gd"
## The way round for Hollowoak Forest's enemies: the Highlands' own (scripts/highlands/nav.gd), told that a forest is shut by
## its trees as well as by rock and water. A tile under close trees, thorns, a trunk or ancient roots counts as rock, for
## walking and for seeing.

const Forest := preload("res://scripts/forest/forest_map.gd")

var looks = null                     # forest_looks.gd, for how deep the shade is where one of them stands (a look only)


func _kinds() -> PackedByteArray:
	var out := map.kinds.duplicate()
	for y in range(region.position.y, region.end.y):
		var row := y * Forest.SIZE
		for x in range(region.position.x, region.end.x):
			if map.thick[row + x] != Forest.CLEAR:
				out[row + x] = Forest.ROCK
	return out


## Trees hide as rock does; water does not.
func sees(from: Vector2, to: Vector2) -> bool:
	var d := to - from
	var n := maxi(ceili(d.length() / 14.0), 1)
	for i in range(1, n):
		var at := tile_of(from + d * (float(i) / float(n)))
		if not map.inside(at.x, at.y) or map.is_rock(at.x, at.y) or map.thick[at.y * Forest.SIZE + at.x] != Forest.CLEAR:
			return false
	return true
