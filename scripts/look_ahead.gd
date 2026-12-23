extends Node
## Gets the body's pictures ready before they are needed, on threads of their own (23 December 2026): every blow of every
## weapon a character carries. Without it the first turn to a weapon in a fight, and the first swing with it, had to read
## and colour its sheets there and then (up to a tenth of a second in a cloud machine's window). One of these hangs in
## each game (game_base.gd `ahead`): it starts AT_ONCE sheets at a time and makes one finished sheet a frame into a
## texture, the part only the game's own thread may do. Whoever needs a sheet before its turn makes it at once, as ever.
## Only pictures: nothing in the game's rules waits for it or asks it.

const Look := preload("res://scripts/look.gd")

const AT_ONCE := 2

var waiting: Array = []       # [[sheet, look], ...], still to start
var flying := {}              # a task's number -> [sheet, look, [the picture it makes]]


## These sheets, for this look (those that are there already are passed over).
func want(sheets: Array, look: Dictionary) -> void:
	for rel in sheets:
		if not Look.has(rel, look):
			waiting.append([rel, look])
	set_process(not (waiting.is_empty() and flying.is_empty()))


func busy() -> bool:
	return not (waiting.is_empty() and flying.is_empty())


func _ready() -> void:
	set_process(busy())


func _process(_delta: float) -> void:
	for id in flying:
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			var job: Array = flying[id]
			flying.erase(id)
			Look.keep(job[0], job[1], job[2][0])
			break
	while flying.size() < AT_ONCE and not waiting.is_empty():
		var next: Array = waiting.pop_front()
		if Look.has(next[0], next[1]):
			continue
		# (What it reads of the game's own lists is copied out here; the thread only has its plan and the files.)
		var plan := Look.plan(next[0], next[1])
		var out: Array = [null]
		flying[WorkerThreadPool.add_task(func(): out[0] = Look.painted(plan))] = [next[0], next[1], out]
	set_process(busy())


func _exit_tree() -> void:
	for id in flying:
		WorkerThreadPool.wait_for_task_completion(id)
	flying.clear()
	waiting.clear()
