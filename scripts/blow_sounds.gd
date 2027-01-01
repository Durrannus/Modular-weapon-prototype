extends RefCounted
## What a player's weapon sounds like (version 181): the air a blow cuts, and what it lands on. The recordings are lines of
## the sounds' book (sounds.gd); where there is none yet, the sound made in code that was always there.

const Sounds := preload("res://scripts/sounds.gd")

## What an enemy is made of, by its `kind`: one that is not here is flesh. (A brute behind its shield says itself what
## was struck: scrap_brute.gd.)
const MADE_OF := {"ore_mite": "stone", "wyrm": "stone", "guardian": "metal", "crawler": "metal", "burrower": "metal",
	"dummy": "wood", "walking_stump": "wood", "root_grabber": "wood"}
const HEAVY := 0.95              # a blade of this heft or more is a heavy one (a sabre 0.84, a broadsword 1)


## A heavier weapon of its kind sounds a little lower, a light one a little higher.
static func lift(p) -> float:
	return clampf(1.0 / sqrt(p._heft()), 0.88, 1.12)


static func swung(p) -> void:
	var hammer: bool = p._is_hammer()
	var name := "swing_hammer" if hammer else ("swing_heavy" if p._heft() >= HEAVY else "swing_light")
	Sounds.play(p, name, "swing", -14.0, (0.55 if hammer else 1.0) / p._heft(), lift(p))


## A blow of a sword or a hammer came down on all of these at once: one sound, of the softest of them.
static func landed(p, hit: Array) -> void:
	var hammer: bool = p._is_hammer()
	var what := struck(hit)
	if what == "shield" and not hammer and Sounds.has("hit_metal"):
		return                   # (its shield rang: that is the sound of this blow)
	var name := "hit_" + what
	if hammer:
		name = {"flesh": "hammer_flesh", "wood": "hit_wood", "stone": "hammer_stone"}.get(what, "hammer_metal")
	elif what == "shield":
		name = "hit_metal"
	Sounds.play(p, name, "thud" if hammer else "hit", -5.0 if hammer else -8.0, 1.0 / p._heft(), lift(p) * (0.85 if hammer and what == "wood" else 1.0))


## An arrow or a bolt came home. `name`: what it sounds like in flesh.
static func shot(p, e, name: String, heavy: bool, pitch: float) -> void:
	var what := struck([e])
	if what == "shield" and Sounds.has("hit_metal"):
		return
	if name == "arrow_hit" and what != "flesh":
		name = "hit_" + ("metal" if what == "shield" else what)
	Sounds.play(p, name, "hit", -6.0 if heavy else (-9.0 if name != "bolt_hit" else -10.0), pitch, 0.92 if heavy else 1.0)


## What the softest of these is made of: "flesh", "wood", "stone", "metal", or "shield" when all of it went into shields.
static func struck(hit: Array) -> String:
	var found := {}
	for e in hit:
		if is_instance_valid(e):
			found["shield" if e.get("_blocked_tick") == Engine.get_physics_frames() else MADE_OF.get(str(e.get("kind")), "flesh")] = true
	for what in ["flesh", "wood", "stone", "metal", "shield"]:
		if found.has(what):
			return what
	return "flesh"
