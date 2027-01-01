extends RefCounted
## THE NEW RUNE EFFECTS (version 179): Shockwave, Shards, Hook, Lance, Overflow, Quake, Aftershock and Arrow Rain, drawn from
## art/fx_new/ in place of today's strips of the same name. Darren, 1 January 2027: "Yes" to these eight; the other sixteen runes
## "was better before" and keep today's. One table says all of it (art/fx_new/fx_new.json): a strip that is not in it is today's, and
## without the folder everything is. Only the eye reads any of this: no rule asks it anything.
##
## Two things are new about them. They are drawn finer (`size_of`: how big a strip's pixel is beside today's), and what lies on the
## ground is drawn there, under everybody. Quake's and Aftershock's cracks are not pictures but maps: shaders/ground_crack.gdshader splits
## whatever floor is under them, so a map may never be drawn without it (`is_crack`, `crack_material`).

const Art := preload("res://scripts/art.gd")
const SpriteOnce := preload("res://scripts/fx/sprite_once.gd")
const CRACK := preload("res://shaders/ground_crack.gdshader")
const FOLDER := "fx_new"
const GROUND_Z := -8                 # on the floor: over the rugs (-9), under whoever stands there
const NONE := {}
const STILL := Color8(128, 128, 20)  # in a crack's map: the floor as it is
const SNAP := [0.05, 0.1]            # a section of Quake's crack opens in three steps: seconds after the front has passed it
const COOLS := 3                     # the first of the frames in which it cools
const TOE := 5.0                     # Quake's crack begins in a point this far ahead of the middle of the feet (strip pixels)
const FRAMES := 6                    # frames of each section, and of each length of its end
const LINK := 10.0                   # Hook's chain: a link this often (strip pixels)
const BITES := 20.0                  # its prongs, not its eye, end in the enemy's chest
const SWELLS := 0.12                 # Overflow's bolt as it leaves the crystal, of its full size

static var on := true                # (false: today's art for all, as without the folder. The checks')
static var _table := {}
static var _read := false
static var _cracks := {}             # ember colour -> its material
static var _warm := false


## Every new strip by its name, each part of one that has several by its own. Worked out once.
static func table() -> Dictionary:
	if not _read:
		_read = true
		_table = _made(Art.json(FOLDER + "/fx_new.json"))
	return _table


static func _made(book: Dictionary) -> Dictionary:
	var out := {}
	for key in book:
		var e: Dictionary = book[key]
		var parts: Dictionary = e.get("parts", {key: str(e.get("blend", "add"))})
		for name in parts:
			if not FileAccess.file_exists(Art.ART_DIR + FOLDER + "/%s.png" % name):
				continue
			out[name] = {"folder": FOLDER, "file": FOLDER + "/%s.png" % name, "frame": e["frame"], "frames": int(e["frames"]),
				"fps": float(e["fps"]), "origin": e["origin"], "normal": parts[name] != "add", "size": float(e["size"]),
				"ground": str(e.get("lies", "")).begins_with("ground"), "crack": e.get("crack_parts", []).has(name),
				"ember": str(e.get("ember", "#f06a2a")), "sections": int(e.get("sections", 0)), "tips": e.get("tips", [])}
	return out


## A new strip's numbers, as BowArt.fx gives today's ({}: there is none, draw today's).
static func of(name: String) -> Dictionary:
	return table().get(name, NONE) if on else NONE


static func has(name: String) -> bool:
	return on and table().has(name)


static func texture(name: String) -> Texture2D:
	return Art.texture(str(of(name)["file"])) if has(name) else null


## How big one of its pixels is beside one of today's strips' (1: it is today's).
static func size_of(name: String) -> float:
	return float(of(name)["size"]) if has(name) else 1.0


static func px(name: String) -> float:
	return Art.PIXEL * size_of(name)


static func blends_normal(folder: String, name: String) -> bool:
	return bool(of(name)["normal"]) if folder == FOLDER and has(name) else Art.blends_normal(folder, name)


static func on_ground(name: String) -> bool:
	return has(name) and bool(of(name)["ground"])


static func is_crack(name: String) -> bool:
	return has(name) and bool(of(name)["crack"])


## What splits the floor under a crack's map. One for each colour of ember.
static func crack_material(name: String) -> ShaderMaterial:
	var ember := str(of(name)["ember"])
	if not _cracks.has(ember):
		var m := ShaderMaterial.new()
		m.shader = CRACK
		m.set_shader_parameter("ember", Color(ember))
		_cracks[ember] = m
	return _cracks[ember]


