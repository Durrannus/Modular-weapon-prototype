extends Node
## Memory, the forge's levels, the role trees' perks and what falling costs (version 45).
##
## From the Game Bible ("Levelling and specializations", decided 11 November; "Role trees", agreed 12 November):
##   - Memory "is earned from everything: killing, mining, chopping and building. It fills a bar on your character."
##     (What earns it is loot.gd's; what you carry is in your purse there, and in your character's save.)
##   - "At the forge you pour your bar in. When the forge's meter is full, every player levels up at the same time."
##     "The level belongs to the world save." "The forge shows how much more Memory the team needs for the next
##     level. On each level up, the forge speaks a short line recalling a fragment of its past."
##   - "One point per level, spent across four role trees." "Tree choices belong to each character." Points can be
##     reset at the forge "for a cost in Memory, paid from the Memory the player is carrying, not from what's banked".
##   - Death: "You lose some money and half your unbanked Memory (left as a glowing marker you or a teammate can
##     collect), never gear."
##
## Claude's choices, until Darren says otherwise (they are listed in the README and the Game Bible):
##   - The squad starts at level 0. Level 1 needs FIRST_LEVEL Memory and every level after it LEVEL_STEP more (the
##     Bible leaves "Memory needed per level" open; it asks for about level 5 at the Highlands' boss). Version 51
##     raised LEVEL_STEP from 100 to 300 once the middle and outer rings were filled: `tools/memory_sum.gd` adds up
##     what lies on the way to Rattlecrown, and a usual run (the inner ring, half the middle ring, the way through the
##     outer ring and the Scrapyard) now comes to about 4,600 Memory, level 5; going straight there, level 4.
##   - EVERY PLAYER POURS THEIR OWN FULL SHARE (loot.gd gives everyone a full share of every chest and kill), so the
##     forge needs that much FROM EACH PLAYER: with two players the meter is twice as long. A squad of four then
##     levels at the pace of one player alone. What is banked is kept as one player's share of it.
##   - A Memory bar is full when you carry what the forge still needs from you for the next level.
##   - Falling leaves HALF your carried Memory at the place you fell, as a marker that anybody can take by walking
##     over it. Markers are saved with the world and stay until somebody takes them. A TENTH of your coins is gone
##     for good ("some money"). The marker is a light: it is drawn over whatever stands there, so a bush or a pine
##     never hides it.
##   - Forgetting your perks costs FORGET_COST Memory for each perk, all of them at once.
##   - A character with more perks than the world's level keeps them, and the first so many are awake (perks.gd).
##   - The forge's lines (FORGE_LINES) are stand-ins written only from what the Bible already says about the forge.
##     The story is Darren's: they are his to rewrite.
##
## THE PERKS (the trees Darren settled on 23 and 24 December; perks.gd has them all in his words) each live with their
## tree: striker.gd, warden.gd, mender.gd, and delver.gd for the Delver. This file owns the first three, passes on what
## the player's body tells it (a finisher that landed, a hit, a dodge) and asks them what a hit comes to. The shimmer
## on Ore Sense's ore is drawn here (a chest's in delver.gd).
##   - What the perks add to damage ADDS TOGETHER, and never comes to more than MORE_MOST (more()).
##   - A perk's own damage never crits, and no perk makes a rune hit harder.
##   - Nothing a perk gives outlasts the perk: each tree's tick() wipes what is left when it is forgotten or asleep.
## Their looks are the Art builder's first drafts (art/roles/: the Spark, the shimmer; enemy.gd draws the mark for a
## taunted enemy).
##
## THE RULES AND THE LOOKS ARE KEPT APART, as everywhere: what changes the game happens on the tick (pour(), learn(),
## forget(), fell(), finisher(), tick()); the bar, the roundel, the markers' pictures and the level-up are looks.

const Striker := preload("res://scripts/highlands/striker.gd")
const Mender := preload("res://scripts/highlands/mender.gd")
const Warden := preload("res://scripts/highlands/warden.gd")
const TreesWait := preload("res://scripts/highlands/trees_wait.gd")
const Hints := preload("res://scripts/highlands/hints.gd")
const PerkLights := preload("res://scripts/ui/perk_lights.gd")
const Perks := preload("res://scripts/highlands/perks.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")

const UNIT := Art.PIXEL
const TILE := 16.0 * UNIT
const FEET := 14.0                 # a player's feet are this far under their middle
const PICK := 44.0                 # how near a marker you come to take it
const MARKER_ARMS := 1.5           # a marker cannot be taken in its first moments (you may wake right beside it)
const BACK_AFTER := 3.0            # the line about the points comes this long after you arrive
const BACK_WORDS := "The role trees are new. All your points are back to spend at the forge"
const BACK_WORDS_SHUT := "The role trees are new. Your points wait until the smith has his journal"
const BACK_WORDS_ALL := "The role trees are new. Everyone's points are back to spend at the forge"
const RISE_TIME := 0.8             # the level-up's eight pictures
const SIZE := Vector2(640, 360)
const MARGIN := 10.0
const HP_BAR := Vector2(92, 12)    # the health bar (scripts/ui/hud.gd): the Memory bar sits right under it
const LIGHTS_X := 114.0            # where the lit perks begin (lights_at())
const BAR_DROP := 8.0              # what is under the health bar moves down this far to make room

