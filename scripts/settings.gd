## The player's settings (version 135, the new Settings screen: scripts/ui/settings_screen.gd). Kept on this computer
## in user://settings.cfg, read once at the start (boot.gd) and written each time one is changed. Claude's choices:
## what is kept and where (the build kit says only which rows the Game tab has).
extends RefCounted

const DamageNumber := preload("res://scripts/fx/damage_number.gd")
const Words := preload("res://scripts/fx/words.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const Rumble := preload("res://scripts/rumble.gd")

const PATH := "user://settings.cfg"
const DEFAULTS := {"damage_numbers": true, "words": false, "shake": 1.0, "rumble": 1.0, "fullscreen": true, "music": 1.0, "sounds": 1.0, "voices": 1.0, "crash_reports": true}

static var values := DEFAULTS.duplicate()
static var file := PATH     # (the checks keep theirs elsewhere)


## Reads what was kept (what is missing keeps its default) and puts it into the game. The window is only changed when
## full screen was set in Settings: otherwise the game opens as it always has (full screen, project.godot).
static func start() -> void:
	var cfg := ConfigFile.new()
	var window := false
	if cfg.load(file) == OK:
		for key in DEFAULTS:
			values[key] = cfg.get_value("settings", key, DEFAULTS[key])
		window = cfg.has_section_key("settings", "fullscreen")
	apply(window)


## What the game does now (a lab line may have changed the words since the start).
static func get_value(key: String):
	if key == "words":
		return Words.SHOWN == 1
	if key == "fullscreen" and DisplayServer.get_name() != "headless":
		return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN    # (F11 changes it too)
	return values.get(key, DEFAULTS.get(key))


## Changes one, puts it into the game and keeps it.
static func set_value(key: String, v) -> void:
	values[key] = v
	apply(key == "fullscreen")
	var cfg := ConfigFile.new()
	for k in values:
		cfg.set_value("settings", k, values[k])
	cfg.save(file)


## Puts every setting into the game (the window too when `window`: not on every change, a window that is already
## fullscreen by F11 is left alone).
static func apply(window := false) -> void:
	DamageNumber.SHOWN = bool(values["damage_numbers"])
	Words.SHOWN = 1 if bool(values["words"]) else 0
	CameraRig.SHAKE = clampf(float(values["shake"]), 0.0, 1.0)
	Rumble.set_strength(float(values["rumble"]))
	_volume("Music", float(values["music"]))
	_volume("Sounds", float(values["sounds"]))
	_volume("Voices", float(values["voices"]))
	if window and DisplayServer.get_name() != "headless":
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if bool(values["fullscreen"]) != full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if bool(values["fullscreen"]) else DisplayServer.WINDOW_MODE_WINDOWED)


## The sound bus `name` ("Music", "Sounds", "Voices": version 136), made the first time it is asked for, sending to the master bus.
static func bus(name: String) -> StringName:
	if AudioServer.get_bus_index(name) < 0:
		AudioServer.add_bus()
		var k := AudioServer.bus_count - 1
		AudioServer.set_bus_name(k, name)
		AudioServer.set_bus_send(k, "Master")
	return StringName(name)


static func _volume(name: String, share: float) -> void:
	var k := AudioServer.get_bus_index(bus(name))
	AudioServer.set_bus_volume_db(k, linear_to_db(maxf(share, 0.0001)))
	AudioServer.set_bus_mute(k, share <= 0.001)
