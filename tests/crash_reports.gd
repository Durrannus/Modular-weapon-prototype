extends SceneTree
## Crash reports (scripts/crash_reports.gd, 28 December 2026): nothing is sent from the folder, the checks or a headless
## run, nothing once the setting is off, and what is sent carries no account name, no folder named after it and no
## character's name. Sentry itself is not in the repository, so a stand-in event is used. Prints PASS / FAIL lines.
## (Sending for real was tried by hand with a packed Linux copy against a stand-in server on this computer.)
##
##   godot --headless --path . -s tests/crash_reports.gd

const CR := preload("res://scripts/crash_reports.gd")
const Settings := preload("res://scripts/settings.gd")
const Version := preload("res://scripts/version.gd")

var fails := 0
var checks := 0


## What `before_send` is given: the same calls as Sentry's own SentryEvent.
class FakeEvent:
	extends RefCounted
	var message := ""
	var values: Array = []
	var tags := {}
	func get_message() -> String:
		return message
	func set_message(m: String) -> void:
		message = m
	func get_exception_count() -> int:
		return values.size()
	func get_exception_value(k: int) -> String:
		return values[k]
	func set_exception_value(k: int, v: String) -> void:
		values[k] = v
	func set_tag(k: String, v: String) -> void:
		tags[k] = v
	var crash := false
	var fingerprint := PackedStringArray()
	func is_crash() -> bool:
		return crash
	func set_fingerprint(f: PackedStringArray) -> void:
		fingerprint = f


## What Sentry is started with: the same `set` as its own options.
class FakeOptions:
	extends RefCounted
	var given := {}
	func _set(k: StringName, v: Variant) -> bool:
		given[str(k)] = v
		return true


class Called:
	extends Node
	var called := ""


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


func _run() -> void:
	var o := FakeOptions.new()
	CR._options(o, "key")
	_check(o.given.get("auto_session_tracking") == false, "no note at each start and close: `before_send` is never asked about those")
	_check(["send_default_pii", "attach_log", "attach_screenshot", "attach_scene_tree"].all(func(k): return o.given.get(k) == false) and int(o.given.get("max_breadcrumbs", 1)) == 0, "and no names, log, pictures, scene tree or breadcrumbs")
	_check(o.given.get("before_send") is Callable, "every report is asked about first")
	var file := Settings.file
	Settings.file = "user://crash_reports_check.cfg"
	_never_here()
	_scrubbed()
	_setting_off()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.file))
	Settings.file = file
	print("crash_reports: %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _never_here() -> void:
	_check(not CR.may_start(), "not from the folder or a headless run")
	_check(not CR.start() and not CR.on, "and so it does not start")
	_check(not FileAccess.file_exists(CR.KEY_FILE), "no key in the repository")
	_check(not DirAccess.dir_exists_absolute("res://addons/sentry"), "nor Sentry's files")
	var beside: Array = preload("res://tools/make_exe.gd").SENTRY_BESIDE["windows"]
	_check(not beside.any(func(f): return "crashpad_wer" in f), "nor, in a Windows copy, the one that sends without asking")
	_check(Settings.DEFAULTS.get(CR.SETTING) == true, "on unless the player turns it off")
	var screen: Control = preload("res://scripts/ui/settings_screen.gd").new()
	_check(not screen.rows().any(func(r): return r[1] == CR.SETTING), "no Settings row in a copy that can send nothing")
	CR.in_copy_for_checks = true
	_check(screen.rows().any(func(r): return r[1] == CR.SETTING), "Settings has a row for it in a copy made with it")
	CR.in_copy_for_checks = false
	screen.free()


func _scrubbed() -> void:
	CR.anywhere = true
	OS.set_environment("USERNAME", "Brindlecombe")
	var p := Called.new()
	p.called = "Ysolde"
	p.add_to_group("player")
	root.add_child(p)
	var e := FakeEvent.new()
	e.message = "Could not save C:\\Users\\Brindlecombe\\AppData\\Roaming\\Godot\\app_userdata\\x.cfg for Ysolde"
	e.values = ["Ysolde fell at D:/Users/someone else/game", "/home/ann/aldervast/game.x86_64 by Brindlecombe", "c:/users/Pat/Downloads/test.exe"]
	var back = CR._before_send(e)
	_check(back == e, "a report goes when the setting is on")
	var all := e.message + " " + " ".join(e.values)
	_check(not "Brindlecombe" in all, "no account name: " + all)
	_check(not "Ysolde" in all, "no character's name")
	_check(not "someone" in all and not "/home/ann/" in all and not "Pat" in all, "no name in any folder")
	_check("AppData\\Roaming" in e.message and "aldervast/game.x86_64" in e.values[1], "the rest of the folder is kept")
	_check(e.tags.get("version") == str(Version.NUMBER), "the version goes with it")
	var a := FakeEvent.new()
	a.values = ["Painter 3 failed at 120, 44"]
	var b := FakeEvent.new()
	b.values = ["Painter 7 failed at 9, 1"]
	var c := FakeEvent.new()
	c.values = ["No such tile"]
	CR._before_send(a)
	CR._before_send(b)
	CR._before_send(c)
	_check(a.fingerprint == b.fingerprint and a.fingerprint != c.fingerprint, "script errors are piled by their words, numbers aside: %s %s" % [a.fingerprint, c.fingerprint])
	var crash := FakeEvent.new()
	crash.crash = true
	crash.values = ["SIGSEGV"]
	CR._before_send(crash)
	_check(crash.fingerprint.is_empty(), "a crash is left to Sentry's own piling, by its call stack")
	p.queue_free()
	CR.anywhere = false


func _setting_off() -> void:
	Settings.set_value(CR.SETTING, false)
	var e := FakeEvent.new()
	e.message = "anything"
	_check(CR._before_send(e) == null, "nothing goes once the setting is off")
	e.crash = true
	_check(CR._before_send(e) == null, "nor a crash of the game (on Windows this is all that stops one: `handler_stays`)")
	e.crash = false
	Settings.set_value(CR.SETTING, true)
	_check(CR._before_send(e) == e, "and goes again once it is on")
	e.message = "Sentry: Please enable `debug/settings/gdscript/always_track_call_stacks` in your Project Settings."
	_check(CR._before_send(e) == null, "Sentry's own word about call stacks is not sent")