## The first crack of all cost the game a frame or two (its shader is made the first time it is drawn). So it is drawn once while the
## game is being put up, over a map that moves nothing and lights nothing: it cannot be seen. The strips are read then too.
static func warm(game: Node) -> void:
	if _warm or not is_crack("quake_crack"):
		return
	_warm = true
	for name in table():
		texture(name)
	var still := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	still.fill(STILL)
	var layer := CanvasLayer.new()
	layer.layer = 0
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(still)
	s.material = crack_material("quake_crack")
	s.position = Vector2(8, 8)
	layer.add_child(s)
	game.add_child(layer)
	s.draw.connect(func(): layer.get_tree().create_timer(0.5).timeout.connect(layer.queue_free))


## The rest of what a strip that has just been put in the world needs: its crack's material (whatever else would colour it), its
## place on the ground, and its other parts. `top`: where what is up in the air goes (the effects layer).
static func dress(n: SpriteOnce, name: String, top: Node) -> void:
	if not has(name):
		return
	if is_crack(name):
		n.material = crack_material(name)
	if on_ground(name):
		n.z_index = GROUND_Z
	for part in [name + "_back", name + "_dust"]:
		if has(part):
			_part(n, part, top)


## Another part of the same effect: it plays in step with the strip it belongs to and goes with it. What lies on the floor is on the
## floor; only the dust is up in the air.
static func _part(n: SpriteOnce, part: String, top: Node) -> void:
	var info := of(part)
	var q := SpriteOnce.new()
	q.texture = texture(part)
	q.frames = info["frames"]
	q.fps = info["fps"]
	q.origin = n.origin
	q.angle = n.angle
	q.size = n.size
	q.additive = not info["normal"]
	q.mate = n
	if part.ends_with("_dust"):
		top.add_child(q)
	else:
		n.get_parent().add_child(q)
		q.z_index = GROUND_Z
	q.global_position = n.global_position


# --- What is drawn by hand ---------------------------------------------------------------------------------------------------

## One of rune_fx.gd's: Shockwave's wave, Hook's chain, Quake's crack. False: it has no new picture, draw today's.
static func draw_rune(n: Node2D) -> bool:
	match n.kind:
		"wave" when has("shockwave_wave"):
			_wave(n)
		"chain" when has("chain_link") and has("hook_head"):
			_chain(n)
		"crack" when lies_split(n):
			_crack(n)
		_:
			return false
	return true


## Is this crack a split in the floor? (Without the shader its map is never drawn.)
static func lies_split(n: Node2D) -> bool:
	return is_crack("quake_crack") and is_crack("quake_crack_end") and n.material == crack_material("quake_crack")


## The strip breaks up and fades by itself.
static func _wave(n: Node2D) -> void:
	var info := of("shockwave_wave")
	var frames: int = info["frames"]
	Art.draw_strip(n, texture("shockwave_wave"), frames, mini(int(n.t / n.life * frames), frames - 1), Vector2.ZERO,
		_origin(info), false, Color.WHITE, px("shockwave_wave") * n.size)


## It flies out at the height of the hand, bites the enemy in the chest and holds while it is dragged; with nobody on it, it comes back.
static func _chain(n: Node2D) -> void:
	var empty: bool = n.to_node == null and n.to_at != Vector2.INF
	if not is_instance_valid(n.from_node) or not empty and not is_instance_valid(n.to_node):
		return
	var a: Vector2 = n.from_node.global_position + n.from_offset - n.global_position
	var b: Vector2 = (n.to_at if empty else n.to_node.global_position) - n.global_position + Vector2(0.0, n.from_offset.y)
	var way := (b - a).normalized()
	if not empty:
		b -= way * minf(BITES, a.distance_to(b))
	var reach := clampf(n.t / 0.08, 0.0, 1.0)
	if empty:
		reach = minf(reach, clampf((n.life - n.t) / maxf(n.life - 0.12, 0.01), 0.0, 1.0))
	var end := a.lerp(b, reach)
	var tint := Color(1, 1, 1, (1.0 - n.t / n.life) * 1.5)
	var step := LINK * px("chain_link")
	for i in int(a.distance_to(end) / step) + 1:
		Art.draw_strip(n, texture("chain_link"), 2, i % 2, a + way * step * i, _origin(of("chain_link")), false, tint, px("chain_link"), way.angle())
	var head := "hook_head_bite" if reach >= 1.0 and not empty and has("hook_head_bite") else "hook_head"
	Art.draw_strip(n, texture(head), 1, 0, end, _origin(of(head)), false, tint, px(head), way.angle())