static var FIRST_LEVEL := 100      # Memory the forge needs from each player for the squad's first level ...
static var LEVEL_STEP := 300       # ... and this much more for every level after it (100 until version 51)
static var MORE_MOST := 0.2        # all that perks add to one hit together: never more than this share (Execution is apart)
static var LEVEL_CAP := 15         # two signatures and one capstone: 15 is the most perks anybody can own (20 until the trees were redone)
static var FALL_MEMORY := 0.5      # the share of your carried Memory that stays where you fell
static var FALL_COINS := 0.1       # the share of your coins that is gone for good
static var FORGET_COST := 20       # Memory for each perk you forget
static var ORE_SENSE_TILES := 20.0   # (version 133, Darren: "the perks acts like terraria's speluker potion": about a whole screen round you; 9 before)
## What the forge says as the squad reaches each level, from level 1. Stand-ins: see the top of this file.
const FORGE_LINES := [
	"I remember hands. Many hands, and the ring of hammers.",
	"I remember these hills before the quarry. Tin came first. Then copper.",
	"They called themselves keepers. I think I was what they kept.",
	"Bells in a gorge. Three notes, or four. I knew the tune once.",
	"A watch was kept on the hill. One of them stayed up there when the others came down to me.",
	"They said that I must sleep. I do not remember agreeing.",
]
const FORGE_LINE_LATER := "More comes back to me. Not enough yet."

const INK := Color("#e8e4bc")
const AMBER := Color("#ffc850")
const FAINT := Color("#5f8072")
const PLATE := Color("#19142a")
const GLINT := Color("#fff0b4")    # the Striker's pale gold: a Hot Streak's glint
const GLINT_TIP := Color("#e0b860")   # the glint's arms fade to this at their ends


class Layer extends Node2D:
	var draws: Callable

	func _draw() -> void:
		draws.call(self)


var game                           # the Highlands scene
var map: LandMap
var players: Array = []
var loot                           # loot.gd: the purses (carried Memory and coins), and the line everyone reads

var level := 0                     # the squad's level: the world's
var banked := 0.0                  # what the forge holds towards the next level, as ONE player's share of it
var perks: Array = []              # per player: the perks they have learnt, in the order they learnt them
var markers: Array = []            # [{at: Vector2, memory: int, age: float}] what fallen players left
var rises: Array = []              # looks only: [{i, t}] the level-up playing over player i
var takes: Array = []              # looks only: [{at, t}] a marker going as it is taken
var was_full: Array = []           # per player: their bar was full on the last tick
var back: Array = []               # the players whose points came back with the new trees: they are told as they arrive
var striker := Striker.new(self)   # the three trees' perks: their rules and what they keep (the Delver's are game.delver)
var warden := Warden.new(self)
var mender := Mender.new(self)
var trees_wait := TreesWait.new(self)   # the trees open once the smith has his journal
var hints := Hints.new(self)       # the three small hints for a new player (version 169)
var lights := PerkLights.new()     # looks only: a perk's icon lights up under the health bar when it works
var sensed: Array = []             # looks only: what Ore Sense shows now, [[tile, "tin" | "copper"]]
var sensed_t := 0.0
var clock := 0.0
var under: Layer
var over: Layer
var layer: CanvasLayer
var panel: Control


func _ready() -> void:
	under = Layer.new()
	under.draws = _draw_under
	under.z_index = -8             # the Sparks: on the ground, under everybody
	add_child(under)
	over = Layer.new()
	over.draws = _draw_over
	over.z_index = 40
	add_child(over)
	layer = CanvasLayer.new()
	layer.layer = 6                # over the health bars' own plate (scripts/ui/hud.gd is on 5)
	add_child(layer)
	panel = Control.new()
	panel.size = SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	panel.draw.connect(_draw_hud)
	for i in players.size():
		perks.append([])
		was_full.append(false)
		striker.add_player()
		warden.add_player()
		mender.add_player()
		lights.add_player()
		if is_instance_valid(players[i]):
			players[i].roles = self


func _exit_tree() -> void:
	for p in players:
		if is_instance_valid(p) and p.roles == self:
			p.roles = null
	if hints.Taught.now == hints.taught:
		hints.Taught.now = null      # (the world is gone: the cave, the arena or the forest opened next has no store)


