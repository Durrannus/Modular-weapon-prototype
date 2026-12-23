extends RefCounted
## The new opening (the Bible, World doc, "Opening and tutorial cave"): the dream of a burning anvil, waking at sea with
## a drawing of it, steering for a glow, the storm and the cliff with the sword in it, the wreck, and the forge stirring.
## Darren, 23 December, on its film: "Yeh for now it's fine, needs better sound effects and visuals. And maybe some
## background low volume music". So it plays; `OLD` in the lab still shows the old one (art/cutscene/intro).
## It is drawn live, not a set of pictures, so that whoever is playing is in the boat: one to four players, each their
## own body. One dot of the 640 x 360 screen is one dot of every picture. cave_ui.gd plays it exactly as it plays the
## old one (its captions, "Press again to skip") and only asks `draw` for the picture. Nothing in here
## remembers anything: the picture at a time is worked out from the time alone.
## Pictures: tools/new_art/make_intro.py, all stand-ins.

const Art := preload("res://scripts/art.gd")
const Look := preload("res://scripts/look.gd")
const BoatSound := preload("res://scripts/cave/boat_sound.gd")      # what it sounds like
static var OLD := 0.0

const DIR := "cutscene/boat/"
const CARD := DIR + "card.png"      ## the picture on the "Shipwrecked" card after it: the boat's bow on the reef
const FPS := 60.0
## When each shot starts, and the end.
const DREAM := 0.0
const WAKE := 5.0
const STEER := 10.8
const STORM := 15.6
const REEF := 20.6
const BEACH := 23.0
const FORGE := 29.9
const END := 33.9
const FADE := 0.5
const W := 640.0
const H := 360.0
## The two flashes of the storm: when each comes, after STORM.
const FLASHES := [1.2, 1.45, 3.1]
const STRIKE := 1.55                ## the boat meets the rocks, after REEF
const FALLS := 3.7                  ## the roof of the way in comes down, after BEACH

var who: Array = []                 ## each player's body: "man" or "woman"
var looks: Array = []              ## each player's colours and haircut (scripts/look.gd); shorter than `who`: as drawn
var _tex := {}
var _sea_now: Array = []            ## the sea last drawn in this picture, for what stands in it (`_lap`)


func _init(bodies: Array = ["man"], their_looks: Array = []) -> void:
	who = bodies.slice(0, 4)
	looks = their_looks
	if who.is_empty():
		who = ["man"]


## Whether this copy of the game has its pictures.
static func ready() -> bool:
	return Art.texture(DIR + "sea_storm.png") != null


## The film for these players, or null: the lab wants the old opening, or there are no pictures. (The old crew
## have no picture of lying down: the man stands in for them.)
static func film(players: Array) -> RefCounted:
	if (OLD > 0.0 and Art.texture("cutscene/intro/f_000.png") != null) or not ready():
		return null
	return new(players.map(func(p): return str(p.character) if str(p.character) in ["man", "woman"] else "man"), players.map(func(p): return p.look))


## What cave_ui.gd needs to play it, in the form of the old one's json.
static func info() -> Dictionary:
	return {"fps": FPS, "frames": int(END * FPS), "caption_fade": 18.0,
		"captions": [
			_words(WAKE + 1.9, STEER - 0.5, "The same dream again. You draw it before it fades."),
			_words(STEER + 1.2, STORM - 0.4, "Tonight there is a light."),
			_words(STORM + 1.6, REEF - 0.4, "It burns inside the rock."),
			_words(BEACH + FALLS + 0.5, FORGE - 0.3, "The sea has the boat. The way back is gone."),
		],}


## Its own sounds and music, each shot's (boat_sound.gd).
func sounds() -> Node:
	return BoatSound.new()


static func _words(from: float, to: float, text: String) -> Dictionary:
	return {"from": int(from * FPS), "to": int(to * FPS), "text": text}


## Which shot is on at a time: its number (0 to 5; the wreck is two pictures), when it started, when it ends.
static func shot(t: float) -> Array:
	var starts := [DREAM, WAKE, STEER, STORM, REEF, BEACH, FORGE, END]
	for k in 7:
		if t < starts[k + 1]:
			return [k, starts[k], starts[k + 1]]
	return [6, FORGE, END]


