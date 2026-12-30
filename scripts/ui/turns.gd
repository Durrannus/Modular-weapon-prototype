extends RefCounted
## THE MOUSE WHEEL OVER A LIST LONGER THAN ITS SCREEN, one rule for every list (version 172; Darren, 29 December:
## "scrolling through menus like building menu fights with mouse, make mouse unable to scroll and just scroll wheel",
## "pips shop cant scroll eiother"):
## - the wheel moves WHAT IS SHOWN, one line for each click of it, and stops at both ends;
## - pointing at something picks it and never moves the list;
## - the picked thing keeps its place on the screen under a turn, so it is still the one under the mouse;
## - the keys and a controller move the pick, and the list goes after it.


## -1 for a turn of the wheel up, 1 for one down, 0 for anything else.
static func way(event: InputEvent) -> int:
	if event is InputEventMouseButton and event.is_pressed():
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_WHEEL_UP: return -1
			MOUSE_BUTTON_WHEEL_DOWN: return 1
	return 0


## The first line shown after a turn, of `lines` in all with `shown` of them on the screen.
static func top(was: int, by: int, shown: int, lines: int) -> int:
	return clampi(was + by, 0, maxi(lines - shown, 0))