# --- The forge's levels -------------------------------------------------------------------

## The Memory the forge needs from each player to take the squad from `at` to the next level (0 at the cap).
static func need(at: int) -> float:
	if at >= LEVEL_CAP:
		return 0.0
	return float(maxi(FIRST_LEVEL + LEVEL_STEP * maxi(at, 0), 1))


## How many are playing: the forge needs every one of them's share.
func squad() -> int:
	return maxi(players.size(), 1)


## What player i carries (it is their purse's, in loot.gd).
func carried(i: int) -> int:
	return int(loot.purses[i].memory) if loot != null and i >= 0 and i < loot.purses.size() else 0


## The Memory the forge still needs from each player for the next level (0 at the cap).
func each_still() -> float:
	return maxf(need(level) - banked, 0.0)


## The forge's meter in whole Memory, as the screen shows it: [what it holds, what it needs], for the whole squad.
func meter() -> Array:
	var n := float(squad())
	return [roundi(banked * n), roundi(need(level) * n)]


## How full player i's bar is, 0 to 1: full when they carry what the forge still needs from them.
func share(i: int) -> float:
	var still := each_still()
	if still <= 0.0:
		return 0.0
	return clampf(float(carried(i)) / still, 0.0, 1.0)


## Player i pours everything they carry into the forge. Returns {poured, levels: how many the squad gained,
## from: the level before, was: how full the meter was before (0 to 1)}. At the cap nothing is taken.
func pour(i: int) -> Dictionary:
	var out := {"poured": 0, "levels": 0, "from": level, "was": banked / need(level) if need(level) > 0.0 else 0.0}
	var m := carried(i)
	if m <= 0 or level >= LEVEL_CAP:
		return out
	var n := float(squad())
	loot.purses[i].memory = 0
	banked += float(m) / n
	while level < LEVEL_CAP and banked >= need(level) - 0.0001:
		banked = maxf(banked - need(level), 0.0)
		level += 1
		out["levels"] = int(out["levels"]) + 1
	if level >= LEVEL_CAP and banked > 0.0:
		# The last level there is: what is left over goes back to whoever brought it.
		var back := floori(banked * n)
		loot.purses[i].memory = back
		m -= back
		banked = 0.0
	out["poured"] = m
	if int(out["levels"]) > 0:
		for k in players.size():
			rises.append({"i": k, "t": -0.12 * float(k)})
		if loot != null:
			loot.say("The squad is level %d: %s" % [level, point_words()])
	return out


## What the forge says on reaching a level.
static func line_for(at: int) -> String:
	if at >= 1 and at <= FORGE_LINES.size():
		return str(FORGE_LINES[at - 1])
	return FORGE_LINE_LATER


# --- The role trees -----------------------------------------------------------------------

## The perks of player i that are awake in this world: the first so many as the squad has levels.
func awake(i: int) -> Array:
	return Perks.awake(perks[i], level) if i >= 0 and i < perks.size() else []


## Is this perk of player i's awake?
func has(i: int, id: String) -> bool:
	return i >= 0 and i < perks.size() and (perks[i] as Array).find(id) >= 0 and (perks[i] as Array).find(id) < level


func has_p(p, id: String) -> bool:
	return has(players.find(p), id)


func any_has(id: String) -> bool:
	for i in perks.size():
		if has(i, id):
			return true
	return false


## The points player i has to spend: one for every level, less what they have spent.
func points(i: int) -> int:
	return maxi(level - (perks[i] as Array).size(), 0) if i >= 0 and i < perks.size() else 0


## What a new level brings, for the line about it.
func point_words() -> String:
	return "a point for everyone, kept for the role trees" if trees_wait.shut() else "a point for everyone to spend at the forge"


## Player i spends a point on a perk. Returns "" if they have it now, or why not, in words.
func learn(i: int, id: String) -> String:
	if i < 0 or i >= perks.size():
		return "Nobody to learn it."
	var why := trees_wait.why()
	if why == "":
		why = Perks.why_not(id, perks[i], points(i))
	if why == "":
		(perks[i] as Array).append(id)
	return why


## What forgetting every perk costs player i, in the Memory they carry.
func forget_cost(i: int) -> int:
	return int(FORGET_COST) * (perks[i] as Array).size() if i >= 0 and i < perks.size() else 0


## Player i forgets all their perks and has their points back, for Memory they are carrying. False if they have no
## perks, or do not carry enough.
func forget(i: int) -> bool:
	if i < 0 or i >= perks.size() or (perks[i] as Array).is_empty() or carried(i) < forget_cost(i) or trees_wait.shut():
		return false
	loot.purses[i].memory -= forget_cost(i)
	perks[i] = []
	return true


# --- Falling ------------------------------------------------------------------------------