## The picture at `t` seconds, over the whole 640 x 360 of `ci`.
func draw(ci: CanvasItem, t: float) -> void:
	var s := shot(t)
	var u: float = t - s[1]
	ci.draw_rect(Rect2(0, 0, W, H), Color.BLACK)
	match int(s[0]):
		0: _dream(ci, u)
		1: _wake(ci, u)
		2: _steer(ci, u)
		3: _storm(ci, u)
		4: _reef(ci, u)
		5: _beach(ci, u)
		6: _forge(ci, u)
	# Out of the dark and back into it, but for the wreck, which cuts from the blow to the sand on white.
	var dark := 1.0 - minf(u / FADE, 1.0)
	var left: float = float(s[2]) - t
	if int(s[0]) != 4:
		dark = maxf(dark, 1.0 - clampf(left / FADE, 0.0, 1.0))
	if int(s[0]) == 5:
		ci.draw_rect(Rect2(0, 0, W, H), Color(0.86, 0.9, 0.92, clampf(1.0 - u / 0.7, 0.0, 1.0)))
		dark = 1.0 - clampf(left / FADE, 0.0, 1.0)
	if dark > 0.0:
		ci.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, dark))


# --- The shots ----------------------------------------------------------------

func _dream(ci: CanvasItem, u: float) -> void:
	# The fire catches, burns, and goes; what it lights goes with it.
	var hot := smoothstep(0.6, 1.8, u) * (1.0 - smoothstep(3.4, 4.6, u))
	var beat := hot * (0.86 + 0.09 * sin(u * 11.0) + 0.05 * sin(u * 23.0 + 1.0))
	var at := Vector2(214, 196)
	_glow(ci, at + Vector2(106, -20), 2, Color(1, 1, 1, 0.5 * beat))
	_put(ci, "anvil", at, Color(1.0, 0.82, 0.68) * Color(1, 1, 1, 0) * (0.10 + 0.85 * beat) + Color(0, 0, 0, clampf(0.2 + hot * 1.4, 0.0, 1.0)))
	if hot > 0.02:
		var row := clampi(int(hot * 5.5), 0, 4)      # five heights of the same fire, catching to full
		var f := _loop(u, 11.0, 8)
		ci.draw_texture_rect_region(_t("flames"), Rect2(at.x + 34, at.y - 128, 168, 150), Rect2(f * 168, row * 150, 168, 150), Color(1, 1, 1, clampf(hot * 1.6, 0.0, 1.0)))
	# Sparks going up.
	for k in 14:
		var life := fposmod(u * (0.32 + 0.03 * (k % 5)) + k * 0.37, 1.0)
		var x := at.x + 60 + fposmod(k * 47.0, 130.0) + sin(life * 6.0 + k) * 9.0
		_dot(ci, Vector2(x, at.y - 10 - life * 170.0), 2 if k % 3 == 0 else 1, Color(0.98, 0.68, 0.34, beat * (1.0 - life)))


func _wake(ci: CanvasItem, u: float) -> void:
	_sea(ci, "sea_calm", u, 0.0, Color(0.86, 0.9, 1.0))
	var at := Vector2(176, 72 + _bob(u, 2.0))
	_boat(ci, at, u, 0.0, Color(0.8, 0.82, 0.92))
	# The drawing, held up where you can see it.
	var show := smoothstep(1.5, 2.3, u)
	if show > 0.0:
		var p := Vector2(456, 118 + roundf((1.0 - show) * 26.0) + _bob(u + 1.0, 1.0))
		_put(ci, "sketch", p + Vector2(3, 4), Color(0, 0, 0, 0.45 * show))
		_put(ci, "sketch", p, Color(0.95, 0.88, 0.8, show))


