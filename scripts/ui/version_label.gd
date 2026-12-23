extends CanvasLayer
## The version number, small, in the bottom-left corner of every screen: the
## title, the arena, the cave and the menus. It is there so you can
## tell which copy of the game you are running, and so two people can check
## they have the same one before they play together.
##
## The number itself lives in scripts/version.gd. This also checks, a few files
## a frame so nothing stutters, that the game's files are still the ones that
## number was given to. If they aren't, it says "+ changes". (In the packed game that was worked out when it was packed,
## version 158: tools/make_exe.gd.)
##
## A screen that fills that corner itself (the forge) joins the group
## "covers_version"; the number steps aside while such a screen is open.
##
## It also says when the lab's numbers are in force (scripts/lab.gd), so nobody
## mistakes a game with changed numbers for the game as it was sent out.
##
## It only draws: it never touches the game, so it is safe for online play.

const Version := preload("res://scripts/version.gd")
const Art := preload("res://scripts/art.gd")
const Lab := preload("res://scripts/lab.gd")
const LandHelper := preload("res://scripts/highlands/land_helper.gd")
# (Version 141, the start screens kit: the number in the menus' cream on a plain dark shade, the same on every screen.)
const DIM := Color8(214, 204, 184)
const EMBER := Color("#f06a40")
const AMBER := Color("#ffc850")
const SHADE := Color(0.0, 0.0, 0.0, 120.0 / 255.0)
const AT := Vector2(10, 357)       # where the words start (their baseline)
const BUDGET_MSEC := 2             # how long the file check may take each frame

var changed := false
var checked := false               # true once every file has been looked at
var lab_count := 0                 # how many numbers the lab has changed (0 online: its numbers are off there)
var _panel: Control
var _left: Array = []
var _ctx: HashingContext


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = Control.new()
	_panel.size = Vector2(640, 360)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_draw_label)
	add_child(_panel)
	if FileAccess.file_exists("res://" + Version.PACKED):     # (the packed game: worked out when it was packed)
		changed = FileAccess.get_file_as_string("res://" + Version.PACKED) != Version.FILES
		checked = true
		return
	_left = Version.files()
	_ctx = Version.begin()


func _process(_delta: float) -> void:
	var covered := false
	for n in get_tree().get_nodes_in_group("covers_version"):
		if n.get("is_open") == true:
			covered = true
	visible = not covered
	var n := Lab.changed_count() if Lab.started and Lab.in_force else 0
	if n != lab_count:
		lab_count = n
		_panel.queue_redraw()
	if checked:
		return
	var until := Time.get_ticks_msec() + BUDGET_MSEC
	while not _left.is_empty() and Time.get_ticks_msec() < until:
		Version.add(_ctx, _left.pop_front())
	if _left.is_empty():
		changed = Version.finish(_ctx) != Version.FILES
		checked = true
		_ctx = null
		if changed:
			_panel.queue_redraw()


func _draw_label() -> void:
	var f := Art.font("Silkscreen-Regular")
	var text := Version.label(changed).to_upper()
	var w := ceilf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
	var lab := lab_words()
	var lab_w := 0.0 if lab == "" else ceilf(f.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) + 8.0
	_panel.draw_rect(Rect2(AT.x - 3, AT.y - 7, w + 6 + lab_w, 9), Art.shade(SHADE))
	_panel.draw_string(f, AT, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, EMBER if changed else DIM)
	if lab != "":
		_panel.draw_string(f, AT + Vector2(w + 8.0, 0), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, AMBER)
	var helper := helper_words()
	if helper != "":
		var at := AT + Vector2(w + 8.0 + lab_w, 0)
		_panel.draw_rect(Rect2(at.x - 3, at.y - 7, ceilf(f.get_string_size(helper, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) + 6, 9), Art.shade(SHADE))
		_panel.draw_string(f, at, helper, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, AMBER)


## What the corner says when the land helper's file is not beside the game (version 142): the land is painted the slow
## way then, which is the very thing Darren saw ("the loading seemed off also in general"). Else "".
func helper_words() -> String:
	return "KEEP %s BESIDE THE GAME: THE LAND LOADS SLOWLY WITHOUT IT" % (LandHelper.NAME + (".DLL" if OS.get_name() == "Windows" else ".SO")).to_upper() if LandHelper.missing else ""


## "LAB: 3 NUMBERS CHANGED" while the lab's numbers are in force, else "".
func lab_words() -> String:
	if lab_count <= 0:
		return ""
	return "LAB: 1 NUMBER CHANGED" if lab_count == 1 else "LAB: %d NUMBERS CHANGED" % lab_count