## Player i fell at this place. Half the Memory they carried stays there as a marker; a tenth of their coins is gone.
func fell(i: int, at: Vector2) -> void:
	if loot == null or i < 0 or i >= loot.purses.size():
		return
	var purse = loot.purses[i]
	var cost := fall_costs(i)
	var lost_m := cost.x
	var lost_c := cost.y
	purse.memory -= lost_m
	purse.coins -= lost_c
	if lost_m > 0:
		_marker(at, lost_m)
		if "rival" in game and game.rival != null:
			game.rival.dropped(i, markers.back())      # (a goblin may come for it: memory_rival.gd)
	var who := "You fell" if players.size() == 1 else "Player %d fell" % (i + 1)
	var whose := "you" if players.size() == 1 else "they"
	if lost_m > 0 and lost_c > 0:
		loot.say("%s: %d Memory waits where %s fell, and %d coins are gone" % [who, lost_m, whose, lost_c])
	elif lost_m > 0:
		loot.say("%s: %d Memory waits where %s fell" % [who, lost_m, whose])
	elif lost_c > 0:
		loot.say("%s: %d coins are gone" % [who, lost_c])


## What waking at the forge costs player i, with what they carry now: (Memory left where they fell, coins gone).
func fall_costs(i: int) -> Vector2i:
	if loot == null or i < 0 or i >= loot.purses.size():
		return Vector2i.ZERO
	var share := clampf(FALL_MEMORY, 0.0, 1.0)
	if game != null and "gear" in game and game.gear != null:
		share = game.gear.fall_share(i, share)      # (the Ashen Locket)
	return Vector2i(floori(float(loot.purses[i].memory) * share), floori(float(loot.purses[i].coins) * clampf(FALL_COINS, 0.0, 1.0)))


## Does player i lie there, knocked out, waiting for a friend? They have not paid for it yet, but a SAVE made now has
## them pay, as if they had woken at the forge: whoever loads it does wake there, and leaving the game (or a friend who
## leaves it) while somebody lies there is no way round the cost. Got up after all, the next save has it all again.
func lying(i: int) -> bool:
	return game != null and "downed" in game and game.downed != null and i < players.size() and is_instance_valid(players[i]) and players[i].is_down


func _marker(at: Vector2, memory: int) -> void:
	markers.append({"at": at, "memory": memory, "age": 0.0})


# --- The signature perks ------------------------------------------------------------------

## Player p's finisher landed on these enemies (player.gd tells us: a melee finisher, a heavy arrow, a staff's surge).
## `shot`: the arrow or the bolt; one that goes on through tells us again for each enemy.
func finisher(p, hits: Array, shot = null) -> void:
	var i := players.find(p)
	if i < 0 or hits.is_empty():
		return
	if shot == null or int(shot.through) == 0:
		striker.finisher(i, p)      # (one finisher, however many an arrow goes on through)
	if has(i, "challenge"):
		warden.taunt(i, p, hits, ["shot", shot.get_instance_id()] if shot is Object else ["blow", clock])
	mender.finisher(i, p, hits)


# --- A player's own hits ----------------------------------------------------------------------
# player.gd's _hit_enemy() asks and tells: a swing, an arrow or a bolt of their own, never a rune's and never a ghost's.

## How much more player p's own hit on e does for the perks they have, as a share: 0.05 is a twentieth more. What the
## perks give ADDS TOGETHER here, and is never more than MORE_MOST.
func more(p, e) -> float:
	var i := players.find(p)
	if i < 0:
		return 0.0
	var out := striker.more(i, p, e) + mender.more(i)
	var delver = game.get("delver") if game != null else null
	if delver != null:
		out += float(delver.laden(i))      # (Laden)
	return clampf(out, 0.0, MORE_MOST)


## What the hit's damage is multiplied by: the perks' share, and a Striker's Execution, which is apart from it. `fin`:
## it is p's finisher.
func worth(p, e, fin: bool) -> float:
	var i := players.find(p)
	if i < 0:
		return 1.0
	var out := striker.worth(i, e, fin)
	if out > 1.0:
		worked(i, "execution")
	if striker.flanks(i, p, e):
		worked(i, "flank")
	if mender.more(i) > 0.0:
		worked(int(mender.strong_by[i]), "bolster")
	return (1.0 + more(p, e)) * out


## How much more crit chance it has (Punish). `shot`: the arrow or the bolt, null for a swing.
func crit_more(p, e, shot) -> float:
	var i := players.find(p)
	return striker.chance(i, p, e, shot) if i >= 0 else 0.0


## It has landed (`crit`: it was one; `was`: e's health before it).
func landed(p, e, crit: bool, fin: bool, was: float) -> void:
	var i := players.find(p)
	if i >= 0 and is_instance_valid(e):
		striker.landed(i, p, e, crit, fin, was)


