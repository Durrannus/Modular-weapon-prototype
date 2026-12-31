extends "res://scripts/highlands/charts.gd"
## The map of Hollowoak Forest: the Highlands' map (its paper, its cursor, its names), with the forest's own colours, all of
## it shown from the start and a click that takes you there: this is a land for looking round in. In the real game it will
## be blank on the first day (Darren), and the dots will not be on it.

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Things := preload("res://scripts/forest/forest_things.gd")
const Signs := preload("res://scripts/forest/forest_signs.gd")
const Herbalist := preload("res://scripts/forest/herbalist.gd")

## The ground's colours, by ForestMap's grounds: open, and under close trees. Then what is the same on every ground.
const OPEN := ["6f8f52", "6d8468", "7a6a4c", "9a8f66", "83a25a", "8fae66", "899266"]
const SHUT := ["2f4632", "35503f", "3f3a34", "2f4632", "3f5d3f", "48663f", "48663f"]
enum { WAY = 7, POOL, STONES, IRON, COAL, THORN, SCORCH, WALLS }
const REST := {WAY: "dcc888", POOL: "35565a", STONES: "6b4f36", IRON: "b8764a", COAL: "24201f", THORN: "6e4a3e", SCORCH: "6b625c", WALLS: "d8cdb4"}
const KEY_AT := Vector2(34, 60)
## Who waits at a fight (forest_plan.gd BANDS), said on this map so that one kind can be picked to try.
const WHO := {"grabbers": "root grabbers", "pack": "a big pack of root grabbers", "stump": "a walking stump", "stumps": "two walking stumps", "elf": "a wood elf",
	"elves": "two wood elves", "stump and roots": "a walking stump and root grabbers", "elf and roots": "a wood elf and root grabbers", "stump and elf": "a walking stump and a wood elf", "guards": "wood elves, over the herbalist's satchel"}
const KEY := ["fight", "trap", "find", "site", "roots", "gather", "stag", "spark", "stone"]


func _ready() -> void:
	title = "Hollowoak Forest"
	hilly = false
	super()
	var data := PackedByteArray()
	var shut := PackedByteArray()
	data.resize(ForestMap.SIZE * ForestMap.SIZE)
	shut.resize(data.size())
	data.fill(FOG)
	for y in range(map.region.position.y, map.region.end.y):
		for x in range(map.region.position.x, map.region.end.x):
			var i := y * ForestMap.SIZE + x
			data[i] = _code(i)
			shut[i] = 255 if data[i] < WAY and map.thick[i] != ForestMap.CLEAR else 0
	kinds_img = Image.create_from_data(ForestMap.SIZE, ForestMap.SIZE, false, Image.FORMAT_R8, data)
	kinds_tex = ImageTexture.create_from_image(kinds_img)
	var pal := Image.create(16, 2, false, Image.FORMAT_RGBA8)
	pal.fill(Color(PLATE, 0.86))
	for k in WAY:
		pal.set_pixel(k, 0, Color(OPEN[k]))
		pal.set_pixel(k, 1, Color(SHUT[k]))
	for k in REST:
		pal.set_pixel(k, 0, Color(REST[k]))
	for m: ShaderMaterial in [mat, corner_mat]:
		m.set_shader_parameter("palette", ImageTexture.create_from_image(pal))
		m.set_shader_parameter("snow", ImageTexture.create_from_image(Image.create_from_data(ForestMap.SIZE, ForestMap.SIZE, false, Image.FORMAT_R8, shut)))


## Only what has been dug since is drawn anew (the Highlands' map would draw it all, in its own colours).
func _refresh() -> void:
	if map.dug.size() != _dug or map.opened.size() != _found:
		_dug = map.dug.size()
		_found = map.opened.size()
		var now: Array = map.dug.keys()
		for v: int in map.opened:
			now.append_array(Array(map.veils[v]["tiles"]))
		for i: int in now:
			kinds_img.set_pixel(i % ForestMap.SIZE, i / ForestMap.SIZE, Color8(_code(i), 0, 0))
		kinds_tex.update(kinds_img)
	super()


func _code(i: int) -> int:
	var k: int = map.kinds[i]
	if map.thick[i] in [ForestMap.WALL, ForestMap.TRUNK]:
		return WALLS
	if map.ores[i] > 0 and ForestMap.rocky(k):
		return IRON if map.ores[i] == 1 else COAL
	if ForestMap.rocky(k):
		return STONES
	if k == ForestMap.WATER:
		return POOL
	if k == ForestMap.PATH:
		return WAY
	if map.thick[i] == ForestMap.BRAMBLES:
		return THORN
	return SCORCH if map.burn[i] > 150 else map.grounds[i]


