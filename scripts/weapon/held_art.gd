extends RefCounted
## The new look's bodies holding their weapon (version 117): Darren's approved animations (the sprite thread's
## hand-off, 7 Dec 2026, "Pass all approved to prototype builder"), each frame the whole body with the weapon drawn in
## its hands. Baked by tools/new_art/cut_held.py into art/body/held/ (its book, held.json, says what each row and
## column is, the approved frame times and the column each blow lands on).
##
## Two examples of each weapon kind are drawn (sword: copper sabre, bronze broadsword; hammer: tin maul, copper
## warhammer; bow: tin shortbow, copper recurve; staff: tin crook, copper orb). A weapon is shown as the example its
## head's shape is nearest to, in its own metal: a copper or bronze example is baked again in each other metal, a tin
## one is not (so a copper or bronze maul, shortbow or crook shows the other example). Drawing every forge part in the
## hands from a hand track is the agreed next step; until then other shapes are shown as one of the two (Claude's).

const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const Art := preload("res://scripts/art.gd")

const DIR := "body/held/"
const ROWS := {"flow": 0, "walk": 3}
const DIRS := {"down": 0, "right": 1, "left": 1, "up": 2}
const FLOW_STAND := 8        # columns 0-7: standing
const FLOW_READY := 8        # 8-9: readying
const FLOW_BLOW := 10        # 10-15: the blow
const FLOW_BACK := 16        # 16-17: back to standing


## FEET THAT STAY PUT UNDER THE HAMMER (22 December 2026, Darren: "character wobbles when attacking with the hammer").
## In the hammer's approved blow the boots stand a few pixels away from the standing frame's from picture to picture. No
## picture is changed: each of columns 8 to 17 is moved by this much across (and STEADY_DOWN down), measured by the
## art thread, so the boots stay where they stood. By body, then seen from the south, east and north; not asked for a
## blow laid on walking legs, which stands on its own hips.
const STEADY := {
	"man": [[1, -1, -1, -1, -1, 0, 0, 0, 1, 1], [0, 0, 0, 0, 0, 0, 0, 0, 4, 1], [0, -3, -3, -3, -3, -3, -3, -2, -3, -1]],
	"woman": [[0, -2, -1, -1, -1, -1, -1, -1, 0, 0], [0, 0, 0, 0, 0, 0, -1, -1, 4, 1], [0, -4, -4, -4, -4, -4, -3, -1, -3, 1]],
}
const STEADY_DOWN := {"man": [1, 16]}      # [row, column]: one pixel down


## How far the approved frame at this row and column is moved so the feet stay put, in its own pixels.
static func steady(body: String, kind: String, row: int, col: int) -> Vector2:
	if kind != "hammer" or row > 2 or col < FLOW_READY or not STEADY.has(body):
		return Vector2.ZERO
	return Vector2(float(STEADY[body][row][clampi(col - FLOW_READY, 0, 9)]), 1.0 if STEADY_DOWN.get(body, []) == [row, col] else 0.0)


static func book() -> Dictionary:
	return Art.json(DIR + "held.json")


## The table a weapon's head is in, by kind.
static func head_shape(weapon: Dictionary) -> String:
	var id := str(weapon.get("blade", ""))
	SwingBuild.know(id)      # (a found part's entry is made the first time its id is met: version 121)
	for table in [SwingBuild.BLADES, SwingBuild.LIMBS, SwingBuild.HEADS, SwingBuild.STAFF_HEADS]:
		if (table as Dictionary).has(id):
			return str((table as Dictionary)[id].get("shape", ""))
	return ""


## [example, metal] to show this weapon as, or [] when there is none for it.
static func pick(weapon: Dictionary) -> Array:
	var kind := str(weapon.get("weapon", "sword"))
	var items: Dictionary = book().get("items", {})
	var shape := head_shape(weapon)
	var metal := SwingBuild.metal_of(str(weapon.get("blade", "")))
	var plain := ""       # the kind's example with no shapes of its own: every other shape
	var chosen := ""
	var coloured := ""    # the kind's copper or bronze example (it can be any metal)
	for id in items:
		var info: Dictionary = items[id]
		if str(info.get("kind", "")) != kind:
			continue
		if str(info.get("metal", "")) != "tin":
			coloured = id
		if shape in (info.get("shapes", []) as Array):
			chosen = id
		elif (info.get("shapes", []) as Array).is_empty():
			plain = id
	if chosen == "":
		chosen = plain
	if chosen == "":
		return []
	var own := str(items[chosen].get("metal", ""))
	# (Iron and wood show the example as it was drawn. So does a rolled found part, version 121: its metal is hidden
	# (Darren, 10 December: one look each, no metal versions), so the hand must not show it by its colour. Claude's.)
	if metal == own or not metal in ["tin", "copper", "bronze"] or SwingBuild.part_entry(str(weapon.get("blade", ""))).has("base"):
		return [chosen, own]
	if own == "tin" and coloured != "":
		chosen = coloured             # (a tin example is never recoloured)
	return [chosen, metal]


