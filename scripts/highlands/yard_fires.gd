extends RefCounted
## The Scrapyard's moving fire, lava and hanging bits (Darren, 22 December 2026: "the molten forge needs a lava
## animation", "firepits need animating, and totems should blow a little in the wind", "the wall torches need
## animating"). Thirty-two small loops over the painted ground, each holding only the pixels that move, so the painting
## under them is untouched: nine wall torches, eighteen firepits, the molten forge (mouth, lava, glowing cracks) and two
## totems. The sheets and their book (art/scrapyard/new/dungeon_fx.json) are the art thread's; every one comes round
## without a jump. STAND-INS until PixelLab is back.
##
## They lie on the ground: over the ground's pictures, under everybody, and under the covers, so a room nobody has seen
## stays hidden. Only the ones on the screen are stepped, and only when their frame changes.

const Art := preload("res://scripts/art.gd")
const BOOK := "scrapyard/new/dungeon_fx.json"
const EDGE := 48.0                 # a loop this near the screen's edge (world units) is kept going

var loops: Array = []              # [{s: Sprite2D, w, frames, fps, now, box: Rect2 (world)}]


## Lays them after the ground's pictures (yard.gd's `_flat` puts each on the ground).
func setup(yard) -> void:
	for l in Art.json(BOOK).get("loops", []):
		var s: Sprite2D = yard._flat(str(l["file"]), Vector2(float(l["x"]), float(l["y"])), -9)
		var size := Vector2(float(l["w"]), float(l["h"]))
		s.region_enabled = true
		s.region_rect = Rect2(Vector2(0, float(l["row"]) * size.y), size)
		s.set_meta("land", true)
		loops.append({"s": s, "name": str(l["name"]), "w": size.x, "frames": int(l["frames"]), "fps": float(l["fps"]), "now": 0,
			"box": Rect2(s.position, size * float(yard.PX))})


## `view`: what the screen shows of the world (an empty one: everything is stepped).
func tick(clock: float, view: Rect2) -> void:
	var all := view.size == Vector2.ZERO
	for l in loops:
		if not all and not view.intersects(l["box"]):
			continue
		var n := int(clock * float(l["fps"])) % int(l["frames"])
		if n != int(l["now"]):
			l["now"] = n
			(l["s"] as Sprite2D).region_rect.position.x = float(n) * float(l["w"])
