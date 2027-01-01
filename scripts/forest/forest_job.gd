extends RefCounted
## ONE HOLLOWOAK FOREST BEING LAID, on a thread of its own, while the game goes on (highlands/biomes.gd): the land from its number, a
## save's own changes done to it again, and everything its view needs (forest_ready.gd). It touches only what it makes itself
## and the pictures' files, and never the pool of threads that paints the land: it has a thread of its own, at low priority.
## `step`, on the game's own thread, first waits for that and then makes the pictures into something to show, one a call.

const ForestGen := preload("res://scripts/forest/forest_gen.gd")
const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Ready := preload("res://scripts/forest/forest_ready.gd")
const OnMap := preload("res://scripts/forest/forest_on_map.gd")
const HerbPlan := preload("res://scripts/forest/herb_plan.gd")
const Shape := preload("res://scripts/highlands/world_shape.gd")
const Breath := preload("res://scripts/breath.gd")
const StuckGoblin := preload("res://scripts/forest/stuck_goblin.gd")

static var SLOW := 0.0          # (the checks: seconds a computer dawdles before it is done)

var map: ForestMap               # once it is laid (null: not yet, or given up)
var made: Ready
var on_map: OnMap                # its colours on the maps
var favour := {}                 # the herbalist's (herb_plan.gd): worked out from the land as it was made, so nothing that is dug or felled ever moves it
var took := {}                   # how long each part took, seconds
var _stop: Array = []            # something in it: nobody wants the land any more
var _thread: Thread
var _gently := false             # the game is played meanwhile: it draws breath (breath.gd)


## `stop`: whoever holds this list may put something in it, and the land is given up. `gently`: the game is played meanwhile.
## `gates`: where the ways from the Highlands come to it (forest_ways.gd). `form`: the form it is laid in (one so far: biomes.gd `FORMS`).
## `folk`: what the save has of its people (stuck_goblin.gd: where he was).
func start(number: int, shape: Shape, changes, stop: Array = [], gently := false, gates: Array = [], form := 1, folk = null) -> void:
	_stop = stop
	_gently = gently
	_thread = Thread.new()
	_thread.start(_work.bind(number, shape.twin(), changes, gates, form, folk.get("stuck") if folk is Dictionary else null), Thread.PRIORITY_LOW)


func _work(number: int, shape: Shape, changes, gates: Array, _form: int, his_place) -> void:
	if _gently:
		Breath.begin()
	var from := Time.get_ticks_usec()
	var its := ForestGen.make(number, shape, _stop, gates)
	if its == null:
		return
	favour = HerbPlan.make(its)
	StuckGoblin.lay(its, his_place, favour.get("trails", []))      # (before the save's own changes: that his roots are cut is one of them)
	if changes is Dictionary:
		its.apply_changes(changes)
	took["land"] = float(Time.get_ticks_usec() - from) / 1000000.0
	from = Time.get_ticks_usec()
	var pictures := Ready.new()
	if not pictures.work(its, _stop):
		pictures.let_go()
		return
	took["pictures"] = float(Time.get_ticks_usec() - from) / 1000000.0
	var till := Time.get_ticks_msec() + int(SLOW * 1000.0)
	while Time.get_ticks_msec() < till and _stop.is_empty():
		OS.delay_msec(20)
	on_map = OnMap.lay(its)
	map = its
	made = pictures
	Breath.done()


## True once all of it is there.
func step() -> bool:
	if _thread != null:
		if _thread.is_alive():
			return false
		_thread.wait_to_finish()
		_thread = null
	return made != null and made.step()


## The same with the game standing still (a world that is opened with the forest in it already): the land and what its view
## needs, but for what only the game's own thread may do.
func wait() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


## Nobody wants it any more (the game is closing).
func give_up() -> void:
	_stop.append(true)
	if _gently:
		Breath.hurry()
	wait()
	if made != null:
		made.let_go()
	made = null
	map = null