## The sheet `look` takes, "" for none (scripts/look_ahead.gd reads it before it is needed).
static func sheet_of(body: String, weapon: Dictionary) -> String:
	var p := pick(weapon)
	if p.is_empty():
		return ""
	var sheet := str(book().get("bodies", {}).get(body, {}).get(p[0], {}).get("sheets", {}).get(p[1], ""))
	return DIR + sheet if sheet != "" else ""


## What a body shows for this weapon: {tex, cell, feet: {down, right, up}, tip, kind, ms, hit, item, metal}, or {}.
static func look(body: String, weapon: Dictionary) -> Dictionary:
	var p := pick(weapon)
	if p.is_empty():
		return {}
	var b: Dictionary = book().get("bodies", {}).get(body, {}).get(p[0], {})
	var sheet := str(b.get("sheets", {}).get(p[1], ""))
	if sheet == "":
		return {}
	var tex := Art.texture(DIR + sheet)
	if tex == null:
		return {}
	var kind := str(book()["items"][p[0]]["kind"])
	var k: Dictionary = book().get("kinds", {}).get(kind, {})
	var cell: Array = b.get("cell", [96, 96])
	var feet := {}
	var tip := {}
	for d in ["south", "east", "north"]:
		var f: Array = b.get("feet", {}).get(d, [48, 80])
		feet[d] = Vector2(float(f[0]), float(f[1]))
		if b.has("tip"):
			var t: Array = b["tip"][d]
			tip[d] = Vector2(float(t[0]), float(t[1]))
	return {"tex": tex, "cell": Vector2(float(cell[0]), float(cell[1])), "feet": feet, "tip": tip, "kind": kind,
		"ms": k.get("ms", []), "hit": int(k.get("hit", 13)), "item": p[0], "metal": p[1],
		"walk_ms": float(book().get("walk_ms", 110))}


## The row's direction name for a facing ("left" is "right" mirrored).
static func dir_name(facing: String) -> String:
	return ["south", "east", "north"][int(DIRS.get(facing, 0))]


## Which of the blow's columns shows at `t` into a blow whose hit lands at `hit_at` and which ends at `end`: the
## columns before the hit (from `first`) share the time up to it, the hit column and those after it the rest, each by
## its approved time ("ms"), so the blow lands, or the arrow or bolt leaves, as the hit column starts. However quick
## the weapon, the hit's own picture is up for `HIT_SHOWS` seconds, two ticks (23 December 2026: a dagger's or a rapier's
## share of it was less than one tick, so on some blows it was never seen); what it is given is taken from the pictures
## after it, and the blow is no longer than before.
const HIT_SHOWS := 0.034
static func blow_column(ms: Array, hit: int, first: int, t: float, hit_at: float, end: float) -> int:
	if t < hit_at and hit > first:
		return share_column(ms, first, hit, clampf(t / maxf(hit_at, 0.001), 0.0, 0.9999))
	var after := maxf(end - hit_at, 0.001)
	var own := float(ms[hit]) if hit < ms.size() else 100.0
	if after * own / maxf(windup_ms(ms, FLOW_BACK, hit), 0.001) < HIT_SHOWS and hit + 1 < FLOW_BACK:
		if t - hit_at < HIT_SHOWS:
			return hit
		return share_column(ms, hit + 1, FLOW_BACK, clampf((t - hit_at - HIT_SHOWS) / maxf(after - HIT_SHOWS, 0.001), 0.0, 0.9999))
	return share_column(ms, hit, FLOW_BACK, clampf((t - hit_at) / after, 0.0, 0.9999))


## The approved time (ms) of the columns from `first` up to (not) `hit`: with the hit column, the readying and the wind-up.
static func windup_ms(ms: Array, hit: int, first: int) -> float:
	var total := 0.0
	for c in range(first, hit):
		total += float(ms[c]) if c < ms.size() else 100.0
	return total


## Which of the columns `from` up to (not) `to` shows at this share (0 to 1) of their approved times together.
static func share_column(ms: Array, from: int, to: int, share: float) -> int:
	var total := 0.0
	for c in range(from, to):
		total += float(ms[c]) if c < ms.size() else 100.0
	var at := share * total
	for c in range(from, to):
		at -= float(ms[c]) if c < ms.size() else 100.0
		if at < 0.0:
			return c
	return to - 1