## The floor splits in sections (Darren: "do it in sections like a ground would crack"): whole ones at their true size, each snapping
## open once the front has passed it, and at the end of what is open the tip that fits. Then all of it cools together.
## It begins in a tip too, the shortest one turned round: it starts at the middle of the feet, and a flat end showed there as soon as
## whoever made it had walked off. (Right up against a wall there is only room for the two tips, pressed together.)
static func _crack(n: Node2D) -> void:
	var info := of("quake_crack")
	var wide := float(info["frame"][0])
	var s := px("quake_crack")
	var full: float = n.reach / s
	var run := maxf(n.run, 0.01)
	var front := full * clampf(n.t / run, 0.0, 1.0)
	var tips: Array = of("quake_crack_end")["tips"]
	var least := float(tips[0])
	var start := least + TOE
	var tight := minf(full / (start + least), 1.0)
	var cool := COOLS + mini(int(clampf((n.t - run) / maxf(n.life - run, 0.01), 0.0, 1.0) * COOLS), COOLS - 1) if n.t > run else 0
	var open := mini(maxi(int((front - start - least) / wide), 0), maxi(int((full - start - least) / wide), 0))
	var root := -1   # the frame of whatever joins the tip it begins in
	for i in open:
		var age := (front - start - float(i + 1) * wide) / maxf(full, 1.0) * run
		var frame := maxi(0 if age < SNAP[0] else (1 if age < SNAP[1] else 2), cool)
		# (Every other one upside down and the four sections in turn, so the same bend never comes twice running.)
		_piece(n, "quake_crack", start + float(i) * wide, (i * 3 + 1) % int(info["sections"]), frame, Vector2(1, -1 if i % 2 == 1 else 1))
		root = frame if i == 0 else root
	var need := front / tight - start - float(open) * wide
	if need >= least * 0.6:
		var frame := maxi(2 if n.t >= run else 1, cool)
		_piece(n, "quake_crack_end", start + float(open) * wide, nearest(tips, need), frame, Vector2(tight, 1))
		root = frame if root < 0 else root
	if root >= 0:
		_piece(n, "quake_crack_end", -start, 0, root, Vector2(-tight, 1))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## `turn`: 1 as it is, -1 turned round (x) or upside down (y); then `along` counts the way it is turned.
static func _piece(n: Node2D, name: String, along: float, which: int, frame: int, turn: Vector2) -> void:
	var size: Array = of(name)["frame"]
	var s := px(name)
	n.draw_set_transform(Vector2.ZERO, n.dir.angle(), Vector2(s, s * maxf(n.size, 1.0)) * turn)
	# (clip_uv off: held still at a piece's edge, the shader would not know how far a pixel is, and drew a dark line down each seam.)
	n.draw_texture_rect_region(texture(name), Rect2(along, -float(size[1]) * 0.5, size[0], size[1]),
		Rect2(float(which * FRAMES + frame) * float(size[0]), 0, size[0], size[1]), Color.WHITE, false, false)


## Which of `lengths` is nearest to `want`.
static func nearest(lengths: Array, want: float) -> int:
	var best := 0
	for j in lengths.size():
		if absf(float(lengths[j]) - want) < absf(float(lengths[best]) - want):
			best = j
	return best


static func _origin(info: Dictionary) -> Vector2:
	return Vector2(info["origin"][0], info["origin"][1])


## Overflow's bolt itself, big and solid, drawn instead of the plain one: it swells out of the crystal, never longer behind its head
## than it has flown since it showed (`shown`).
static func draw_bolt(arrow: Node2D, name: String, at: Vector2, shown: float) -> void:
	var info := of(name)
	var o := _origin(info)
	var s: float = px(name) * arrow.big
	s *= clampf(shown / maxf(o.x * s, 1.0), SWELLS, 1.0)
	var frame := int(Time.get_ticks_msec() / 1000.0 * float(info["fps"])) % int(info["frames"])
	var size := Vector2(info["frame"][0], info["frame"][1])
	arrow.draw_set_transform(at, arrow.dir.angle(), Vector2(s, s))
	arrow.draw_texture_rect_region(texture(name), Rect2(-o, size), Rect2(Vector2(frame * size.x, 0), size))