func _steer(ci: CanvasItem, u: float) -> void:
	var bob := _bob(u, 2.0)
	var turn := smoothstep(0.2, 2.6, u)
	# The bow comes round to the light: what is far off slides across the screen.
	var far := roundf(lerpf(-190.0, 0.0, turn))
	_put(ci, "sky", Vector2(0, -40 + bob))
	var near := smoothstep(0.0, 4.4, u)
	_cloud(ci, "cloud_a", far * 0.6 - 60.0 - u * 9.0, -96.0 + near * 80.0 + bob, Color(0.9, 0.9, 1.0))
	_sea(ci, "sea_far", u, 118.0 + bob, Color(0.9, 0.95, 1.0))
	var light := Vector2(330 - far, 116 + bob)
	var beat := smoothstep(0.3, 1.8, u) * (0.8 + 0.2 * sin(u * 3.0))
	_glow(ci, light, 1, Color(1, 1, 1, 0.6 * beat), Rect2(0, 0, W, 118 + bob))
	for k in 9:                                    # its road on the water
		var y := 121.0 + bob + k * k * 0.9
		var wide := 5.0 + k * 1.6 + sin(u * 4.0 + k * 1.9) * 3.0
		ci.draw_rect(Rect2(roundf(light.x - wide * 0.5 + sin(u * 3.0 + k) * 2.0), roundf(y), roundf(wide), 1), Color(0.94, 0.56, 0.28, 0.55 * beat * (1.0 - k / 10.0)))
	_dot(ci, light + Vector2(-1, -1), 3, Color(1.0, 0.8, 0.52, beat))
	# Seen from behind, everybody looking where it goes.
	var at := Vector2(245, 186 + bob * 2.0)
	_away(ci, at, u, Color(0.74, 0.77, 0.88))


func _storm(ci: CanvasItem, u: float) -> void:
	var flash := 0.0
	for f in FLASHES:
		if u >= f:
			flash = maxf(flash, 1.0 - (u - f) / 0.55)
	var bob := _bob(u * 1.5, 4.0)
	var lit := Color(0.62, 0.66, 0.8).lerp(Color(1.55, 1.6, 1.7), flash)
	_put(ci, "sky", Vector2(0, -4 + bob), Color(0.7, 0.7, 0.8).lerp(Color(2.4, 2.5, 2.7), flash))
	_cloud(ci, "cloud_b", -80.0 - u * 26.0, 14.0 + bob, lit)
	_cloud(ci, "cloud_b", -340.0 - u * 20.0, -42.0 + bob, lit)      # (over the other's upper edge)
	if flash > 0.35:
		_bolt(ci, 452 if u > 2.5 else 118, 166.0 + bob, 3 if u > 2.5 else 1, flash)
	_sea(ci, "sea_storm", u * 1.5, 184.0 + bob, Color(0.72, 0.78, 0.9).lerp(Color(1.25, 1.3, 1.36), flash))
	# The hill, all but black until the lightning; the fire in its seams needs none.
	var hill := Vector2(196 - roundf(u * 3.0), -26 + bob)
	var clip := 222.0 + bob - hill.y
	_part(ci, "cliff", hill, clip, Color(0.2, 0.22, 0.29).lerp(Color(1.0, 1.05, 1.12), flash))
	_part(ci, "cliff_glow", hill, clip, Color(1, 1, 1, 0.72 + 0.2 * sin(u * 5.0)))
	# The sea against its foot: further up between some rocks than others, breaking on them here and there.
	var surf := Color(0.42, 0.51, 0.55).lerp(Color(0.8, 0.86, 0.88), flash)
	_lap(ci, int(hill.x) + 4, int(hill.x) + 416, func(x: int) -> float:
		var h := x - int(hill.x)
		return 211.0 + bob - 5.0 * _wave(h, 31, 3) - 3.0 * _wave(h, 11, 8) - 2.0 * sin(u * 2.6 + h * 0.05), 224.0 + bob, surf, 0.46, u)
	for k in 26:                                   # and what it leaves on the water before it
		var x := hill.x + 20.0 + fposmod(k * 151.0, 380.0) + sin(u * 0.9 + k) * 5.0
		var y := 216.0 + bob + pow(fposmod(k * 0.377, 1.0), 1.6) * 26.0
		var wide := 3.0 + float((k * 5) % 9)
		var here := 0.5 + 0.5 * sin(u * 1.7 + k * 2.3)
		ci.draw_rect(Rect2(roundf(x), roundf(y), wide, 1), Color(surf.r, surf.g, surf.b, 0.6 * here))
		ci.draw_rect(Rect2(roundf(x) + 2 + k % 3, roundf(y) + 1, maxf(wide - 5.0, 1.0), 1), Color(surf.r, surf.g, surf.b, 0.35 * here))
	# The boat among the waves, near.
	var at := Vector2(6 + roundf(u * 14.0), 170 + _bob(u * 1.9, 8.0))
	_boat(ci, at, u, 0.05 * sin(u * 2.3), Color(0.5, 0.54, 0.66).lerp(Color(1.1, 1.12, 1.18), flash))
	_rain(ci, u, 0.8)
	if flash > 0.8:
		ci.draw_rect(Rect2(0, 0, W, H), Color(0.86, 0.9, 1.0, (flash - 0.8) * 1.2))


