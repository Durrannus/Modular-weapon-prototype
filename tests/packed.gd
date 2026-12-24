extends SceneTree
## What goes into the packed game (tools/make_exe.gd, version 158): a picture in its smaller kind comes back the same to
## the last byte, whatever kind of PNG it was; and what is left out is nothing the game asks for.
## (A packed game itself is held against this folder by tools/check_exe.gd, for each tester copy.) Prints PASS / FAIL lines.
##
##   godot --headless --path . -s tests/packed.gd

const Art := preload("res://scripts/art.gd")
const Make := preload("res://tools/make_exe.gd")
const Small := preload("res://tools/small_pictures.gd")
const Lab := preload("res://scripts/lab.gd")
const Boat := preload("res://scripts/cave/boat_intro.gd")

var fails := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


func _run() -> void:
	_pictures()
	_left_out()
	print("packed: %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _pictures() -> void:
	# Every kind of picture a PNG can give, with colours kept under what is see-through (the land's painter reads those).
	var kinds := {"grey": Image.FORMAT_L8, "grey and see-through": Image.FORMAT_LA8, "colour": Image.FORMAT_RGB8, "colour and see-through": Image.FORMAT_RGBA8}
	for name in kinds:
		var img := Image.create(23, 17, false, Image.FORMAT_RGBA8)
		for y in 17:
			for x in 23:
				img.set_pixel(x, y, Color8(x * 11, y * 15, (x * y) % 256, 0 if (x + y) % 5 == 0 else 255 - x))
		img.convert(kinds[name])
		var png := img.save_png_to_buffer()
		var first := Art.picture(png)
		var small := Art.SMALL.duplicate()
		small.append(first.get_format())
		small.append_array(first.save_webp_to_buffer(false))
		var back := Art.picture(small)
		_check(first != null and back != null and back.get_format() == first.get_format() and back.get_data() == first.get_data(),
			"a small picture is the same as its PNG: %s" % name)
	var solid := Image.create(8, 8, false, Image.FORMAT_RGBA8)      # nothing see-through, but kept as if there could be
	solid.fill(Color("#405060"))
	var s := Art.SMALL.duplicate()
	s.append(Image.FORMAT_RGBA8)
	s.append_array(solid.save_webp_to_buffer(false))
	_check(Art.picture(s).get_format() == Image.FORMAT_RGBA8 and Art.picture(s).get_data() == solid.get_data(), "a solid picture stays the kind it was")
	# And as the packer makes them.
	var keep := "user://packed_test_%d" % OS.get_process_id()
	var files := ["art/body/hand.png", "art/swing/ui/mark_ruby.png"]
	var made := Small.make(files, keep)
	var ok := true
	for f in made:
		var a := Art.image("res://" + f)
		var b := Art.picture(made[f])
		ok = ok and (made[f] as PackedByteArray).size() < FileAccess.get_file_as_bytes("res://" + f).size() and a.get_data() == b.get_data() and a.get_format() == b.get_format()
	_check(ok and DirAccess.get_files_at(keep).size() == files.size(), "the packer's own small pictures are smaller and the same (%d of %d)" % [made.size(), files.size()])
	for f in DirAccess.get_files_at(keep):
		DirAccess.remove_absolute(keep.path_join(f))
	DirAccess.remove_absolute(keep)


func _left_out() -> void:
	var gone: Array = []
	var wrong: Array = []
	for l in Make.LEFT_OUT:
		if not (DirAccess.dir_exists_absolute("res://" + l) if l.ends_with("/") else FileAccess.file_exists("res://" + l)):
			gone.append(l)
		if l.ends_with(".json"):
			wrong.append(l)
	_check(gone.is_empty() and wrong.is_empty(), "everything on the packer's list of what to leave out is really there, and no book is on it %s" % [gone + wrong])
	# Nothing in the code names one of them (the old opening apart: its switch goes with it, below).
	var code := ""
	for f in _scripts("res://scripts"):
		code += FileAccess.get_file_as_string(f)
	var named: Array = []
	for l: String in Make.LEFT_OUT:
		if not l.begins_with("art/cutscene/intro") and code.contains(l.trim_prefix("art/").trim_suffix("/").trim_suffix(".png")):
			named.append(l)
	_check(named.is_empty(), "the game's code names none of them %s" % [named])


func _scripts(dir: String) -> Array:
	var out: Array = []
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir + "/" + d))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	return out