## An attack of this enemy's found player p while p's dodge made them untouchable (Close Call).
func dodged(p, by) -> void:
	var i := players.find(p)
	if i >= 0:
		striker.dodged(i, p, by)


## Keep the Chain: does p's dodge leave their combo where it was?
func keeps_chain(p) -> bool:
	return has_p(p, "keep_the_chain")


## LOOKS ONLY: player i's perk has just done something (its icon lights up on their screen: ui/perk_lights.gd). No rule
## may ever ask what is lit.
func worked(i: int, id: String) -> void:
	lights.worked(i, id)


func worked_p(p, id: String) -> void:
	lights.worked(players.find(p), id)


# --- A hit on a player ------------------------------------------------------------------------
# player.gd's take_damage() asks and tells, in this order: softened(), what they wear, guarded(), then the hit lands
# (struck()), whether it throws them (unmoved()), whether they fall (unbroken()).

## What a hit on player p comes to after a Warden's taunt and a Rally.
func softened(p, amount: float, by) -> float:
	var i := players.find(p)
	return warden.softened(i, p, amount, by) if i >= 0 else amount


## What a Bodyguard leaves of it.
func guarded(p, amount: float) -> float:
	return warden.guarded(p, amount)


## What a banked shield leaves of it (Banked Warmth).
func through(p, amount: float) -> float:
	var i := players.find(p)
	return mender.through(i, amount) if i >= 0 else amount


## How much a banked shield of player p's holds, as a share of their health (for the health bar).
func shield_share(p) -> float:
	var i := players.find(p)
	return float(mender.shield[i]) / float(p.max_hp) if i >= 0 and p.max_hp > 0.0 else 0.0


## It landed, and hurt. `afar`: a stone, a gob, a ring: nothing that was struck up close.
func struck(p, by, afar: bool) -> void:
	var i := players.find(p)
	if i >= 0:
		warden.struck(i, p, by, afar)


func unmoved(p) -> bool:
	return warden.unmoved(p)


func unbroken(p) -> bool:
	var i := players.find(p)
	return i >= 0 and warden.unbroken(i, p)


## A rune of player p's has gone off (its name), covers ground (`inside`: is this player standing in it?), or has hit
## an enemy: Mending Runes.
func rune_off(p, id: String) -> void:
	mender.rune_off(players.find(p), p, id)


func rune_over(p, inside: Callable) -> void:
	mender.rune_over(players.find(p), p, inside)


func rune_hit(p) -> void:
	mender.rune_hit(players.find(p), p)


## Player p is dodging, this tick (Shoulder Charge).
func shoulder(p) -> void:
	var i := players.find(p)
	if i >= 0:
		warden.shoulder(i, p)


# --- Once a tick --------------------------------------------------------------------------

func tick(delta: float) -> void:
	clock += delta
	striker.tick(delta)
	warden.tick(delta)
	mender.tick(delta)
	trees_wait.tick(delta)
	if not back.is_empty() and clock > BACK_AFTER and loot != null:
		loot.say(BACK_WORDS_SHUT if trees_wait.shut() else (BACK_WORDS if players.size() == 1 else BACK_WORDS_ALL))
		if trees_wait.shut():
			for i in back:
				trees_wait.told[i] = true        # (that line says it too)
		back = []
	for i in players.size():
		var p = players[i]
		if not is_instance_valid(p):
			continue
		var full := share(i) >= 1.0
		if full and not bool(was_full[i]):
			p._word_up("ENOUGH FOR A LEVEL", AMBER)
			Sfx.play(game, "pickup", -10.0, 0.8)
		was_full[i] = full
	# What fallen players left: whoever walks over it takes it.
	for m in markers.duplicate():
		m["age"] = float(m["age"]) + delta
		if float(m["age"]) < MARKER_ARMS:
			continue
		for i in players.size():
			var p = players[i]
			if not is_instance_valid(p) or p.is_down or p.global_position.distance_to(m["at"]) > PICK:
				continue
			markers.erase(m)
			loot.give(i, "memory", int(m["memory"]), (m["at"] as Vector2) + Vector2(0, -20), 0.1)
			loot.say("%s %d Memory back" % ["You have" if players.size() == 1 else "Player %d has" % (i + 1), int(m["memory"])])
			Sfx.play(game, "pickup", -8.0, 1.1)
			takes.append({"at": m["at"], "t": 0.0})
			break


## What two computers must agree on, beside what world_data() has.
func net_state() -> Array:
	return [perks.duplicate(true), striker.state(), warden.state(), mender.state()]


# --- What is saved ------------------------------------------------------------------------

## The squad's level, what the forge holds towards the next, and the markers, as plain values for the world save.
func world_data() -> Dictionary:
	var left: Array = []
	for m in markers:
		left.append([roundi((m["at"] as Vector2).x), roundi((m["at"] as Vector2).y), int(m["memory"])])
	for i in players.size():
		if lying(i) and fall_costs(i).x > 0:
			left.append([roundi(players[i].global_position.x), roundi(players[i].global_position.y), fall_costs(i).x])
	return {"level": level, "banked": snappedf(banked, 0.001), "markers": left}


