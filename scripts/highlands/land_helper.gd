extends RefCounted
## THE LAND HELPER (version 142). Darren, 22 December: "the loading seemed off also in general, when i walk around was
## still waiting on things loading like last time". Painting one piece of land (16 x 16 tiles, 640 x 640 pixels) took
## about half a second in GDScript, up to a second in the snow round the Hound Den, so on a slower machine, or walking
## fast, the land was still black when it came into view. This hands the slow half of that work to the same sums in C
## (tools/land_helper/land.c, built into native/aldervast_land.dll for Windows and .so for Linux): about twenty times as
## fast, and the same picture to the byte (tests/highlands_helper.gd).
##
## The helper is a file of its own beside the game. Without it, or with another version's, everything still works: the
## GDScript painter does all of the work, as before, only slower. The version in the corner of the screen says so then
## (scripts/ui/version_label.gd, `missing`).

const NAME := "aldervast_land"
const CLASS := "AldervastLand"
## The fingerprint of tools/land_helper/land.c the helper was built from (build.sh writes it): a file left over from
## another version is not used.
const ID := 124675852294906
## The painter's kit in the order land.c reads it (its J_ names): what stays the same from chunk to chunk is laid in
## once by painted_land.gd (`lay_kit`); the rest is a job's own.
enum { INTS, NUMS, KG, DP, NA, NB, NC, GRASS_A, GRASS_B, GRASS_C, EARTH, FLOOR, FACE, FOOT, TOP_G, TOP_C, TOP_T, GREY_L,
	ORE0, ORE1, WATER, SNOW, TOP_S, BAY, KK, W15, W20, W12, W10, W8, TUFT, WEAR, SLUSH,
	OUT, FL, SN, O, FY0, GLOW, ALL }

static var ON := true             # (a switch for the tests: false and the GDScript paints)
static var ready := false         # the helper is loaded, is this version's, and has the painter's kit
static var missing := false       # looked for and not found, on a machine it is made for
static var _tried := false
static var _kit: Array = []
static var _kinds := PackedInt64Array()     # the map's kinds of tile, as land.c's I_WATER .. I_SCREE
static var _px := 0
static var _n := 0


## Finds and loads the helper, once. On the main thread only (Godot loads libraries there).
static func find() -> bool:
	if _tried:
		return ClassDB.class_exists(CLASS) and not missing
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return false
	_tried = true
	var ending: String = {"Windows": ".dll", "Linux": ".so"}.get(OS.get_name(), "")
	if ending == "" or Engine.get_architecture_name() != "x86_64":
		return false
	if not ClassDB.class_exists(CLASS):
		var beside := OS.get_executable_path().get_base_dir().path_join(NAME + ending)
		if not FileAccess.file_exists(ProjectSettings.globalize_path("res://native/" + NAME + ending)) and not FileAccess.file_exists(beside):
			missing = true
			return false
		GDExtensionManager.load_extension("res://native/" + NAME + ".gdextension")
	if not ClassDB.class_exists(CLASS) or int(ClassDB.class_call_static(CLASS, "id")) != ID:
		missing = true
		return false
	return true


## Is the land painted by the helper now?
static func quick() -> bool:
	return ready and ON


## The painter's pictures and tables, in their places. `region` is the pixels of the painter's region (RW * RH).
static func lay_kit(parts: Dictionary, kinds: PackedInt64Array, px: int, region: int) -> void:
	_kit.resize(ALL)
	for at in parts:
		_kit[at] = parts[at]
	_kinds = kinds
	_px = px
	_n = region
	ready = find()


## Steps 1 to 6 of a chunk's picture (painted_land.gd `_land`, the same answer): {} if the helper would not.
static func land(tiles: PackedByteArray, x0: int, y0: int, t: int, depth: PackedFloat32Array, nums: PackedFloat64Array, squares := PackedInt64Array()) -> Dictionary:
	var job := _kit.duplicate()
	var ints := PackedInt64Array([x0 * t, y0 * t, x0, 0 if depth.is_empty() else 1, 0 if (_kit[WATER] as PackedByteArray).is_empty() else 1, 1 if depth.is_empty() else 0])
	ints.append_array(_kinds)
	ints.append(squares.size() / 5)          # (base building's boxes, build_paint.gd `squares`: x, y, w, h, 1 open or 0 rock)
	ints.append_array(squares)
	job[INTS] = ints
	job[NUMS] = nums
	job[KG] = tiles
	job[DP] = depth
	var out := PackedByteArray()
	var fl := PackedByteArray()
	var sn := PackedByteArray()
	var open := PackedByteArray()
	var foot := PackedByteArray()
	var glow := PackedByteArray()
	out.resize(_px * _px * 4)
	fl.resize(_px * _px)
	if not depth.is_empty():
		sn.resize(_px * _px)
	open.resize(_n)
	foot.resize(_n)
	glow.resize(_px * _px)
	job[OUT] = out
	job[FL] = fl
	job[SN] = sn
	job[O] = open
	job[FY0] = foot
	job[GLOW] = glow
	if int(ClassDB.class_call_static(CLASS, "land", job)) < 0:
		return {}
	return {"out": out, "floor": fl, "snow": sn, "open": open, "foot": foot, "glow": glow}


## The ore faces' shining pixels out of the helper's `mask` (1 tin, 2 copper), as painted_land.gd lists them.
static func glowing(mask: PackedByteArray, into: Array) -> void:
	var tin := mask.find(1)
	var copper := mask.find(2)
	while tin >= 0 or copper >= 0:
		var is_tin := copper < 0 or (tin >= 0 and tin < copper)
		var at := tin if is_tin else copper
		into.append(Vector3i(at % _px, at / _px, 0 if is_tin else 1))
		if is_tin:
			tin = mask.find(1, at + 1)
		else:
			copper = mask.find(2, at + 1)


## A blob of dressing (painted_land.gd `_put`).
static func put(at: PackedInt64Array, src: PackedByteArray, out: PackedByteArray, open: PackedByteArray, fl: PackedByteArray) -> void:
	ClassDB.class_call_static(CLASS, "put", [at, src, _kit[BAY], out, open, fl])


## The lamps' light (land_painter.gd `_light`) laid into the picture's bytes.
static func light(ints: PackedInt64Array, nums: PackedFloat64Array, tiles: PackedByteArray, out: PackedByteArray, fl: PackedByteArray) -> bool:
	return int(ClassDB.class_call_static(CLASS, "light", [ints, nums, tiles, out, fl])) >= 0


## Granite's stone laid over the grey (granite_paint.gd `_stone`, the same answer). False if the helper would not.
static func granite(job: Array) -> bool:
	return int(ClassDB.class_call_static(CLASS, "granite", job)) >= 0
