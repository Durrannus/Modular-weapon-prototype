extends Node2D
## Getting a knocked-out friend back up (co-op only). From the Game Bible ("Death and revives", Darren, 11 November:
## revives are in the full game; the times are its suggestions): with a friend on their feet, a player at zero health
## lies where they fell. A friend beside them HOLDS USE for UP_TIME and they are up on UP_HEALTH of their health; the
## Mender's Helping Hand does it in half the time, and nothing else.
##
## Nobody lies there for good: after LIE_TIME, or when they hold Use themselves, or when everybody has fallen, they wake
## at the forge as they always did. Only then is what falling costs paid (half the Memory they carry, a tenth of their
## coins: levels.gd's fell()): whoever is got up in time has lost nothing.
##
## Alone there is none of this: you wake at the forge at once.
##
## Claude's: that being got up costs nothing; holding Use to give up; how near the friend must stand; that letting go,
## dodging or striking starts it over; that blows do not stop it (it is a risk to take, not a wall).
##
## The rules run on the game's tick; the ring and the words are looks.

const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const PartnerPlates := preload("res://scripts/ui/partner_plates.gd")
const UNIT := Art.PIXEL
const CREAM := Color("#ece4c8")
const DARK := Color(0.06, 0.04, 0.09, 0.6)

static var UP_TIME := 3.0        # Use held this long gets a friend up (the Bible's suggestion) ...
static var UP_HEALTH := 0.3      # ... on this share of their health
static var HAND := 0.5           # Helping Hand: this much of the time
static var LIE_TIME := 20.0      # nobody came: they wake at the forge
static var GIVE_UP := 1.0        # they hold Use this long themselves: at once
static var REACH := 60.0         # how near the friend must stand (a tile is 32)

var game
var players: Array = []
var left: Array = []             # per player: seconds they still lie there (0: not down)
var up: Array = []               # how far a friend has got them, 0 to 1
var by: Array = []               # and who: a player's number, or -1
var giving: Array = []           # how long they have held Use themselves
var let_go: Array = []           # they had Use down as they fell: not until they have let go of it
var over := false                # the last one standing has just fallen: everybody wakes at the forge


func setup() -> void:
	z_index = 60
	material = Art.unshaded()
	for p in players:
		left.append(0.0)
		up.append(0.0)
		by.append(-1)
		giving.append(0.0)
		let_go.append(false)
		p.lies = lies


## Player p has no health left: do they lie there (somebody could come), or wake at the forge? (player.gd's _fall().)
func lies(p) -> bool:
	for q in players:
		if q != p and is_instance_valid(q) and not q.is_down:
			return true
	over = players.size() > 1
	return false


## They lie there now (highlands.gd's _on_player_down()).
func fell(i: int) -> void:
	left[i] = LIE_TIME
	up[i] = 0.0
	by[i] = -1
	giving[i] = 0.0
	let_go[i] = false


## Is player p's Use button down? (On a controller A uses too, while it is not only the dodge.)
static func holds_use(p) -> bool:
	return p.input != null and (p.input.interact_held or (p.input.using_pad and p.use_on_dodge and p.input.dash_held))


## The friend player i would get up from where they stand, or -1: the nearest who lies in reach.
func near(i: int) -> int:
	var p = players[i]
	var best := -1
	var best_d := REACH
	if not is_instance_valid(p) or p.is_down or str(p.carried) != "":
		return -1
	for k in players.size():
		if k == i or not is_instance_valid(players[k]) or not players[k].is_down or float(left[k]) <= 0.0:
			continue
		var d: float = players[k].global_position.distance_to(p.global_position)
		if d < best_d:
			best = k
			best_d = d
	return best


## How long player i needs.
func time_of(i: int) -> float:
	return UP_TIME * (HAND if game.levels != null and game.levels.has(i, "helping_hand") else 1.0)


func tick(delta: float) -> void:
	for k in players.size():
		var p = players[k]
		if not is_instance_valid(p) or not p.is_down:
			left[k] = 0.0
			continue
		if float(left[k]) <= 0.0:
			continue
		if over:
			_home(k)
			continue
		_lifted(k, delta)
		if not p.is_down:
			continue
		if not holds_use(p):
			let_go[k] = true
			giving[k] = 0.0
		elif let_go[k]:
			giving[k] = float(giving[k]) + delta
		if int(by[k]) < 0:           # (nobody runs out of time in a friend's hands)
			left[k] = float(left[k]) - delta
		if float(left[k]) <= 0.0 or float(giving[k]) >= GIVE_UP:
			_home(k)
	over = false


## Whoever is getting player k up, and how far they have come.
func _lifted(k: int, delta: float) -> void:
	var who := -1
	for i in players.size():
		var h = players[i]
		if i == k or not is_instance_valid(h) or near(i) != k or not holds_use(h) or h.dodge_timer > 0.0 or int(h.current_step) >= 0 or game.is_forging(i):
			continue
		if who < 0 or time_of(i) < time_of(who):
			who = i
	if who != int(by[k]):
		up[k] = 0.0
		by[k] = who
	if who < 0:
		return
	up[k] = float(up[k]) + delta / maxf(time_of(who), 0.05)
	if float(up[k]) < 1.0:
		return
	left[k] = 0.0
	players[k].get_up(Vector2.INF, UP_HEALTH)
	players[k]._word_up("BACK UP", CREAM)
	Sfx.play(game, "pickup", -6.0, 0.9)


## Player k wakes at the forge, and pays for it.
func _home(k: int) -> void:
	var p = players[k]
	left[k] = 0.0
	p.is_down = false
	p.fell_at = p.global_position
	p.wake()
	game.woke(p)


## What the prompt says to player i, who stands by a friend who lies there.
func words(i: int) -> String:
	var k := near(i)
	return "Hold: get %s up" % PartnerPlates.name_of(players[k], k) if k >= 0 else ""


## What it says to player k, who lies there.
func own_words(k: int) -> String:
	if int(by[k]) >= 0:
		return "%s is getting you up" % PartnerPlates.name_of(players[int(by[k])], int(by[k]))
	return "Hold: wake at the forge (%d)" % ceili(float(left[k]))


func _process(_delta: float) -> void:
	visible = left.any(func(t): return float(t) > 0.0)
	if visible:
		queue_redraw()


## A ring over whoever lies there: the time they have left runs out of it, thin; a friend's help fills it.
func _draw() -> void:
	for k in players.size():
		var p = players[k]
		if not is_instance_valid(p) or not p.is_down or float(left[k]) <= 0.0:
			continue
		var at: Vector2 = p.global_position + Vector2(0, -34)
		var r := 11.0
		draw_circle(at, r + 3.0, DARK)
		draw_arc(at, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(float(left[k]) / LIE_TIME, 0.0, 1.0), 40, Color(CREAM, 0.45), 1.5, true)
		if float(up[k]) > 0.0:
			draw_arc(at, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(float(up[k]), 0.0, 1.0), 40, CREAM, 4.0, true)
		elif float(giving[k]) > 0.0:
			draw_arc(at, r - 4.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(float(giving[k]) / GIVE_UP, 0.0, 1.0), 40, Color(CREAM, 0.8), 3.0, true)


## What two computers must agree on.
func net_state() -> Array:
	return [left.map(func(t): return snappedf(t, 0.01)), up.map(func(t): return snappedf(t, 0.01)), by.duplicate(), giving.map(func(t): return snappedf(t, 0.01))]
