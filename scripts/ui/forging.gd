extends CanvasLayer
## THE LOADING SCREEN: THE WALKER (version 141, the menus kit's `build-kit-preplay`, its part 6; a STAND-IN until the
## proper art). Shown while a Highlands world is made: Player 1's own body walks on a strip of the moor that scrolls
## under their feet, over the title's picture made dark, with "Laying out the Greystone Highlands" and a tip under it.
## It loops for as long as the land takes, and it really does keep moving: the land is made on a thread of its own
## and its first view painted on the painting threads (scripts/highlands/opening.gd), so the main thread is free to
## draw this. Until version 141 "FORGING THE LAND..." stood still on the old plum panel while the game hung.
##
## EVERYTHING THIS DRAWS WITH IS LOADED IN `_ready`, before the land's thread starts, and held: nothing here asks
## `Art` for a picture or a book while that thread runs.
##
## `leave()` ends it: the screen fades to the cream the game itself fades in from (highlands.gd `ui.fade_color`), so
## the one short stop that is left, the game's nodes being made, happens on a flat cream screen with nothing on it
## that could be seen to stand still.

const Art := preload("res://scripts/art.gd")
const Look := preload("res://scripts/look.gd")
const Plain := preload("res://scripts/ui/plain.gd")

signal left                         # the fade to cream is done

const SCREEN := Vector2(640, 360)
const BACK := "title/highlands.png"                 # the title's picture, whatever its size, over the whole screen
const DARK := Color8(6, 5, 8, 225)                  # over it
const STRIP := "ui/preplay/loading_path_strip.png"  # 256 x 32, tiles every 256
const PATH_AT := Vector2(200, 190)                  # the window on the strip: 240 wide
const PATH_W := 240
const PATH_MOST := 0.92                             # its alpha in the middle; it fades to nothing at both ends
const PATH_FADE := 0.7
const STEP := 8                                     # the strip moves this far left each frame of the walk
const FPS := 10.0                                   # the walk's frames a second (the body book's own pace)
const FEET := Vector2(320, 215)
const SHADOW := Vector2(30, 6)
const SHADOW_INK := Color8(0, 0, 0, 90)
const WORDS_Y := 240.0
const TIP_Y := 256.0
const DOTS_EVERY := 4                               # frames of the walk between one more dot
const CREAM := Color(1.0, 0.98, 0.9)                # what the game fades in from
const LEAVE := 0.3                                  # seconds of the fade to cream
## A tip is picked each time (Claude's words but the first, which is the kit's own example; each is true of the game).
const TIPS := [
	"Tip: ore glints in the rock face. Bring a pick.",
	"Tip: a weapon is made at the forge from the parts you find.",
	"Tip: take the parts you find to the forge to keep them.",
	"Tip: felled trees grow back after a few nights.",
	"Tip: the goblins see further after dark.",
]

var world_name := ""               # the saved world's name, if it has one
var older := false                 # it was saved on a land made differently: it is being laid out again
var who := "man"                   # Player 1's body (game_base.gd `CHARACTERS`)
var look := {}                     # and its colours and haircut (scripts/look.gd)
var tip := ""                      # the tip shown; picked in `_ready` when none was given
var root: Control
var t := 0.0
var leaving := -1.0                # seconds into the fade to cream, or -1
var _back: Texture2D
var _strip: Texture2D
var _walk: Texture2D
var _cell := Vector2(70, 68)       # one frame of the walk
var _feet := Vector2(35, 65)       # the feet in it
var _frames := 8
var _shown := -1                   # the walk's frame the screen was last drawn for


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_back = Art.texture(BACK)
	_strip = Art.texture(STRIP)
	_walk = Look.texture("body/%s_walk_right.png" % who, look)
	var book: Dictionary = Art.json("body/%s.json" % who)
	var frame = book.get("frame")
	if frame is Array and frame.size() >= 2:
		_cell = Vector2(float(frame[0]), float(frame[1]))
	var feet = book.get("origin_feet")
	if feet is Array and feet.size() >= 2:
		_feet = Vector2(float(feet[0]), float(feet[1]))
	_frames = maxi(1, int((book.get("strips", {}) as Dictionary).get("walk_right", {}).get("frames", 8)))
	for kind in ["text", "small"]:
		Plain.font_of(kind)
	if tip == "":
		var dice := RandomNumberGenerator.new()   # its own dice: the game's are not touched
		dice.randomize()
		tip = TIPS[dice.randi() % TIPS.size()]
	root = Control.new()
	root.size = SCREEN
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.draw.connect(_draw_screen)


