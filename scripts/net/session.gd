extends Node
## Online play for two players, one on each computer.
##
## HOW IT WORKS, IN SHORT
## Both computers run the whole game themselves. The only thing sent between them
## is what each player pressed. Every press is acted on a few ticks later (the
## "delay", usually 2 to 5 sixtieths of a second), on both computers, on the same
## tick. Both games start the same and get the same presses on the same ticks, so
## they stay identical: enemies, the boss, the forge, everything, without any of
## that needing network code of its own.
##
## If a computer hasn't yet received the other player's presses for the next
## tick, it waits (the game holds still for a moment). Every twenty ticks the two
## compare a checksum of the game; if they ever differ, a warning shows.
##
## WHAT THIS ASKS OF THE REST OF THE GAME
## - Anything that decides what happens runs in _physics_process, never _process.
## - Random numbers that matter come from scripts/sim.gd, never plain randf().
## - Nothing reads Input for gameplay: players only read their PlayerInput.
## - A choice made in a menu (a sword change, closing the forge) is sent with
##   Net.command() and applied on a tick, in the game's net_command().
## - Nothing but this script pauses the tree while online.

signal lobby_changed               # something the "Play online" screen shows has changed
signal start_game(mode: String)    # both computers: make the game now, then call attach()
signal ended(reason: String)       # the session is over; reason is shown on the title screen
signal dropped(reason: String)     # a game in the Highlands stopped by itself (a friend who left, a lost line, two games that
                                   # were no longer the same): back to the "Play online" screen, where it can go on (version 155)
signal sampling                    # just before this computer's controls are read (tests drive bots from here)

const PlayerInput := preload("res://scripts/player_input.gd")
const Net := preload("res://scripts/net/net.gd")
const Sim := preload("res://scripts/sim.gd")
const PortOpener := preload("res://scripts/net/port_opener.gd")
const JoinCode := preload("res://scripts/net/join_code.gd")
const Art := preload("res://scripts/art.gd")
const Look := preload("res://scripts/look.gd")
const Save := preload("res://scripts/save.gd")

const PROTOCOL := 3                # change when the messages below change
const PORT := 24565
const INPUT_BYTES := 15            # one player's controls for one tick
const HASH_EVERY := 20             # ticks between checksums
const MIN_DELAY := 2
const MAX_DELAY := 12
const WAIT_NOTICE := 0.7           # seconds of waiting before "Waiting for your friend" shows
const WAIT_GIVE_UP := 20.0
const FIRST_GIVE_UP := 120.0       # and until the friend's world is up too (`_real_from`): a slower computer takes longer to lay one out
const JOIN_GIVE_UP := 6.0          # how long each of a friend's addresses is tried for
const KNOCK_MS := 400              # while letting a friend in, how often this computer knocks at their door
const EASE_MS := 1000              # how often the delay is looked at while playing (see _ease)
const EASE_DOWN := 15              # so many roomy looks in a row before it is made shorter again
const ROOM_LOW := 1                # ticks to spare, both computers together: with fewer the delay grows
const ROOM_HIGH := 6               # and with this many or more, for a while, it shrinks
const HOLD_APART := 12             # a computer that runs ahead lets a tick go by at most this often
const RESEND_MS := 12              # while waiting, ask again this often
const FULL := "That game already has two players."
const FULL_MS := 2000              # joining a game that still has somebody in it: how long until it is asked again
const APART_MS := 3000             # how long two games that are no longer the same go on in the Highlands, so that the line can be read
const APART_LEAVE := "Out of sync: your two games no longer match. Leave and start again."
const APART_WORDS := "Your two games were no longer the same, so the game stopped. It goes on from the last save, a minute ago at most."
const APART_NOW := "Your two games no longer match. Going back to the last save..."
## Through Steam (steam_link.gd, 28 December 2026): Steam's relay takes longer to set up than a straight line.
const STEAM_GIVE_UP := 20.0
const STEAM_FAILED := "Steam could not reach your friend's game. They may have stopped hosting: try again, or use the code."
const STEAM_FULL := "Your friend's game still has two players in it. Try again in a moment."
const LET_GO_MS := 300             # through Steam: how long a last word (goodbye, "the game is full") is given before the line is cut

var port := PORT
var use_router := true             # ask the router to open the port when hosting
var peer: MultiplayerPeer = null   # an ENetMultiplayerPeer, or through Steam a SteamMultiplayerPeer (steam_way)
var steam_way := false             # the connection goes through Steam (use_steam)
var by_steam := false              # the "Play online" screen: the player picked Steam over the code
var hosting := false
var my_index := 0                  # which player this computer is: the host is 0
var other_id := 0                  # the other computer's id on the connection (0 = nobody)
var linked := false                # connected, and both copies of the game match
var playing := false               # a game is running
var status := ""                   # one line for the "Play online" screen
var error := ""                    # the last thing that went wrong, for the same screen
var notice := ""                   # and why the last game in the Highlands stopped, until the next one begins
var ping_ms := -1.0
var opener: PortOpener = null

var game: Node = null
var local: PlayerInput             # this computer's controls
var mode := ""
var character := {}                # the character this computer's player brings to the Highlands (a save, character_*.json)
var mine := {}                     # the same as it was picked, untouched: what an online game is saved under here (online_save.gd)
var world := {}                    # hosting: the world they picked to play in (its save)
var played := false                # a game in the Highlands was played on this connection: the screen offers to go on with it
var their_character := {}          # and the other player's, once they have said who they are
var payload := {}                  # what the game starts with, the same on both computers: {"world", "characters"} for the Highlands
var delay := 3                     # ticks between pressing and acting
var tick := 0                      # the next tick to run
var desynced := false
var waits := 0                     # how many frames this game has spent waiting for the other computer
var stop_apart := true             # tests: false lets two games that are no longer the same go on, to find out why
var test_drop := 0.0               # tests: lose this share of the packets on purpose
var test_lag := 0                  # tests: hold every packet back this many milliseconds (a far-away friend)
var _held: Array = []              # [[clock milliseconds to send at, what to send]]
var dump: FileAccess = null        # tests: every checksum and what went into it

