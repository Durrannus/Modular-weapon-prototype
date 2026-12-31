extends RefCounted
## OPENING A HIGHLANDS WORLD WHILE THE LOADING SCREEN PLAYS (version 141; the menus kit's walker "loops for as long as
## the land takes", and until now the land was made, and its first view painted, in one go on the main thread with the
## screen standing still).
##
## The game is made but NOT put in the tree. Then, with the main thread free to draw:
##   "land"   `game.lay_land()` runs on a thread of its own: the land from its number, the plans, what is stood on it,
##            a save's digging. It reads the kit's pictures and books (`Painter.load_kit()`, `Art.json`: locked) and
##            touches nothing else that the main thread uses.
##   "paint"  the chunks of the first view (where the players will stand: `LandView.wanted_in`) are painted on the
##            painting threads, each from its own copy of the land (`LandMap.frozen()`), as the view's own jobs are.
##            Never every thread at once: one is always left free (`in_flight()`), because the engine's own tick waits
##            on the same pool (version 140's freeze). They run at high priority, so more of them paint at once than
##            the view's own low-priority jobs did: the wait is shorter, not longer.
##   "done"   `game.first_view` holds those pictures; `boot.gd` adds the game to the tree, and its `_ready` makes the
##            nodes and puts the pictures up without asking for them again. A chunk this missed is asked for as ever.
##
## The same number gives the same land and the same pictures whichever way a world is opened:
## tests/highlands_opening.gd.

const LandMap := preload("res://scripts/highlands/land_map.gd")
const LandView := preload("res://scripts/highlands/land_view.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")

var game                         # the Highlands game being opened (scripts/highlands/highlands.gd)
var stage := "idle"              # "land", "paint", "done"
var times := {}                  # how long each stage took, in seconds (the checks and the loading screen's own note)
var _thread: Thread
var _todo: Array = []            # the first view's chunks not asked for yet: [Vector2i], nearest the middle first
var _flying := {}                # chunk key -> its task
var _lock := Mutex.new()
var _made := {}                  # chunk key -> [picture, light], filled by the painting threads
var _from := 0


func start(g) -> void:
	game = g
	game.begin()
	stage = "land"
	_from = Time.get_ticks_usec()
	_thread = Thread.new()
	_thread.start(game.lay_land)


## Moves the work on. Call it once a frame; true once the game can go in the tree.
func tick() -> bool:
	if stage == "land":
		if _thread.is_alive():
			return false
		_thread.wait_to_finish()
		_thread = null
		_lap("land")
		_todo = first_chunks(game.map)
		stage = "paint"
	if stage == "paint":
		for key in _flying.keys():
			if WorkerThreadPool.is_task_completed(_flying[key]):
				WorkerThreadPool.wait_for_task_completion(_flying[key])
				_flying.erase(key)
		while _flying.size() < in_flight() and not _todo.is_empty():
			var at: Vector2i = _todo.pop_front()
			var key := LandMap.chunk_key(at.x, at.y)
			_flying[key] = WorkerThreadPool.add_task(_paint.bind(key, at.x, at.y, game.map.frozen()), true)
		if not _flying.is_empty():
			return false
		_lap("paint")
		game.first_view = _made
		_made = {}
		stage = "done"
	return stage == "done"


## Waits for whatever is under way and gives it up (the screen changed while the land was being made).
func abandon() -> void:
	if _thread != null:
		game.given_up.append(true)          # (another biome that is being laid beside it stops at its next step)
		_thread.wait_to_finish()
		_thread = null
	_todo.clear()
	for key in _flying:
		WorkerThreadPool.wait_for_task_completion(_flying[key])
	_flying.clear()
	_made = {}
	stage = "idle"


## The same work with the screen standing still (the checks).
func finish() -> void:
	while not tick():
		OS.delay_msec(2)


func _lap(what: String) -> void:
	var now := Time.get_ticks_usec()
	times[what] = float(now - _from) / 1000000.0
	_from = now


## How many of these pictures may be painted at once: every thread of the pool but one.
static func in_flight() -> int:
	return maxi(LandView.pool_threads() - 1, 1)


## The chunks the view will want the moment the game starts, nearest the middle of the screen first: the players
## stand round `map.spawn`, and the camera starts on their middle.
static func first_chunks(map: LandMap) -> Array:
	var mid: Vector2 = Vector2(map.spawn) * LandView.TILE
	var want := LandView.wanted_in(Rect2(mid - CameraRig.VIEW * 0.5, CameraRig.VIEW))
	var out: Array = []
	for cy in range(want.position.y, want.end.y):
		for cx in range(want.position.x, want.end.x):
			out.append(Vector2i(cx, cy))
	var c: Vector2 = mid / LandView.CHUNK - Vector2(0.5, 0.5)
	out.sort_custom(func(a: Vector2i, b: Vector2i): return Vector2(a).distance_squared_to(c) < Vector2(b).distance_squared_to(c))
	return out


## Runs on a painting thread.
func _paint(key: int, cx: int, cy: int, m: LandMap) -> void:
	var made := LandView.paint_one(m, cx, cy)
	_lock.lock()
	_made[key] = made
	_lock.unlock()
