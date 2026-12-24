extends SceneTree
## Opens a packed game (tools/make_exe.gd) and holds every file in it against this folder: the same bytes, or, for a
## picture packed in its smaller kind, the same picture to the last byte. What the pack leaves out has to be on its list.
## It runs in an empty project, so nothing but the pack can answer for a file, and the pictures are read by the packed
## game's own code:
##
##   mkdir -p /tmp/empty; touch /tmp/empty/project.godot
##   godot --headless --path /tmp/empty -s "$PWD/tools/check_exe.gd" -- folder="$PWD" exe="/path/to/test Version158.exe"
##
## Ends ", 0 bad" and exits 0 when the packed game is this game.


func _initialize() -> void:
	var opt := {}
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	var folder := str(opt.get("folder", ""))
	var exe := str(opt.get("exe", ""))
	if FileAccess.file_exists("res://scripts/art.gd") or not ProjectSettings.load_resource_pack(exe, true):
		print("Run it in an empty project, with exe=<the packed game> and folder=<this folder>.")
		quit(2)
		return
	var art: GDScript = load("res://scripts/art.gd")
	var version: GDScript = load("res://scripts/version.gd")
	var make := GDScript.new()      # (the packer is not in the pack: only its lists are wanted)
	make.source_code = "const FOLDERS := %s\nconst SKIP_ENDINGS := %s\nconst LEFT_OUT := %s\n" % [_line(folder, "FOLDERS"), _line(folder, "SKIP_ENDINGS"), _line(folder, "LEFT_OUT")]
	make.reload()
	var files: Array = ["project.godot"]
	for f in make.FOLDERS:
		_list(folder, f, make.SKIP_ENDINGS, files)
	var same := 0
	var small := 0
	var out := 0
	var bad: Array = []
	for rel in files:
		var here := FileAccess.get_file_as_bytes(folder.path_join(rel))
		if not FileAccess.file_exists("res://" + rel):
			if rel.get_extension() in ["png", "ogg"] and make.LEFT_OUT.any(func(l): return rel == l or (l.ends_with("/") and rel.begins_with(l))):
				out += 1
			else:
				bad.append(rel + " is not in the pack")
			continue
		var there := FileAccess.get_file_as_bytes("res://" + rel)
		if there == here:
			same += 1
			continue
		var a: Image = art.picture(here) if rel.ends_with(".png") else null
		var b: Image = art.picture(there) if rel.ends_with(".png") else null
		if a != null and b != null and a.get_size() == b.get_size() and a.get_format() == b.get_format() and a.get_data() == b.get_data():
			small += 1
		else:
			bad.append(rel + " is not the same")
	if FileAccess.get_file_as_string("res://" + version.PACKED) != version.FILES:
		bad.append("the corner would say \"+ changes\"")
	for b in bad.slice(0, 20):
		print("BAD  ", b)
	print("%s: %d files the same, %d pictures the same in their smaller kind, %d left out, %d bad" % [exe.get_file(), same, small, out, bad.size()])
	quit(0 if bad.is_empty() and same > 0 else 1)


## One of the packer's lists, as it is written in tools/make_exe.gd.
static func _line(folder: String, name: String) -> String:
	var code := FileAccess.get_file_as_string(folder.path_join("tools/make_exe.gd"))
	var from := code.find("[", code.find("= ", code.find("const %s" % name)))
	return code.substr(from, code.find("]", from) - from + 1)


static func _list(folder: String, rel_dir: String, skip: Array, into: Array) -> void:
	for sub in DirAccess.get_directories_at(folder.path_join(rel_dir)):
		if not sub.begins_with("."):
			_list(folder, rel_dir + "/" + sub, skip, into)
	for file in DirAccess.get_files_at(folder.path_join(rel_dir)):
		if not file.begins_with(".") and not file.get_extension().to_lower() in skip:
			into.append(rel_dir + "/" + file)