func _reef(ci: CanvasItem, u: float) -> void:
	var hit := u - STRIKE
	var shake := Vector2.ZERO
	if hit > 0.0:
		var k := 6.0 * maxf(1.0 - hit / 0.8, 0.0)
		shake = Vector2(roundf(sin(hit * 71.0) * k), roundf(cos(hit * 57.0) * k))
	_sea(ci, "sea_reef", u * 1.6, 0.0, Color(0.72, 0.78, 0.92))
	if shake != Vector2.ZERO:
		_sea(ci, "sea_reef", u * 1.6, 0.0, Color(0.72, 0.78, 0.92), shake)
	var go := minf(u / STRIKE, 1.0)
	var at := Vector2(roundf(lerpf(-150.0, 182.0, go * go * 0.5 + go * 0.5)), 60 + _bob(u * 1.8, 5.0)) + shake
	var tip := 0.04 * sin(u * 2.6) - (0.10 * minf(hit / 0.2, 1.0) if hit > 0.0 else 0.0)
	_boat(ci, at, u, tip, Color(0.6, 0.64, 0.76))
	_put(ci, "reef", Vector2(322, 122) + shake, Color(0.8, 0.84, 0.95))
	if hit > 0.0:
		# Boards and water thrown up where the bow went in.
		for k in 46:
			var way := Vector2.from_angle(-PI * (0.1 + 0.8 * _some(k, 61))) * (30.0 + 170.0 * _some(k, 62))
			var p := at + Vector2(222.0 + 16.0 * _some(k, 63), 122) + way * hit + Vector2(0, 170.0 * hit * hit)
			if k % 4 == 0:
				ci.draw_rect(Rect2(p.round(), Vector2(8, 3) if k % 8 == 0 else Vector2(3, 7)), Color(0.36, 0.25, 0.18))
			else:
				_dot(ci, p, 2 + k % 2, Color(0.62, 0.72, 0.76, 0.9))
	_rain(ci, u, 0.8)
	if hit > 0.0:
		ci.draw_rect(Rect2(0, 0, W, H), Color(0.86, 0.9, 0.92, smoothstep(0.35, END_WHITE, hit)))


const END_WHITE := 0.8


