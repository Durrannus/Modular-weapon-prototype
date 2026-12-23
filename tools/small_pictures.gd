extends RefCounted
## Makes the game's pictures smaller for the packed copy, WITHOUT CHANGING A PIXEL (version 158; the zip has to stay
## under the 100 MB GitHub takes). The repo keeps its PNGs: only what goes into the pack is the small kind, under the
## same name, and scripts/art.gd `picture` reads both.
##
## A small picture is art.gd's `SMALL` mark, one byte for the kind of picture the PNG gives (Image.Format: the land's
## painter reads bytes, so it has to come back as the same kind), and the picture as WebP, the kind that loses nothing.
## Each one is read back and compared with its PNG, size, kind and every byte; if anything differs, or it is no
## smaller, the PNG itself goes in.
##
## The slowest and smallest setting takes half a second a picture, so what is made is kept in the folder `keep`, named
## by what is in the PNG: the first time takes a quarter of an hour, later only new pictures are made.

const Art := preload("res://scripts/art.gd")
const METHOD := 6
const QUALITY := 100.0

static var made := 0
static var told := 0


## What goes into the pack for each picture in `files` (paths in the folder): {path: bytes}. One that stays a PNG is left out.
static func make(files: Array, keep: String) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(keep)
	ProjectSettings.set_setting("rendering/textures/webp_compression/compression_method", METHOD)
	ProjectSettings.set_setting("rendering/textures/webp_compression/lossless_compression_factor", QUALITY)
	var out: Array = []
	out.resize(files.size())
	var task := WorkerThreadPool.add_group_task(func(i: int): out[i] = one(files[i], keep), files.size(), -1, true)
	while not WorkerThreadPool.is_group_task_completed(task):
		OS.delay_msec(200)
		if WorkerThreadPool.get_group_processed_element_count(task) >= told + 500:
			told += 500
			print("  %d of %d pictures" % [told, files.size()])
	WorkerThreadPool.wait_for_group_task_completion(task)
	var small := {}
	for i in files.size():
		if not (out[i] as PackedByteArray).is_empty():
			small[files[i]] = out[i]
	return small


## The small kind of one picture, or nothing when its PNG should go in.
static func one(path: String, keep: String) -> PackedByteArray:
	var png := FileAccess.get_file_as_bytes("res://" + path)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(png)
	var kept := keep.path_join(ctx.finish().hex_encode().substr(0, 32))
	var small := FileAccess.get_file_as_bytes(kept) if FileAccess.file_exists(kept) else PackedByteArray()
	var first := Image.new()
	if first.load_png_from_buffer(png) != OK:
		return PackedByteArray()
	if small.is_empty():
		small = Art.SMALL.duplicate()
		small.append(first.get_format())
		small.append_array(first.save_webp_to_buffer(false))
		var f := FileAccess.open(kept, FileAccess.WRITE)
		if f != null:
			f.store_buffer(small)
			f.close()
	if small.size() >= png.size():
		return PackedByteArray()
	var back := Art.picture(small)
	if back == null or back.get_size() != first.get_size() or back.get_format() != first.get_format() or back.get_data() != first.get_data():
		return PackedByteArray()
	return small
