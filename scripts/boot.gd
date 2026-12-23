extends Node
## The game's front door: shows the title screen, then runs the mode you pick
## (the tutorial cave, the Highlands or the test arena) and comes back here when it
## ends. The cave's stairs lead out onto the Highlands.
## The Highlands are played with a saved character in a saved world (scripts/save.gd):
## the title's Highlands row goes to the screen where both are picked
## (scripts/ui/save_pick.gd) first, and the cave's stairs make a new character
## for each player, with what they built, and a new world.
## "Play online" goes to the host / join screen first; the online session
## (scripts/net/session.gd) then tells both computers when to start the game.
##
## To skip the title while testing, add a mode after "--":
##   godot --path . -- cave        (or: arena, or: highlands seed=123456)

const Title := preload("res://scripts/ui/title.gd")
const Cave := preload("res://scripts/cave/cave.gd")
const Arena := preload("res://scripts/main.gd")
const Highlands := preload("res://scripts/highlands/highlands.gd")
const OnlineMenu := preload("res://scripts/ui/online_menu.gd")
const Session := preload("res://scripts/net/session.gd")
const Net := preload("res://scripts/net/net.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Lab := preload("res://scripts/lab.gd")
const Settings := preload("res://scripts/settings.gd")
const LandHelper := preload("res://scripts/highlands/land_helper.gd")
const SavePick := preload("res://scripts/ui/save_pick.gd")
const Save := preload("res://scripts/save.gd")
const Look := preload("res://scripts/look.gd")
const MakeCharacter := preload("res://scripts/ui/make_character.gd")
const Forging := preload("res://scripts/ui/forging.gd")
const Opening := preload("res://scripts/highlands/opening.gd")
const GameBase := preload("res://scripts/game_base.gd")

var title
var game
var online_menu
var pick           # the screen where a character and a world are picked
var maker          # the screen where a character is made, before the tutorial cave
var given_looks: Array = []   # what each player made there: [{look, name}, ...]
var forging        # the loading screen (the walker), while a Highlands world is made
var making         # the work of opening that world while the screen plays (scripts/highlands/opening.gd), or null
var open_times := {}   # how long the last world took to open: {land, paint} in seconds
var opening := 0   # raised whenever the screen changes: a world still waiting to be made is not made after all
var last_inputs: Array = []
var notice := ""   # shown once on the title screen ("Your friend left the game.")


func _ready() -> void:
	# The player's settings (version 135), then the lab's numbers (scripts/lab.gd), if this computer has changed any:
	# a lab line wins over a setting.
	Settings.start()
	Lab.start()
	LandHelper.find()             # (the land helper is looked for once, here: the corner says so if it is missing)
	var args := OS.get_cmdline_user_args()
	if "cave" in args:
		_start("cave", [])
	elif "arena" in args:
		_start("arena", [])
	elif "highlands" in args:
		_start("highlands", [])
	else:
		_show_title()


## The window shut while a world was being made: its thread is waited for, never left running.
func _exit_tree() -> void:
	if making != null:
		making.abandon()
		if is_instance_valid(making.game) and not making.game.is_inside_tree():
			making.game.free()
		making = null


func _clear() -> void:
	opening += 1
	for n in [title, game, online_menu, pick, forging, maker]:
		if is_instance_valid(n):
			n.queue_free()
	title = null
	game = null
	online_menu = null
	pick = null
	forging = null
	maker = null


func _show_title() -> void:
	get_tree().paused = false
	Lab.set_in_force(true)
	_clear()
	title = Title.new()
	title.notice = notice
	notice = ""
	add_child(title)
	title.set_joined(last_inputs)
	title.start.connect(_chosen)


## A row of the title screen was picked.
func _chosen(mode: String, inputs: Array) -> void:
	if mode == "highlands":
		_show_pick(inputs)
	elif mode == "cave":
		_show_maker(inputs, [])
	else:
		_start(mode, inputs)


## Before the tutorial cave: each player in turn makes the character that will come out of it (23 December). `made` is
## what the players before this one made; B goes back to the one before, then to the title.
func _show_maker(inputs: Array, made: Array) -> void:
	last_inputs = inputs
	_clear()
	var i := made.size()
	maker = MakeCharacter.new()
	maker.inputs = inputs
	maker.who = i
	var was: Dictionary = given_looks[i] if i < given_looks.size() else {}
	maker.look = Look.clean(was.get("look"), GameBase.CHARACTERS[i % GameBase.CHARACTERS.size()])
	maker.called = str(was.get("name", ""))
	var taken: Array = []
	for k in i + 1:
		taken.append(Save.new_id(Save.CHARACTERS, taken))
	maker.instead = "Character %d" % Save.number(str(taken[-1]))
	maker.pad_last = i < inputs.size() and (inputs[i].kind == "pad" or bool(inputs[i].get("using_pad")))
	maker.back.connect(func():
		if i == 0:
			_show_title()
		else:
			_show_maker(inputs, made.slice(0, i - 1)), CONNECT_DEFERRED)
	maker.made.connect(func(look: Dictionary, name: String):
		var all := made + [{"look": look, "name": name}]
		given_looks = all + given_looks.slice(all.size())
		if all.size() < clampi(inputs.size(), 1, 2):
			_show_maker(inputs, all)
		else:
			_start("cave", inputs), CONNECT_DEFERRED)
	add_child(maker)


## Before the Highlands: who plays which character, and in which world.
func _show_pick(inputs: Array) -> void:
	last_inputs = inputs
	_clear()
	pick = SavePick.new()
	pick.inputs = inputs
	pick.back.connect(_show_title, CONNECT_DEFERRED)
	pick.chosen.connect(func(characters: Array, world: Dictionary):
		_start("highlands", last_inputs, {}, {"characters": characters, "world": world}), CONNECT_DEFERRED)
	add_child(pick)


## Up the cave's stairs: each player becomes a new saved character, with what they built down there, in a new world.
func _out_of_cave(what: Dictionary) -> void:
	var characters: Array = []
	var given: Array = []
	for i in maxi((what.get("builds", []) as Array).size(), 1):
		var c := Save.fresh(Save.CHARACTERS, given)
		given.append(c["id"])
		SavePick.dress(c, given_looks[i] if i < given_looks.size() else {})
		characters.append(c)
	given_looks = []
	_start("highlands", last_inputs, what, {"characters": characters, "world": Save.fresh(Save.WORLDS)})


## `saves` (the Highlands): {characters: [a saved character for each player], world: the saved world}. Without it
## nothing is saved (`-- highlands` on the command line).
func _start(mode: String, inputs: Array, carry := {}, saves := {}) -> void:
	if mode == "online":
		_show_online()
		return
	last_inputs = inputs
	_clear()
	if mode == "highlands":
		_open_highlands(inputs, carry, saves)
		return
	game = {"cave": Cave}.get(mode, Arena).new()
	game.inputs = inputs
	if mode == "cave":
		# The stairs at the end of the cave lead out onto the Highlands, with what you built.
		game.leads_outside = true
		game.given_looks = given_looks
		game.go_outside.connect(_out_of_cave, CONNECT_DEFERRED)
	game.exit_to_title.connect(_show_title, CONNECT_DEFERRED)
	game.quit_to_title.connect(_show_title, CONNECT_DEFERRED)
	add_child(game)


## Opens a Highlands world behind the loading screen (version 141: the walker keeps walking, because the land is made
## on a thread of its own and its first view on the painting threads: scripts/highlands/opening.gd). The game is kept
## in `making`, out of the tree and out of `game`, until its land is there; if the screen changes meanwhile
## (`opening` is no longer this call's ticket) the work is waited for and thrown away.
func _open_highlands(inputs: Array, carry: Dictionary, saves: Dictionary) -> void:
	var ticket := opening
	var w: Dictionary = saves.get("world", {})
	forging = Forging.new()
	forging.world_name = str(w.get("name", "")) if not w.get("unsaved", false) else ""
	forging.older = not w.is_empty() and SavePick.older_land(w)
	var walks: Array = saves.get("characters", [])
	var first: Dictionary = walks[mini(Net.me(), walks.size() - 1)] if not walks.is_empty() else {}      # (online: this computer's own)
	forging.look = Look.clean(first.get("look"), GameBase.CHARACTERS[0])
	forging.who = str(forging.look["body"])
	add_child(forging)
	var screen = forging
	await get_tree().process_frame
	await get_tree().process_frame
	if ticket != opening:
		return
	var g = Highlands.new()
	g.inputs = inputs
	g.carry = carry
	g.characters = saves.get("characters", [])
	g.world_save = saves.get("world", {})
	var job := Opening.new()
	making = job
	job.start(g)
	while not job.tick():
		await get_tree().process_frame
		if ticket != opening:
			job.abandon()
			g.free()
			if making == job:
				making = null
			return
	open_times = job.times
	making = null
	if g.welcome and is_instance_valid(screen):
		# The game fades in from cream: the loading screen goes to that cream first, so that the short stop while the
		# game's nodes are made is on a flat screen.
		screen.leave()
		await screen.left
		if ticket != opening:
			g.free()
			return
		await get_tree().process_frame
		if ticket != opening:
			g.free()
			return
	game = g
	if Net.online():
		# (The session holds the game still until both computers are this far.)
		game.exit_to_title.connect(_online_game_over, CONNECT_DEFERRED)
		game.quit_to_title.connect(_leave_online, CONNECT_DEFERRED)
	else:
		game.exit_to_title.connect(_show_title, CONNECT_DEFERRED)
		game.quit_to_title.connect(_show_title, CONNECT_DEFERRED)
	add_child(game)
	if Net.online():
		Net.session.attach(game)
	if is_instance_valid(forging):
		forging.queue_free()
		forging = null


# --- Online -----------------------------------------------------------------------

## `view`: "" the way it stands (the first page, or the lobby two connected computers come back to), "host" or "join" once
## this player has picked who they are.
func _show_online(view := "") -> void:
	get_tree().paused = false
	# Online, both computers play with the game's own numbers, never the lab's.
	Lab.set_in_force(false)
	_clear()
	if not is_instance_valid(Net.session):
		var s := Session.new()
		get_tree().root.add_child(s)
		Net.session = s
		s.start_game.connect(_start_online)
		s.ended.connect(_on_session_ended)
	online_menu = OnlineMenu.new()
	online_menu.session = Net.session
	online_menu.start_view = view
	online_menu.back.connect(_leave_online)
	online_menu.pick.connect(_pick_online, CONNECT_DEFERRED)
	add_child(online_menu)


## Before hosting or joining: which character this player is, and the host's world. (The same screen as for a game at
## home; the pick is kept for as long as the online screen is.)
func _pick_online(kind: String) -> void:
	_clear()
	pick = SavePick.new()
	pick.only_who = kind == "join"
	pick.back.connect(_show_online, CONNECT_DEFERRED)
	pick.chosen.connect(func(characters: Array, world: Dictionary):
		if not is_instance_valid(Net.session):
			_show_title()
			return
		Net.session.world = world
		# (One from before there were looks is drawn as the body its player sees at home, not by their number online.)
		var mine: Dictionary = characters[0].duplicate(true)
		mine["look"] = Look.clean(mine.get("look"), GameBase.CHARACTERS[0])
		Net.session.set_character(mine)
		_show_online(kind), CONNECT_DEFERRED)
	add_child(pick)


## Both computers get this at the same moment in the game's time: make the same
## game, with both players' controls coming from the session.
func _start_online(mode: String) -> void:
	Lab.set_in_force(false)
	_clear()
	if mode == "highlands":
		_open_highlands([PlayerInput.make("net"), PlayerInput.make("net")], {}, Net.session.payload)
		return
	game = (Cave if mode == "cave" else Arena).new()
	game.inputs = [PlayerInput.make("net"), PlayerInput.make("net")]
	game.given_looks = Net.session.both_characters().map(func(c): return {"look": c.get("look"), "name": str(c.get("name", ""))} if not c.is_empty() else {})
	game.exit_to_title.connect(_online_game_over, CONNECT_DEFERRED)
	game.quit_to_title.connect(_leave_online, CONNECT_DEFERRED)
	add_child(game)
	Net.session.attach(game)


## The game ended for both players (the end of the cave): back to the lobby,
## still connected.
func _online_game_over() -> void:
	if is_instance_valid(Net.session):
		Net.session.stop_game()
		_show_online()
	else:
		_show_title()


## This player backed out: the session ends, and the other player is told.
func _leave_online() -> void:
	if is_instance_valid(Net.session):
		Net.session.leave("")
	else:
		_show_title()


func _on_session_ended(reason: String) -> void:
	notice = reason
	_show_title()
