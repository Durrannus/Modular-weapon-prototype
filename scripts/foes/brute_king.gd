extends "res://scripts/foes/scrap_brute.gd"
## THE BIG BRUTE, one of the two goblins who would be king once Rattlecrown has fallen (highlands/goblin_split.gd). Darren,
## 31 December 2026: "elite fights, not bosses": he is the elite Scrap Brute in every way, only more of him, in his own
## camp, with no boss's bar and nothing new to learn. Every number is Claude's, in the lab.

var king := true                      # (goblin_split.gd asks)
static var KING_HP := 340.0          # (the elite brute has 200)
static var KING_HIT := 1.15          # his swing and his bash against the elite brute's
static var KING_SHIELD := 16         # blows on his shield that break it (12)


func _stats() -> void:
	super._stats()
	max_hp = KING_HP
	hit_share = KING_HIT


func break_hits() -> int:
	return KING_SHIELD


func art_name() -> String:
	return "brute_king" if actors_of(BOOK, "enemies").has("brute_king") else super.art_name()
