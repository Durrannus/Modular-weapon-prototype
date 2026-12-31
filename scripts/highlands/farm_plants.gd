extends RefCounted
## WHAT CAN BE GROWN in a wee farm (farm.gd): one table, a row a plant, easy to change.
##
## Darren, 31 December 2026: "you can clear ground to plant trees and flowers", "With a chance when gathering plants to drop a
## seed". Every plant that can be gathered has a seed of its own; three trees have a sapling, which the woodcutter sells. The
## names, the list and every number are Claude's.
##
## A plant's item is its name here ("harebell"), its seed's is "<name>_seed", a tree's sapling "<name>_sapling": their pictures
## have those names too (art/items/). What a shoot looks like is art/farm/plants.json "sprout".

const MOOR := "moor"
const FOREST := "forest"
const SEED := "_seed"
const SAPLING := "_sapling"

## plant: [what its seeds are called, the land it comes from, its picture half grown, its pictures when it is ripe]
const PLANTS := {
	"heather": ["Heather seeds", MOOR, "half_heather", ["heather_a", "heather_b"]],
	"harebell": ["Harebell seeds", MOOR, "half_flowers_b", ["flower_harebell"]],
	"yarrow": ["Yarrow seeds", MOOR, "half_flowers_c", ["flower_yarrow"]],
	"thrift": ["Thrift seeds", MOOR, "half_flowers_b", ["flower_thrift"]],
	"tormentil": ["Tormentil seeds", MOOR, "half_flowers_a", ["flower_tormentil"]],
	"scabious": ["Scabious seeds", MOOR, "half_flowers_b", ["flower_scabious"]],
	"eyebright": ["Eyebright seeds", MOOR, "half_flowers_c", ["flower_eyebright"]],
	"moor_moss": ["Moor moss spores", MOOR, "half_moor_moss", ["ripe_moor_moss"]],
	"thistle": ["Thistle seeds", MOOR, "half_thistle", ["thistle_a", "thistle_b"]],
	"toadstool": ["Toadstool spores", MOOR, "half_toadstool", ["toadstools"]],
	"bog_cotton": ["Bog cotton seeds", MOOR, "half_bog_cotton", ["cotton_grass_a", "cotton_grass_b"]],
	"bracken": ["Bracken spores", MOOR, "half_bracken", ["bracken_a", "bracken_b"]],
	"reeds": ["Reed seeds", MOOR, "half_reeds", ["reeds_a", "reeds_b"]],
	"wood_sorrel": ["Wood sorrel seeds", FOREST, "half_wood_sorrel", ["wood_sorrel_a", "wood_sorrel_b"]],
	"fiddlehead": ["Fiddlehead spores", FOREST, "half_fiddlehead", ["fiddlehead_a", "fiddlehead_b"]],
	"bog_myrtle": ["Bog myrtle seeds", FOREST, "half_bog_myrtle", ["bog_myrtle_a", "bog_myrtle_b"]],
	"sloe": ["Sloe stones", FOREST, "half_sloe", ["sloe_a", "sloe_b"]],
	"foxglove": ["Foxglove seeds", FOREST, "half_foxglove", ["foxglove_a", "foxglove_b"]],
	"coltsfoot": ["Coltsfoot seeds", FOREST, "half_coltsfoot", ["coltsfoot_a", "coltsfoot_b"]],
}
## tree: [what its sapling is called, its pictures grown, what is left of each when it is felled, the name tools.gd knows it by
## (its kind of tree), the same for its stump, the wood it gives, what stops you at its foot (the map's pixels)]
const TREES := {
	"pine": ["Pine sapling", ["pine", "pine_b"], ["stump_pine", "stump_pine_b"], "pine_", "stump_pine", "wood", [6, 4]],
	"rowan": ["Rowan sapling", ["rowan"], ["stump_rowan"], "rowan_", "stump_rowan", "wood", [6, 4]],
	"oak": ["Oak sapling", ["oak_a", "oak_b"], ["stump_oak", "stump_oak"], "wood_oak_a", "wood_stump_oak", "oak_wood", [18, 9]],
}
## Everything that is put in the ground, in the order a bar goes through them.
const SEEDS := ["heather_seed", "harebell_seed", "yarrow_seed", "thrift_seed", "tormentil_seed", "scabious_seed", "eyebright_seed", "moor_moss_seed", "thistle_seed",
	"toadstool_seed", "bog_cotton_seed", "bracken_seed", "reeds_seed", "wood_sorrel_seed", "fiddlehead_seed", "bog_myrtle_seed", "sloe_seed", "foxglove_seed",
	"coltsfoot_seed", "pine_sapling", "rowan_sapling", "oak_sapling"]


static func is_seed(id: String) -> bool:
	return id in SEEDS


static func is_tree(plant: String) -> bool:
	return TREES.has(plant)


## What grows from this seed or sapling ("" for anything else).
static func of_seed(id: String) -> String:
	return id.trim_suffix(SEED).trim_suffix(SAPLING) if is_seed(id) else ""


static func seed_of(plant: String) -> String:
	return plant + (SAPLING if is_tree(plant) else SEED)


static func name_of(id: String) -> String:
	var plant := of_seed(id)
	return str(TREES[plant][0] if is_tree(plant) else PLANTS[plant][0])


## One of a plant, by its short name, as its seeds have it: "Reed", "Bog cotton".
static func called(plant: String) -> String:
	return str(PLANTS[plant][0]).rsplit(" ", true, 1)[0]


static func text_of(id: String) -> String:
	var plant := of_seed(id)
	return "A young tree." if is_tree(plant) else "Grows on the moor." if PLANTS[plant][1] == MOOR else "Grows in the forest."


## The seeds of the plants of one land, in the table's order (what the herbalist sells).
static func seeds_from(land: String) -> Array:
	return PLANTS.keys().filter(func(p): return PLANTS[p][1] == land).map(seed_of)