func _beach(ci: CanvasItem, u: float) -> void:
	var fell := u - FALLS
	var shake := Vector2.ZERO
	if fell > -0.6:
		var k := 3.0 * clampf(fell + 0.6, 0.0, 1.0) * clampf(1.0 - (fell - 0.4) / 0.8, 0.0, 1.0)
		shake = Vector2(roundf(sin(u * 63.0) * k), roundf(cos(u * 51.0) * k))
	var night := Color(0.62, 0.66, 0.78)
	_put(ci, "cave", Vector2.ZERO, night)          # (under the shaken one, so no bare edge shows)
	_put(ci, "cave", shake, night)
	var tide := roundf(4.0 * sin(u * 1.3)) + 268.0
	_put(ci, "surf", Vector2(0, tide), night)
	_put(ci, "surf", Vector2(0, tide) + shake, night)
	# A few of the boat's boards, washed up.
	for b in [[96, 286, 26, 4], [506, 280, 20, 4], [528, 288, 30, 5], [420, 292, 14, 4]]:
		var r := Rect2(Vector2(b[0], b[1] + roundf(sin(u * 1.3 + b[0]))) + shake, Vector2(b[2], b[3]))
		ci.draw_rect(r.grow(1), Color(0.05, 0.05, 0.07))
		ci.draw_rect(r, Color(0.25, 0.18, 0.15))
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(0.36, 0.27, 0.21))
	# Everybody gets up out of the shallows and makes for the way in, one after another.
	for k in who.size():
		var late: float = [0.0, 0.22, 0.1, 0.34][k]
		var x0: float = [318.0, 236.0, 396.0, 180.0][k]
		var up := (u - 0.35 - late) / 1.35
		if up < 1.0:
			_lying(ci, k, Vector2(x0, 262 + (k % 2) * 7) + shake, up, night)
			continue
		var walk := clampf((u - 1.75 - late) / (FALLS - 2.15), 0.0, 1.0)
		var p := Vector2(lerpf(x0, 325.0 + (x0 - 318.0) * 0.12, smoothstep(0.0, 1.0, walk)), lerpf(262.0 + (k % 2) * 7, 170.0, walk))
		if walk < 1.0:
			var dim := clampf((p.y - 172.0) / 26.0, 0.0, 1.0)
			_body(ci, k, "walk", "up", p + shake, u, Color(night.r * dim, night.g * dim, night.b * dim, clampf((p.y - 170.0) / 12.0, 0.0, 1.0)))
	# And it comes down behind them.
	if fell > -0.5:
		for k in 16:
			var s := fell + 0.5 - k * 0.07
			if s > 0.0:
				var y := 60.0 + (k % 3) * 9.0 + 420.0 * s * s
				if y < 186.0:
					var z := 5.0 + float(k % 4) * 3.0
					var r := Rect2(roundf(276.0 + fposmod(k * 37.0, 100.0)), roundf(y), z, z - 1.0)
					ci.draw_rect(r.grow(1), Color(0.05, 0.05, 0.07))
					ci.draw_rect(r, Color(0.2, 0.22, 0.27))
					ci.draw_rect(Rect2(r.position, Vector2(z, 2)), Color(0.33, 0.35, 0.4))
	if fell > 0.0:
		var down := minf(fell / 0.22, 1.0)
		_put(ci, "fall", Vector2(236, 46 - roundf((1.0 - down * down) * 90.0)) + shake, Color(night.r, night.g, night.b, minf(fell / 0.08, 1.0)))
		_dust(ci, Vector2(326, 190) + shake, fell)
	_rain(ci, u, 0.55)


func _forge(ci: CanvasItem, u: float) -> void:
	# One coal, then a few; then for a moment enough to see by.
	var ember := smoothstep(0.7, 1.7, u) * (0.34 + 0.1 * sin(u * 9.0))
	var flare := smoothstep(1.75, 1.95, u) * (1.0 - smoothstep(2.35, 3.0, u))
	var out := 1.0 - smoothstep(3.0, 3.6, u)
	var lit := (ember + flare * 0.75) * out
	_glow(ci, Vector2(320, 250), 2, Color(1, 1, 1, 0.42 * lit))
	_put(ci, "floor", Vector2(110, 196), Color(0.86 * lit, 0.52 * lit, 0.36 * lit, clampf(lit * 2.0, 0.0, 1.0)))
	# (he is behind the hearth: seen only while it flares, and it is then that his head comes up)
	var seen := flare * out
	var up := 1 if u > 2.05 else 0
	ci.draw_texture_rect_region(_t("smith"), Rect2(220, 138, 200, 150), Rect2(up * 200, 0, 200, 150), Color(0.62 * seen, 0.42 * seen, 0.32 * seen, clampf(seen * 1.5, 0.0, 1.0)))
	_put(ci, "hearth", Vector2(254, 222), Color(0.72, 0.52, 0.42) * Color(1, 1, 1, 0) * (0.05 + lit * 0.9) + Color(0, 0, 0, clampf(lit * 3.0, 0.0, 1.0)))
	_put(ci, "coals", Vector2(254, 222), Color(1, 1, 1, clampf(lit * 1.25, 0.0, 1.0)))
	for k in 6:
		var life := fposmod(u * 0.4 + k * 0.31, 1.0)
		_dot(ci, Vector2(296 + k * 9 + sin(life * 5.0 + k) * 5.0, 256 - life * 70.0), 1, Color(0.95, 0.55, 0.28, lit * (1.0 - life)))


# --- What the shots are made of -----------------------------------------------

