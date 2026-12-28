extends SceneTree
## Steam (scripts/net/steam_link.gd, 28 December 2026), as far as it can be tried without Steam: a copy without it built
## in shows nothing of it and works as before, and the session's own way for a line that is not ENet (Steam's) says the
## right things. The whole game played over such a line: `tests/online.sh <godot> fast steam_way`. Prints PASS / FAIL.
##
##   godot --headless --path . -s tests/steam_link.gd

const SteamLink := preload("res://scripts/net/steam_link.gd")
const Session := preload("res://scripts/net/session.gd")
const OnlineMenu := preload("res://scripts/ui/online_menu.gd")
const Net := preload("res://scripts/net/net.gd")

var fails := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


## A Steam link's stand-in: what the "Join a Steam friend" page reads of it, and whether it was let go of.
class FakeLink:
	extends Node
	var why := ""
	var friends: Array = []
	var left := 0
	func leave() -> void:
		left += 1


## Esc or B on "Join a Steam friend" gives up a join Steam has not answered yet, as "Back" does. (Until version 171 it
## only turned the page, and the answer then pulled the player into the friend's game from the first page.)
func _back_lets_go(m: Node) -> void:
	var fake := FakeLink.new()
	root.add_child(fake)
	m.steam = fake
	for press in [[InputEventKey.new(), KEY_ESCAPE], [InputEventJoypadButton.new(), JOY_BUTTON_B]]:
		m._show("steam_join")
		var e: InputEvent = press[0]
		e.set("keycode" if e is InputEventKey else "button_index", press[1])
		e.set("pressed", true)
		fake.left = 0
		m._unhandled_input(e)
		_check(fake.left == 1, "%s on the friends' page lets go of a join on its way" % ("Esc" if e is InputEventKey else "B"))
	m.steam = null
	fake.queue_free()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


func _run() -> void:
	_check(not SteamLink.built_in(), "Godot's own editor has no Steam in it")
	_check(SteamLink.get_link(self, "x") == null and not SteamLink.usable(), "so there is no link, and nothing is started")
	var s := Session.new()
	s.use_router = false
	root.add_child(s)
	Net.session = s
	var m := OnlineMenu.new()
	m.session = s
	root.add_child(m)
	await process_frame
	var rows: Array = m.box.get_children().filter(func(c): return c is Button).map(func(b): return str(b.get_meta("words", "")))
	_check(rows == ["Host a game", "Join a game", "Back"], "the first page is as it was: %s" % [rows])
	_check(not "Steam" in m.info.text, "and says nothing of Steam")
	# A line that is not ENet, as Steam's is not.
	# (Two copies of one version, the Steam trial and the normal one, run on two versions of Godot.)
	_check(s._mismatch({"engine": "4.7.9 stable"}).contains("the Steam trial and the normal one"), "a trial copy and a normal one: both are told which is which")
	s.character = {"name": "Ann"}
	s.world = {"name": "World 5"}
	m.view = "steam_host"
	_check(m._who_line().contains("You are Ann, in World 5."), "the host through Steam reads which world it is")
	s.notice = "Your friend left the game."
	_check(m._who_line().contains("Your character and your world are saved."), "and after a friend has left, that the world is saved too")
	s.notice = ""
	m.view = "choose"
	var host := WebSocketMultiplayerPeer.new()
	_check(host.create_server(24639) == OK, "a stand-in line listens")
	s.use_steam(host, true)
	_check(s.steam_way and s.hosting and s.my_index == 0 and s.peer == host, "hosting through it")
	var said: Array = s.steps().map(func(l): return str(l[1]))
	_check(said.size() == 2 and said[0].contains("Steam friends") and said[1].contains("Join a Steam friend"), "its steps speak of Steam: %s" % [said])
	var kept: WeakRef = weakref(host)
	host = null
	s.close()
	var shut_at := Time.get_ticks_msec()
	_check(s.peer == null and not s.steam_way, "closed, it is the code's way again")
	await create_timer(0.1).timeout
	var line = kept.get_ref()
	_check(line != null and line.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED, "the line is held open a moment, for the goodbye")
	line = null
	# (The moment is by the clock, and the checks run at a fixed 60 frames a second, faster than the clock: wait by it.)
	while Time.get_ticks_msec() < shut_at + Session.LET_GO_MS + 200:
		await process_frame
	line = kept.get_ref()
	_check(line == null or line.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED, "and then closed")
	line = null
	var join := WebSocketMultiplayerPeer.new()
	join.create_client("ws://127.0.0.1:24640")      # (nobody there)
	s.use_steam(join, false)
	_check(not s.hosting and s.my_index == 1 and s.tries.size() == 1, "joining through it")
	s._on_failed()
	_check(s.error == Session.STEAM_FAILED and s.peer == null, "no answer says so in its own words")
	_back_lets_go(m)
	m.queue_free()
	s.queue_free()
	await process_frame
	print("steam_link: %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)
