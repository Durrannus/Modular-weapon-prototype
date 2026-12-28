extends Node
## PLAYING TOGETHER THROUGH STEAM (28 December 2026; README "Joining a friend through Steam"; Darren's "Yes to both").
## A copy made on GodotSteam's runner (`tools/addons/fetch.sh`, `tools/make_exe.gd` `template=` and `steam=`) has Steam
## built in. When Steam is running on the computer, the "Play online" screen offers to host for Steam friends and lists
## the friends who are hosting, and the connection goes through Steam's own relay: no code, no router, no firewall. The
## join code stays as it was, for a copy without Steam or a friend not on Steam.
##
## Until the game has its own page on Steam it uses Valve's shared test app, 480 ("Spacewar"): that is what Steam shows
## friends you are playing, and only friends whose game says Aldervast and the same version are listed (`TAG`).
##
## Nothing here is asked for by a rule of the game: it only makes the connection (a `SteamMultiplayerPeer`) and hands
## it to the session (`session.gd` `use_steam`), which plays exactly as it does over the join code. Nothing names a
## Steam class in the code either (`Engine.has_singleton`, `ClassDB.instantiate`), so the same scripts run in a copy
## without Steam, and in the checks.

const Net := preload("res://scripts/net/net.gd")

const APP := 480                      # Valve's test app, until Aldervast has its own
const TAG := "aldervast"              # a lobby's "game" data: Spacewar is everybody's, so ours are told apart by this
const MOST := 4                       # room in a lobby (the session turns a third away itself, with words)
const FRIENDS := 4                    # Steam's k_EFriendFlagImmediate: real friends only
const LOBBY_FRIENDS := 1              # Steam's k_ELobbyTypeFriendsOnly
const LOOK_EVERY := 2.0               # seconds between looks at which friends are hosting
const PORT := 0                       # the peer's own "virtual port" on Steam

signal changed                        # something the "Play online" screen shows has changed
signal hosted(peer: Object)           # a lobby is made and the peer listens: hand it to the session
signal joining(peer: Object)          # a friend's game was picked and the peer is on its way there

static var link: Node = null          # the one there is, made the first time `get_link` is asked

var started := false                  # Steam answered at `steamInitEx`
var why := ""                         # when it did not, why, in a player's words ("" when nothing went wrong)
var lobby := 0                        # the lobby this computer is in (0 none)
var owner_id := 0                     # whose lobby that is (this computer's own when hosting)
var hosting := false
var friends: Array = []               # [{id, name, lobby}]: friends hosting a game of ours, refreshed every `LOOK_EVERY`
var _look_t := 0.0
var _version := ""                    # what a lobby says of our copy (the corner's version number and the build)
var _waiting_lobby := 0               # asked to join this lobby; its answer comes as `lobby_joined`


## Is Steam built into this copy at all?
static func built_in() -> bool:
	return Engine.has_singleton("Steam") and ClassDB.class_exists("SteamMultiplayerPeer")


## The one link, started the first time (only ever when the "Play online" screen asks: nobody is shown playing
## "Spacewar" who did not go there).
static func get_link(tree: SceneTree, version: String) -> Node:
	if not built_in():
		return null
	if link == null or not is_instance_valid(link):
		link = new()
		link.name = "SteamLink"
		link._version = version
		tree.root.add_child(link)
		link._start()
	return link


## Steam built in, running and answering: the "Play online" screen shows its rows only then.
static func usable() -> bool:
	return link != null and is_instance_valid(link) and link.started


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # (the session stops the tree while it waits: Steam must still be heard)


func _start() -> void:
	var steam: Object = Engine.get_singleton("Steam")
	var got = steam.call("steamInitEx", APP, false)
	var status := int((got as Dictionary).get("status", -1)) if got is Dictionary else -1
	started = status == 0 and bool(steam.call("loggedOn"))
	if not started:
		why = "Steam is not running, or you are not signed in to it." if status != 0 else "Steam is offline."
		return
	steam.connect("lobby_created", _on_lobby_created)
	steam.connect("lobby_joined", _on_lobby_joined)
	# (Not Steam's own "Join game" (join_requested): it would join from any screen, in the middle of a game or before a
	# character is picked. Friends join from the "Join a Steam friend" page.)


func _process(delta: float) -> void:
	if not started:
		return
	Engine.get_singleton("Steam").call("run_callbacks")
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = LOOK_EVERY
		_look_for_friends()
		# (The session closed or ended: nobody is to be shown a game that is not there any more.)
		if lobby != 0 and _waiting_lobby == 0 and not (is_instance_valid(Net.session) and Net.session.steam_way):
			leave()
			changed.emit()


# --- Hosting --------------------------------------------------------------------------------

## Makes a lobby that only friends can see; `hosted` comes once it is made.
func host() -> bool:
	if not started:
		return false
	leave()
	why = ""
	hosting = true
	Engine.get_singleton("Steam").call("createLobby", LOBBY_FRIENDS, MOST)
	changed.emit()
	return true


