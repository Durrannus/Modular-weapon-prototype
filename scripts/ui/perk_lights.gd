extends RefCounted
## A SIGN THAT A PERK WORKED: the perk's own small icon lights up in the row under your health bar when it does
## something, and goes out a second after the last time. (The night's AI players, 25 December: a perk that worked could
## not be told from one that did not. Darren wants no words over heads: version 114.)
##
## LOOKS ONLY. The perks' own files say when (levels.gd's worked()), at the very place where the perk changes something,
## and nothing ever asks this file anything: not a rule, not a check on what two computers agree on (net_state()). It
## counts in _process.
##
## MOST at once. An icon keeps its place while it is lit; a fifth takes the place of the one that worked longest ago.
## Only your own perks, on your own screen: a Bodyguard lights on the Warden's, not on the friend's he helped.
##
## Claude's: which perks have one (SHOWN: those that otherwise show nothing at all; a taunt has its rings, a Spark lies
## there, a Hot Streak glints), where the row is, and its colour.

const Art := preload("res://scripts/art.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const ICONS := "roles/perk_icons.png"     # 16 x 16 stand-ins, white and grey (tools/perk_icons/): the tree screen's own
const SIDE := 16.0
const STEP := 19.0
const MOST := 4
const STAYS := 1.0                  # seconds it is lit after the last time
const COMES := 0.08                 # it comes up in this long, and goes in that: a light that fades, never a flash
const GOES := 0.25
const EDGE := Color(0.05, 0.04, 0.08)
const SHOWN := ["punish", "close_call", "flank", "keep_the_chain", "third_wind", "achilles_heel", "execution",
	"unmoved", "bodyguard", "payback", "tempered", "unbroken", "bolster", "mending_runes"]

static var ON := 1                  # (in the lab, "Role trees": 0 draws none)

var rows: Array = []                # per player: MOST places, each null or {id, age, since}


func add_player() -> void:
	var row: Array = []
	row.resize(MOST)
	rows.append(row)


## Player i's perk has just done something.
func worked(i: int, id: String) -> void:
	if i < 0 or i >= rows.size() or not id in SHOWN:
		return
	var row: Array = rows[i]
	var to := -1
	for k in MOST:
		if row[k] != null and str(row[k]["id"]) == id:
			row[k]["since"] = 0.0
			return
		if row[k] == null and to < 0:
			to = k
	if to < 0:
		to = 0
		for k in MOST:
			if float(row[k]["since"]) > float(row[to]["since"]):
				to = k
	row[to] = {"id": id, "age": 0.0, "since": 0.0}


func looks(delta: float) -> void:
	for row in rows:
		for k in MOST:
			if row[k] == null:
				continue
			row[k]["age"] = float(row[k]["age"]) + delta
			row[k]["since"] = float(row[k]["since"]) + delta
			if float(row[k]["since"]) >= STAYS + GOES:
				row[k] = null


## How brightly the icon in this place is lit, 0 to 1.
static func shine(one) -> float:
	if one == null:
		return 0.0
	return minf(clampf(float(one["age"]) / COMES, 0.0, 1.0), clampf((STAYS + GOES - float(one["since"])) / GOES, 0.0, 1.0))


## The perks lit for player i now.
func lit(i: int) -> Array:
	return (rows[i] as Array).filter(func(one): return one != null).map(func(one): return str(one["id"])) if i < rows.size() else []


## Player i's row, its first icon's top left corner at `at`; the next ones go on to the right, or to the left.
func draw(ci: CanvasItem, i: int, at: Vector2, to_left := false, fade := 1.0) -> void:
	if ON < 1 or i >= rows.size() or fade <= 0.0:
		return
	var icons := Art.texture(ICONS)
	if icons == null:
		return
	var order: Array = Art.json(ICONS.replace(".png", ".json")).get("order", [])
	for k in MOST:
		var a := shine(rows[i][k]) * fade
		if a <= 0.0:
			continue
		var n := order.find(rows[i][k]["id"])
		var from := Rect2(Vector2(float(n % 8), floorf(float(n) / 8.0)) * SIDE, Vector2(SIDE, SIDE))
		var to := Rect2(at + Vector2(STEP * float(k) * (-1.0 if to_left else 1.0), 0.0), Vector2(SIDE, SIDE))
		# (A soft dark place behind it and a dark edge, so that it reads on snow, on flowers and on dark floor alike.)
		Plain.shade(ci, to.grow(-1.0), 0.55 * a, 3)
		for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(-1, 1)]:
			ci.draw_texture_rect_region(icons, Rect2(to.position + d, to.size), from, Color(EDGE, 0.8 * a))
		ci.draw_texture_rect_region(icons, to, from, Color(Plain.CREAM, a))
