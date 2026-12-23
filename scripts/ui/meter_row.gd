extends RefCounted
## EVERY WEAPON'S METER, IN ONE PLACE JUST BELOW THE HEALTH BAR (the Game Bible: "Every weapon's resource sits in the
## same place"; Darren, 14 December): the sword's Focus, the hammer's Force, the bow's arrows with their count, the
## staff's mana. hud.gd draws it for each player, in the new look and in the old one. The most a quiver or a staff
## holds is asked every time it is drawn (Forge Sparks raise it).

const Plain := preload("res://scripts/ui/plain.gd")
const Art := preload("res://scripts/art.gd")

const WIDE := 90.0                    # as the health bar
const TALL := 4.0
const DROP := 7.0                     # the room the row takes under the health bar
const COUNT_W := 15.0                 # the arrow count's, at the row's right end
const PICTURED := 18                  # more arrows than this are drawn as a bar in as many cuts

const FOCUS := [Color8(74, 86, 92), Color8(150, 168, 170), Color8(206, 220, 214)]      # pale steel: dark edge, fill, light
const FOCUSED := [Color8(120, 92, 44), Color8(236, 210, 142), Color8(255, 244, 208)]   # ... and while Focused, lamplight
const FORCE := [Color8(96, 66, 44), Color8(182, 138, 98), Color8(218, 182, 142)]       # clay (gold is the Memory bar's)
const FORCE_FULL := [Color8(120, 70, 30), Color8(240, 186, 104), Color8(255, 236, 190)]
const SPENT := Color(0.35, 0.33, 0.31, 0.8)


## Does this player's weapon have a meter to show?
static func has(p) -> bool:
	if not is_instance_valid(p) or p.is_down or not p.weapon.has("blade"):
		return false
	match str(p.weapon.get("weapon", "sword")):
		"bow":
			return int(p.quiver_most()) > 0
		"staff", "sword", "hammer":
			return true
	return false


static func room(p) -> float:
	return DROP if has(p) else 0.0


## The sword's or the hammer's, with its top left at `at`.
static func draw_built(ci: CanvasItem, p, at: Vector2, fade: float) -> void:
	var m = p.meters
	var hot: bool = m.focused > 0.0 or m.full()
	var ramp: Array = (FOCUSED if hot else FOCUS) if m.kind != "hammer" else (FORCE_FULL if hot else FORCE)
	_bar(ci, at, m.shown(), ramp, fade, m.lost)
	if m.flash > 0.0:
		Plain.box(ci, Rect2(at, Vector2(WIDE, TALL)), 4, Color(1.0, 0.97, 0.88, 0.55 * fade * clampf(m.flash / 0.35, 0.0, 1.0)))


static func _bar(ci: CanvasItem, at: Vector2, share: float, ramp: Array, fade: float, lost := 0.0) -> void:
	var r := Rect2(at, Vector2(WIDE, TALL))
	Plain.box(ci, r, 4, Color(0, 0, 0, 0.55 * fade))
	if lost > 0.0:
		Plain.box(ci, Rect2(at, Vector2(minf(ceilf(WIDE * (share + lost)), WIDE), TALL)), 4, Color(0.93, 0.85, 0.78, 0.4 * fade))
	if share > 0.0:
		var w := maxf(ceilf(WIDE * clampf(share, 0.0, 1.0)), 3.0)
		Plain.box(ci, Rect2(at, Vector2(w, TALL)), 4, Color(ramp[1], fade))
		Plain.box(ci, Rect2(at + Vector2(1.0, 0.5), Vector2(maxf(w - 2.0, 1.0), 1.0)), 1, Color(ramp[2], fade))
		Plain.box(ci, Rect2(at + Vector2(0.5, TALL - 1.0), Vector2(maxf(w - 1.0, 1.0), 1.0)), 1, Color(ramp[0], 0.8 * fade))
	Plain.box(ci, r, 4, Color(0, 0, 0, 0), Color(1.0, 0.96, 0.86, 0.22 * fade))


## A bow's: a small arrow for each the quiver holds, pale while it is there and dark once shot, and how many are left
## as a number at the row's right end; while it reloads, a bar filling in their place.
static func draw_arrows(ci: CanvasItem, p, at: Vector2, fade: float) -> void:
	var most: int = p.quiver_most()
	if most <= 0:
		return
	var ink := Color(Plain.CREAM, fade)
	if p.reload_t > 0.0:
		_bar(ci, at, clampf(1.0 - float(p.reload_t) / float(p.reload_time()), 0.0, 1.0), [SPENT, Plain.DIM, Plain.CREAM], fade)
		return
	var full: int = p.quiver_left()
	var wide := WIDE - COUNT_W
	if most > PICTURED:
		# Too many to tell apart: cuts of a bar.
		var cut := wide / float(most)
		for k in most:
			var x0 := at.x + roundf(float(k) * cut * 2.0) * 0.5
			var x1 := at.x + roundf(float(k + 1) * cut * 2.0) * 0.5
			ci.draw_rect(Rect2(x0, at.y, maxf(x1 - x0 - 0.5, 0.5), TALL), ink if k < full else Color(SPENT, SPENT.a * fade))
	else:
		var step := minf(12.0, floorf(wide / float(most) * 2.0) * 0.5)
		for k in most:
			var col := ink if k < full else Color(SPENT, SPENT.a * fade)
			var ax := at.x + float(k) * step
			var ay := at.y + 2.5
			var w := step - 1.5
			ci.draw_line(Vector2(ax, ay), Vector2(ax + w - 2.0, ay), col, 1.0)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(ax + w, ay), Vector2(ax + w - 2.0, ay - 1.5), Vector2(ax + w - 2.0, ay + 1.5)]), col)
	Plain.text(ci, Vector2(at.x + wide, at.y - 3.0), str(full), "caps", ink, HORIZONTAL_ALIGNMENT_RIGHT, COUNT_W)


## The meter of a weapon nobody holds yet, partly full: the crate's cards show what each builds or spends.
static func draw_sample(ci: CanvasItem, kind: String, at: Vector2) -> void:
	match kind:
		"bow":
			for k in 12:
				var col := Plain.CREAM if k < 8 else SPENT
				var a := at + Vector2(float(k) * 7.5, 2.5)
				ci.draw_line(a, a + Vector2(4.0, 0), col, 1.0)
				ci.draw_colored_polygon(PackedVector2Array([a + Vector2(6.0, 0), a + Vector2(4.0, -1.5), a + Vector2(4.0, 1.5)]), col)
		"staff":
			var frame := Art.texture("hud/mana_frame.png")
			var fill := Art.texture("hud/mana_fill.png")
			if frame == null or fill == null:
				return
			var inner: Array = Art.json("swing/staff/staff.json").get("hud", {}).get("mana_frame", {}).get("fill_at", [6, 2])
			var w := roundf(fill.get_width() * 0.65)
			at.x += roundf((WIDE - frame.get_width()) * 0.5)
			ci.draw_texture(frame, at)
			ci.draw_texture_rect_region(fill, Rect2(at + Vector2(inner[0], inner[1]), Vector2(w, fill.get_height())), Rect2(0, 0, w, fill.get_height()))
		"hammer":
			_bar(ci, at, 0.65, FORCE, 1.0)
		_:
			_bar(ci, at, 0.65, FOCUS, 1.0)