func _on_lobby_created(result: int, id: int) -> void:
	if not hosting or lobby != 0:
		# (An answer that came after "Stop hosting", or after a newer lobby: nobody may be shown a game that is not there.)
		if result == 1 and id != 0 and id != lobby:
			Engine.get_singleton("Steam").call("leaveLobby", id)
		return
	if result != 1 or id == 0:          # (1 = k_EResultOK)
		hosting = false
		why = "Steam could not make a game for your friends (Steam said %d). Try again, or use the code." % result
		changed.emit()
		return
	var steam: Object = Engine.get_singleton("Steam")
	lobby = id
	owner_id = int(steam.call("getSteamID"))
	steam.call("setLobbyData", id, "game", TAG)
	steam.call("setLobbyData", id, "version", _version)
	steam.call("setLobbyData", id, "name", str(steam.call("getPersonaName")))
	steam.call("setLobbyJoinable", id, true)
	var peer: Object = ClassDB.instantiate("SteamMultiplayerPeer")
	_quick(peer)
	if int(peer.call("create_host", PORT)) != OK:
		why = "Steam would not let this computer host. Try again, or use the code."
		leave()
		changed.emit()
		return
	hosted.emit(peer)
	changed.emit()


# --- Joining --------------------------------------------------------------------------------

## The friends hosting a game of ours with the same version: they are what the screen lists.
func _look_for_friends() -> void:
	var steam: Object = Engine.get_singleton("Steam")
	var found: Array = []
	for k in int(steam.call("getFriendCount", FRIENDS)):
		var id := int(steam.call("getFriendByIndex", k, FRIENDS))
		var played = steam.call("getFriendGamePlayed", id)
		if not played is Dictionary or int(played.get("id", 0)) != APP:
			continue
		var their_lobby := int(played.get("lobby", 0))
		if their_lobby == 0:
			continue
		# (A lobby's data is known only once Steam has been asked for it; until then the friend is listed as found.)
		if steam.has_method("requestLobbyData"):
			steam.call("requestLobbyData", their_lobby)
		var game := str(steam.call("getLobbyData", their_lobby, "game"))
		if game != "" and game != TAG:
			continue
		var version := str(steam.call("getLobbyData", their_lobby, "version"))
		found.append({"id": id, "name": str(steam.call("getFriendPersonaName", id)), "lobby": their_lobby, "same": version == "" or version == _version, "version": version})
	if found != friends:
		friends = found
		changed.emit()


## Joins a friend's lobby; the peer goes to its owner once Steam has let this computer in (`joining`).
func join(friend: Dictionary) -> bool:
	if not started:
		return false
	leave()
	why = ""
	_waiting_lobby = int(friend.get("lobby", 0))
	if _waiting_lobby == 0:
		return false
	Engine.get_singleton("Steam").call("joinLobby", _waiting_lobby)
	changed.emit()
	return true


func _on_lobby_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if id == lobby or (hosting and lobby == 0):
		return                          # (the host's own lobby: Steam says it joined the lobby it made)
	if hosting or id != _waiting_lobby:
		# (A friend's lobby whose answer came after "Back" or another pick: out of it again at once.)
		if response == 1:
			Engine.get_singleton("Steam").call("leaveLobby", id)
		return
	_waiting_lobby = 0
	if response != 1:                   # (1 = k_EChatRoomEnterResponseSuccess)
		why = "Steam did not let you into your friend's game (it said %d). They may have stopped hosting." % response
		changed.emit()
		return
	var steam: Object = Engine.get_singleton("Steam")
	lobby = id
	owner_id = int(steam.call("getLobbyOwner", id))
	var theirs := str(steam.call("getLobbyData", id, "version"))
	if theirs != "" and theirs != _version:
		why = "Your friend has another version of the game (%s, and yours is %s). You both need the same one." % [theirs, _version]
		leave()
		changed.emit()
		return
	var peer: Object = ClassDB.instantiate("SteamMultiplayerPeer")
	_quick(peer)
	if int(peer.call("create_client", owner_id, PORT)) != OK:
		why = "Steam could not start the way to your friend's computer. Try again, or use the code."
		leave()
		changed.emit()
		return
	joining.emit(peer)
	changed.emit()


# --- Both ------------------------------------------------------------------------------------

## Leaves the lobby (the session closes the connection itself).
func leave() -> void:
	if started and lobby != 0:
		Engine.get_singleton("Steam").call("leaveLobby", lobby)
	lobby = 0
	owner_id = 0
	hosting = false
	_waiting_lobby = 0


## Every press goes at once, not gathered up for a few milliseconds: the game sends a little every tick. (Not "no delay":
## Steam then drops an unreliable message it cannot send at once, and that flag is not allowed on reliable ones.)
static func _quick(peer: Object) -> void:
	peer.call("set_no_nagle", true)


func _exit_tree() -> void:
	leave()
	if link == self:
		link = null
