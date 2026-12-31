extends RefCounted
## A long piece of work on a thread of its own, while the game is played beside it, draws breath now and then: for every
## moment it works it rests REST times as long. So on a computer whose every core is busy (a small one, or one that draws without a
## graphics card) the picture hardly slows while it goes on; and as long as the game has something more pressing on its other
## threads (`give_way`: the land that somebody walks toward is being painted) it waits, LONGEST at a time. The work says `begin` and `done`, and asks `take` often: once a row
## of tiles. For any other thread that comes by the same lines (a world being opened, the checks) `take` does nothing.

const WORK := 1000                   # microseconds at a stretch
const LONGEST := 400                  # milliseconds
static var REST := 2.0

static var give_way := false
static var _who := -1                 # the thread that rests (one at a time; another works on without)
static var _from := 0


static func begin() -> void:
	_from = Time.get_ticks_usec()
	_who = OS.get_thread_caller_id()


static func done() -> void:
	if _who == OS.get_thread_caller_id():
		hurry()


## Whoever waits for the work wants it over with (the game is closing).
static func hurry() -> void:
	_who = -1


static func take() -> void:
	if _who != OS.get_thread_caller_id():
		return
	var worked := Time.get_ticks_usec() - _from
	if worked >= WORK:
		OS.delay_usec(int(worked * REST))
		var till := Time.get_ticks_msec() + LONGEST
		while give_way and _who >= 0 and Time.get_ticks_msec() < till:
			OS.delay_msec(4)
		_from = Time.get_ticks_usec()