func _process(delta: float) -> void:
	t += delta
	if leaving >= 0.0:
		leaving += delta
		root.queue_redraw()
		if leaving >= LEAVE:
			set_process(false)
			left.emit()
	elif frame() != _shown:
		root.queue_redraw()


## Which frame of the walk is up (it goes on counting past the strip's 8: the path and the dots go by it too).
func frame() -> int:
	return int(t * FPS)


## Fades the screen to cream; `left` says when.
func leave() -> void:
	if leaving < 0.0:
		leaving = 0.0


## The line under the walker: what is being laid out.
func words() -> String:
	if older:
		return "Laying out %s again" % (world_name if world_name != "" else "this world")
	return "Laying out the Greystone Highlands" if world_name == "" else "Laying out %s" % world_name


func _draw_screen() -> void:
	var k := frame()
	_shown = k
	if _back != null:
		root.draw_texture_rect(_back, Rect2(Vector2.ZERO, SCREEN), false)
	else:
		root.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color8(20, 26, 22))
	root.draw_rect(Rect2(Vector2.ZERO, SCREEN), DARK)
	# The path: a window on the strip, moving left under the feet, faded out toward both ends.
	if _strip != null:
		var wide := int(_strip.get_width())
		var tall := float(_strip.get_height())
		var off := posmod(k * STEP, wide)
		var half := float(PATH_W) * 0.5
		for x in PATH_W:
			var a := pow(clampf(1.0 - absf(float(x) + 0.5 - half) / half, 0.0, 1.0), PATH_FADE) * PATH_MOST
			root.draw_texture_rect_region(_strip, Rect2(PATH_AT + Vector2(x, 0), Vector2(1, tall)),
					Rect2(float(posmod(off + x, wide)), 0.0, 1.0, tall), Color(1, 1, 1, a))
	# The walker, feet on the path, and the shadow under them.
	_oval(Rect2(FEET - Vector2(SHADOW.x * 0.5, SHADOW.y * 0.5), SHADOW), SHADOW_INK)
	if _walk != null:
		root.draw_texture_rect_region(_walk, Rect2(FEET - _feet, _cell), Rect2(Vector2(float(k % _frames) * _cell.x, 0.0), _cell))
	# The words, with one to three dots after them, and the tip.
	var said := words()
	var w := Plain.width(said, "text")
	var x0 := floorf((SCREEN.x - w) * 0.5)
	Plain.text(root, Vector2(x0, WORDS_Y), said, "text", Plain.HEAD)
	Plain.text(root, Vector2(x0 + w, WORDS_Y), ".".repeat(1 + (k / DOTS_EVERY) % 3), "text", Plain.HEAD)
	Plain.text(root, Vector2(0.0, TIP_Y), tip, "small", Plain.DIM, HORIZONTAL_ALIGNMENT_CENTER, SCREEN.x)
	if leaving >= 0.0:
		root.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(CREAM, clampf(leaving / LEAVE, 0.0, 1.0)))


## A flat oval, row by row (whole dots, like the rest of the screen).
func _oval(r: Rect2, col: Color) -> void:
	var rows := int(r.size.y)
	for y in rows:
		var v := (float(y) + 0.5) / float(rows) * 2.0 - 1.0
		var half := floorf(r.size.x * 0.5 * sqrt(maxf(0.0, 1.0 - v * v)))
		if half > 0.0:
			root.draw_rect(Rect2(r.position.x + r.size.x * 0.5 - half, r.position.y + float(y), half * 2.0, 1.0), col)
