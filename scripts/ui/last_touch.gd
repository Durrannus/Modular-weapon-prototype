extends RefCounted
## WHAT WAS TOUCHED LAST, a controller or the keyboard and mouse, for the screens that are nobody's own (the pause menu and
## the settings): their button pictures follow it (version 169). A player's own screens ask `input.on_pad()` instead.
## Whoever shows such a screen feeds it every event; the rule is player_input.gd `feed`'s.

static var _pad := 0                 # 1 a controller, -1 the keyboard or the mouse, 0 nothing yet


## Notes an event. True if the pictures have to change.
static func feed(event: InputEvent) -> bool:
	var before := on_pad()
	if event is InputEventJoypadButton or event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4:
		_pad = 1
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion and (event as InputEventMouseMotion).relative != Vector2.ZERO:
		_pad = -1
	return on_pad() != before


## Before anything has been touched: a controller, if one is plugged in.
static func on_pad() -> bool:
	return _pad > 0 or _pad == 0 and not Input.get_connected_joypads().is_empty()
