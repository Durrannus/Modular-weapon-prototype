extends RefCounted
## Everything the Highlands game holds, written down a few times a second, so that two computers' notes can be laid side
## by side (tests/online_diff.py) and the FIRST number that differs is named, with the script it belongs to. The session's
## own checksum says that two games have drifted apart; this says where it began.
##
## It walks from the game through every script's own variables. What only one computer has (its screens, its camera, the
## painted land) is left out, and only what changed since the last look is written: `tick <tab> script:variable <tab>
## path <tab> value`.

const Nav := preload("res://scripts/highlands/nav.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")

## Variables that belong to one computer: its screens, camera, painting and sounds.
const NOT := ["land", "rig", "hud", "build_menu", "pause_menu", "lab_screen", "charts", "chart", "music", "tunes", "packs", "hall",
	"snowfall", "first_view", "note_panel", "fx_layer", "fx_parent", "weapon_group", "ghost_group", "light", "draft", "inputs", "input",
	"game", "world", "homes_view", "screen", "_tex", "book", "sheet", "boxes", "ui"]
const TOO_DEEP := 9

var file: FileAccess
var last := {}                  # path -> the hash of what was written for it
var names := {}                 # script -> its variables
var seen := {}
var tick := 0
var lines := 0


func _init(path: String) -> void:
	file = FileAccess.open(path, FileAccess.WRITE)


func take(at_tick: int, game: Node) -> void:
	tick = at_tick
	seen = {}
	_object("game", game, 0)
	var n := 0
	for group in ["foes", "arrows", "enemies"]:
		n = 0
		for e in game.get_tree().get_nodes_in_group(group):
			if is_instance_valid(e) and not e.is_queued_for_deletion():
				_object("%s[%d]" % [group, n], e, 1)
				n += 1
		_write("count:" + group, group + ".count", str(n))
	file.flush()


func _write(what: String, path: String, value: String) -> void:
	var h := value.hash()
	if last.get(path) == h:
		return
	last[path] = h
	lines += 1
	file.store_line("%d\t%s\t%s\t%s" % [tick, what, path, value.replace("\n", " ").replace("\t", " ").left(200) + ("" if value.length() <= 200 else " #%d" % h)])


func _vars_of(o: Object) -> Array:
	var s = o.get_script()
	if not names.has(s):
		var out: Array = []
		for p in o.get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and not (str(p["name"]) in NOT) and int(p["type"]) != TYPE_CALLABLE and int(p["type"]) != TYPE_SIGNAL:
				out.append(str(p["name"]))
		names[s] = out
	return names[s]


static func _short(o: Object) -> String:
	var s = o.get_script()
	if s == null:
		return o.get_class()
	var path := str(s.resource_path)
	return path.get_file().get_basename() if path != "" else "inner(%s)" % ",".join((s as Script).get_script_property_list().slice(1, 4).map(func(p): return str(p["name"])))


func _object(path: String, o: Object, deep: int) -> void:
	if o == null or not is_instance_valid(o):
		return
	seen[o.get_instance_id()] = path
	var who := _short(o)
	if o is Node2D:
		_write(who + ":@at", path + "@at", var_to_str(o.global_position if o.is_inside_tree() else o.position))
	if o is LandMap:
		_write("map:changes", path + "@changes", var_to_str(o.changes()))
		_write("map:mark", path + "@mark", str(o.mark()))
		_write("map:things", path + "@things", str(o.things.size()))
		_write("map:age", path + "@age", var_to_str(o.age))
		return
	if o is Nav:
		return
	for name in _vars_of(o):
		_value(who + ":" + name, path + "." + name, o.get(name), deep + 1)


func _plain(v) -> bool:
	match typeof(v):
		TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			return false
		TYPE_ARRAY:
			for x in v:
				if not _plain(x):
					return false
		TYPE_DICTIONARY:
			for k in v:
				if not _plain(k) or not _plain(v[k]):
					return false
	return true


func _value(what: String, path: String, v, deep: int) -> void:
	match typeof(v):
		TYPE_NIL:
			_write(what, path, "null")
		TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
			return
		TYPE_OBJECT:
			if not is_instance_valid(v):
				_write(what, path, "gone")
				return
			if v is RandomNumberGenerator:
				_write(what, path, "dice %d" % v.state)
				return
			if v is Resource and v.get_script() == null:
				return
			if seen.has(v.get_instance_id()):
				_write(what, path, "-> " + str(seen[v.get_instance_id()]))
				return
			if v.get_script() == null:
				if v is Node2D:
					_write(what + "@at", path + "@at", var_to_str(v.position) + " " + str(v.visible))
				return
			if deep < TOO_DEEP:
				_object(path, v, deep)
		TYPE_ARRAY:
			_write(what + "#", path + "#", str(v.size()))
			if _plain(v):
				_write(what, path, var_to_str(v))
			elif deep < TOO_DEEP:
				for i in v.size():
					_value(what, "%s[%d]" % [path, i], v[i], deep + 1)
		TYPE_DICTIONARY:
			if _plain(v):
				_write(what, path, var_to_str(v))
			elif deep < TOO_DEEP:
				_write(what + "#", path + "#", str(v.size()))
				var k := 0
				for key in v:
					var called := str(key) if not (key is Object) else "#%d" % k
					if not (called in NOT):
						_value(what + "." + called if not (key is Object or key is int or key is Vector2i) else what, "%s.%s" % [path, called], v[key], deep + 1)
					k += 1
		_:
			_write(what, path, var_to_str(v))
