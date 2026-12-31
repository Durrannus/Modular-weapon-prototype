extends RefCounted
## EVERYTHING HOLLOWOAK FOREST'S VIEW NEEDS BEFORE ITS FIRST FRAME, got ready without the game standing still: `work` does all
## that takes long (what the ground looks like everywhere, the shadows, reading every picture) and may run on a thread;
## then `step` makes one finished picture at a time into something the screen can show, which only the game's own thread
## may do. forest_view.gd takes it as `made`. (Until 31 December 2026 the view did all of it in one go as the lab's
## forest opened; a forest that is laid while the game runs has no loading screen to hide that.)

const ForestMap := preload("res://scripts/forest/forest_map.gd")
const Looks := preload("res://scripts/forest/forest_looks.gd")
const Things := preload("res://scripts/forest/forest_things.gd")
const Art := preload("res://scripts/art.gd")
const Breath := preload("res://scripts/breath.gd")

const GROUNDS := ["moss_a", "moss_b", "moss_c", "litter_a", "litter_b", "fern", "bog", "bog_water", "thorn", "singed", "scorched", "track",
	"#painted/grass_a", "#painted/dug_floor", "top_forest", "top_iron", "top_coal", "#painted/top_grey_joined"]
const FACES := ["face_forest", "face_iron_full", "face_coal_full", "#painted/face_grey"]
const SHADER := "res://shaders/forest_ground.gdshader"
const NOISE := "forest/ground/noise.png"

var looks: Looks
var things: Things
var fields := {}                 # the ground's small pictures as the shader has them, by their names there
var material: ShaderMaterial
var rim: ImageTexture            # in a world: the dark over its outer edges (forest_view.gd `rim_of`) ...
var _rim: Image                  # ... still a picture
var _pictures := {}              # a sheet -> its picture, read
var _layers := {}                # "ground" and "face" -> their pictures


## `stop`: as in forest_gen.gd `lay`. False if it was given up.
func work(map: ForestMap, stop: Array = []) -> bool:
	looks = Looks.new(map)
	if not map.dug.is_empty():
		looks.dug(map.dug.keys().map(func(i): return ForestMap.tile(i)))
	if not stop.is_empty():
		return false
	if map.joined:
		_rim = load("res://scripts/forest/forest_view.gd").rim_of(map)
		Breath.take()
	looks.draw_shadows()
	things = Things.new(map, looks)
	if not stop.is_empty():
		return false
	for rel: String in ["forest/feet.png", NOISE] + things.sheets() + _foes():
		_pictures[rel] = Art.image(Art.ART_DIR + rel)
		Breath.take()
	_pictures["forest/trees.png"] = looks.sheet()
	_layers = {"ground": _read(GROUNDS), "face": _read(FACES)}
	return stop.is_empty()


## Who lives there: their pictures are read here, too, or the first of a kind on the screen holds the game up.
static func _foes() -> Array:
	var out := {}
	for who in Art.json("forest/foes.json").get("actors", {}).values():
		out[str(who["sheet"])] = true
	return out.keys()


static func _read(names: Array) -> Array[Image]:
	var all: Array[Image] = []
	for n: String in names:
		var img := Art.image(Art.ART_DIR + ("highlands/" + n.substr(1) if n.begins_with("#") else "forest/ground/" + n) + ".png")
		img.convert(Image.FORMAT_RGB8)
		all.append(img)
		Breath.take()
	return all


## The next piece; true once there is nothing left to do.
func step() -> bool:
	if material == null:
		material = ShaderMaterial.new()
		material.shader = load(SHADER)
		return false
	if _rim != null:
		rim = ImageTexture.create_from_image(_rim)
		_rim = null
		return false
	if not _pictures.is_empty():
		var rel: String = _pictures.keys()[0]
		if not Art.has_loaded(rel) and _pictures[rel] != null:
			Art.keep(rel, ImageTexture.create_from_image(_pictures[rel]))
		_pictures.erase(rel)
		return false
	for name: String in looks.fields:
		if not fields.has(name):
			fields[name] = ImageTexture.create_from_image(looks.fields[name])
			material.set_shader_parameter(name, fields[name])
			return false
	if not _layers.is_empty():
		var name: String = _layers.keys()[0]
		var array := Texture2DArray.new()
		array.create_from_images(_layers[name])
		material.set_shader_parameter(name, array)
		_layers.erase(name)
		return false
	if looks.show_shadow():
		return false
	material.set_shader_parameter("ores", fields["stone"])       # (read softly, for the veins)
	material.set_shader_parameter("noise", Art.texture(NOISE))
	return true


func let_go() -> void:
	if looks != null:
		looks.let_go()
