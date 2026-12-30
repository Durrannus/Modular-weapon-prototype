extends RefCounted
## THE GROUND OVER A THING'S FOOT, IN THE GROUND'S OWN LIGHT. The grass, earth or snow that painted_land.gd `feet_for` lays
## over the foot of whatever stands on the land is a piece of the ground, so by night and under the hill it takes the ground's
## colours and not its thing's (which is kept a little lighter, so it is seen: LandLight.actor_tint). Until version 173 it
## was a picture beside its thing's that the night never reached, and stood bright green round every foot in the dark.
##
## `over` puts it on a node; land_view.gd tells it the light at its foot (`light`) and gives the land's own trees and
## boulders `material()`.

const SHADER := preload("res://shaders/grown_foot.gdshader")
const MARK := "grown_foot"

static var _mat: ShaderMaterial


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
	return _mat


## Lays `f` ({img, fx, fy} of `feet_for`; {}: nothing) over node n's foot, `at` from the node, `px` of its units a pixel.
static func over(n: CanvasItem, f: Dictionary, at: Vector2, px: float) -> Sprite2D:
	if f.is_empty():
		return null
	var s := Sprite2D.new()
	s.name = "Feet"
	s.texture = ImageTexture.create_from_image(f["img"])
	s.centered = false
	s.scale = Vector2(px, px)
	s.position = at - Vector2(float(f["fx"]), float(f["fy"])) * px
	s.material = material()
	n.add_child(s)
	n.set_meta(MARK, true)
	return s


## Node n is itself a piece of the ground (the bare earth a stone lay on).
static func ground(n: CanvasItem) -> void:
	n.material = material()
	n.set_meta(MARK, true)


## The light at node n's foot, for what lies over it. True if n itself is ground: it wants no tint but this.
static func light(n: CanvasItem, tint: Color) -> bool:
	if n.material == _mat:
		n.self_modulate = Color(tint.r, tint.g, tint.b, n.self_modulate.a)
		return true
	for c in n.get_children():
		if c is Sprite2D and c.material == _mat:
			c.self_modulate = Color(tint.r, tint.g, tint.b, c.self_modulate.a)
	return false
