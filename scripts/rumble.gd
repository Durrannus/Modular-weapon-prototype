extends Node
## The controller's rumble (version 181; Darren, 1 January 2027: "Yes" to "Controller rumble: there isn't any, and you play
## on a Deck"). THE ONLY CALLER of Input.start_joy_vibration: everything else says what happened, in one line.
##
##   Rumble.feel(self, "ready")                 something of this player's own
##   Rumble.blow(self, finisher)                their swing has landed (light for a sword, most for a hammer)
##   Rumble.hurt(self, amount, from, by)        they were hit, this hard
##   Rumble.near(global_position, "keg")        something big, felt by whoever is near, less with distance
##   Rumble.still(self)                         stop at once
##
## Felt only by who holds that controller, on that controller, and only while it is the last thing they touched. Online
## both computers play both players; each feels only its own. One a tick: the strongest asked for wins, nothing adds up,
## and no weaker or equal one cuts in until it has ended and REST is over, so quick blows never become a buzz. It stops
## at once when the game is paused, a screen is open, they fall, the land is left, the window is not in front, or the
## game closes.
##
## It is only felt: no rule asks it anything, it throws no dice and nothing of it is in net_state(). Strengths and lengths
## are Claude's guesses (nobody here can feel them): the lab's Rumble page plays each one and changes it.
## README, "Controller rumble".

const Net := preload("res://scripts/net/net.gd")

## "weak": the light, buzzing motor, "strong": the heavy, slow one (0 to 1), "secs": how long, "reach": how far off a big
## thing is felt (world units; whole within a third of it), "share" and the rest: the lab's.
static var BOOK := {
	"tool": {"name": "A tool bites", "group": "You", "weak": 0.25, "strong": 0.12, "secs": 0.05, "share": 1.0},
	"hit": {"name": "A blow, arrow or bolt lands", "group": "You", "weak": 0.3, "strong": 0.2, "secs": 0.07, "share": 1.0},
	"ready": {"name": "A full draw or charge is ready", "group": "You", "weak": 0.5, "strong": 0.0, "secs": 0.05, "share": 1.0},
	"heavy": {"name": "A heavy blow or a finisher lands", "group": "You", "weak": 0.4, "strong": 0.45, "secs": 0.11, "share": 1.0},
	"rune": {"name": "A rune lands", "group": "You", "weak": 0.45, "strong": 0.5, "secs": 0.12, "share": 1.0},
	"hammer": {"name": "A hammer lands", "group": "You", "weak": 0.45, "strong": 0.6, "secs": 0.13, "share": 1.0},
	"slam": {"name": "A hammer's finisher lands", "group": "You", "weak": 0.6, "strong": 0.8, "secs": 0.18, "share": 1.0},
	"break": {"name": "A guard breaks, or a stun", "group": "You", "weak": 0.75, "strong": 0.7, "secs": 0.2, "share": 1.0},
	"hurt": {"name": "You are hit, at the hardest", "group": "You", "weak": 0.7, "strong": 0.9, "secs": 0.25, "share": 1.0},
	"keg": {"name": "A keg blows", "group": "Big things near you", "weak": 1.0, "strong": 1.0, "secs": 0.3, "share": 1.0, "reach": 560.0},
	"crown": {"name": "Rattlecrown's slam", "group": "Big things near you", "weak": 0.6, "strong": 0.85, "secs": 0.22, "share": 1.0, "reach": 620.0},
	"wyrm": {"name": "The Wyrm breaks through", "group": "Big things near you", "weak": 0.9, "strong": 1.0, "secs": 0.3, "share": 1.0, "reach": 700.0},
	"guardian": {"name": "The forge guardian's slam", "group": "Big things near you", "weak": 0.65, "strong": 0.9, "secs": 0.24, "share": 1.0, "reach": 620.0},
}

const REST := 0.05                 # seconds between one rumble and the next that is no stronger
const LEAST := 0.06                # fainter than this is not asked for: a motor would not turn
const LONGEST := 0.5               # whatever the lab says: never a buzz
const HURT_MOST := 0.25            # a hit that takes this share of your health is felt whole
const HURT_LEAST := 0.35           # and the smallest this much of it