## And back. Whatever is missing stays as it was.
func set_world_data(d: Dictionary) -> void:
	if d.get("level") is int or d.get("level") is float:
		level = clampi(int(d["level"]), 0, LEVEL_CAP)
	if d.get("banked") is int or d.get("banked") is float:
		banked = clampf(float(d["banked"]), 0.0, maxf(need(level) - 0.001, 0.0))
	if d.get("markers") is Array:
		markers = []
		for v in d["markers"]:
			if v is Array and v.size() == 3 and (v[0] is int or v[0] is float) and (v[1] is int or v[1] is float) and (v[2] is int or v[2] is float) and int(v[2]) > 0:
				_marker(Vector2(float(v[0]), float(v[1])), int(v[2]))
				markers[-1]["age"] = MARKER_ARMS


## Player i's perks, for the character save.
func perks_data(i: int) -> Dictionary:
	return {"perks": (perks[i] as Array).duplicate(), "trees": Perks.TREES_NOW, "point_told": trees_wait.told.has(i)}


func set_perks_data(i: int, d: Dictionary) -> void:
	if d.get("point_told") == true:
		trees_wait.told[i] = true
	if d.get("perks") is Array:
		perks[i] = Perks.kept(d)
		if Perks.given_back(d):
			back.append(i)


# --- Looks only ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	for t in takes:
		t["t"] = float(t["t"]) + delta
	takes = takes.filter(func(t): return float(t["t"]) < 4.0 / 12.0)
	for r in rises:
		var before: float = r["t"]
		r["t"] = before + delta
		if before < 0.4 and float(r["t"]) >= 0.4 and int(r["i"]) == 0:
			Sfx.play(game, "anvil", -9.0, 1.5)       # frame 4: the moment the level lands
	rises = rises.filter(func(r): return float(r["t"]) < RISE_TIME)
	mender.looks(delta)
	lights.looks(delta)
	# What Ore Sense shows is looked up twice a second.
	sensed_t -= delta
	if sensed_t <= 0.0:
		sensed_t = 0.5
		_sense()
	under.queue_redraw()
	over.queue_redraw()
	panel.queue_redraw()


## The ore tiles near every player who has Ore Sense awake.
func _sense() -> void:
	sensed = []
	if map == null or not any_has("ore_sense"):
		return
	var seen := {}
	var r := int(ceilf(ORE_SENSE_TILES))
	for i in players.size():
		if not has(i, "ore_sense") or not is_instance_valid(players[i]):
			continue
		var at: Vector2 = players[i].global_position / TILE
		var mid := Vector2i(int(floorf(at.x)), int(floorf(at.y)))
		for y in range(mid.y - r, mid.y + r + 1):
			for x in range(mid.x - r, mid.x + r + 1):
				var t := Vector2i(x, y)
				if seen.has(t) or Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(at) > ORE_SENSE_TILES:
					continue
				var k := map.kind(x, y)
				if k == LandMap.TIN or k == LandMap.COPPER:
					seen[t] = true
					sensed.append([t, "tin" if k == LandMap.TIN else "copper"])


## On the ground, under everybody: what Ore Sense shows through the rock, and the Sparks.
func _draw_under(ci: Node2D) -> void:
	warden.draw_under(ci, clock)
	mender.draw_under(ci, clock)
	# The shimmer: a few glints that come and go on each ore tile, in the ore's own colours. Every tile starts its
	# loop somewhere else, so a vein does not blink as one.
	for k in sensed.size():
		var t: Vector2i = sensed[k][0]
		var what := str(sensed[k][1])
		var at := Vector2(t) * 16.0 * UNIT
		if ItemArt.draw(ci, "shimmer_" + what, at, UNIT, Color.WHITE, int(clock * 4.0) + t.x * 3 + t.y * 5) == Vector2.ZERO:
			if fmod(clock * 0.5 + float(posmod(t.x * 7 + t.y * 13, 10)) * 0.1, 1.0) < 0.3:
				ci.draw_rect(Rect2(at + Vector2(float(3 + posmod(t.x * 5 + t.y * 3, 9)), float(3 + posmod(t.x * 3 + t.y * 11, 9))) * UNIT, Vector2(UNIT, UNIT)), INK)