var _build := ""
var _game_id := 0
var _inputs: Array = [{}, {}]      # per player: tick -> their controls for that tick
var _outbox := {}                  # my controls the other computer hasn't confirmed yet
var _newest := -1                  # the newest tick my controls are known for
var _got_upto := -1                # I have the other player's controls for every tick up to this
var _real_from := 0                # the first tick that needs the other player's own controls: once it has run, both worlds are up
var _peer_got_upto := -1           # and they have mine up to this
var _cmds: Array = []              # menu choices waiting to go out with the next tick
var _hashes := {}                  # tick -> my checksum
var _dumps := {}                   # tick -> what went into it (for the out-of-sync report)
var _their_hashes := {}
var _last_hash_tick := -1
var agreed := -1                   # the newest tick at which both games were found to be the same
var _apart_at := 0                 # when they were found not to be (clock milliseconds): the Highlands stop a moment later
var _wait_from := -1                # when the current wait began (clock milliseconds), -1 = not waiting
var _need_release := false
var _ping_at := 0                   # clock milliseconds of the next ping
var _rtts: Array = []
var _join_from := 0
var _again_at := 0                 # joining: the game over there is full; asked again then (clock milliseconds)
var tries: Array = []              # joining: the friend's addresses in the order they are tried: {"what", "at", "port", "said": "" waiting / "trying" / "no answer" / "answered"}
var _try := -1                     # which of them is being tried now
var rounds := 0                    # how many times the whole list has been gone through without an answer
var reached := ""                  # hosting: what is known of somebody at the door: "" nobody yet, "knock" somebody's first message came, "in" they got through once
var letting_in := {}               # hosting: the friend's code (as JoinCode reads it) whose door this computer knocks at
var _knock_at := 0
var _slack := 99                   # how many ticks of the other's controls lay ready, at the worst since the last look (-1: it had to wait)
var _slack_said := 99              # what that was at the last look: the other computer is told with every message
var _their_slack := 99             # and what the other computer said of my controls
var _roomy := 0
var _ease_at := 0
var _holds := 0                    # ticks to let go by, so that the computer that runs ahead stops leaning on the other
var _hold_wait := 0
var _left := false
var _resent_at := 0
var _polling := false               # inside multiplayer.poll(): the connection mustn't be closed under it
var _closing: Array = []            # connections to close as soon as the poll returns
var _late: Array = []               # through Steam: [clock milliseconds, what to do then] (`_later`)
var _overlay: CanvasLayer
var _note: Label
var _warn: Label


func _init() -> void:
	name = "NetSession"            # the same path on both computers, so their messages find each other
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -1000   # first thing every tick, before the game moves
	local = PlayerInput.make("any")


func _ready() -> void:
	_build = build_id()
	_make_overlay()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)


func _exit_tree() -> void:
	_polling = false
	_shut()
	if not _late.is_empty():
		# (The session is going, the goodbye still on its way: a timer of the tree's own holds the lines a moment,
		# and lets go of them after it. A line let go of is closed.)
		var keep := Timer.new()
		keep.set_meta("lines", _late.map(func(l): return l[1]))
		keep.process_mode = Node.PROCESS_MODE_ALWAYS
		keep.wait_time = LET_GO_MS / 1000.0
		keep.one_shot = true
		keep.autostart = true
		keep.timeout.connect(keep.queue_free)
		get_tree().root.add_child.call_deferred(keep)
		_late.clear()


# --- Hosting and joining --------------------------------------------------------

## Opens a game for a friend to join. False (with `error` set) if the port is taken.
func host() -> bool:
	_shut()
	error = ""
	peer = ENetMultiplayerPeer.new()
	# (Room for more than the one friend: a third who comes is told that the game is full instead of getting no answer,
	# and a friend whose line broke can come back at once, while the old line is still being given up.)
	if peer.create_server(port, 4) != OK:
		peer = null
		error = "Couldn't open port %d on this computer. Is another copy of the game already hosting?" % port
		lobby_changed.emit()
		return false
	hosting = true
	my_index = 0
	reached = ""
	_use_peer()
	if use_router:
		opener = PortOpener.new()
		opener.open(port)
	status = "Waiting for your friend to join."
	lobby_changed.emit()
	return true


## Connects to a friend who is hosting. `text` is the code their screen shows (scripts/net/join_code.gd), or an address
## typed as it is. A code holds several addresses: each is tried in turn, round and round, until one answers or this
## player gives up; so the friend can change something on their side (let this computer in, allow the game through
## Windows' firewall) and nobody has to press anything again here.
func join(text: String) -> bool:
	_shut()
	error = ""
	var got := JoinCode.read(text, port)
	if not got["ok"]:
		error = got["why"]
		lobby_changed.emit()
		return false
	tries = way_in(got, IP.get_local_addresses())
	hosting = false
	my_index = 1
	rounds = 0
	_try = -1
	if use_router:
		# (The way in is opened on this side too: this computer's own code then holds its internet address, and a
		# friend who has that code can knock back: see let_in.)
		opener = PortOpener.new()
		opener.open(port)
	if not _try_next():
		_shut()
		error = "That doesn't look like an address. It should look like 81.2.69.160"
		lobby_changed.emit()
		return false
	return true


## The friend's addresses, the likeliest first: the same house, the internet, a VPN, and the house address last if
## it is not in this one (somebody's network may still lead there).
static func way_in(got: Dictionary, locals: Array) -> Array:
	var out: Array = []
	var add := func(what: String, at: String):
		if at != "":
			out.append({"what": what, "at": at, "port": int(got["port"]), "said": ""})
	if str(got["plain"]) != "":
		add.call("That address", got["plain"])
		return out
	var home := str(got["home"])
	var near := JoinCode.same_house(home, locals)
	if near:
		add.call("Your home network", home)
	add.call("Over the internet", str(got["internet"]))
	# (A new-style address only helps if this computer has one of its own.)
	if str(JoinCode.mine(locals, "")["six"]) != "":
		add.call("Over the internet, the newer way", str(got["six"]))
	add.call("Over a VPN app", str(got["vpn"]))
	if not near:
		add.call("Your friend's home network", home)
	return out


## The next of the friend's addresses. False if not one of them could even be tried.
func _try_next() -> bool:
	for k in tries.size():
		_try += 1
		if _try >= tries.size():
			_try = 0
			rounds += 1
		var t: Dictionary = tries[_try]
		_drop_peer()
		var p := ENetMultiplayerPeer.new()
		# (From the usual port when it is free, so that a friend's knock at this computer's door finds this very
		# connection; another copy of the game here may have it already, or be the one this copy is looking for.)
		var here: bool = t["at"] in ["127.0.0.1", "localhost", "::1"] or t["at"] in IP.get_local_addresses()
		if here or p.create_client(t["at"], t["port"], 0, 0, 0, port) != OK:
			p = ENetMultiplayerPeer.new()
			if p.create_client(t["at"], t["port"]) != OK:
				t["said"] = "no answer"
				continue
		peer = p
		_again_at = 0
		other_id = 0
		t["said"] = "trying"
		_use_peer()
		_join_from = Time.get_ticks_msec()
		status = "Trying to reach your friend's computer..."
		lobby_changed.emit()
		return true
	return false


