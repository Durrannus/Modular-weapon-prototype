extends SceneTree
## Packs the whole game into one file that runs with a double-click: no Godot to
## install (and since version 142 the land helper beside it). This is the copy to send to a friend.
##
##   godot --headless --path . -s tools/make_exe.gd -- \
##       template=/path/to/windows_release_x86_64.exe  out="/path/to/test Version138.exe" [small=/a/folder/to/keep]
##       [sentry=/tmp/aldervast-addons/sentry sentry_key=<the project's key>] [steam=/tmp/aldervast-addons/steam]
##
## `template` is Godot's own empty game runner for the same Godot version as the
## editor you run this with. It comes in "Export templates" on the Godot download
## page (the .tpz file is a zip; the runner is templates/windows_release_x86_64.exe
## inside it). A Linux runner (linux_release.x86_64) works the same way.
##
## What it does:
##  1. Puts project.godot and every file of the game (scripts, art, parts, scenes,
##     shaders) into one pack. Nothing the game does or shows is changed: the
##     online "same copy?" check gives the same answer as running the folder in
##     Godot. Two things keep the file small (version 158; GitHub takes 100 MB):
##     `LEFT_OUT` names the files the game never opens, and with `small` the
##     pictures go in in a smaller kind, the same pixel for pixel
##     (tools/small_pictures.gd; `small` is a folder that keeps them for the next
##     time). So the corner's version number can't be worked out from the packed
##     files any more: it is worked out here, from the folder, and put in the pack
##     as `Version.PACKED`.
##  2. Copies the runner and puts the pack on its end, the way Godot's own export
##     does with "Embed PCK" on (same layout, and the same note in the Windows
##     file's section table saying where the pack is).
##
##  3. Copies the land helper (version 142: native/aldervast_land.dll, or .so for a
##     Linux runner) beside the file it makes. It must stay beside it: Windows can
##     only load a library that is a file of its own. Without it the game still
##     runs, but paints the land slowly, and says so in the corner. So what is sent
##     to a friend is TWO files in one folder.
##
##  4. With `sentry` and `sentry_key` (28 December 2026, scripts/crash_reports.gd): crash reports. Sentry for Godot,
##     laid out by tools/addons/fetch.sh, is never in this repository: its extension's list and the key go into the
##     pack (res://addons/sentry/sentry.gdextension, res://crash_key.txt), and its library and crash handler beside
##     the file, as the land helper is. Without them the copy is made exactly as before and sends nothing.
##
##  5. With `steam` (28 December 2026, scripts/net/steam_link.gd): a copy with Steam built in. `template` is then
##     GodotSteam's runner (godotsteam.472.template.win64.exe, Godot 4.7.2 with Steam in it), which does not start
##     without Valve's steam_api64.dll (libsteam_api.so) beside it: that is copied there from `steam`. Such a copy plays
##     over the join code as before, and through Steam where Steam is running. (Godot 4.7.2: a copy made on Godot's own
##     4.7 runner cannot play with it. The online check says so.)
##
## Not in the pack: the helper's built files, tests/, tools/, the README, and the notes and generator
## scripts inside art/ (.md, .py).

