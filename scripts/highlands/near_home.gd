extends RefCounted
## Small things put right on a land after it has been made, so that no older world is laid out again (`WorldGen.GEN` stays
## as it is). Runs on the thread that lays the land: the map and plain values only. Called by highlands.gd `lay_land`.

const LandMap := preload("res://scripts/highlands/land_map.gd")


## Two of the Scrapyard's heaps side by side were one picture twice (the Overseer, 23 December): every other heap is
## turned round. Only how it is drawn: it lies where it lay.
static func turn_heaps(map: LandMap) -> void:
	var odd := false
	for t in map.things:
		if str(t["n"]).begins_with("heap_"):
			t["f"] = odd
			odd = not odd