## Hosting: a friend who cannot get in has sent THEIR code. This computer knocks at every address in it until they
## are in. A home router and Windows' own firewall both let answers back in from wherever something was sent to, so a
## knock from this side opens the way for theirs. (No other computer is asked for help.) False with `error` set if the
## code cannot be read.
func let_in(text: String) -> bool:
	var got := JoinCode.read(text, port)
	if not got["ok"]:
		error = got["why"]
		lobby_changed.emit()
		return false
	error = ""
	letting_in = got
	_knock_at = 0
	lobby_changed.emit()
	return true


func _knock() -> void:
	var now := Time.get_ticks_msec()
	if letting_in.is_empty() or linked or not peer is ENetMultiplayerPeer or now < _knock_at:
		return
	_knock_at = now + KNOCK_MS
	for k in ["internet", "six", "vpn", "home", "plain"]:
		var at := str(letting_in[k])
		if at != "" and (k != "six" or str(JoinCode.mine(IP.get_local_addresses(), "")["six"]) != ""):
			# (One byte: the friend's copy throws it away unread. It is the sending that opens the door.)
			(peer as ENetMultiplayerPeer).host.socket_send(at, int(letting_in["port"]), PackedByteArray([0]))


func _use_peer() -> void:
	# The connection is read at the top of every game tick (see _physics_process),
	# so presses are never left waiting for the next drawn frame.
	get_tree().multiplayer_poll = false
	multiplayer.multiplayer_peer = peer


## Plays through Steam (steam_link.gd): `p` is a SteamMultiplayerPeer that already listens (`as_host`) or is on its way
## to a friend. From here on everything is as over the join code: the same handshake, the same version check, the same
## game. (No router, no code: Steam's relay finds the way.)
func use_steam(p: MultiplayerPeer, as_host: bool) -> void:
	_shut()
	error = ""
	peer = p
	steam_way = true
	hosting = as_host
	my_index = 0 if as_host else 1
	reached = ""
	other_id = 0
	if not as_host:
		tries = [{"what": "Through Steam", "at": "", "port": 0, "said": "trying"}]
		_try = 0
		rounds = 0
		_join_from = Time.get_ticks_msec()
	_use_peer()
	status = "Waiting for your friend to join." if as_host else "Reaching your friend through Steam..."
	lobby_changed.emit()


## What was sent goes now. (Steam sends at once by itself: steam_link.gd sets its peer so.)
func _flush() -> void:
	if peer is ENetMultiplayerPeer:
		(peer as ENetMultiplayerPeer).host.flush()


## Cuts the line to `id` once what was just said to it has gone (`later`: a refusal, which is said first).
func _let_go(id: int, later: bool) -> void:
	if peer is ENetMultiplayerPeer:
		var pp := (peer as ENetMultiplayerPeer).get_peer(id)
		if pp != null and later:
			pp.peer_disconnect_later()
		elif pp != null:
			pp.peer_disconnect()
		return
	var p := peer
	_later(func():
		if peer == p and p.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
			p.disconnect_peer(id))


## Does `then` after `LET_GO_MS` by the clock (not by a timer, which one long frame runs out at once): `_run_later`,
## every tick. (When the session itself goes first: `_exit_tree`.)
func _later(then: Callable) -> void:
	_late.append([Time.get_ticks_msec() + LET_GO_MS, then])


func _run_later() -> void:
	var now := Time.get_ticks_msec()
	while not _late.is_empty() and int(_late[0][0]) <= now:
		(_late.pop_front()[1] as Callable).call()


## Closes the connection (and the router's port) without ending the session.
func _shut() -> void:
	if opener != null:
		opener.close()
		opener = null
	_drop_peer()
	steam_way = false
	tries = []
	_try = -1
	_again_at = 0
	reached = ""
	letting_in = {}
	linked = false
	other_id = 0
	ping_ms = -1.0
	_rtts.clear()


func _drop_peer() -> void:
	if peer == null:
		return
	# Closing a connection while Godot is in the middle of reading from it
	# crashes, so if that is where we are, it waits until the read is done.
	_closing.append(peer)
	peer = null
	if not _polling:
		_close_waiting()


func _close_waiting() -> void:
	for old in _closing:
		if old is ENetMultiplayerPeer or not is_inside_tree():
			old.close()
		else:
			# (Through Steam a line cut at once loses what was just said on it: the goodbye. It is given a moment, and
			# is held until then by the lambda: a Callable of its method alone would not keep it.)
			var line: MultiplayerPeer = old
			_later(func(): line.close())
	_closing.clear()
	if peer == null and is_inside_tree():
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		get_tree().multiplayer_poll = true


## Stops hosting or joining, but keeps the session for another try.
func close() -> void:
	if peer != null and other_id != 0:
		_bye.rpc_id(other_id)
		_flush()
	_shut()
	status = ""
	error = ""
	lobby_changed.emit()


## The addresses a friend could type to reach this computer.
## {router: "asking" / "open" / "shared" / "failed" / "off", internet: "81.2.69.160" or "", local: ["192.168.1.20", ...]}
func addresses() -> Dictionary:
	var local_ones: Array = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			local_ones.append(a)
	var out := {"router": "off", "internet": "", "local": local_ones}
	if opener != null:
		out["router"] = opener.state
		if opener.state == "open":
			out["internet"] = opener.address
	return out


## The code a friend types to reach this computer ("" while there is no address to put in it: no network at all).
func code() -> String:
	var a := addresses()
	return JoinCode.make(JoinCode.mine(IP.get_local_addresses(), a["internet"]), port, PORT)