static var STRENGTH := 1.0         # Settings, Game, "Controller rumble": 0 = none
static var told = null             # an Array here (the checks) is handed each call: [tick, device, what, weak, strong, secs]
static var front = null            # a check says here whether the window is in front (null: the window itself is asked)
static var gaming_mode := OS.get_environment("SteamGamepadUI") == "1"      # a Steam Deck's own full screen (not its desktop)
static var _node: Node = null
static var _set_once := false

var _asked := {}                   # device -> the strongest asked for since the last frame
var _on := {}                      # device -> what it is doing: {until, much, who}
var _behind := false               # the window is not in front
var _last_pad := -1                # the controller touched last, by anyone (the lab's Play)


# --- What the game says ---------------------------------------------------------------------------------------------

static func feel(p, what: String, scale := 1.0) -> void:
	if STRENGTH <= 0.0 or not is_instance_valid(p) or not p.is_inside_tree():
		return
	var device := pad_of(p)
	if device >= 0:
		_here()._ask(device, what, scale, p)


## A swing of theirs has landed (once, however many it struck).
static func blow(p, finisher: bool) -> void:
	var hammer: bool = p._is_hammer()
	feel(p, ("slam" if finisher else "hammer") if hammer else ("heavy" if finisher else "hit"), clampf(p._heft(), 0.7, 1.3))


## Hit for `amount`. What comes from nowhere and nobody is no blow (cold water, a fall's price): not felt.
static func hurt(p, amount: float, from: Vector2, by) -> void:
	if amount > 0.0 and (from != Vector2.INF or by != null):
		feel(p, "hurt", lerpf(HURT_LEAST, 1.0, clampf(amount / maxf(float(p.max_hp) * HURT_MOST, 0.001), 0.0, 1.0)))


static func near(at: Vector2, what: String, scale := 1.0) -> void:
	if STRENGTH <= 0.0:
		return
	var reach := float(BOOK[what]["reach"])
	for p in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("player"):
		if is_instance_valid(p) and p.get("input") != null:
			feel(p, what, scale * clampf((reach - p.global_position.distance_to(at)) / (reach * 2.0 / 3.0), 0.0, 1.0))


static func still(p) -> void:
	if is_instance_valid(_node) and is_instance_valid(p):
		_node._hush(p)


## The controller this player holds at this computer and touched last; -1: none (keys and mouse, a partner online, a
## player some check drives).
static func pad_of(p) -> int:
	var input = p.get("input")
	if input == null:
		return -1      # (no player: the rival's rune, say)
	if Net.online():
		if int(p.index) != Net.me():
			return -1
		input = Net.session.local      # (theirs in the game is what came back over the line: it knows no controller)
	if input == null or not input.kind in ["any", "pad"]:
		return -1
	if input.kind == "pad":
		return int(input.device)
	return int(input.pad_seen) if input.using_pad else -1


# --- The setting and the lab -----------------------------------------------------------------------------------------

## From Settings. Changed there with a controller in hand, it gives a taste of itself.
static func set_strength(v: float) -> void:
	var changed := _set_once and not is_equal_approx(v, STRENGTH)
	STRENGTH = clampf(v, 0.0, 1.0)
	_set_once = true
	var n := _here()
	if STRENGTH <= 0.0:
		n._stop_all()
	elif changed and n._last_pad >= 0:
		n._ask(n._last_pad, "heavy", 1.0, null)


## The lab's Play: on the controller touched last, or the first there is. Says what it did.
static func try_out(what: String) -> String:
	var n := _here()
	var pads := Input.get_connected_joypads()
	var device: int = n._last_pad if n._last_pad >= 0 else (int(pads[0]) if not pads.is_empty() else -1)
	if device < 0:
		return "No controller is connected."
	if STRENGTH <= 0.0:
		return "Controller rumble is off in Settings."
	if n._behind:
		return "The game's window isn't in front, so nothing is felt."
	n._on.erase(device)
	n._ask(device, what, 1.0, null)
	var can := "" if Input.has_joy_vibration(device) else " (it says it cannot rumble)"
	return "%s: controller %d%s." % [BOOK[what]["name"], device + 1, can]