func _t(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = Art.texture(DIR + n + ".png")
	return _tex[n]


func _put(ci: CanvasItem, n: String, at: Vector2, tint := Color.WHITE) -> void:
	ci.draw_texture(_t(n), at.round(), tint)


## A picture down to its row `rows` only: what stands in the sea.
func _part(ci: CanvasItem, n: String, at: Vector2, rows: float, tint: Color) -> void:
	var tex := _t(n)
	var r := Rect2(0, 0, tex.get_width(), minf(rows, tex.get_height()))
	ci.draw_texture_rect_region(tex, Rect2(at.round(), r.size), r, tint)


static func _loop(t: float, rate: float, n: int) -> int:
	return posmod(int(t * rate), n)


static func _bob(t: float, high: float) -> float:
	return roundf((sin(t * 1.7) + 0.4 * sin(t * 2.9 + 1.0)) * high)


## The sea from row `top` down: eight pictures that run into each other, each let into the next.
func _sea(ci: CanvasItem, n: String, t: float, top: float, tint: Color, off := Vector2.ZERO) -> void:
	var tex := _t(n)
	var h := tex.get_height() / 8.0
	var f := fposmod(t * 5.0, 8.0)
	_sea_now = [tex, h, f, roundf(top) + off.y, off.x, tint]
	var k := int(f)
	var to := Rect2(Vector2(0, roundf(top)) + off, Vector2(W, h))
	ci.draw_texture_rect_region(tex, to, Rect2(0, k * h, W, h), tint)
	ci.draw_texture_rect_region(tex, to, Rect2(0, ((k + 1) % 8) * h, W, h), Color(tint.r, tint.g, tint.b, f - k))


## Water over the foot of what stands in it, from column `x0` to `x1`: `edge` says how far up it comes at a column, `down`
## how far down it is laid. It is the sea just drawn, laid again. It breaks white along part of its edge (`much`, a
## share), in runs of their own length and height, with nothing between them.
func _lap(ci: CanvasItem, x0: int, x1: int, edge: Callable, down: float, foam: Color, much: float, t: float) -> void:
	var tex: Texture2D = _sea_now[0]
	var h: float = _sea_now[1]
	var k := int(_sea_now[2])
	var tint: Color = _sea_now[5]
	for x in range(maxi(x0, 0), mini(x1, int(W))):
		var y := roundf(edge.call(x))
		var row := y - float(_sea_now[3])
		var tall := minf(down - y, h - row)
		if tall > 0.0:
			var from := Vector2(fposmod(x - float(_sea_now[4]), W), row)
			ci.draw_texture_rect_region(tex, Rect2(x, y, 1, tall), Rect2(from + Vector2(0, k * h), Vector2(1, tall)), tint)
			ci.draw_texture_rect_region(tex, Rect2(x, y, 1, tall), Rect2(from + Vector2(0, ((k + 1) % 8) * h), Vector2(1, tall)), Color(tint.r, tint.g, tint.b, float(_sea_now[2]) - k))
		var c := x - x0
		var white := lerpf(_wave(c + int(t * 5.0), 17, 21), _wave(c - int(t * 3.0), 7, 33), 0.4) - (1.0 - much)
		if white > 0.0:
			var hi := roundf(1.0 + white * 9.0 * _wave(c, 5, 40 + int(t * 4.0)))
			ci.draw_rect(Rect2(x, y - hi + 1.0, 1, hi), Color(foam.r, foam.g, foam.b, 0.55 + 0.4 * minf(white * 5.0, 1.0)))
			if (c * 7 + int(t * 6.0)) % 5 == 0:
				ci.draw_rect(Rect2(x, y + 2.0, 1, 1), Color(foam.r, foam.g, foam.b, 0.45))


## A smooth uneven line, 0 to 1: a number for every `step` columns, eased between.
static func _wave(x: int, step: int, salt: int) -> float:
	var k := floori(float(x) / step)
	var u := float(posmod(x, step)) / step
	u = u * u * (3.0 - 2.0 * u)
	return lerpf(_some(k, salt), _some(k + 1, salt), u)


static func _some(k: int, salt: int) -> float:
	return fposmod(sin(float(k) * 127.1 + float(salt) * 311.7) * 43758.5453, 1.0)


func _cloud(ci: CanvasItem, n: String, x: float, y: float, tint: Color) -> void:
	var w := float(_t(n).get_width())
	var from := roundf(fposmod(x, w) - w)
	while from < W:
		_put(ci, n, Vector2(from, y), tint)
		from += w


func _rain(ci: CanvasItem, t: float, thick: float) -> void:
	var f := _loop(t, 15.0, 3)
	ci.draw_texture_rect_region(_t("rain"), Rect2(0, 0, W, H), Rect2(0, f * H, W, H), Color(1, 1, 1, thick))


## A round light, `many` of its pictures laid over each other wider and wider. `into`: only inside this part.
func _glow(ci: CanvasItem, at: Vector2, many: int, tint: Color, into := Rect2(0, 0, 640, 360)) -> void:
	var tex := _t("halo")
	for k in many:
		var s := tex.get_size() * (1.0 + k)
		var to := Rect2((at - s * 0.5).round(), s)
		var cut := to.intersection(into)
		if cut.has_area():
			ci.draw_texture_rect_region(tex, cut, Rect2((cut.position - to.position) / (1.0 + k), cut.size / (1.0 + k)), Color(tint.r, tint.g, tint.b, tint.a / (1.0 + k * 0.7)))


static func _dot(ci: CanvasItem, at: Vector2, wide: int, col: Color) -> void:
	ci.draw_rect(Rect2(at.round(), Vector2(wide, wide)), col)


func _bolt(ci: CanvasItem, x: float, down: float, seed_: int, strong: float) -> void:
	var y := 0.0
	var k := seed_ * 7
	while y < down:
		var step := 5.0 + roundf(_some(k, 51) * 9.0)
		var side := roundf((_some(k, 52) - 0.5) * 26.0)
		for j in int(step):
			ci.draw_rect(Rect2(roundf(x + side * j / step), y + j, 2, 1), Color(0.86, 0.91, 1.0, strong))
		x += side
		y += step
		k += 1


func _dust(ci: CanvasItem, at: Vector2, age: float) -> void:
	for k in 26:
		var life := age / (0.9 + 0.5 * fposmod(k * 0.37, 1.0))
		if life >= 1.0:
			continue
		var way := Vector2((k - 12.5) * 11.0, -14.0 - 26.0 * fposmod(k * 0.61, 1.0))
		var p := (at + way * (1.0 - pow(1.0 - life, 2.0))).round()
		var z := roundf(5.0 + 9.0 * life)
		ci.draw_rect(Rect2(p - Vector2(z, z * 0.6).round() * 0.5, Vector2(z, roundf(z * 0.6))), Color(0.40, 0.39, 0.42, 0.55 * (1.0 - life)))


# --- Who is in it -------------------------------------------------------------

## A sheet of player k's body (`name` with %s for the body) in their own colours.
func _sheet(k: int, name: String) -> Texture2D:
	return Look.texture(name % str(who[k]), looks[k] if k < looks.size() else {})


## One player's body, its feet at `at`.
func _body(ci: CanvasItem, k: int, move: String, facing: String, at: Vector2, t: float, tint: Color, still := -1) -> void:
	var tex := _sheet(k, "body/%s_" + "%s_%s.png" % [move, facing])
	if tex == null:
		return
	var cell := Vector2(tex.get_width() / 8.0, tex.get_height())
	var f := still if still >= 0 else _loop(t, 12.0 if move == "walk" else 7.0, 8)
	var foot := Vector2(cell.x * 0.5, cell.y - 3.0)
	ci.draw_texture_rect_region(tex, Rect2((at - foot).round(), cell), Rect2(Vector2(f * cell.x, 0), cell), tint)


## Lying (`up` at or under 0), sitting up, kneeling, standing (1): the last frames of being thrown down.
func _lying(ci: CanvasItem, k: int, at: Vector2, up: float, tint: Color, most := 11) -> void:
	var tex := _sheet(k, "body/grabbed/%s_landing_east.png")
	if tex == null:
		return
	var cell := float(tex.get_height())
	var n := int(tex.get_width() / cell)
	var f := clampi(6 + int(clampf(up, 0.0, 1.0) * float(n - 6)), 6, mini(n - 1, most))
	ci.draw_texture_rect_region(tex, Rect2((at - Vector2(cell * 0.5, cell - 18.0)).round(), Vector2(cell, cell)), Rect2(f * cell, 0, cell, cell), tint)


## The boat from its side with everybody in it, its picture's corner at `at`, leaning by `lean`. The first player lies
## in the middle and sits up in the waking (`u` its seconds); in the storm (a lean) all of them are down, holding on.
func _boat(ci: CanvasItem, at: Vector2, u: float, lean: float, tint: Color) -> void:
	var mid := Vector2(126, 140)
	var turn := Transform2D(lean, (at + mid).round()) * Transform2D(0.0, -mid)
	# The dark water under it, and the lamp's light on it all.
	for k in 10:
		var w := 236.0 - absf(k - 4.0) * 13.0
		ci.draw_rect(Rect2(roundf(at.x + 128 - w * 0.5), roundf(at.y + 152 + k), w, 1), Color(0.02, 0.04, 0.07, 0.5))
	ci.draw_set_transform_matrix(turn)
	_put(ci, "boat_back", Vector2.ZERO, tint)
	var storm := lean != 0.0
	var spots := [[98, 146], [186, 141], [46, 142], [150, 145]]
	for k in [1, 2, 3, 0]:
		if k >= who.size():
			continue
		var p := Vector2(spots[k][0], spots[k][1])
		if storm:
			_lying(ci, k, p, 0.55, tint, 9)
		elif k == 0:
			_lying(ci, k, p, clampf((u - 0.7) / 2.2, 0.0, 0.5), tint, 8)
		else:
			_lying(ci, k, p, 0.0 if k == 3 else clampf((u - 2.6 - k * 0.5) / 2.2, 0.0, 0.5), tint, 8)
	_put(ci, "boat_front", Vector2.ZERO, tint)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	# The sea over the lowest of its boards, bow and stern too, higher and lower as it rides.
	_lap(ci, int(at.x) + 8, int(at.x) + 244, func(x: int) -> float:
		var c := clampf(x - at.x, 14.0, 238.0)
		var up := 8.0 + 4.0 * _wave(x - int(at.x), 23, 5) + 2.0 * sin(u * 2.1 + c * 0.045)
		up += 7.0 * pow(clampf(1.0 - (c - 14.0) / 16.0, 0.0, 1.0), 2.0)
		return (turn * Vector2(c, _keel(c) - up)).y, at.y + 176.0 + absf(lean) * 60.0, Color(0.62, 0.72, 0.76) * Color(tint.r, tint.g, tint.b).lerp(Color.WHITE, 0.4), 0.42, u)
	_glow(ci, turn * Vector2(152, 60), 1, Color(1, 0.95, 0.8, 0.34 + 0.05 * sin(u * 9.0)))


## The row its hull ends at, at a column of its picture (tools/new_art/make_intro.py boat_side() draws it so).
static func _keel(x: float) -> float:
	var s := clampf((x - 14.0) / 224.0, 0.0, 1.0)
	var half := 25.0 * (1.0 - 0.38 * pow(1.0 - s / 0.35, 2.0) if s < 0.35 else 1.0 - pow((s - 0.35) / 0.65, 2.3))
	return 128.0 - 13.0 * pow(s, 2.6) - 3.0 * pow(1.0 - s, 3.0) + half + (21.0 - 10.0 * s * s * s) * clampf(half / 12.0, 0.25, 1.0)


## The boat from behind, everybody standing in it with their backs to you.
func _away(ci: CanvasItem, at: Vector2, u: float, tint: Color) -> void:
	for k in 9:                                    # its wake
		var y := at.y + 140 + k * 5.0
		for side in [-1, 1]:
			ci.draw_rect(Rect2(roundf(at.x + 75 + side * (36 + k * 6.0) - 6 + sin(u * 5.0 + k) * 2.0), roundf(y), 12 - k, 1), Color(0.6, 0.7, 0.74, 0.6 - k * 0.06))
	_put(ci, "away_back", at, tint)
	var spots := [[75, 114], [53, 94], [97, 96], [75, 80]]
	if who.size() == 2:
		spots = [[60, 102], [92, 78]]
	for k in [3, 1, 2, 0]:
		if k < who.size():
			_body(ci, k, "idle", "up", at + Vector2(spots[k][0], spots[k][1]), u + k * 0.4, tint)
	_put(ci, "away_front", at, tint)
	_lap(ci, int(at.x) + 34, int(at.x) + 117, func(x: int) -> float:
		var c := absf(x - at.x - 75.0)
		return at.y + 135.0 - 4.0 * _wave(x - int(at.x), 13, 6) - sin(u * 2.4 + c * 0.1) - 0.02 * maxf(c - 26.0, 0.0) * c, at.y + 150.0, Color(0.5, 0.6, 0.66), 0.45, u)
