extends Node
## CRASH AND ERROR REPORTS FROM THE TESTERS' COPIES (28 December 2026; README "Crash reports"; Darren's "Yes to both").
## When a tester's game crashes, or a script goes wrong, Sentry (sentry.io, its free plan) is told what broke and where,
## so it can be fixed without anybody having to describe it. Sentry for Godot 2.6.1 is a GDExtension that lives beside
## the exe; it is NOT in this repository: `tools/addons/fetch.sh` fetches it and `tools/make_exe.gd` (`sentry=`,
## `sentry_key=`) packs it with the project's key. Without those, nothing here does anything.
##
## Sent only from a packed copy (`OS.has_feature("template")`), never from the editor, the checks, a headless run or the
## bot, never when the key is missing, and never once "Send crash reports" in Settings is off (`Settings` key
## "crash_reports"; turning it off stops what is not yet sent: `before_send`). What is sent carries no name: no account
## name, no folder with a name in it, no character's name, no IP, no screenshot, no log, no scene tree (`_scrub`).
##
## Looks only: no rule of the game may read this, and it is never in `net_state()`.

const Settings := preload("res://scripts/settings.gd")
const Version := preload("res://scripts/version.gd")

const EXTENSION := "res://addons/sentry/sentry.gdextension"
const KEY_FILE := "res://crash_key.txt"           # written into the pack by make_exe, never kept in the repository
const SETTING := "crash_reports"
const WHERE := "tester"                           # Sentry's "environment": which copies these are

static var on := false                            # Sentry is running in this copy
static var anywhere := false                      # the checks may start it outside a packed copy (tests/crash_reports.gd)
static var key_for_checks := ""                   # and give a key of their own (a fake place on this computer)
static var in_copy_for_checks := false            # (a check looks at the Settings row, which only such a copy shows)
static var _names: Array = []                     # what to take out of anything sent (`_scrub`)


var _look_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS     # (Settings opens over a stopped game)
	start.call_deferred()        # after boot.gd has read the player's settings


## Turned off in Settings: Sentry is shut at once, its crash handler too; turned on again, it starts at the next start of
## the game. On Windows it is NOT shut (`handler_stays`): there its crash handler can't be taken out of a running game,
## and once Sentry is shut nobody asks `_before_send` any more, so a crash went out although reports were off (found
## with a crash made on purpose in the packed Windows copy, 28 December). Left running, every report and every crash
## asks `_before_send` first, and that lets nothing through while the setting is off.
func _process(delta: float) -> void:
	_look_t -= delta
	if on and _look_t <= 0.0:
		_look_t = 0.5
		_names = _private_words()
		if not anywhere and not bool(Settings.get_value(SETTING)) and not handler_stays():
			stop()


static func handler_stays() -> bool:
	return OS.has_feature("windows")


## Starts Sentry when this copy may send. True when it is running.
static func start() -> bool:
	if on:
		return true
	if not may_start():
		return false
	var key := key_for_checks if key_for_checks != "" else _key()
	if key == "" or not FileAccess.file_exists(EXTENSION):
		return false
	# Sentry would start itself from project settings: it is started here instead, with the settings below.
	ProjectSettings.set_setting("sentry/options/auto_init", false)
	if not Engine.has_singleton("SentrySDK"):
		GDExtensionManager.load_extension(EXTENSION)
	if not Engine.has_singleton("SentrySDK"):
		return false
	_names = _private_words()
	var sdk: Object = Engine.get_singleton("SentrySDK")
	sdk.call("init", func(o): _options(o, key))
	on = bool(sdk.call("is_enabled"))
	return on


## Was this copy made with crash reports in it? Settings shows its row only then: in a copy that can send nothing, a
## row that says "Send crash reports: On" would not be true.
static func in_copy() -> bool:
	return in_copy_for_checks or (FileAccess.file_exists(KEY_FILE) and FileAccess.file_exists(EXTENSION))


## A packed copy, with a window, with the setting on (or a check that asked for it).
static func may_start() -> bool:
	if anywhere:
		return true
	if not OS.has_feature("template") or DisplayServer.get_name() == "headless":
		return false    # (the bot and the checks run headless, from the folder)
	return bool(Settings.get_value(SETTING))


## Stops it (Settings, or the game closing).
static func stop() -> void:
	if on and Engine.has_singleton("SentrySDK"):
		Engine.get_singleton("SentrySDK").call("close")
	on = false