## Over everybody: the Memory left where somebody fell (a light: nothing that stands there hides it), and the
## level-up.
func _draw_over(ci: Node2D) -> void:
	var stand := ItemArt.origin("memory_marker")
	for m in markers:
		var at := ((m["at"] as Vector2) + Vector2(0, FEET)) / UNIT
		if ItemArt.draw(ci, "memory_marker", (at.floor() - stand) * UNIT, UNIT, Color.WHITE, int(clock * 6.0)) == Vector2.ZERO:
			ci.draw_rect(Rect2((at.floor() + Vector2(-2, -12)) * UNIT, Vector2(4, 4) * UNIT), AMBER)
	for t in takes:
		var at := ((t["at"] as Vector2) + Vector2(0, FEET)) / UNIT
		ItemArt.draw(ci, "memory_marker_take", (at.floor() - stand) * UNIT, UNIT, Color.WHITE, clampi(int(float(t["t"]) * 12.0), 0, 3))
	for r in rises:
		var i := int(r["i"])
		if float(r["t"]) < 0.0 or i >= players.size() or not is_instance_valid(players[i]):
			continue
		if ItemArt.find("level_up").is_empty():
			continue
		var feet: Vector2 = players[i].global_position + Vector2(0, FEET)
		ItemArt.draw(ci, "level_up", ((feet / UNIT).floor() - ItemArt.origin("level_up")) * UNIT, UNIT, Color.WHITE, clampi(int(float(r["t"]) * 10.0), 0, 7))
	# Hot Streak at its most: the tip of the weapon twinkles, a pale gold cross that flares into a small star about once a
	# second (slow, and never a glow): the Art builder's "sharp_glint" (art/roles), at 6 frames a second. If the
	# picture is missing, a cross drawn here stands in.
	for i in players.size():
		var p = players[i]
		if not striker.glinting(i) or not is_instance_valid(p) or p.is_down or not p.armed() or not p.has_method("_tip_world"):
			continue
		var at: Vector2 = (p._tip_world() / UNIT).floor()
		var beat := fmod(clock * 1.1 + float(i) * 0.37, 1.0)
		if ItemArt.draw(ci, "sharp_glint", (at - ItemArt.origin("sharp_glint")) * UNIT, UNIT, Color.WHITE, int(clock * 6.0)) != Vector2.ZERO:
			continue
		var arm := 4 if beat < 0.1 else (3 if beat < 0.22 else 2)
		var flare := arm >= 3
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			ci.draw_rect(Rect2((at + d * (2.0 if flare else 1.0)) * UNIT, Vector2(UNIT, UNIT)), Color(PLATE, 0.7))
			if flare:
				ci.draw_rect(Rect2((at + d) * UNIT, Vector2(UNIT, UNIT)), GLINT)
		for k in range(1, arm + 1):
			for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				ci.draw_rect(Rect2((at + d * float(k)) * UNIT, Vector2(UNIT, UNIT)), GLINT if k < arm else GLINT_TIP)
		ci.draw_rect(Rect2(at * UNIT, Vector2(UNIT, UNIT)), Color.WHITE)


## Where player i's Memory bar is: under their health bar and the meter of the weapon in their hand (meter_row.gd: the
## Bible has that "just below the health bar", so since 23 December the Memory bar is the one below it).
func bar_at(i: int) -> Vector2:
	var lead := 26.0 if players.size() > 1 else 0.0
	var x := SIZE.x - MARGIN - HP_BAR.x if i % 2 == 1 else MARGIN + lead
	if Hud.fresh(players.size()):
		x = MARGIN                    # (one player to a screen: the top left, whichever player it is)
	return Vector2(x, 7.0 + HP_BAR.y - 1.0 + (Hud.row_drop(players[i]) if i < players.size() else 0.0))