const FOLDERS := ["scripts", "art", "parts", "scenes", "shaders", "native"]
const SKIP_ENDINGS := ["md", "py", "dll", "so"]
const HELPER := "native/aldervast_land"      # the land helper, version 142: .dll for Windows, .so for Linux
const Version := preload("res://scripts/version.gd")
const Small := preload("res://tools/small_pictures.gd")
## Pictures and sounds the game never opens, and whole folders of them (ending in /): old looks, and what the bakers in
## tools/ start from. A book (.json) always goes in: the online "same copy?" check reads them all.
const LEFT_OUT: Array[String] = [
	"art/cutscene/intro/",                  # the opening before version 149, the storm at sea: only the lab still showed it
	"art/swing/mockup_forge_A.png", "art/swing/mockup_forge_B.png", "art/swing/mockup_forge_complete.png",
	"art/swing/mockup_in_game.png", "art/swing/overview.png", "art/swing/new_fittings_nov6.png",
	"art/swing/hand_swords_nov7.png", "art/swing/pommels_nov7.png",      # November's drawings of what was planned
]
const PACK_MAGIC := 0x43504447     # "GDPC", the mark Godot looks for
const CLASS_LIST := ".godot/global_script_class_cache.cfg"
## Valve's library beside a GodotSteam runner, by the runner's kind (the paths are inside `steam=`).
const STEAM_BESIDE := {"windows": "steam_api64.dll", "linux": "libsteam_api.so"}
## Sentry's files beside the game, by the runner's kind (crash_reports.gd; the paths are inside `sentry=`). Not its
## crashpad_wer.dll: that sends a few rare crashes (Windows' own "fast fail") without asking crash_reports.gd first, so
## they would go although the player turned reports off, and it writes in the player's Windows registry.
const SENTRY_BESIDE := {
	"windows": ["bin/windows/x86_64/crashpad/libsentry.windows.release.x86_64.dll", "bin/windows/x86_64/crashpad/crashpad_handler.exe"],
	"linux": ["bin/linux/x86_64/crashpad/libsentry.linux.release.x86_64.so", "bin/linux/x86_64/crashpad/crashpad_handler"],
}


func _initialize() -> void:
	var template := ""
	var out := ""
	var small := ""
	var sentry := ""
	var sentry_key := ""
	var steam := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("template="):
			template = a.substr(9)
		elif a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("small="):
			small = a.substr(6)
		elif a.begins_with("sentry="):
			sentry = a.substr(7)
		elif a.begins_with("sentry_key="):
			sentry_key = a.substr(11)
		elif a.begins_with("steam="):
			steam = a.substr(6)
	if template == "" or out == "":
		print("Use: -- template=<windows_release_x86_64.exe> out=<the file to make> [small=<a folder to keep small pictures in>] [sentry=<folder> sentry_key=<key>]")
		quit(2)
		return
	if (sentry == "") != (sentry_key == ""):
		print("Crash reports need both sentry=<the folder tools/addons/fetch.sh laid out> and sentry_key=<the project's key>.")
		quit(2)
		return
	if template.get_file().to_lower().contains("godotsteam") != (steam != ""):
		print("A GodotSteam runner goes with steam=<the folder tools/addons/fetch.sh laid out>, and only it.")
		quit(2)
		return
	quit(_make(template, out, small, sentry, sentry_key, steam))