# --- The one that keeps time ------------------------------------------------------------------------------------------

static func _here() -> Node:
	if not is_instance_valid(_node):
		_node = new()
		_node.name = "Rumble"
		_node.process_mode = Node.PROCESS_MODE_ALWAYS
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_node)
	return _node


## Ticks go on while the game is paused, and a check run faster than life still keeps time.
static func _clock() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)


func _ask(device: int, what: String, scale: float, who) -> void:
	var row: Dictionary = BOOK[what]
	var k := scale * float(row["share"]) * STRENGTH
	var weak := clampf(float(row["weak"]) * k, 0.0, 1.0)
	var strong := clampf(float(row["strong"]) * k, 0.0, 1.0)
	var much := strong + weak * 0.5        # (the heavy motor is felt about twice as much)
	if maxf(weak, strong) < LEAST or much <= float(_asked.get(device, {"much": 0.0})["much"]):
		return
	_asked[device] = {"what": what, "weak": weak, "strong": strong, "much": much, "who": who,
		"secs": minf(float(row["secs"]) * (1.0 if what != "hurt" else lerpf(0.5, 1.0, scale)), LONGEST)}


## Once a frame, right after the game's ticks: what must stop stops, then the strongest asked for starts.
func _process(_delta: float) -> void:
	var now := _clock()
	for device in _on.keys():
		var r: Dictionary = _on[device]
		if now >= float(r["until"]) + REST - 0.001:
			_on.erase(device)
		elif not _may(device, r["who"]):
			_stop(device)
	for device in _asked:
		var a: Dictionary = _asked[device]
		if not _may(device, a["who"]) or (_on.has(device) and float(a["much"]) <= float(_on[device]["much"]) + 0.001):
			continue
		_on[device] = {"until": now + float(a["secs"]), "much": a["much"], "who": a["who"]}
		Input.start_joy_vibration(device, float(a["weak"]), float(a["strong"]), float(a["secs"]))
		if told != null:
			told.append([Engine.get_physics_frames(), device, a["what"], a["weak"], a["strong"], a["secs"]])
	_asked.clear()


## May this controller rumble now, for `who` (null: the lab's Play, or the setting's taste)?
func _may(device: int, who) -> bool:
	if _behind:
		return false
	if who == null:
		return true
	if not is_instance_valid(who) or not who.is_inside_tree() or who.is_queued_for_deletion() or who.is_down or pad_of(who) != device:
		return false
	# (At home with two, one's open chest leaves the other fighting: then only their own `menu` counts.)
	if get_tree().paused or (not Net.online() and who.input.menu):
		return false
	return not Net.screen_up(get_tree()) or (not Net.online() and get_tree().get_nodes_in_group("player").size() > 1)


func _hush(p) -> void:
	for device in _on.keys():
		if is_same(_on[device]["who"], p):
			_stop(device)
	for device in _asked.keys():
		if is_same(_asked[device]["who"], p):
			_asked.erase(device)


func _stop(device: int) -> void:
	_on.erase(device)
	Input.stop_joy_vibration(device)


func _stop_all() -> void:
	_asked.clear()
	for device in _on.keys():
		_stop(device)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		_last_pad = event.device
		if _behind:
			_behind = not _in_front()
	elif event is InputEventKey or event is InputEventMouseButton:
		_behind = false      # (only the window in front is given keys and clicks)


## Is the game in front after all? Asked when a controller is pressed after the window was said to be behind, in case the word
## that it is back never comes: then nothing would be felt for the rest of the evening. What Godot says of the window can hang on
## that same word (on Linux it does), so in a Steam Deck's Gaming Mode the press itself is enough: with Steam's own menus up,
## they have the buttons and the game none.
func _in_front() -> bool:
	if front != null:
		return bool(front) or gaming_mode
	return gaming_mode or DisplayServer.window_is_focused()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_behind = true
			_stop_all()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_behind = false
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE, NOTIFICATION_CRASH:
			_stop_all()