func lab_on() -> bool:
	return true


## (It is always day here.)
func day_shown() -> bool:
	return false


func pins() -> Array:
	var l := layout()
	var out: Array = []
	var add := func(id: String, text: String, tile: Vector2, reach: float, icon: bool) -> void:
		out.append({"id": id, "text": text, "at": (l[0].position + (tile - l[1].position) * l[2]).round(), "reach": reach, "icon": icon})
	for p in map.places:
		if p["id"] != "hideout" or _her() == null or _her().kept.has("found"):      # (the one place she sends you to look for)
			add.call(p["id"], p["name"], Vector2(p["at"]), 8.0, true)
	for m in _her().marks() if _her() != null else []:
		add.call(m["id"], m["text"], m["at"], m["r"] * 0.6, false)
	add.call("scrapyard", "The Scrapyard's back", Vector2(map.scrap.get_center()), 8.0, true)
	_set_apart(out, l[0])
	for e in map.entries:
		add.call("way", e["name"], Vector2(e["at"]), 4.0, false)
	for s in map.spots:
		if s["kind"] != "stone":
			add.call("spot", _words_for(s), Vector2(s["at"]), 1.5, false)
	return out


static func _words_for(s: Dictionary) -> String:
	if WHO.has(s.get("band", "")):
		return Things.KINDS["fight"][0] + ": " + WHO[s["band"]]
	var inside := {"spark": ", a Forge Spark in it", "chest": ", a chest in it"}.get(s["what"], "") as String if s["kind"] == "ancient" else ""
	return Things.KINDS[s["what"] if s["kind"] == "site" else s["kind"]][0] + inside


func _her():
	return game.get("herbalist")


func _draw_icon(ci: CanvasItem, id: String, c: Vector2) -> void:
	var k: int = (Art.json("forest/signs.json").get("order", []) as Array).find(Signs.SIGNS.get(id, id))
	ci.draw_texture_rect_region(Art.texture("forest/icons.png"), Rect2(c - Vector2(8, 8), Vector2(16, 16)), Rect2(16.0 * k, 0, 16, 16))


func _draw_marks(ci: CanvasItem, r: Rect2, top_left: Vector2, scale: float) -> void:
	var inside := r.grow(-2.0)
	var under: Array = pins().filter(func(p): return p["icon"]) if ci != corner_marks else []
	for s in map.spots:
		var at := r.position + (Vector2(s["at"]) + Vector2(0.5, 0.5) - top_left) * scale
		if inside.has_point(at) and not under.any(func(p): return (p["at"] as Vector2).distance_to(at) < 8.0):
			_dot(ci, at.round(), s["kind"])
	for m in _her().marks() if _her() != null else []:
		Herbalist.draw_mark(ci, m, r, top_left, scale)
	super(ci, r, top_left, scale)


func _dot(ci: CanvasItem, c: Vector2, kind: String) -> void:
	var r := 0.5 if kind == "stone" else 1.0
	ci.draw_rect(Rect2(c, Vector2.ZERO).grow(r + 0.5), PLATE)
	ci.draw_rect(Rect2(c, Vector2.ZERO).grow(r), Color(Things.KINDS[kind][1]))


func _draw_over() -> void:
	super()
	var over := screen.get_node("Over") as Control
	var at := KEY_AT
	for k: String in KEY:
		_dot(over, at + Vector2(3, 6), k)
		Crafted.ink(over, at + Vector2(12, 0), Things.KINDS[k][0], "small", Crafted.INK)
		at.y += 14.0
	at.y += 6.0
	for e in [[WAY, "A worn way"], [IRON, "Iron"], [COAL, "Coal"], [THORN, "Thorns"], [SCORCH, "Scorched, by the Ashen Fields"]]:
		over.draw_rect(Rect2(at + Vector2(0, 3), Vector2(7, 7)), PLATE)
		over.draw_rect(Rect2(at + Vector2(1, 4), Vector2(5, 5)), Color(REST[e[0]]))
		Crafted.ink(over, at + Vector2(12, 0), e[1], "small", Crafted.INK)
		at.y += 14.0
	Crafted.ink(over, Vector2(500, 60), "World %d" % map.seed_value, "small", Crafted.INK)