func _make(template: String, out: String, small := "", sentry := "", sentry_key := "", steam := "") -> int:
	if not FileAccess.file_exists(template):
		push_error("No runner at %s" % template)
		return 1
	var windows := FileAccess.get_file_as_bytes(template).slice(0, 2) == "MZ".to_ascii_buffer()
	if sentry != "" and not _sentry_ready(sentry, windows):
		return 1
	var steam_lib := "" if steam == "" else steam.path_join(STEAM_BESIDE["windows" if windows else "linux"])
	if steam != "" and not FileAccess.file_exists(steam_lib):
		push_error("No %s in %s: run tools/addons/fetch.sh" % [steam_lib.get_file(), steam])
		return 1
	var root_dir := ProjectSettings.globalize_path("res://")

	# 1. The pack.
	var files: Array = ["project.godot"]
	for folder in FOLDERS:
		_list(folder, files)
	files.sort()
	var pack_path := out + ".pack.tmp"
	var packer := PCKPacker.new()
	if packer.pck_start(pack_path, 16) != OK:
		push_error("Could not write %s" % pack_path)
		return 1
	var smaller := {} if small == "" else Small.make(files.filter(func(f): return f.ends_with(".png")), small)
	for rel in files:
		var put := packer.add_file_from_buffer("res://" + rel, smaller[rel]) if smaller.has(rel) else packer.add_file("res://" + rel, root_dir.path_join(rel))
		if put != OK:
			push_error("Could not add %s" % rel)
			return 1
	if packer.add_file_from_buffer("res://" + Version.PACKED, Version.files_id().to_utf8_buffer()) != OK:
		push_error("Could not add the version's mark")
		return 1
	# A packed game looks for the editor's list of named script classes. This game
	# names none, but the list has to be there: take the editor's, or an empty one.
	var classes := FileAccess.get_file_as_bytes("res://" + CLASS_LIST)
	if classes.is_empty():
		classes = "list=[]\n".to_utf8_buffer()
	if sentry != "" and not _sentry_in(packer, sentry, sentry_key):
		return 1
	if packer.add_file_from_buffer("res://" + CLASS_LIST, classes) != OK or packer.flush() != OK:
		push_error("Could not finish the pack")
		return 1
	var pack := FileAccess.get_file_as_bytes(pack_path)
	DirAccess.remove_absolute(pack_path)
	if pack.size() < 8 or pack.decode_u32(0) != PACK_MAGIC:
		push_error("The pack did not come out right")
		return 1

	# 2. The runner with the pack on its end.
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		push_error("Could not write %s" % out)
		return 1
	f.store_buffer(FileAccess.get_file_as_bytes(template))
	var embed_pos := f.get_position()
	for i in embed_pos % 8:
		f.store_8(0)
	var pack_pos := f.get_position()
	f.store_buffer(pack)
	for i in (f.get_position() - embed_pos + 12) % 8:
		f.store_8(0)
	f.store_64(f.get_position() - pack_pos)   # how far back the pack starts
	f.store_32(PACK_MAGIC)
	var embed_size := f.get_position() - embed_pos
	f.close()

	var note := ""
	var kind := FileAccess.get_file_as_bytes(template).slice(0, 2)
	if kind == "MZ".to_ascii_buffer():
		if not _note_in_windows_file(out, embed_pos, embed_size):
			push_error("Could not mark where the pack is in the Windows file")
			return 1
		note = ", marked in the Windows section table"
	elif OS.get_name() != "Windows":
		FileAccess.set_unix_permissions(out, 493)   # rwxr-xr-x: it may be run
	var helper := HELPER + (".dll" if kind == "MZ".to_ascii_buffer() else ".so")
	var beside := out.get_base_dir().path_join(helper.get_file())
	if DirAccess.copy_absolute(root_dir.path_join(helper), beside) != OK:
		push_error("Could not put %s beside it" % helper.get_file())
		return 1
	if sentry != "":
		for rel in SENTRY_BESIDE["windows" if windows else "linux"]:
			var to := out.get_base_dir().path_join(rel.get_file())
			if DirAccess.copy_absolute(sentry.path_join(rel), to) != OK:
				push_error("Could not put %s beside it" % rel.get_file())
				return 1
			if not windows:
				FileAccess.set_unix_permissions(to, 493)
	if steam != "" and DirAccess.copy_absolute(steam_lib, out.get_base_dir().path_join(steam_lib.get_file())) != OK:
		push_error("Could not put %s beside it" % steam_lib.get_file())
		return 1
	print("Made %s" % out)
	print("  and beside it %s" % beside)
	if steam != "":
		print("  with Steam built in: %s beside it" % steam_lib.get_file())
	if sentry != "":
		print("  with crash reports: Sentry's %d files beside it, its key in the pack" % SENTRY_BESIDE["windows" if windows else "linux"].size())
	if small != "":
		print("  %d pictures in their smaller kind" % smaller.size())
	print("  %d files, pack %.1f MB at byte %d%s" % [files.size() + 2, pack.size() / 1048576.0, pack_pos, note])
	print("  whole file %.1f MB" % ((embed_pos + embed_size) / 1048576.0))
	return 0


