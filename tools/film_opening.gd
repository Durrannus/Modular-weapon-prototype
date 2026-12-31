extends SceneTree
## Films the opening (scripts/cave/boat_intro.gd) from end to end with its sounds and captions, for showing it.
##   xvfb-run godot --path . --fixed-fps 30 --resolution 1280x720 --write-movie /tmp/o/opening.avi -s tools/film_opening.gd -- man woman
## (The bodies after `--` are the players in the boat; one man by default. `from=15.6 to=20.6` films only those seconds.
## `real` plays it at real speed instead, without --write-movie, and prints the slowest frame.)

const Boat := preload("res://scripts/cave/boat_intro.gd")
const Art := preload("res://scripts/art.gd")


class Page:
	extends Node2D
	var film: RefCounted
	var t := 0.0
	var info := {}

	func _draw() -> void:
		draw_rect(Rect2(0, 0, 640, 360), Color.BLACK)
		film.draw(self, t)
		var fps := float(info["fps"])
		var frame := int(t * fps)
		var font := Art.font("Silkscreen-Regular")
		for c in info["captions"]:
			var from := int(c["from"])
			var to := int(c["to"])
			if frame < from or frame > to:
				continue
			var a := clampf(minf(float(frame - from + 1), float(to - frame + 1)) / float(info.get("caption_fade", 3.0)), 0.0, 1.0)
			var text := str(c["text"])
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x if font else 300.0
			var top := float(info.get("caption_bottom", 326.0)) - 14.0
			var back := Rect2(roundf(320.0 - w * 0.5) - 10, top - 4, w + 20, 23)
			if not Art.draw_nine(self, "cave/ui/hint_plate.png", back, 4, Color(1, 1, 1, a)):
				draw_rect(back, Color(0.08, 0.07, 0.06, 0.8 * a))
			if font:
				draw_string(font, Vector2(back.position.x + 10, top + 11), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.93, 0.88, 0.78, a))


var page: Page
var sound: Node
var t := 0.0
var stop := 0.0
var real := false
var slowest := 0.0
var slowest_at := 0.0
var frames := 0


func _initialize() -> void:
	var who := []
	stop = Boat.END + 0.6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("from="):
			t = float(a.substr(5))
		elif a == "real":
			real = true
		elif a.begins_with("to="):
			stop = float(a.substr(3))
		else:
			who.append(a)
	if who.is_empty():
		who = ["man"]
	page = Page.new()
	page.film = Boat.new(who)
	page.info = Boat.info()
	root.add_child(page)
	sound = page.film.sounds()
	root.add_child(sound)


func _process(delta: float) -> bool:
	page.t = t
	sound.tick(t)
	page.queue_redraw()
	if not real:
		t += 1.0 / 30.0
		return t > stop
	frames += 1
	if frames > 3 and delta > slowest:
		slowest = delta
		slowest_at = t
	t += delta
	if t > stop:
		print("%d frames in %.1f s, slowest %.1f ms at %.1f s" % [frames, t, slowest * 1000.0, slowest_at])
	return t > stop
