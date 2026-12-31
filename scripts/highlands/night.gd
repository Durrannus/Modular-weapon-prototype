extends Node
## NIGHT IN THE HIGHLANDS (version 73). Darren, 28 November 2026: "add day and night cycle too. night time being more
## dangerous". Since version 68 day and night went round only when the lab said so; now they always do
## (LandLight.ALWAYS_DAY is 0: a day and a night in LandLight.DAY_MINUTES), and the time of day belongs to the world: it is
## saved with it (highlands.gd, the world's "day").
##
## IN THE DARK (LandLight.dark(): from the middle of dusk to the middle of dawn) the land is more dangerous:
##   - its enemies see and hear you SIGHT times as far (pack.gd's `sight_share`) and hit HIT times as hard
##     (player.gd's take_damage asks `harder`);
##   - the moor's creatures stop waiting for a blow: a boar or a badger comes at whoever it sees, and a capercaillie
##     runs (pack.gd's `wild`);
##   - and twice a night or so it attacks: a few bats (night_bats.gd), or a pack of hounds out hunting picks up the
##     squad's scent. night_raids.gd says when, on one clock for both. Of the hounds a howl and a line on the screen
##     tell first, then HOWL_AHEAD seconds later they come running from out of sight. Never in the safe hills round the cave (FoePlan.SAFE), never inside the
##     Scrapyard's walls or in a boss fight, and one pack at a time. Calm and out of sight, a prowling pack slips
##     away; when the dark is over it goes as soon as it has stopped hunting and nobody sees it. Once everybody
##     standing is back in the safe hills it gives up at once (version 74, `all_home`: the Overseer's note on 73).
## And the dark pays: every kill in it gives MEMORY times the Memory (loot.gd's foe_died asks `memory_share`).
## Under a roof none of it counts: the Scrapyard's rooms (a group with a "room") and Rattlecrown's fight are as by day.
##
## THE SQUAD IS TOLD: a line on the screen when dusk comes, when the dark falls and at dawn, and a thin strip under
## the small map shows the whole day, its night dark, with a mark for now (charts.gd `_draw_day`, a stand-in drawn in
## code until the Art builder draws one).
##
## Every number here is Claude's choice, in the lab's "Night in the Highlands" group. Nothing here is saved but the
## clock: load a world at night and its attacks are counted from there.

const LandLight := preload("res://scripts/highlands/land_light.gd")
const Pack := preload("res://scripts/foes/pack.gd")
const FoePlan := preload("res://scripts/highlands/foe_plan.gd")
const Nav := preload("res://scripts/highlands/nav.gd")
const Make := preload("res://scripts/foes/make.gd")
const Sim := preload("res://scripts/sim.gd")
const Sounds := preload("res://scripts/sounds.gd")

const TILE := 32.0
static var SIGHT := 1.5            # the land's enemies see and hear this many times as far in the dark
static var HIT := 1.25             # and hit this many times as hard
static var MEMORY := 1.5           # a kill in the dark gives this many times the Memory
static var PROWL_PACK := 4         # hounds in a prowling pack ("hounds hunt in bigger packs": by day they go in twos to fours near in) ...
static var PROWL_OUT := 5          # ... and far out, where the packs by day are up to five
const OUT := 150.0                 # tiles from the cave: from here on it is far out
const HOWL_AHEAD := 3.0            # seconds between the howl and the pack coming
const PROWL_FAR := [520.0, 440.0, 600.0, 360.0]   # how far off they come from (world units; a tile is 32) ...
const PROWL_UNSEEN := 380.0        # ... never nearer anybody than this
const PROWL_STEPS := 40            # and never more than this many steps' walk from whoever they are after
const AROUND := 24                 # directions tried at each of those distances (version 74: 12 left gaps a quarter of the time)
const PROWL_GONE := 760.0          # nobody this near any of them: nobody sees them go
const BEYOND := 6.0                # tiles past the safe hills a player must be before a pack comes for them
const TRY_AGAIN := 6.0             # seconds before looking again when nobody could be found or reached

const WORDS := {
	"dusk": "Dusk: night is coming",
	"dark": "Night: enemies see further and hit harder",
	"dawn": "Dawn: the night is passing",
}
const HOWL_WORD := "A howl: hounds are hunting you"

