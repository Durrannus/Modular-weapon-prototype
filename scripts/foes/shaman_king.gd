extends "res://scripts/foes/shaman.gd"
## THE OLD SHAMAN, one of the two goblins who would be king once Rattlecrown has fallen (highlands/goblin_split.gd). Darren,
## 31 December 2026: "elite fights, not bosses": he is the elite shaman in every way, only tougher and quicker with his
## wards, in his own camp, with no boss's bar and nothing new to learn. Every number is Claude's, in the lab.

var king := true                      # (goblin_split.gd asks)
static var KING_HP := 150.0          # (the elite shaman has 70)
static var KING_WARD := 6.0          # seconds between two of his wards (9)


func _stats() -> void:
	super._stats()
	max_hp = KING_HP


func _fight(delta: float) -> Vector2:
	ward_in = minf(ward_in, KING_WARD)
	return super._fight(delta)


func art_name() -> String:
	return "shaman_king" if actors_of(BOOK, "enemies").has("shaman_king") else super.art_name()
