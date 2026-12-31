extends RefCounted
## THE CRAFTING STATIONS' STEPS (31 December 2026). Darren: "For the crafting stations we need an upgrade path for them". The Bible
## (Items doc, "Crafting, materials and potions"): a station is upgraded WHERE IT STANDS, keeps what it makes, makes that
## land's things too, and looks different. One step a land, none in the Highlands (that is how a station is first made).
##
## A TABLE: a later land is a row under each station (STEPS), its pictures and its recipes (stations.gd, "step"). A
## station of a later step is a piece of its own ("smelter_2": build_pieces.gd), so it is taken down, carried, put up
## again, saved and sent to the other player as that and nothing else has to know. The three ready-made ones by the cave
## are no built pieces: the world remembers their step ("station_steps", stations.gd `world_data`).
##
## Seen and done, not read (Darren, 31 December: "Make all these new systems intuitive"): the next step is the first slip on the station's own board, with
## the better station's picture and what it takes; it shows from the day iron can be smelted.

const UP := "up:"                 # an upgrade's recipe: "up:" and what it becomes

## What each becomes, step 2 first. "land": where its bars and wood come from, which it is named after; "more": what
## it makes from then on, for its card.
const STEPS := {
	"workbench": [{"id": "workbench_2", "land": "Hollowoak", "more": "New: oak walls, doors and fences, a big chest."}],
	"smelter": [{"id": "smelter_2", "land": "Hollowoak", "more": "New: steel. Burns coal, which lasts longer."}],
	"anvil": [{"id": "anvil_2", "land": "Hollowoak", "more": "New: steel armour and tools."}],
	"brew": [{"id": "brewing_stand_2", "land": "Hollowoak", "more": "New: the forest's potions."}],
}
const PLAIN := {"brew": "brewing_stand"}      # (the id of a station's first step, where it is not the station's own name)
## What each step takes (the lab has them; Darren's thumbs up on these, 31 December).
static var NEEDS := {
	"workbench_2": {"iron_bar": 4, "oak_wood": 10}, "smelter_2": {"iron_bar": 5, "stone": 20, "coal": 5},
	"anvil_2": {"iron_bar": 6, "oak_wood": 5}, "brewing_stand_2": {"iron_bar": 3, "oak_wood": 5},
}


## [which station, its step] of a piece: "smelter_2" -> ["smelter", 2]. ["", 0]: it is none.
static func of(id: String) -> Array:
	for kind in STEPS:
		if id == str(PLAIN.get(kind, kind)):
			return [kind, 1]
		for n in (STEPS[kind] as Array).size():
			if id == str(STEPS[kind][n]["id"]):
				return [kind, n + 2]
	return ["", 0]


static func kind_of(id: String) -> String:
	return str(of(id)[0])


static func step_of(id: String) -> int:
	return int(of(id)[1])


## What this station is called when it stands at a step ("smelter", 2 -> "smelter_2"). A step nobody knows is its last.
static func id_at(kind: String, step: int) -> String:
	var rows: Array = STEPS.get(kind, [])
	step = mini(step, rows.size() + 1)
	return str(rows[step - 2]["id"]) if step >= 2 else str(PLAIN.get(kind, kind))


## What it becomes next, or "" at its last step.
static func after(id: String) -> String:
	var its := of(id)
	return id_at(str(its[0]), int(its[1]) + 1) if int(its[1]) in range(1, (STEPS.get(str(its[0]), []) as Array).size() + 1) else ""


static func row(id: String) -> Dictionary:
	var its := of(id)
	return STEPS[its[0]][int(its[1]) - 2] if int(its[1]) >= 2 else {}


## "Hollowoak smelter".
static func name_of(id: String, plain: String) -> String:
	var r := row(id)
	return plain if r.is_empty() else "%s %s" % [str(r["land"]), plain.to_lower()]


## An upgrade's recipe out of its key, {} if it is none.
static func recipe(key: String) -> Dictionary:
	if not key.begins_with(UP) or step_of(key.trim_prefix(UP)) < 2:
		return {}
	return {"key": key, "gives": "station", "id": key.trim_prefix(UP), "kind": kind_of(key.trim_prefix(UP)), "step": step_of(key.trim_prefix(UP)) - 1}
