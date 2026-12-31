extends RefCounted
## The new opening (the Bible, World doc, "Opening and tutorial cave"): the dream of a burning anvil, waking at sea with
## a drawing of it, steering for a glow, the storm under the island's cliffs, the wreck, and the forge stirring.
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
const BAR := 34.0                   ## how tall each black bar is, top and bottom
const CAPTION_BOTTOM := 350.0       ## the row the captions' last line sits on: inside the lower bar (cave_ui.gd)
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
	return {"fps": FPS, "frames": int(END * FPS), "caption_fade": 18.0, "caption_bottom": CAPTION_BOTTOM,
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
	# The black bars of a film, top and bottom: they come in at the start and go at the end, in whole dots. The captions
	# are set in the lower one, and the skip prompt sits over the upper one (cave_ui.gd draws both after this).
	var bars := roundf(BAR * smoothstep(0.0, 0.8, t) * (1.0 - smoothstep(END - 0.8, END, t)))
	if bars > 0.0:
		ci.draw_rect(Rect2(0, 0, W, bars), Color.BLACK)
		ci.draw_rect(Rect2(0, H - bars, W, bars), Color.BLACK)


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
	_far_isle(ci, light.x, 118.0 + bob, near, beat)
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
	# The camera starts on the peaks and the top of the cliffs and tilts down them, in whole dots, to their foot: the
	# cave, and the boat coming into the picture from below, making for it.
	var go := smoothstep(0.3, TILT_ENDS, u)
	var cam := roundf(TILT * (1.0 - go))
	var bob := _bob(u * 1.5, 3.0)
	_put(ci, "sky_storm", Vector2(0, roundf(cam * 0.15) - 32), Color(0.78, 0.8, 0.9).lerp(Color(2.2, 2.3, 2.5), flash))
	var foot := FOOT + cam + bob
	var isle := Vector2(-40 - roundf(u * 3.0), foot - ISLE_H)
	if flash > 0.35:                               # (behind the island: it strikes the peaks)
		_bolt(ci, 452 if u > 2.5 else 300, isle.y + 150.0, 3 if u > 2.5 else 1, flash)
	var sea_tint := Color(0.72, 0.78, 0.9).lerp(Color(1.25, 1.3, 1.36), flash)
	_sea(ci, "sea_storm", u * 1.5, foot, sea_tint)
	# The island, all but black until the lightning; the light in its cave needs none, and comes and goes softly.
	_put(ci, "island", isle, Color(0.36, 0.39, 0.48).lerp(Color(1.0, 1.05, 1.12), flash))
	var beat := 0.78 + 0.12 * sin(u * 5.0) + 0.06 * sin(u * 13.0 + 1.0)
	_put(ci, "island_glow", isle, Color(1, 1, 1, beat))
	# Its light on the water, from the cave's mouth toward us, broken by the waves.
	var mouth := Vector2(isle.x + CAVE_X, foot)
	_streak(ci, mouth, u, beat, 1.0)
	# The sea against the foot of the cliffs and on the rocks before the cave, breaking white.
	var surf := Color(0.42, 0.51, 0.55).lerp(Color(0.8, 0.86, 0.88), flash)
	_lap(ci, 0, int(W), func(x: int) -> float:
		var on_rock := maxf(0.0, 1.0 - absf(absf(x - mouth.x) - 50.0) / 22.0)
		return foot - 3.0 * _wave(x, 31, 3) - 2.0 * _wave(x, 11, 8) - 1.5 * sin(u * 2.6 + x * 0.05) - on_rock * 5.0 * absf(sin(u * 1.7 + x * 0.2)), foot + 10.0, surf, 0.42, u)
	# The boat from behind, everybody in it low and holding on, making for the cave: up into the picture. The swells
	# roll in under it from the cliffs' side; one between it and the cave is in front of what is beyond.
	var at := Vector2(roundf(CAVE_X - 40 - 75 + sin(u * 0.9) * 4.0), roundf(BOAT_FROM - BOAT_GOES * smoothstep(0.8, STORM_LONG, u)) + _bob(u * 1.9, 3.0))
	var water := at.y + 135.0
	at.y += roundf(_lift(u, foot, water) * 7.0)
	_swells(ci, u, foot, foot, water, surf)
	_away(ci, at, u, Color(0.5, 0.54, 0.66).lerp(Color(1.1, 1.12, 1.18), flash), true, 0.07 * sin(u * 1.9) + 0.03 * sin(u * 3.3))
	_swells(ci, u, foot, water, H + 40.0, surf)
	_rain(ci, u, 0.8)
	if flash > 0.8:
		ci.draw_rect(Rect2(0, 0, W, H), Color(0.86, 0.9, 1.0, (flash - 0.8) * 1.2))


## The cave's light on the water from its mouth toward us, broken by the waves; `size` 1 for the island far off.
func _streak(ci: CanvasItem, mouth: Vector2, u: float, beat: float, size: float) -> void:
	for k in 30:
		var y := mouth.y + 2.0 + (k * 3.0 + k * k * 0.12) * size
		if y > H:
			break
		var wide := (8.0 + k * 1.6 + sin(u * 4.0 + k * 1.9) * 4.0) * size
		var gap := _wave(k * 7 + int(u * 9.0), 3, 91)
		if gap < 0.3:
			continue
		ci.draw_rect(Rect2(roundf(mouth.x - wide * 0.5 + sin(u * 3.0 + k) * 4.0 * size), roundf(y), roundf(wide * gap), 1), Color(0.98, 0.6, 0.3, 0.85 * beat * (1.0 - k / 31.0)))


## The storm's swells: long waves rolling in from the cliffs toward us, each a dark trough with a white crest, bigger
## as they come nearer. Drawn only for those whose crest is between rows `from` and `to`.
func _swells(ci: CanvasItem, u: float, foot: float, from: float, to: float, foam: Color) -> void:
	for k in SWELLS:
		var y := _swell_row(u, k, foot)
		if y < from or y >= to:
			continue
		var near := clampf((y - foot) / (H - foot), 0.0, 1.0)
		var tall := 4.0 + 20.0 * near
		var face := roundf(4.0 + 20.0 * near)
		for x in range(0, int(W), 2):
			var crest := roundf(y - tall * (0.5 + 0.5 * sin(x * 0.011 + k * 2.1 + u * 0.7)) - 3.0 * _wave(x, 19, 30 + k))
			# its back, lit a little; its crest; the dark face it shows us, darkest under the crest
			ci.draw_rect(Rect2(x, crest - roundf(face * 0.5), 2, roundf(face * 0.5)), Color(0.36, 0.46, 0.52, 0.18 + 0.1 * near))
			ci.draw_rect(Rect2(x, crest, 2, roundf(face * 0.4)), Color(0.0, 0.02, 0.04, 0.75))
			ci.draw_rect(Rect2(x, crest + roundf(face * 0.4), 2, roundf(face * 0.6)), Color(0.0, 0.03, 0.05, 0.4))
			var white := _wave(x + int(u * 20.0) + k * 97, 11, 40 + k) - 0.3
			if white > 0.0:
				ci.draw_rect(Rect2(x, crest - roundf(1.0 + white * 4.0 * (0.4 + near)), 2, roundf(2.0 + white * 4.0 * (0.4 + near))), Color(foam.r, foam.g, foam.b, 0.9))


const SWELLS := 3


## Where swell `k`'s crest is at `u`: from the cliffs' foot toward us and out of the bottom, then again.
func _swell_row(u: float, k: int, foot: float) -> float:
	var p := fposmod(u * 0.26 + k / float(SWELLS) + 0.1, 1.0)
	return foot + 8.0 + pow(p, 1.5) * (H + 40.0 - foot)


## How much the swells lift what floats at row `water`: 1 on a crest, 0 between them.
func _lift(u: float, foot: float, water: float) -> float:
	var most := 0.0
	for k in SWELLS:
		most = maxf(most, 1.0 - clampf(absf(_swell_row(u, k, foot) - water) / 26.0, 0.0, 1.0))
	return -most


## The storm: the island's picture (tools/new_art/make_intro.py island(); its foot is its bottom row), where its foot is
## on the screen once the camera has come down, how far above that the camera starts, when it is down, and where the
## cave is in the picture.
const ISLE_H := 420.0
const CAVE_X := 360.0
const FOOT := 196.0
const TILT := 210.0
const TILT_ENDS := 3.9
const STORM_LONG := 5.0
const BOAT_FROM := 372.0           ## the boat's top as it comes in below the picture (its picture is 150 high)...
const BOAT_GOES := 196.0           ## ... and how far it goes up into the picture, toward the cave


## The island far off on the horizon (the storm's cliffs, seen from miles away): a long low line of dark with peaks on
## it, the light at its foot. It comes up as the boat nears (`near`, 0 to 1); its edges take a little of the light.
func _far_isle(ci: CanvasItem, cx: float, base: float, near: float, beat: float) -> void:
	var half := 150.0 + 40.0 * near
	for x in range(int(cx - half), int(cx + half)):
		if x < 0 or x >= int(W):
			continue
		var off := absf(x - cx) / half
		var tall := (5.0 + 7.0 * _wave(x - int(cx) + 400, 23, 71) + 14.0 * maxf(0.0, 1.0 - absf(x - cx + 70.0) / 34.0) + 10.0 * maxf(0.0, 1.0 - absf(x - cx - 60.0) / 28.0)) * (1.0 - off * off) * (0.6 + 0.4 * near)
		tall = roundf(tall)
		if tall < 1.0:
			continue
		ci.draw_rect(Rect2(x, base - tall, 1, tall), Color(0.035, 0.04, 0.06))
		var warm := maxf(0.0, 1.0 - absf(x - cx) / 60.0) * beat
		ci.draw_rect(Rect2(x, base - tall, 1, 1), Color(0.5, 0.3, 0.2, 0.25 + 0.4 * warm))


func _reef(ci: CanvasItem, u: float) -> void:
	var hit := u - STRIKE
	var shake := Vector2.ZERO
	if hit > 0.0:
		var k := 6.0 * maxf(1.0 - hit / 0.8, 0.0)
		shake = Vector2(roundf(sin(hit * 71.0) * k), roundf(cos(hit * 57.0) * k))
	_sea(ci, "sea_reef", u * 1.6, 0.0, Color(0.72, 0.78, 0.92))
	if shake != Vector2.ZERO:
		_sea(ci, "sea_reef", u * 1.6, 0.0, Color(0.72, 0.78, 0.92), shake)
	# Close to now: the foot of the cliffs across the top, the cave's light right ahead and its streak on the water
	# between the rocks. Seen from behind as in the storm, the boat has nearly made it when it runs onto them.
	var cliff := Vector2(REEF_CAVE - 360.0, REEF_FOOT - 170.0) + shake
	_put(ci, "cliff_near", cliff, Color(0.42, 0.45, 0.55))
	var beat := 0.8 + 0.12 * sin(u * 5.0) + 0.06 * sin(u * 13.0 + 1.0)
	_put(ci, "cliff_near_glow", cliff, Color(1, 1, 1, beat))
	_streak(ci, Vector2(REEF_CAVE, REEF_FOOT) + shake, u, beat, 2.0)
	_lap(ci, 0, int(W), func(x: int) -> float:
		return cliff.y + 170.0 - 3.0 * _wave(x, 31, 3) - 2.0 * _wave(x, 11, 8) - 1.5 * sin(u * 2.6 + x * 0.05), cliff.y + 182.0, Color(0.5, 0.58, 0.62), 0.42, u)
	_put(ci, "reef", Vector2(160, 18 + REEF_DOWN) + shake, Color(0.8, 0.84, 0.95))
	var go := minf(u / STRIKE, 1.0)
	var at := Vector2(245 + roundf(sin(u * 1.3) * 3.0), roundf(lerpf(300.0, 150.0 + REEF_DOWN, go * (2.0 - go))) + _bob(u * 1.8, 4.0)) + shake
	_away(ci, at, u, Color(0.6, 0.64, 0.76), true, 0.06 * sin(u * 2.1), hit if hit > 0.0 else -1.0)
	if hit > 0.0:
		# Boards and water thrown up where the bow went in.
		for k in 46:
			var way := Vector2.from_angle(-PI * (0.1 + 0.8 * _some(k, 61))) * (30.0 + 170.0 * _some(k, 62))
			var p := at + Vector2(60.0 + 30.0 * _some(k, 63), 16) + way * hit + Vector2(0, 170.0 * hit * hit)
			if k % 4 == 0:
				ci.draw_rect(Rect2(p.round(), Vector2(8, 3) if k % 8 == 0 else Vector2(3, 7)), Color(0.36, 0.25, 0.18))
			else:
				_dot(ci, p, 2 + k % 2, Color(0.62, 0.72, 0.76, 0.9))
	_rain(ci, u, 0.8)
	if hit > 0.0:
		ci.draw_rect(Rect2(0, 0, W, H), Color(0.86, 0.9, 0.92, smoothstep(0.35, END_WHITE, hit)))


const END_WHITE := 0.8
const REEF_FOOT := 132.0     ## the row the near cliffs meet the sea at, in the wreck (make_intro.py near_cliff(), its cave at x 360)
const REEF_CAVE := 270.0     ## ... and where its cave is on the screen, left of the tall rock
const REEF_DOWN := 40.0      ## the rocks (and where the boat stops on them) that far lower than they were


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


## The boat from behind, everybody in it with their backs to you: standing (the calm), or `braced`, down low on its two
## seats and holding on, only their upper halves over the seat in front of them, rocking with it (the storm).
func _away(ci: CanvasItem, at: Vector2, u: float, tint: Color, braced := false, lean := 0.0, broke := -1.0) -> void:
	for k in 9:                                    # its wake
		var y := at.y + 140 + k * 5.0
		for side in [-1, 1]:
			ci.draw_rect(Rect2(roundf(at.x + 75 + side * (36 + k * 6.0) - 6 + sin(u * 5.0 + k) * 2.0), roundf(y), 12 - k, 1), Color(0.6, 0.7, 0.74, 0.6 - k * 0.06))
	_put(ci, "away_back", at, tint)
	var lamp := _mast(ci, at + MAST_FOOT, lean, broke, tint)
	if braced:
		# Two seats (make_intro.py boat_away(): rows 52 and 86, 10 high); the far one first. Each sits with the seat's
		# top at its hips, and the seat is laid again over what is below.
		var seats := {52: [], 86: []}
		var where := [[86, 58], [86, 92], [52, 64], [52, 86]]
		if who.size() == 1:
			where = [[86, 75]]
		elif who.size() == 3:
			where = [[86, 56], [86, 94], [52, 75]]
		for k in who.size():
			seats[where[k][0]].append(k)
		for row in [52, 86]:
			for k in seats[row]:
				var rock := roundf(sin(u * 2.3 + k * 1.3) * 1.5)
				_body(ci, k, "idle", "up", at + Vector2(where[k][1] + rock, row + SITS), u + k * 0.4, tint, 0)
			var seat := Rect2(0, row - 1, 150, 12)
			ci.draw_texture_rect_region(_t("away_back"), Rect2(at + seat.position, seat.size), seat, tint)
			ci.draw_texture_rect_region(_t("away_back"), Rect2(at + Vector2(0, row + 11), Vector2(150, 117 - row - 11)), Rect2(0, row + 11, 150, 117 - row - 11), tint)
			# The boat's dark inside over them up to the shoulders: only heads and shoulders show over the seat.
			for k in seats[row]:
				ci.draw_rect(Rect2(at + Vector2(where[k][1] - 10, row - HUNCH), Vector2(20, HUNCH)), Color(0.07, 0.05, 0.05, 0.82))
	else:
		var spots := [[75, 114], [53, 94], [97, 96], [75, 80]]
		if who.size() == 2:
			spots = [[60, 102], [92, 78]]
		for k in [3, 1, 2, 0]:
			if k < who.size():
				_body(ci, k, "idle", "up", at + Vector2(spots[k][0], spots[k][1]), u + k * 0.4, tint)
	_put(ci, "away_front", at, tint)
	if lamp != Vector2.ZERO:                       # the lamp's small warm light on them
		_glow(ci, lamp, 1, Color(1, 0.86, 0.6, 0.3 + 0.04 * sin(u * 9.0)))
	_lap(ci, int(at.x) + 34, int(at.x) + 117, func(x: int) -> float:
		var c := absf(x - at.x - 75.0)
		return at.y + 135.0 - 4.0 * _wave(x - int(at.x), 13, 6) - sin(u * 2.4 + c * 0.1) - 0.02 * maxf(c - 26.0, 0.0) * c, at.y + 150.0, Color(0.5, 0.6, 0.66), 0.45, u)


## How far below a seat's top a braced rider's feet are drawn: the rest of them is behind the seat and the boat's floor.
const SITS := 20
const HUNCH := 8                        ## how much of a braced rider over the seat is in the boat's shadow (their arms)
const MAST_FOOT := Vector2(75, 58)      ## where the mast stands in the boat from behind (make_intro.py mast_away())
const MAST_PIC_FOOT := Vector2(48, 139) ## ... and its foot in its own picture
const MAST_BREAK := 72.0                ## the row of its picture it snaps at, on the rocks
const LAMP := Vector2(56, 48)           ## its lamp, in its picture


## The mast from behind, leaning `lean` from its foot, and snapped `broke` seconds ago (below 0: whole): the top falls
## away to the right. Where its lamp is, or nothing once it has gone with the top.
func _mast(ci: CanvasItem, foot: Vector2, lean: float, broke: float, tint: Color) -> Vector2:
	var tex := _t("mast_away")
	var stand := Transform2D(lean, foot.round()) * Transform2D(0.0, -MAST_PIC_FOOT)
	if broke < 0.0:
		ci.draw_set_transform_matrix(stand)
		ci.draw_texture(tex, Vector2.ZERO, tint)
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		return stand * LAMP
	var cut := Rect2(0, MAST_BREAK, tex.get_width(), tex.get_height() - MAST_BREAK)
	ci.draw_set_transform_matrix(stand)
	ci.draw_texture_rect_region(tex, cut, cut, tint)
	var snap := stand * Vector2(MAST_PIC_FOOT.x, MAST_BREAK)
	var falls := Transform2D(lean + minf(broke * 3.2, 1.7), (snap + Vector2(40.0 * broke, 140.0 * broke * broke)).round())
	ci.draw_set_transform_matrix(falls * Transform2D(0.0, -Vector2(MAST_PIC_FOOT.x, MAST_BREAK)))
	var top := Rect2(0, 0, tex.get_width(), MAST_BREAK)
	ci.draw_texture_rect_region(tex, top, top, tint)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	return Vector2.ZERO