## On the screen: each player's Memory bar under their health, and the squad's level in a roundel, top middle.
func _draw_hud() -> void:
	var fill := ItemArt.find("memory_fill")
	var empty := ItemArt.find("memory_empty")
	var frame: Dictionary = ItemArt.find("memory_frame")[1] if not ItemArt.find("memory_frame").is_empty() else {}
	var inner: Array = frame.get("fill_at", [6, 2])
	for i in players.size():
		if not is_instance_valid(players[i]) or (Hud.fresh(players.size()) and i != Hud.lead()):
			continue
		var at := bar_at(i)
		var frac := share(i)
		var lit := 0.0
		if loot != null and i < loot.purses.size():
			lit = clampf(1.0 - (float(loot.clock) - float(loot.purses[i].gained.get("memory", -9.0))) / 0.7, 0.0, 1.0)
		var fill_at := at + Vector2(float(inner[0]), float(inner[1]))
		if Hud.fresh(players.size()):
			# The no-plates look (version 135): a thin rounded bar in pale gold under the health bar, no frame.
			var fade := Hud.top_fade()
			var track := Rect2(at.x, at.y + 1.0, 90.0, 3.0)
			Plain.box(panel, track, 3, Color(0, 0, 0, 0.55 * fade))
			if frac > 0.0:
				Plain.box(panel, Rect2(track.position, Vector2(maxf(ceilf(90.0 * frac), 2.0), 3.0)), 3, Color(Plain.BRONZE_HEAD, fade))
			var shine := maxf(lit * 0.45, 0.22 + 0.12 * sin(clock * 2.4) if frac >= 1.0 else 0.0)
			if shine > 0.0 and frac > 0.0:
				Plain.box(panel, Rect2(track.position, Vector2(maxf(ceilf(90.0 * frac), 2.0), 3.0)), 3, Color(1.0, 0.96, 0.8, shine * fade))
			lights.draw(panel, i, lights_at(i), false, fade)
			continue
		lights.draw(panel, i, lights_at(i), i % 2 == 1)
		if fill.is_empty() or empty.is_empty() or frame.is_empty():
			panel.draw_rect(Rect2(fill_at - Vector2(1, 1), Vector2(82, 5)), PLATE)
			panel.draw_rect(Rect2(fill_at, Vector2(ceilf(80.0 * frac), 3)), AMBER)
			continue
		ItemArt.draw(panel, "memory_frame", at)
		ItemArt.draw(panel, "memory_empty", fill_at)
		var w := ceilf(80.0 * frac)
		var box: Array = (fill[1] as Dictionary)["box"]
		if w > 0.0:
			panel.draw_texture_rect_region(fill[0], Rect2(fill_at, Vector2(w, float(box[3]))), Rect2(float(box[0]), float(box[1]), w, float(box[3])))
		# It lights as Memory arrives, and breathes slowly while it holds enough for a level.
		var glow := maxf(lit * 0.45, 0.22 + 0.12 * sin(clock * 2.4) if frac >= 1.0 else 0.0)
		if glow > 0.0 and w > 0.0:
			panel.draw_rect(Rect2(fill_at, Vector2(w, float(box[3]))), Color(1.0, 0.96, 0.8, glow))
	# The squad's level: in a roundel, top middle. In the new look (version 92, one player) it is on the health plate,
	# under the health's number: the word LEVEL, then the badge with the number in it.
	var badge := ItemArt.size("level_badge")
	var f := Art.font("Silkscreen-Regular")
	var badge_at := Vector2(floorf((SIZE.x - maxf(badge.x, 15.0)) * 0.5), 4.0)
	if Hud.fresh(players.size()):
		# The no-plates look (version 135): the word LEVEL in the headings' pale colour, the number beside it.
		var fade := Hud.top_fade()
		var top := level_at() - Vector2(0, Plain.ascent("caps"))
		var lw := Plain.text(panel, top, "LEVEL", "caps", Color(Plain.HEAD, fade))
		Plain.text(panel, Vector2(top.x + lw + 4.0, top.y - 1.5), str(level), "text", Color(Plain.CREAM, fade))
		return
	if Hud.fresh(players.size()):
		var at := level_at()
		panel.draw_string(f, at, "LEVEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, FAINT)
		badge_at = Vector2(at.x + ceilf(f.get_string_size("LEVEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) + 2.0, at.y - 10.0)
	if badge == Vector2.ZERO:
		panel.draw_rect(Rect2(badge_at, Vector2(15, 13)), PLATE)
	else:
		ItemArt.draw(panel, "level_badge", badge_at)
	var words := str(level)
	var tw := ceilf(f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
	panel.draw_string(f, Vector2(badge_at.x + 3.0 + floorf((9.0 - tw) * 0.5) + 1.0, badge_at.y + 10.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, AMBER)


## The new look: where the word LEVEL is written on the health plate (its baseline). Since version 135 (the menus
## kit's HUD: "Then LEVEL and coins") it starts the row under the health bar and its meter, the coins after it
## (loot.gd `purse_rect`); its top lines up with the coins' number.
func level_at() -> Vector2:
	var p = players[Hud.lead()] if Hud.lead() < players.size() else null
	return Vector2(MARGIN + 1.0, 32.0 + Hud.row_drop(p) + Plain.ascent("caps"))


## Where player i's perks light up: on the row under the health bar, after the coins, clear of them up to four digits.
## With two on one screen it is beside the plate, under the coins. Nothing else is ever there, so nothing moves for it.
func lights_at(i: int) -> Vector2:
	if Hud.fresh(players.size()):
		var x := LIGHTS_X
		if loot != null and i < loot.purses.size():
			x = maxf(x, loot.purse_rect(i).end.x + 7.0)
		return Vector2(x, 29.0 + Hud.row_drop(players[i]))
	var past := MARGIN + 26.0 + HP_BAR.x + 10.0
	return Vector2(SIZE.x - past - PerkLights.SIDE if i % 2 == 1 else past, 28.0)


## Where the level's row ends (its number's right edge): the coins come after it.
func level_end() -> float:
	return level_at().x + Plain.width("LEVEL", "caps") + 4.0 + Plain.width(str(level), "text")