## How things stand, a line for each step on the way to playing together, for the "Play online" screen: [["ok" / "wait" /
## "bad" / "todo", words]]. The first that is not "ok" is where it is stuck, and its words say what to do.
func steps() -> Array:
	var out: Array = []
	if peer == null and _closing.is_empty():
		return out
	if hosting and steam_way:
		out.append(["ok", "Your Steam friends can see your game."])
		if linked:
			out.append(["ok", "Your friend is in, with the same version of the game."])
		elif reached == "in":
			out.append(["bad", "Somebody got through, but you are not playing together yet. See below."])
		else:
			out.append(["todo", "Nobody has joined yet. Your friend picks \"Join a Steam friend\" and then your name."])
		return out
	var a := addresses()
	var router := str(a["router"])
	if hosting:
		if (a["local"] as Array).is_empty():
			out.append(["bad", "This computer is not on a network. Check its Wi-Fi or cable."])
		else:
			out.append(["ok", "This computer is ready for a friend."])
		match router:
			"asking":
				out.append(["wait", "Asking your router to let a friend in..."])
			"open":
				out.append(["ok", "Your router lets a friend in."])
			"shared":
				out.append(["bad", "Your internet provider shares one address between homes: only the same house, or a friend whose code you have, can get in."])
			"failed":
				out.append(["bad", "Your router did not open the way in. The same house can join; for anybody else, ask for their code and pick \"Let my friend in\"."])
		if linked:
			out.append(["ok", "Your friend is in, with the same version of the game."])
		elif reached == "knock":
			out.append(["wait", "Somebody is at the door..."])
		elif reached == "in":
			out.append(["bad", "Somebody got through, but you are not playing together yet. See below."])
		elif not letting_in.is_empty():
			out.append(["wait", "Knocking at your friend's door to let them in. They only have to keep trying."])
		else:
			out.append(["todo", "Nobody has reached this computer yet. Send your friend the code."])
		return out
	for t in tries:
		match str(t["said"]):
			"trying":
				out.append(["wait", "%s: trying..." % t["what"]])
			"no answer":
				out.append(["bad", "%s: no answer." % t["what"]])
			"answered":
				out.append(["ok", "%s: your friend's computer answered." % t["what"]])
			"full":
				out.append(["wait", "Your friend's game still has two players in it. It asks again until there is room."])
			_:
				out.append(["todo", "%s: next." % t["what"]])
	if linked:
		out.append(["ok", "You both have the same version of the game."])
	return out


## Joining: has every address been tried without an answer? (The screen then says what usually helps.)
func stuck() -> bool:
	return not hosting and not linked and rounds > 0


# --- The handshake ----------------------------------------------------------------

## A fingerprint of everything that decides how the game plays: every script and
## the numbers that come with the art. Two computers can only play together if
## theirs match, or the two games would drift apart within seconds.
static func build_id() -> String:
	var files: Array = []
	_list("res://scripts", [".gd"], files)
	_list("res://art", [".json"], files)
	_list("res://parts", [".tres"], files)
	files.sort()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for path in files:
		ctx.update(("%s\n" % path).to_utf8_buffer())
		# Windows may save the same file with different line endings: ignore those.
		ctx.update(FileAccess.get_file_as_string(path).replace("\r", "").to_utf8_buffer())
	return ctx.finish().hex_encode().substr(0, 12)


static func _list(dir_path: String, endings: Array, into: Array) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		if not sub.begins_with("."):
			_list(dir_path + "/" + sub, endings, into)
	for f in dir.get_files():
		for ending in endings:
			if f.ends_with(ending):
				into.append(dir_path + "/" + f)


func _my_info() -> Dictionary:
	var v := Engine.get_version_info()
	return {"protocol": PROTOCOL, "engine": "%d.%d.%d %s" % [v["major"], v["minor"], v["patch"], v["status"]], "build": _build}


## Why these two copies can't play together ("" if they can).
func _mismatch(theirs: Dictionary) -> String:
	var mine := _my_info()
	if str(theirs.get("engine", "")) != str(mine["engine"]):
		return "You two have different kinds of copy, such as the Steam trial and the normal one (Godot %s and %s). You both need the same kind." % [str(theirs.get("engine", "?")), mine["engine"]]
	if int(theirs.get("protocol", -1)) != PROTOCOL or str(theirs.get("build", "")) != str(mine["build"]):
		return "Your two copies of the game are different. Look at the version number in the bottom-left corner: you both need the same one."
	return ""


func _on_peer_connected(_id: int) -> void:
	if hosting and not linked:
		reached = "in"
		status = "Someone is joining..."
		lobby_changed.emit()


## (The joining computer.) Connected: say which copy of the game this is.
func _on_connected() -> void:
	other_id = 1
	if _try >= 0 and _try < tries.size():
		tries[_try]["said"] = "answered"
	status = "Connected. Checking that your two copies of the game match..."
	_hello.rpc_id(1, _my_info())
	lobby_changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _hello(info: Dictionary) -> void:
	if not hosting:
		return
	var id := multiplayer.get_remote_sender_id()
	var why := FULL if linked else _mismatch(info)
	if why != "":
		_refuse.rpc_id(id, why)
		_let_go(id, true)
		if not linked:
			error = "Your friend tried to join, but: " + why
			status = "Waiting for your friend to join."
			lobby_changed.emit()
		return
	other_id = id
	linked = true
	error = ""
	_rtts.clear()
	ping_ms = -1.0
	_welcome.rpc_id(id)
	if not character.is_empty():
		_character.rpc_id(id, character)
	status = "Your friend has joined. Pick what to play."
	lobby_changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _welcome() -> void:
	if hosting or multiplayer.get_remote_sender_id() != 1:
		return
	linked = true
	status = "Connected. Waiting for your friend to start the game."
	if not character.is_empty():
		_character.rpc_id(1, character)
	lobby_changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _refuse(why: String) -> void:
	if hosting or multiplayer.get_remote_sender_id() != 1:
		return
	if why == FULL and steam_way:
		_fail(STEAM_FULL)
		return
	if why == FULL and _try >= 0 and _try < tries.size():
		# (Nearly always it is this very friend who is "still in it": their line broke or their game crashed, and the
		# host's computer has not given the old connection up yet. That takes twenty seconds at most. So: ask again.)
		tries[_try]["said"] = "full"
		_again_at = Time.get_ticks_msec() + FULL_MS
		status = "Trying to reach your friend's computer..."
		lobby_changed.emit()
		return
	_fail(why)


func _fail(why: String) -> void:
	_shut()
	status = ""
	error = why
	lobby_changed.emit()


## This address gave no answer: on to the next one.
func _on_failed() -> void:
	_again_at = 0
	other_id = 0
	if _try >= 0 and _try < tries.size():
		tries[_try]["said"] = "no answer"
	if steam_way:
		_fail(STEAM_FAILED)
		return
	if not _try_next():
		_fail("None of the addresses in that code can be used from this computer.")


