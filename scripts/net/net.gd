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
## is the stopped game. (Online the session stops the tree itself while it waits for the other player: not a screen.)
static func screen_up(tree: SceneTree) -> bool:
	return session.menu_open() if online() else tree.paused


## Sends something this player did in a menu (changed their sword, closed the
## forge) to both computers, to happen on the same tick. Does nothing offline.
static func command(cmd: Array) -> void:
	if online():
		session.command(cmd)