static func _key() -> String:
	if not FileAccess.file_exists(KEY_FILE):
		return ""
	return FileAccess.get_file_as_string(KEY_FILE).strip_edges()


static func _options(o: Object, key: String) -> void:
	o.set("dsn", key)
	o.set("release", "aldervast@%d" % Version.NUMBER)
	o.set("environment", WHERE)
	o.set("send_default_pii", false)
	o.set("attach_log", false)
	o.set("attach_screenshot", false)
	o.set("attach_scene_tree", false)
	o.set("max_breadcrumbs", 0)     # a breadcrumb keeps an error's words as they were: `before_send` cannot reach them
	o.set("traces_sample_rate", 0.0)
	# No note at each start and close ("sessions": how many games ended without a crash). Nobody asks `_before_send` about
	# those, so on Windows the closing one still went with reports turned off (found in the packed copy, 29 December).
	o.set("auto_session_tracking", false)
	o.set("before_send", _before_send)


## Every report passes through here last, a crash of the game too: nothing goes once the setting is off, and the private words are taken out.
## It may run on any thread (an error on a painting thread): it reads only what the main thread keeps ready (`_names`,
## made again every half second), and nothing in it may raise an error, which would be a report of its own.
static func _before_send(event: Object) -> Variant:
	if not anywhere and not bool(Settings.values.get(SETTING, true)):
		return null
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		_names = _private_words()
	if _sentry_own(event):
		return null
	event.call("set_message", _scrub(str(event.call("get_message"))))
	for k in int(event.call("get_exception_count")):
		event.call("set_exception_value", k, _scrub(str(event.call("get_exception_value", k))))
	event.call("set_tag", "version", "%d" % Version.NUMBER)
	if not bool(event.call("is_crash")) and int(event.call("get_exception_count")) > 0:
		event.call("set_fingerprint", _group(str(event.call("get_exception_value", 0))))
	return event


## Which pile a script error goes in on Sentry's page: by its words, numbers left out. (Without call stacks every
## script error looks the same to Sentry, so it put them all in one pile: tried on the real project 28 December.)
static func _group(said: String) -> PackedStringArray:
	return PackedStringArray(["script-error", RegEx.create_from_string("[0-9]+").sub(said, "#", true)])


## Sentry's own word at every start, that script call stacks are not kept: they are left off on purpose (they cost
## about 3 to 10 per cent of the scripts' time in every copy, measured 28 December), so it is not sent.
static func _sentry_own(event: Object) -> bool:
	var said := str(event.call("get_message"))
	if int(event.call("get_exception_count")) > 0:
		said = str(event.call("get_exception_value", 0))
	return said.begins_with("Sentry:")


## A line with the computer's account name, the folders named after it and the characters' names taken out.
static func _scrub(text: String) -> String:
	for w in _names:
		text = text.replace(w, "<name>")
	return _scrub_folders(text)


## C:\Users\<anyone>\ and /home/<anyone>/ (and /Users/<anyone>/), whatever the account is called (spaces too: a
## path that stops there takes the rest of the line with it, which is more than needed, never less).
static func _scrub_folders(text: String) -> String:
	var re := RegEx.create_from_string("(?i)([A-Z]:[\\\\/](?:Users|Documents and Settings)[\\\\/])[^\\\\/\"'\\n]+|(/(?:home|Users)/)[^/\"'\\n]+")
	var out := ""
	var at := 0
	for m in re.search_all(text):
		out += text.substr(at, m.get_start() - at) + (m.get_string(1) if m.get_string(1) != "" else m.get_string(2)) + "<name>"
		at = m.get_end()
	return out + text.substr(at)


## The account's name and every character's name in this game now (longest first, so "Ann" never cuts "Anna").
static func _private_words() -> Array:
	var words := {}
	for env in ["USERNAME", "USER", "LOGNAME", "COMPUTERNAME", "HOSTNAME"]:
		var w := OS.get_environment(env).strip_edges()
		if w.length() >= 2:
			words[w] = true
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		for p in tree.get_nodes_in_group("player"):
			var called = p.get("called")
			if called is String and called.strip_edges().length() >= 2:
				words[called.strip_edges()] = true
	var list := words.keys()
	list.sort_custom(func(a, b): return a.length() > b.length())
	return list