func _on_server_gone() -> void:
	if _again_at > 0:
		return                             # (turned away a moment ago: see _refuse)
	if playing:
		_lose_friend("Your friend left the game.")
	else:
		_fail("Your friend stopped hosting.")


func _on_peer_disconnected(id: int) -> void:
	if id != other_id:
		return
	if playing:
		_lose_friend("Your friend left the game.")
	elif hosting:
		linked = false
		other_id = 0
		ping_ms = -1.0
		status = "Your friend left. Waiting for them to join again."
		lobby_changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _bye() -> void:
	if multiplayer.get_remote_sender_id() == other_id:
		_on_peer_disconnected(other_id) if hosting else _on_server_gone()


# --- Ping -------------------------------------------------------------------------

## Sends now, or (tests) after test_lag milliseconds, as if the other computer were far away.
func _post(send: Callable) -> void:
	if test_lag <= 0:
		send.call()
		_flush()
	else:
		_held.append([Time.get_ticks_msec() + test_lag, send])


func _post_held() -> void:
	var now := Time.get_ticks_msec()
	var sent := false
	while not _held.is_empty() and int(_held[0][0]) <= now:
		(_held.pop_front()[1] as Callable).call()
		sent = true
	if sent:
		_flush()


@rpc("any_peer", "call_remote", "unreliable")
func _ping(sent_at: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if id == other_id:
		_post(func(): _pong.rpc_id(id, sent_at))


@rpc("any_peer", "call_remote", "unreliable")
func _pong(sent_at: int) -> void:
	if multiplayer.get_remote_sender_id() != other_id:
		return
	_rtts.append(float(Time.get_ticks_usec() - sent_at) / 1000.0)
	while _rtts.size() > 12:
		_rtts.pop_front()
	var sorted := _rtts.duplicate()
	sorted.sort()
	var was := ping_ms
	ping_ms = sorted[sorted.size() / 2]
	if absf(was - ping_ms) >= 1.0:
		lobby_changed.emit()


## How many ticks to wait between a press and acting on it: long enough for the
## press to reach the other computer first, with a little room for hiccups.
func pick_delay() -> int:
	if _rtts.is_empty():
		return 4
	var sorted := _rtts.duplicate()
	sorted.sort()
	var there_and_back: float = sorted[int(float(sorted.size() - 1) * 0.75)]
	return clampi(ceili((there_and_back * 0.5 + 8.0) / (1000.0 / 60.0)) + 1, MIN_DELAY, MAX_DELAY)


# --- Starting and stopping a game ---------------------------------------------------

## This computer's player has picked who they play as: the other computer is told (and told again whenever it changes).
func set_character(data: Dictionary) -> void:
	character = data
	if linked and other_id != 0:
		_character.rpc_id(other_id, character)


@rpc("any_peer", "call_remote", "reliable")
func _character(data: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != other_id or not linked:
		return
	# (Their words, on this screen: only a name's letters, and a look this game knows.)
	data["name"] = Look.clean_name(str(data.get("name", "")))
	data["look"] = Look.clean(data.get("look"), Look.BODIES[0])
	their_character = data
	lobby_changed.emit()


## Both players' characters, the host's first (player 1), the same on both computers. {} for one that is not known.
func both_characters() -> Array:
	return [character, their_character] if hosting else [their_character, character]


## (The host.) Starts the game on both computers. mode: "cave", "arena" or "highlands". The Highlands need the host's
## world (`world_`, its save): both computers lay out the same land from it, and nothing in it is written by the other.
func start(mode_: String, world_ := {}) -> void:
	if not hosting or not linked or playing or (mode_ == "highlands" and their_character.is_empty()):
		return
	var id := _game_id + 1
	var seed_value := randi()
	var ticks := pick_delay()
	var with := {}
	if mode_ == "highlands":
		# (A new world gets its number here, or each computer would roll one of its own and lay out another land.)
		var land := world_.duplicate(true)
		if int(land.get("seed", 0)) <= 0:
			land["seed"] = 100000 + randi() % 900000
		var who := both_characters().map(func(c): return (c as Dictionary).duplicate(true))
		for i in range(1, who.size()):
			# (A visitor goes by their character's own number: "character_1" is the name of somebody here too.)
			var n := Save.clean_number(who[i].get("uid"))
			who[i]["id"] = "guest_" + (n if n != "" else str(i))
		with = {"world": land, "characters": who}
	_start.rpc_id(other_id, id, mode_, seed_value, ticks, with)
	# (Through bytes and back, as it reaches the other computer: neither shares a dictionary with a save in use.)
	notice = ""
	_begin(id, mode_, seed_value, ticks, bytes_to_var(var_to_bytes(with)))


@rpc("any_peer", "call_remote", "reliable")
func _start(id: int, mode_: String, seed_value: int, ticks: int, with: Dictionary) -> void:
	if hosting or multiplayer.get_remote_sender_id() != 1 or not linked or playing:
		return
	if mode_ in ["cave", "arena", "highlands"]:
		_begin(id, mode_, seed_value, ticks, with)


func _begin(id: int, mode_: String, seed_value: int, ticks: int, with: Dictionary) -> void:
	_game_id = id
	payload = with
	mode = mode_
	delay = clampi(ticks, MIN_DELAY, MAX_DELAY)
	playing = true
	game = null
	tick = 0
	waits = 0
	desynced = false
	_warn.visible = false
	_cmds.clear()
	Net.forget()
	_outbox.clear()
	_hashes.clear()
	_dumps.clear()
	_their_hashes.clear()
	_last_hash_tick = -1
	agreed = -1
	_apart_at = 0
	played = played or mode == "highlands"
	if mode == "highlands":
		# (It is in `payload` now. After the game they say who they are again, with what the game gave them, and only then
		# can the next one begin: the character from before it would be saved over the newer one.)
		their_character = {}
	_wait_from = -1
	_need_release = true
	# Nobody could have pressed anything for the first `delay` ticks: they are empty.
	_inputs = [{}, {}]
	for t in delay:
		for i in 2:
			_inputs[i][t] = _neutral()
	_slack = 99
	_slack_said = 99
	_their_slack = 99
	_roomy = 0
	_holds = 0
	_ease_at = 0
	_real_from = delay
	_patience(true)
	_newest = delay - 1
	_got_upto = delay - 1
	_peer_got_upto = delay - 1
	Sim.seed_with(seed_value)
	# Hold everything still until the game exists; tick 0 starts it (see _step).
	get_tree().paused = true
	_announce_start.call_deferred()


## How long the line to the friend may be silent before the engine calls it dead. Left alone it does so after 5 to 10
## seconds, and a computer putting a world together answers nobody while it does: until both worlds are up it is as patient
## as `_step` is. (Through Steam the line has its own rules.)
func _patience(loading: bool) -> void:
	if not peer is ENetMultiplayerPeer or not other_id in multiplayer.get_peers():
		return
	var line := (peer as ENetMultiplayerPeer).get_peer(other_id)
	var ms := int(FIRST_GIVE_UP * 1000.0) if loading else 0      # (0: the engine's own)
	if line != null:
		line.set_timeout(0, ms, ms)


func _announce_start() -> void:
	if playing:
		start_game.emit(mode)


## Call once the game made for start_game is in the tree.
func attach(game_: Node) -> void:
	game = game_
	local.tools = mode == "highlands"      # (the equipment bar's buttons)
	local.clear()
	print("Online: player %d, %d ticks of delay (%d ms), build %s" % [my_index + 1, delay, roundi(delay * 1000.0 / 60.0), _build])


## The game finished on both computers at once (the end of the cave): back to the
## lobby, still connected, ready for another go.
func stop_game() -> void:
	playing = false
	game = null
	_note.visible = false
	get_tree().paused = false
	if linked:
		status = "Your friend is here. Pick what to play." if hosting else "Connected. Waiting for your friend to start the game."
	lobby_changed.emit()


## The other player is gone in the middle of a game. In the Highlands that is not the end: this computer goes back to the
## "Play online" screen, the host's still open for a friend and the friend's trying to get in again, and the game can go
## on from what was just saved. (The cave and the arena have nothing to go on from.)
func _lose_friend(reason: String) -> void:
	if mode != "highlands":
		leave(reason, false)
		return
	if hosting:
		if peer != null and other_id != 0 and other_id in multiplayer.get_peers():
			_let_go(other_id, false)
		linked = false
		other_id = 0
		ping_ms = -1.0
		_rtts.clear()
		reached = ""
		their_character = {}
	else:
		_shut()
	_drop(reason)


func _drop(reason: String) -> void:
	_held.clear()
	playing = false
	_note.visible = false
	_warn.visible = false
	get_tree().paused = false
	error = ""
	notice = reason
	status = "Waiting for your friend to join." if hosting else ""
	dropped.emit(reason)
	game = null


## Ends the session and tells whoever is listening why.
func leave(reason := "", tell_friend := true) -> void:
	if _left:
		return
	_left = true
	if tell_friend and peer != null and other_id != 0:
		_bye.rpc_id(other_id)
		_flush()
	_held.clear()
	_shut()
	playing = false
	game = null
	if Net.session == self:
		Net.session = null
	if is_inside_tree():
		get_tree().paused = false
	_overlay.visible = false
	ended.emit(reason)
	queue_free()


# --- Every tick ---------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if playing:
		local.feed(event)


func _physics_process(_delta: float) -> void:
	if not _late.is_empty():
		_run_later()
	if peer == null:
		return
	_polling = true
	multiplayer.poll()
	_polling = false
	if not _closing.is_empty():
		_close_waiting()
	if peer == null:   # something that just arrived closed the connection
		return
	if opener != null and opener.poll():
		lobby_changed.emit()
	if not _held.is_empty():
		_post_held()
	if not playing:
		_lobby_tick()
	elif is_instance_valid(game):
		_step()


## Waiting is timed by the clock, not by game ticks: the game may be standing still.
func _lobby_tick() -> void:
	var now := Time.get_ticks_msec()
	if _again_at > 0 and now >= _again_at:
		_try -= 1                              # (the same address again)
		if not _try_next():
			_fail(FULL)
		return
	if not hosting and not linked and _again_at == 0 and float(now - _join_from) / 1000.0 > (STEAM_GIVE_UP if steam_way else JOIN_GIVE_UP) * (1.0 if other_id == 0 else 2.0):
		_on_failed()
		return
	if hosting and not linked:
		_knock()
		# (Somebody's first message is here but the two have not shaken hands yet: they can reach this computer.)
		if reached == "" and peer is ENetMultiplayerPeer and (peer as ENetMultiplayerPeer).host != null and (peer as ENetMultiplayerPeer).host.get_peers().any(func(q): return q.get_state() != ENetPacketPeer.STATE_DISCONNECTED):
			reached = "knock"
			lobby_changed.emit()
	if linked and now >= _ping_at:
		_ping_at = now + 250
		var sent_at := Time.get_ticks_usec()
		_post(func(): _ping.rpc_id(other_id, sent_at))


## Runs one tick of the game if everyone's controls for it are here; waits if not.
func _step() -> void:
	if desynced and mode == "highlands" and stop_apart and Time.get_ticks_msec() - _apart_at > APART_MS:
		_drop(APART_WORDS)
		return
	if not (_inputs[0].has(tick) and _inputs[1].has(tick)):
		get_tree().paused = true
		waits += 1
		_slack = -1
		var now := Time.get_ticks_msec()
		if _wait_from < 0:
			_wait_from = now
		var waited := float(now - _wait_from) / 1000.0
		_note.visible = waited > WAIT_NOTICE
		# Send again, in case the last lot was lost on the way (but not in a flood).
		if now - _resent_at >= RESEND_MS:
			_resent_at = now
			_send_inputs()
		if waited > (FIRST_GIVE_UP if tick <= _real_from else WAIT_GIVE_UP):
			_lose_friend("Lost the connection to your friend.")
		return
	_wait_from = -1
	_note.visible = false
	if tick == _real_from:
		_patience(false)
	_slack = mini(_slack, _got_upto - tick)
	_ease()
	if _hold_wait > 0:
		_hold_wait -= 1
	elif _holds > 0:
		# (This computer runs ahead of the other: it lets one tick go by now and then, which nobody sees, instead of
		# waiting at the last moment every tick, which stutters with every message that is a little late.)
		_holds -= 1
		_hold_wait = HOLD_APART
		get_tree().paused = true
		return
	get_tree().paused = false
	# This computer's controls now, to be acted on `delay` ticks from now. (The delay may have changed: a longer one
	# leaves a tick between that has the same buttons held and nothing new pressed; a shorter one has this tick's
	# already, and what is pressed now goes with the next.)
	sampling.emit()
	if _newest < tick + delay:
		var mine := _sample()
		while _newest < tick + delay - 1:
			_newest += 1
			_inputs[my_index][_newest] = _echo(_inputs[my_index].get(_newest - 1, _neutral()))
			_outbox[_newest] = _inputs[my_index][_newest]
		_newest += 1
		_inputs[my_index][_newest] = mine
		_outbox[_newest] = mine
	if tick % HASH_EVERY == 0:
		_checksum()
	_send_inputs()
	# Everyone's controls for this tick. The game's own _physics_process runs
	# after this one and acts on them.
	for i in 2:
		_apply(i, _inputs[i][tick])
		_inputs[i].erase(tick)
	tick += 1


## How long after a press it is acted on, looked at once a second. Each computer chooses its own: it only says for which
## tick its presses are meant, so nobody has to agree on anything. What counts is how many ticks of the other's controls
## lie ready at the worst moment, here and over there: with hardly any, on both sides together, a message that comes a
## little late stops the game, and both give their presses more time; with plenty for a while they give them less.
func _ease() -> void:
	var now := Time.get_ticks_msec()
	if _ease_at == 0:
		_ease_at = now + EASE_MS * 2      # (the first moments, while both are still getting going, say nothing)
		_slack = 99
		return
	if now < _ease_at:
		return
	_ease_at = now + EASE_MS
	_slack_said = clampi(_slack, -1, 99)
	_slack = 99
	if _slack_said >= 99 or _their_slack >= 99:
		return
	var room := _slack_said + _their_slack
	if room < ROOM_LOW:
		delay = mini(delay + 1, MAX_DELAY)
		_roomy = 0
	elif room >= ROOM_HIGH:
		_roomy += 1
		if _roomy >= EASE_DOWN and delay > MIN_DELAY:
			delay -= 1
			_roomy = 0
	else:
		_roomy = 0
	_holds = clampi((_their_slack - _slack_said) / 2, 0, 3)


## The same buttons still held, and nothing pressed just now.
static func _echo(b: PackedByteArray) -> PackedByteArray:
	var out := b.slice(0, INPUT_BYTES)
	out[0] &= 1 | 16
	out[13] &= 1 | 4 | 16 | 64 | 128
	out[14] = 0
	return out


static func _neutral() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(INPUT_BYTES)
	b.fill(0)
	return b


## Is a screen open over the game on this computer (the forge, the pause menu, whatever the game itself says)?
func menu_open() -> bool:
	if not is_instance_valid(game):
		return false
	return (game.get("build_menu") != null and game.build_menu.is_open) or (game.get("pause_menu") != null and game.pause_menu.is_open()) \
		or (game.has_method("screen_open") and bool(game.screen_open()))


## This computer's controls, packed into a few bytes:
##   byte 0      bits: 1 attack held, 2 attack pressed, 4 dodge pressed, 8 use pressed,
##               16 on a controller, 32 menu choices follow, 64 the bow's reload pressed (version 107),
##               128 a screen is open there (version 154: everything else is then still)
##   bytes 1-2   move (x, y) from -127 to 127
##   bytes 3-4   right stick the same way
##   bytes 5-12  the mouse, as an offset from the player (two 32-bit floats)
##   byte 13     the ability buttons: 1 first held, 2 first pressed, 4 second held,
##               8 second pressed, 16 third held, 32 third pressed; 64 use held, 128 dodge held
##   byte 14     the Highlands' equipment bar: 1 next, 2 the one before, 4 the weapon, 8 the thing held last,
##               and times 16 the slot picked with a number key (1 to 8, 0 none)
##   then, if bit 32 is set, the menu choices made since the last tick
func _sample() -> PackedByteArray:
	local.poll()
	var b := _neutral()
	var flags := 16 if local.using_pad else 0
	if menu_open():
		# A menu is open on this computer: the player stands still.
		_need_release = true
		flags |= 128
	else:
		var held := local.attack_held
		var pressed := [local.attack_pressed, local.dash_pressed, local.interact_pressed]
		var ability := 0
		for k in 3:
			if local.ability_held[k]:
				ability |= 1 << (k * 2)
			if local.ability_pressed[k]:
				ability |= 2 << (k * 2)
		if local.interact_held:
			ability |= 64
		if local.dash_held:
			ability |= 128
		if _need_release:
			# The click or button that closed a menu shouldn't also swing or dodge.
			pressed = [false, false, false]
			ability = 0
			if held:
				held = false
			else:
				_need_release = false
		b[13] = ability
		if held:
			flags |= 1
		if pressed[0]:
			flags |= 2
		if pressed[1]:
			flags |= 4
		if pressed[2]:
			flags |= 8
		if local.reload_pressed and not _need_release:
			flags |= 64
		if local.tools and not _need_release:
			b[14] = (1 if local.tool_next_pressed else 0) | (2 if local.tool_prev_pressed else 0) | (4 if local.weapon_pressed else 0) \
				| (8 if local.back_pressed else 0) | (clampi(local.slot_pick + 1, 0, 8) << 4)
		b.encode_s8(1, roundi(clampf(local.move.x, -1.0, 1.0) * 127.0))
		b.encode_s8(2, roundi(clampf(local.move.y, -1.0, 1.0) * 127.0))
		b.encode_s8(3, roundi(clampf(local.stick_aim.x, -1.0, 1.0) * 127.0))
		b.encode_s8(4, roundi(clampf(local.stick_aim.y, -1.0, 1.0) * 127.0))
		var offset := local.aim_offset
		if local.kind != "script" and my_index < game.players.size():
			var me: Node2D = game.players[my_index]
			offset = me.get_global_mouse_position() - me.global_position
		b.encode_float(5, offset.x)
		b.encode_float(9, offset.y)
	if not _cmds.is_empty():
		flags |= 32
		b.append_array(var_to_bytes(_cmds))
		_cmds = []
	b[0] = flags
	return b


## Hands player i's controls for this tick to their player in the game. Both
## computers unpack the same bytes, so both see exactly the same numbers.
func _apply(i: int, b: PackedByteArray) -> void:
	if i >= game.players.size() or b.size() < INPUT_BYTES:
		return
	var inp: PlayerInput = game.players[i].input
	var flags := b[0]
	inp.attack_held = flags & 1 != 0
	inp.attack_pressed = flags & 2 != 0
	inp.dash_pressed = flags & 4 != 0
	inp.interact_pressed = flags & 8 != 0
	inp.using_pad = flags & 16 != 0
	inp.reload_pressed = flags & 64 != 0
	inp.menu = flags & 128 != 0
	inp.move = (Vector2(b.decode_s8(1), b.decode_s8(2)) / 127.0).limit_length(1.0)
	inp.stick_aim = (Vector2(b.decode_s8(3), b.decode_s8(4)) / 127.0).limit_length(1.0)
	inp.aim_offset = Vector2(b.decode_float(5), b.decode_float(9))
	inp.ability_held = [b[13] & 1 != 0, b[13] & 4 != 0, b[13] & 16 != 0]
	inp.ability_pressed = [b[13] & 2 != 0, b[13] & 8 != 0, b[13] & 32 != 0]
	inp.interact_held = b[13] & 64 != 0
	inp.dash_held = b[13] & 128 != 0
	inp.tool_next_pressed = b[14] & 1 != 0
	inp.tool_prev_pressed = b[14] & 2 != 0
	inp.weapon_pressed = b[14] & 4 != 0
	inp.back_pressed = b[14] & 8 != 0
	inp.slot_pick = (b[14] >> 4) - 1
	if flags & 32 != 0 and b.size() > INPUT_BYTES:
		var cmds = bytes_to_var(b.slice(INPUT_BYTES))
		if cmds is Array:
			for c in cmds:
				if c is Array and not c.is_empty() and c[0] is String:
					game.net_command(i, c)


## A menu choice by this computer's player, to happen on both computers on the
## same tick. cmd is [name, values...]; see net_command() in game_base.gd.
func command(cmd: Array) -> void:
	if playing:
		_cmds.append(cmd)


## Sends every tick of my controls the other computer hasn't confirmed, so one
## lost packet costs nothing: the next one carries the same ticks again.
func _send_inputs() -> void:
	if peer == null or other_id == 0:
		return
	if test_drop > 0.0 and randf() < test_drop:
		return
	var first := _peer_got_upto + 1
	var blobs: Array = []
	var t := first
	while t <= _newest and blobs.size() < 60:
		blobs.append(_outbox.get(t, _neutral()))
		t += 1
	var id := _game_id
	var got := _got_upto
	var hash_tick := _last_hash_tick
	var hash_value := int(_hashes.get(_last_hash_tick, 0))
	var slack := _slack_said
	_post(func(): _take_inputs.rpc_id(other_id, id, first, blobs, got, hash_tick, hash_value, slack))


@rpc("any_peer", "call_remote", "unreliable", 1)
func _take_inputs(id: int, first: int, blobs: Array, got: int, hash_tick: int, hash_value: int, slack: int) -> void:
	if not playing or id != _game_id or multiplayer.get_remote_sender_id() != other_id:
		return
	_their_slack = clampi(slack, -1, 99)
	var them := 1 - my_index
	if blobs.size() <= 64:
		for k in blobs.size():
			var t := first + k
			var b = blobs[k]
			if t > _got_upto and t < tick + 600 and b is PackedByteArray and b.size() >= INPUT_BYTES and b.size() <= 4096 and not _inputs[them].has(t):
				_inputs[them][t] = b
	while _inputs[them].has(_got_upto + 1):
		_got_upto += 1
	if got > _peer_got_upto and got <= _newest:
		for t in range(_peer_got_upto + 1, got + 1):
			_outbox.erase(t)
		_peer_got_upto = got
	if hash_tick >= 0:
		if _hashes.has(hash_tick):
			if int(_hashes[hash_tick]) != hash_value:
				_out_of_sync(hash_tick)
			elif not desynced:
				agreed = maxi(agreed, hash_tick)
		elif hash_tick >= tick:
			_their_hashes[hash_tick] = hash_value


# --- Checking the two games still match -----------------------------------------------

func _checksum() -> void:
	var state: Array = [tick]
	state.append_array(game.net_state())
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(var_to_bytes(state))
	var h := ctx.finish().decode_s64(0)
	_hashes[tick] = h
	_dumps[tick] = state
	_last_hash_tick = tick
	if dump != null:
		dump.store_line("%d %d %s" % [tick, h, var_to_str(state).replace("\n", " ")])
	if _their_hashes.has(tick):
		if int(_their_hashes[tick]) != h:
			_out_of_sync(tick)
		elif not desynced:
			agreed = maxi(agreed, tick)
	for old in [tick - HASH_EVERY * 30]:
		_hashes.erase(old)
		_dumps.erase(old)
		_their_hashes.erase(old)


func _out_of_sync(at_tick: int) -> void:
	if desynced:
		return
	desynced = true
	_apart_at = Time.get_ticks_msec()
	if is_instance_valid(game) and "keeper" in game and game.keeper != null:
		game.keeper.broken = true          # (nothing more of this game is written)
	if other_id != 0:
		_apart.rpc_id(other_id, at_tick)
	_warn.text = APART_NOW if mode == "highlands" else APART_LEAVE
	_warn.visible = true
	push_warning("Online: the two games no longer match (first seen at tick %d)." % at_tick)
	# Keep what this computer thought was going on, to compare with the other's.
	var f := FileAccess.open("user://out_of_sync_player%d.txt" % (my_index + 1), FileAccess.WRITE)
	if f != null:
		f.store_line("Out of sync at tick %d. Build %s, delay %d, mode %s." % [at_tick, _build, delay, mode])
		var ticks := _dumps.keys()
		ticks.sort()
		for t in ticks:
			f.store_line("%d %d %s" % [t, int(_hashes.get(t, 0)), var_to_str(_dumps[t]).replace("\n", " ")])


## The other computer found out first.
@rpc("any_peer", "call_remote", "reliable")
func _apart(at_tick: int) -> void:
	if playing and multiplayer.get_remote_sender_id() == other_id:
		_out_of_sync(at_tick)


# --- On-screen notes ------------------------------------------------------------------

func _make_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 60
	add_child(_overlay)
	_note = _label("Waiting for your friend...", Color("#e8e4bc"), 150.0)
	_warn = _label(APART_LEAVE, Color("#f06a40"), 8.0)


func _label(text: String, col: Color, y: float) -> Label:
	var l := Label.new()
	l.text = text
	l.position = Vector2(0, y)
	l.size = Vector2(640, 14)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f := Art.font(Art.TEXT)
	if f != null:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", Art.TEXT_SIZE)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("#19142a"))
	l.add_theme_constant_override("outline_size", 4)
	l.visible = false
	_overlay.add_child(l)
	return l
