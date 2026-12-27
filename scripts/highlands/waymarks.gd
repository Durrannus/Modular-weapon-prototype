extends CanvasLayer
## The old signposts where the main ways part (version 168; world_gen.gd `_sign_posts`, land things "signpost_w/e/b" with a
## "to" {place: the way it lies}). Whoever comes near one reads it: over its boards stand the places' names, an arrow
## before those that lie one way. Nothing to press, nothing saved, and nobody else sees what you read. Claude's idea,
## words and numbers; the pictures are stand-ins (tools/new_art/make_moor.py).

const Plain := preload("res://scripts/ui/plain.gd")
const PLACE_NAMES := preload("res://scripts/highlands/charts.gd").PLACE_NAMES
const Net := preload("res://scripts/net/net.gd")
const Art := preload("res://scripts/art.gd")

const NEAR := 62.0                # world units from a post at which its words begin to show (two tiles: not while you use the anvil by it) ...
const FULL := 46.0                # ... and at which they are quite clear
const OVER := 50.0                # how far over the post's foot the lowest line stands
const LINE := 11.0                # dots from a line to the next
const A_ROW := 2                  # names on one line
const BESIDE := 200.0             # world units from a post within which its words could lie over a chest
const HOME := "The cave"
const SCREEN := Rect2(0, 0, 640, 360)
const GAP := 3.0                  # dots kept between the words and whoever they make way for
const UNDER := 24.0               # and from a post's foot down to its words, where they go under it (past the feet of whoever reads there)

var game
var folk                          # who stands on the land (folk.gd `standing`): the words never cover them
var players: Array = []
var ui                            # the screen everything over the world is drawn on (cave_ui.gd): where a place in the world is on it
var posts: Array = []             # [{at: its foot in the world, rows: [[the way or null, words]]}]
var shown := {}                   # the number of a post -> how clear its words are (0 to 1)
var root: Control


func setup(map) -> void:
	layer = 4                     # under the HUD
	process_mode = PROCESS_MODE_ALWAYS       # (a screen that opens stops the game, and the words go all the same)
	for t in map.things:
		if t.has("to"):
			posts.append({"at": Vector2(t["x"], t["y"]) * Art.PIXEL, "rows": rows_of(t["to"])})
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.draw.connect(_draw_words)
	add_child(root)
	set_process(not posts.is_empty())


## What a post says, a row at a time: the places that lie one way together, the first of their rows with the arrow.
static func rows_of(to: Dictionary) -> Array:
	var by := {}                  # an eighth of the round -> the names that way
	for place in to:
		var way := posmod(roundi((to[place] as Vector2).angle() / (PI * 0.25)), 8)
		if not by.has(way):
			by[way] = []
		by[way].append(HOME if place == "home" else str(PLACE_NAMES.get(place, place)))
	var out: Array = []
	for way: int in by:
		var names: Array = by[way]
		for k in range(0, names.size(), A_ROW):
			out.append([way if k == 0 else null, ", ".join(names.slice(k, k + A_ROW)) + ("," if k + A_ROW < names.size() else "")])
	return out


func _process(_delta: float) -> void:
	var now := {}
	if not ui.covered.call():
		for k in posts.size():
			var near := INF
			for i in players.size():
				if not Net.online() or i == Net.me():
					near = minf(near, players[i].global_position.distance_to(posts[k]["at"]))
			if near < NEAR:
				now[k] = clampf((NEAR - near) / (NEAR - FULL), 0.0, 1.0)
	if not now.is_empty() or not shown.is_empty():
		shown = now
		root.queue_redraw()


## Where a post's words stand on the screen: over its boards, or aside or under it where they would cover somebody.
func box_of(k: int) -> Rect2:
	var rows: Array = posts[k]["rows"]
	var wide := 0.0
	for row in rows:
		wide = maxf(wide, Plain.width(row[1], "small"))
	var over: Vector2 = ui._to_screen(posts[k]["at"] - Vector2(0, OVER))
	var under: Vector2 = ui._to_screen(posts[k]["at"])
	var x := clampf(roundf(over.x - wide * 0.5), 14.0, 634.0 - wide)
	var y := maxf(roundf(over.y - rows.size() * LINE), 4.0)
	var home := Rect2(x - 14, y - 2, wide + 20, rows.size() * LINE + 4)
	var foot := under + Vector2(0, UNDER)
	var off := taken()
	# (A chest by the post is kept clear too, but nobody is ever covered for its sake.)
	var with_chests := off + chests_by(k)
	var box := place(home, foot, with_chests)
	return box if _free(box, with_chests) else place(home, foot, off)


## What the words must not cover, on the screen: the smith, Pip, his cage, the waystone, and the prompt of what you can use.
func taken() -> Array:
	var out: Array = folk.standing().map(_on_screen) if folk != null else []
	for pr in ui.prompts:
		out.append(ui.prompt_box(pr))
	return out


## The chests that stand by a post, on the screen.
func chests_by(k: int) -> Array:
	return game.loot.standing(posts[k]["at"], BESIDE).map(_on_screen) if game != null and game.loot != null else []


func _on_screen(r: Rect2) -> Rect2:
	var from: Vector2 = ui._to_screen(r.position)
	return Rect2(from, ui._to_screen(r.end) - from)


## `home` where it covers nothing of `off`; else slid aside, the shorter way that keeps it on the screen and still over
## the post (`foot`: under its foot); else under the post.
static func place(home: Rect2, foot: Vector2, off: Array) -> Rect2:
	var best := home
	var least := INF
	for way in [0.0, 1.0, -1.0]:
		var box := _aside(home, way, off)
		var far := absf(box.position.x - home.position.x)
		if far < least and _free(box, off) and SCREEN.encloses(box) and foot.x > box.position.x and foot.x < box.end.x:
			best = box
			least = far
	return best if least < INF else Rect2(Vector2(home.position.x, foot.y), home.size)


## The box moved one way past everything it meets, and past what it meets there.
static func _aside(box: Rect2, way: float, off: Array) -> Rect2:
	for _i in (off.size() if way != 0.0 else 0):
		for r: Rect2 in off:
			if box.intersects(r):
				box.position.x = r.end.x + GAP if way > 0.0 else r.position.x - GAP - box.size.x
	return box


static func _free(box: Rect2, off: Array) -> bool:
	return not off.any(func(r): return box.intersects(r))


func _draw_words() -> void:
	for k: int in shown:
		var rows: Array = posts[k]["rows"]
		var clear: float = shown[k]
		var box := box_of(k)
		var x := box.position.x + 14.0
		var y := box.position.y + 2.0
		Plain.shade(root, box, clear * 0.55)
		for row in rows:
			if row[0] != null:
				_arrow(Vector2(x - 7, y + 5), float(row[0]) * PI * 0.25, Color(Plain.BRONZE_HEAD, clear))
			Plain.text(root, Vector2(x, y), row[1], "small", Color(Plain.CREAM, clear))
			y += LINE


func _arrow(at: Vector2, turn: float, ink: Color) -> void:
	for pass_i in 2:
		var off := Vector2(0, 1 - pass_i)
		var tint := ink if pass_i == 1 else Color(Plain.SHADE, ink.a * 0.8)
		var way := Vector2.from_angle(turn)
		var side := way.orthogonal()
		root.draw_colored_polygon(PackedVector2Array([at + off + way * 4.5, at + off - way * 0.5 + side * 3.5, at + off - way * 0.5 - side * 3.5]), tint)
		root.draw_line(at + off - way * 4.0, at + off, tint, 1.5)
