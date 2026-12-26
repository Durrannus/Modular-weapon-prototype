extends RefCounted
## Where the rest of the game asks "are we playing online, and which player am I?"
## The session itself is scripts/net/session.gd; this only points at it.

static var session: Node = null
static var doing := -1             # the player whose press is being acted on right now (-1: nobody's), for who a line is meant for


## True while an online game is being played.
static func online() -> bool:
	return is_instance_valid(session) and session.playing


## Which player this computer controls (0 = the host). Always 0 offline.
static func me() -> int:
	return session.my_index if online() else 0


## Does player i sit at another computer? Then a screen of theirs opens there, not here. (At home nobody does.)
static func away(i: int) -> bool:
	return online() and i != session.my_index


## A screen over the game stops it (`on`) or lets it go on. Online nobody's game may stop, or both would: the screen is
## then only drawn over it, and the player whose screen it is stands still (session.gd `menu_open`).
static func pause(tree: SceneTree, on: bool) -> void:
	if not online():
		tree.paused = on


## Is a screen up over the game on this computer, so that no other may open and the game takes no presses? Offline that
## is the stopped game, or a screen the game goes on behind (an open chest: version 166), which the game itself knows of.
## (Online the session stops the tree itself while it waits for the other player: not a screen.)
static func screen_up(tree: SceneTree) -> bool:
	if online():
		return session.menu_open()
	return tree.paused or tree.get_nodes_in_group("game").any(func(g): return g.has_method("screen_open") and g.screen_open())


## Sends something this player did in a menu (changed their sword, closed the
## forge) to both computers, to happen on the same tick. Does nothing offline.
static func command(cmd: Array) -> void:
	if online():
		session.command(cmd)


# --- The choices made on a screen (version 154) ------------------------------------------------
#
# A screen (the inventory, a crafting station, Pip's shop...) is open only on the computer of the player whose screen it
# is. What is PRESSED on it happens on both computers, on the same tick, by the same function. So a screen never changes
# the game itself: it asks, and shows the answer when it comes.
#
#     Net.act(stations, "make", who, [key], func(why): _made(key, str(why)))
#
# runs `stations.make(who, key)` and then the function with what it gave back. At home both happen at once, exactly as if
# the screen had called it. Online the ask goes to both computers (`session.gd`), each runs it on the tick it falls on,
# and only the one who asked is told the answer, a few ticks later.
#
# What a system needs for it: `const NET_NAME := "stations"`, `const NET_ACTS := ["make"]` (nothing else of it can be
# asked for), a line in highlands.gd `net_system`, and functions whose FIRST argument is the player (the receiving side
# puts the asking player there itself, so nobody can act for somebody else) and whose others are plain values: numbers,
# words, lists, dictionaries. They must work the same on both computers: nothing in them may read a screen, the mouse
# or the camera. A function that needs to know what the screen showed gets it as an argument.

static var theirs := false          # what is happening right now was pressed by the OTHER player: no click and no line of it here
static var _asked: Array = []       # what to do with each answer still to come, in the order they were asked
static var _held: Array = []        # presses made on a screen while it waits: [the screen, the event]


static func act(system: Object, method: String, i: int, args: Array = [], then := Callable()) -> void:
	if not online():
		var got = system.callv(method, [i] + args)
		if then.is_valid():
			then.call(got)
		return
	_asked.append(then)
	session.command(["act", str(_constant(system, "NET_NAME", "")), method, args])


## Both computers, on the tick it falls on (highlands.gd `net_command`): player i asked `system` for this.
static func acted(system: Object, i: int, method: String, args: Array) -> void:
	var got = null
	if system != null and method in _constant(system, "NET_ACTS", []) and system.get_method_argument_count(method) == args.size() + 1:
		theirs = i != me()
		got = system.callv(method, [i] + args)
		theirs = false
	else:
		push_warning("Online: player %d asked for %s, which is not something a screen can ask for" % [i + 1, method])
	if i != me() or _asked.is_empty():
		return
	var then: Callable = _asked.pop_front()
	if then.is_valid():
		then.call(got)
	# What was pressed on the screen while it waited, in its order (until one of them asks for something again).
	while _asked.is_empty() and not _held.is_empty():
		var h: Array = _held.pop_front()
		if is_instance_valid(h[0]):
			h[0]._input(h[1])


## A screen asks this first for each press it gets: while an answer is still to come the press is kept for after it, so a
## quick hand never acts on a screen that is about to change. (At home nothing is ever waited for.)
static func hold(screen: Object, event: InputEvent) -> bool:
	if not online() or _asked.is_empty():
		return false
	if not event is InputEventMouseMotion and _held.size() < 30:
		_held.append([screen, event])
	return true


## A new game: nothing is waited for (session.gd).
static func forget() -> void:
	_asked = []
	_held = []
	theirs = false


static func _constant(system: Object, name: String, otherwise):
	var script: Script = system.get_script()
	while script != null:
		if script.get_script_constant_map().has(name):
			return script.get_script_constant_map()[name]
		script = script.get_base_script()
	return otherwise