var game
var foes
var map
var players: Array = []
var phase := ""                    # "day", "dusk", "night" or "dawn": what was last seen
var dark := false                  # what was last seen
var howl_left := -1.0              # seconds until the pack that howled comes (-1: none howled)
var howl_for = null                # the player it is after
var howl_at := Vector2.INF         # where it will come from, found before the howl (version 74: never a howl and no pack)
var prowlers := {}                 # foes.packs key (always below 0) -> its Pack
var prowls := 0                    # how many packs have come (the checks count them)
var _key := -1
var bats := preload("res://scripts/highlands/night_bats.gd").new()
var raids := preload("res://scripts/highlands/night_raids.gd").new()


func _ready() -> void:
	bats.night = self
	raids.night = self
	for p in players:
		if is_instance_valid(p):
			p.night = self


func _exit_tree() -> void:
	Pack.sight_share = 1.0
	Pack.wild = false
	for p in players:
		if is_instance_valid(p) and p.night == self:
			p.night = null


## Online: what must be the same on both computers (README, "Playing online"; asked by the Highlands' own `net_state`):
## the night's clock, the pack that howled, and what is out.
func net_state() -> Array:
	return [dark, raids.next_in, raids.left, raids.turn, raids.on, howl_left, prowls, prowlers.keys(), bats.flocks, bats.left]


## Called by the game every tick, beside the enemies' own (it stands still when the game does).
func tick(delta: float) -> void:
	var now_dark := LandLight.dark()
	Pack.sight_share = SIGHT if now_dark else 1.0
	Pack.wild = now_dark
	var now := LandLight.phase()
	if now != phase:
		if phase != "" and now in ["dusk", "dawn"]:
			_say(str(WORDS[now]))
		phase = now
	if now_dark != dark:
		dark = now_dark
		if dark:
			_say(str(WORDS["dark"]))
			raids.dusk()
	_prowl(delta)
	bats.tick(delta)
	raids.tick(delta)


## A hit on a player: harder in the dark if it came from one of the land's enemies out under the sky.
func harder(amount: float, by) -> float:
	if not dark or by == null or not is_instance_valid(by) or not _outside(by):
		return amount
	return amount * HIT


## How many times its usual Memory a foe that has just fallen gives.
func memory_share(e) -> float:
	return MEMORY if dark and is_instance_valid(e) and _outside(e) else 1.0


## Is this one of the land's enemies, out under the sky (not one of the Scrapyard's rooms, not a boss)?
static func _outside(e) -> bool:
	var pack = e.get("pack")
	return pack != null and not (pack.plan as Dictionary).has("room")


func _say(text: String) -> void:
	if game == null or game.loot == null:
		return
	var crown = game.crown if "crown" in game else null
	if crown != null and crown.fighting():
		return                 # (the boss's line has the screen)
	game.loot.say(text)


# --- The prowling packs ----------------------------------------------------------------------

func _prowl(delta: float) -> void:
	var home := all_home()
	for key in prowlers.keys():
		var pack: Pack = prowlers[key]
		var living := pack.living()
		if living.is_empty():
			_drop(key)
		elif not pack.alert and not _seen(living):
			_drop(key)         # calm again (the squad got away, or the dark is over) and nobody sees them go
		elif home and pack.alert:
			# Everybody standing is back in the safe hills (the Overseer's note on version 73: a chase could follow
			# a player about 20 tiles in towards the cave): the pack gives up, goes back where it came from and slips
			# away unseen; only a blow wakes it again.
			pack.alert = false
			pack.plan["left"] = true
	if not dark or foes == null or not foes.on:
		howl_left = -1.0
	elif howl_left >= 0.0:
		howl_left -= delta
		if howl_left < 0.0:
			_come(howl_for)


## Is the night attacking somebody now: a pack is out or has howled, or a flock of bats is about?
func attacked() -> bool:
	return not prowlers.is_empty() or howl_left >= 0.0 or bats.pack != null


## A pack picks up player p's scent and howls. false if there is nowhere it could come from.
func howl(p) -> bool:
	var at := spot_for(p)
	if at == Vector2.INF:
		return false
	howl_for = p
	howl_at = at
	howl_left = HOWL_AHEAD
	_say(HOWL_WORD)
	if game != null:
		Sounds.say(game, "hound_howl", 1.0, -8.0)      # (far off)
	return true


## Who a prowling pack would come after now: the player standing farthest out on the open land, past the safe
## hills, outside the Scrapyard's walls, while no boss is being fought. null for nobody.
func hunted():
	if map == null:
		return null
	var crown = game.crown if game != null and "crown" in game else null
	if crown != null and crown.fighting():
		return null
	var mouth := Vector2(map.mouth) * TILE
	var best = null
	var best_d := (FoePlan.SAFE + BEYOND) * TILE
	for p in players:
		if not is_instance_valid(p) or p.is_down:
			continue
		if foes.yard.size.x > 0.0 and foes.yard.has_point(p.global_position):
			continue
		var on := Nav.tile_of(p.global_position)
		if map.own_map(on.x, on.y) != null:
			continue                         # (another biome has nights of its own: the moor's hounds and bats stay on the moor)
		if game != null and "beacons" in game and game.beacons != null and game.beacons.guards(p.global_position):
			continue                         # (by a keepers' beacon that burns: beacons.gd)
		var d: float = p.global_position.distance_to(mouth)
		if d >= best_d:
			best = p
			best_d = d
	return best