## Sentry's folder holds what this runner needs.
func _sentry_ready(sentry: String, windows: bool) -> bool:
	for rel in SENTRY_BESIDE["windows" if windows else "linux"] + ["sentry.gdextension"]:
		if not FileAccess.file_exists(sentry.path_join(rel)):
			push_error("No %s in %s: run tools/addons/fetch.sh" % [rel, sentry])
			return false
	return true


## The extension's list and the key, into the pack (crash_reports.gd reads both from there).
func _sentry_in(packer: PCKPacker, sentry: String, key: String) -> bool:
	if packer.add_file("res://addons/sentry/sentry.gdextension", sentry.path_join("sentry.gdextension")) != OK:
		push_error("Could not add Sentry's extension")
		return false
	if packer.add_file_from_buffer("res://crash_key.txt", key.strip_edges().to_utf8_buffer()) != OK:
		push_error("Could not add the crash reports' key")
		return false
	return true


func _list(rel_dir: String, into: Array) -> void:
	var dir := DirAccess.open("res://" + rel_dir)
	if dir == null:
		return
	for sub in dir.get_directories():
		if not sub.begins_with("."):
			_list(rel_dir + "/" + sub, into)
	for file in dir.get_files():
		if file.begins_with(".") or file.get_extension().to_lower() in SKIP_ENDINGS:
			continue
		if not _left_out(rel_dir + "/" + file):
			into.append(rel_dir + "/" + file)


static func _left_out(rel: String) -> bool:
	if not rel.get_extension() in ["png", "ogg"]:
		return false
	for l in LEFT_OUT:
		if rel == l or (l.ends_with("/") and rel.begins_with(l)):
			return true
	return false


## A Windows runner carries an empty section called "pck". Godot's export points
## it at the pack (and moves it to the end of the section table, since the pack
## is now the last thing in the file). This does the same, step for step, as
## EditorExportPlatformWindows::fixup_embedded_pck in Godot's source.
func _note_in_windows_file(path: String, start: int, size: int) -> bool:
	if start + size >= 0x100000000:
		return false     # a Windows program can't be 4 GB or more
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	if f == null:
		return false
	f.seek(0x3c)
	var pe := f.get_32()
	f.seek(pe)
	if f.get_32() != 0x00004550:      # "PE\0\0"
		return false
	var header := pe + 4
	f.seek(header + 2)
	var sections := f.get_16()
	f.seek(header + 16)
	var optional_size := f.get_16()
	var optional := header + 20
	f.seek(optional + 32)
	var alignment := f.get_32()
	f.seek(optional + 56)
	var image_size := f.get_32()
	var table := optional + optional_size
	var found := -1
	for i in sections:
		f.seek(table + i * 40)
		var name := f.get_buffer(8)
		if name == PackedByteArray([0x70, 0x63, 0x6b, 0, 0, 0, 0, 0]):     # "pck"
			found = i
			break
	if found < 1:
		return false
	# The section before it grows to cover the gap the moved section leaves.
	f.seek(table + (found - 1) * 40 + 8)
	var before := f.get_32()
	f.seek(table + (found - 1) * 40 + 8)
	f.store_32(before + alignment)
	# Close up the table, and write "pck" again as its last line.
	for i in range(found, sections - 1):
		f.seek(table + (i + 1) * 40)
		var line := f.get_buffer(40)
		f.seek(table + i * 40)
		f.store_buffer(line)
	f.seek(table + (sections - 1) * 40)
	f.store_buffer(PackedByteArray([0x70, 0x63, 0x6b, 0, 0, 0, 0, 0]))
	f.store_32(8)                 # size in memory: next to nothing
	f.store_32(image_size)        # where it would sit in memory
	f.store_32(size)              # size in the file
	f.store_32(start)             # where in the file
	f.store_32(0)
	f.store_32(0)
	f.store_16(0)
	f.store_16(0)
	f.store_32(0x40000000)        # read only
	f.seek(optional + 56)
	f.store_32(image_size + alignment)
	f.close()
	return true
