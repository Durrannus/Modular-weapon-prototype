extends Node2D
## A character's name over its head, for the others in the squad to see (Darren, 23 December 2026: "the ability to name a
## character"). One for each player when there is more than one; online only over your partner. It lies on the layer
## over the land that moves with it (game_base.gd `fx_layer`), so the night does not darken it, and it is drawn once:
## afterwards only its place changes. In the player's own colour; faint while they are down.

const Art := preload("res://scripts/art.gd")
const Plain := preload("res://scripts/ui/plain.gd")

const OVER := 46.0            # above the feet's point, in world units
const FAINT := 0.45
const ROOM := 140.0         # wide enough for twelve of the widest letter

var player = null
var shown := ""


static func hang(p, layer: Node) -> Node2D:
	var n = new()
	n.player = p
	layer.add_child(n)
	return n


func _ready() -> void:
	scale = Vector2(Art.VIEW_UNIT, Art.VIEW_UNIT)
	_process(0.0)


func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		queue_free()
		return
	visible = player.is_visible_in_tree() and player.called != ""
	if not visible:
		return
	global_position = (player.global_position + Vector2(0.0, -OVER - float(player.carried_lift))).round()
	modulate.a = FAINT if player.is_down else 0.9
	if shown != player.called:
		shown = player.called
		queue_redraw()


func _draw() -> void:
	var ink := (Art.PLAYER_COLORS[player.index % Art.PLAYER_COLORS.size()] as Color).lerp(Plain.CREAM, 0.6)
	# (A dark edge all round, as it lies on grass, rock and fog alike.)
	var foot := Vector2(-ROOM * 0.5, 0.0)
	draw_string_outline(Plain.font_of("small"), foot, shown, HORIZONTAL_ALIGNMENT_CENTER, ROOM, Plain.size_of("small"), 4, Color(0.04, 0.03, 0.06, 0.85))
	draw_string(Plain.font_of("small"), foot, shown, HORIZONTAL_ALIGNMENT_CENTER, ROOM, Plain.size_of("small"), ink)