## Is everybody still standing in the safe hills round the cave (FoePlan.SAFE of its mouth)? (false with nobody up)
func all_home() -> bool:
	if map == null:
		return false
	var mouth := Vector2(map.mouth) * TILE
	var any := false
	for p in players:
		if not is_instance_valid(p) or p.is_down:
			continue
		any = true
		if p.global_position.distance_to(mouth) >= FoePlan.SAFE * TILE:
			return false
	return any


## The pack comes, from out of sight but not far round. false if the land has no such place near the player now (or
## the player has gone somewhere they may not be followed).
func _come(p) -> bool:
	if p == null or not is_instance_valid(p) or hunted() == null:
		return false
	var at := spot_for(p)
	if at == Vector2.INF and howl_at != Vector2.INF and _unseen(howl_at):
		at = howl_at       # (the squad moved: the place found at the howl still does, out of sight)
	if at == Vector2.INF:
		return false
	var pack := Pack.new()
	var key := _key
	_key -= 1
	pack.id = key
	pack.plan = {"what": "hounds", "members": [], "home": at / TILE, "r": 3.0, "prowl": true}
	pack.nav = foes.nav
	pack.home = p.global_position          # (they hunt round where the player was: get far enough off and they give up)
	pack.reach = 200.0
	foes.packs[key] = pack
	prowlers[key] = pack
	for k in pack_size(at):
		var e = Make.make("hound", false)
		if e == null:
			continue
		e.set_meta("prowler", true)
		e.pack = pack
		e.nav = foes.nav
		var stand: Vector2 = foes._apart(at, pack)
		e.home = stand
		e.position = stand
		e.facing = (p.global_position - stand).normalized()
		foes.world.add_child(e)
		pack.members.append(e)
		e.died.connect(_died)
	pack.wake()
	prowls += 1
	return true


## How many come, for a pack that comes from `at`.
func pack_size(at: Vector2) -> int:
	return maxi(int(PROWL_OUT) if at.distance_to(Vector2(map.mouth) * TILE) > OUT * TILE else int(PROWL_PACK), 1)


## Where a pack after player p comes from: free ground PROWL_FAR off, out of everybody's sight, a short walk from p,
## outside the safe hills and the Scrapyard's walls. INF if there is none.
func spot_for(p) -> Vector2:
	var nav = foes.nav
	var mouth := Vector2(map.mouth) * TILE
	var turn := float(prowls) * 2.4 + float(Sim.tick % 16) * TAU / 16.0
	for far in PROWL_FAR:
		for s in AROUND:
			var spot: Vector2 = p.global_position + Vector2.from_angle(turn + TAU * float(s) / float(AROUND)) * float(far)
			if not nav.is_free(Nav.tile_of(spot)):
				continue
			if spot.distance_to(mouth) < FoePlan.SAFE * TILE:
				continue
			if foes.yard.size.x > 0.0 and foes.yard.has_point(spot):
				continue
			if not _unseen(spot):
				continue
			var n: int = nav.steps(spot, p.global_position)
			if n < 0 or n > PROWL_STEPS:
				continue
			return Nav.middle_of(Nav.tile_of(spot))
	return Vector2.INF


## Is a place out of everybody's sight (PROWL_UNSEEN from all of them)?
func _unseen(spot: Vector2) -> bool:
	for q in players:
		if is_instance_valid(q) and q.global_position.distance_to(spot) < PROWL_UNSEEN:
			return false
	return true


func _died(e) -> void:
	if game != null and game.loot != null:
		game.loot.foe_died(e)
	if foes != null:
		foes.credit(e)


func _seen(living: Array) -> bool:
	for p in players:
		if not is_instance_valid(p):
			continue
		for e in living:
			if p.global_position.distance_to(e.global_position) < PROWL_GONE:
				return true
	return false


func _drop(key: int) -> void:
	var pack: Pack = prowlers[key]
	for e in pack.members:
		if is_instance_valid(e):
			e.queue_free()
	pack.members.clear()
	prowlers.erase(key)
	foes.packs.erase(key)
