extends Node
## Placeholder sounds, made in code so there are no audio files to manage yet.
## Each rune has its own sound so you can hear which one fired.
## Usage: Sfx.play(self, "shockwave")

const Settings := preload("res://scripts/settings.gd")
const Net := preload("res://scripts/net/net.gd")
const RATE := 22050
## The storm sounds of the opening cutscene, and how long each is in seconds.
const WEATHER := {"thunder": 2.6, "wave": 1.8, "crash": 1.2, "rockfall": 1.8, "storm": 4.0}

static var warned := -1000        # the tick an enemy's warning was last heard (sounds.gd GIVE_WAY: the everyday sounds make room for it)
static var _cache := {}

## Online in the Highlands the two of you may be far apart, so what happens far from this computer's player is quieter,
## and past HEARD_END not heard at all (at home, and in the cave, everything is on the one screen: `ears` stays INF).
const HEARD_FULL := 416.0        # 13 tiles: as far as the screen shows
const HEARD_END := 832.0         # 26 tiles
const QUIETER := 26.0            # decibels less, just before it is out of hearing
static var ears := Vector2.INF   # where this computer's player stands (highlands.gd, each tick of an online game)
static var at := Vector2.INF     # where what is going on right now goes on, for a sound made by something with no place of its own


## How many decibels less a sound made by `from` is heard here with (INF: not at all).
static func _far(from: Node) -> float:
	if ears == Vector2.INF:
		return 0.0
	var place := at
	if from is Node2D and (from as Node2D).global_position != Vector2.ZERO:
		place = (from as Node2D).global_position
	if place == Vector2.INF:
		return 0.0
	var d := place.distance_to(ears)
	return INF if d > HEARD_END else QUIETER * clampf((d - HEARD_FULL) / (HEARD_END - HEARD_FULL), 0.0, 1.0)


static func play(from: Node, kind: String, volume_db := -6.0, pitch := 1.0) -> void:
	if not is_instance_valid(from) or not from.is_inside_tree() or Net.theirs:      # (the other player's screen makes no sound here)
		return
	var less := _far(from)
	if less == INF:
		return
	if kind == "warn":
		warned = Engine.get_physics_frames()
	var p := AudioStreamPlayer.new()
	p.stream = stream(kind)
	p.volume_db = volume_db - less
	p.bus = Settings.bus("Sounds")   # the Settings screen's Sounds (version 135)
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	from.get_tree().root.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


static func stream(kind: String) -> AudioStreamWAV:
	if _cache.has(kind):
		return _cache[kind]
	var s := _make(kind)
	_cache[kind] = s
	return s


static func _make(kind: String) -> AudioStreamWAV:
	if kind in WEATHER:
		return _weather(kind)
	var data := PackedByteArray()
	var length := 0.25
	match kind:
		"shockwave": length = 0.55
		"hook": length = 0.35
		"cleave": length = 0.14
		"second_wind": length = 0.4
		"finisher": length = 0.2
		"swing": length = 0.09
		"click": length = 0.05
		"anvil": length = 0.45
		"forged": length = 1.0
		"hit": length = 0.07
		"hurt": length = 0.18
		"squish": length = 0.16
		"gate": length = 0.7
		"pickup": length = 0.45
		"slam": length = 0.5
		"talk": length = 0.045
		"rumble": length = 1.4
		"warn": length = 0.16
		"dodge": length = 0.12
		"ghost": length = 0.5
		"bow": length = 0.16
		"cast": length = 0.15
		"thud": length = 0.14
		"bark": length = 0.13
	var n := int(RATE * length)
	data.resize(n * 2)
	var phase := 0.0
	var noise := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / length              # 0..1 through the sound
		var v := 0.0
		match kind:
			"shockwave":  # deep boom falling in pitch, plus rumble
				phase += TAU * lerpf(140.0, 38.0, k) / RATE
				noise = lerpf(noise, randf_range(-1, 1), 0.08)
				v = (sin(phase) * 0.8 + noise * 0.5) * pow(1.0 - k, 1.6)
			"hook":  # rattling chain: square chirps rising
				phase += TAU * lerpf(300.0, 900.0, k) / RATE
				var rattle := 1.0 if int(t * 40.0) % 2 == 0 else 0.4
				v = signf(sin(phase)) * 0.35 * rattle * (1.0 - k)
			"cleave":  # sharp bright slice
				noise = randf_range(-1, 1) - noise * 0.6
				phase += TAU * 2400.0 / RATE
				v = (noise * 0.4 + sin(phase) * 0.3) * pow(1.0 - k, 3.0)
			"second_wind":  # rising chime, two notes
				var f := 660.0 if k < 0.45 else 990.0
				phase += TAU * f / RATE
				v = sin(phase) * 0.45 * (1.0 - fmod(k, 0.45) / 0.45 * 0.6) * (1.0 - k * 0.5)
			"finisher":  # heavy thump
				phase += TAU * lerpf(90.0, 45.0, k) / RATE
				v = sin(phase) * 0.9 * pow(1.0 - k, 2.0)
			"anvil":  # metal clang: two bright partials ringing out, with a hard hit
				phase += TAU / RATE
				var ring := sin(phase * 1250.0) * 0.5 + sin(phase * 1870.0) * 0.35 + sin(phase * 3020.0) * 0.15
				noise = randf_range(-1, 1)
				v = ring * pow(1.0 - k, 2.5) * 0.7 + noise * maxf(0.0, 1.0 - t * 60.0) * 0.6
			"forged":  # quench hiss plus a rising chime
				noise = lerpf(noise, randf_range(-1, 1), 0.6)
				phase += TAU * lerpf(520.0, 1040.0, minf(k * 2.0, 1.0)) / RATE
				v = noise * 0.35 * pow(1.0 - k, 1.5) + sin(phase) * 0.3 * sin(k * PI)
			"swing":
				noise = lerpf(noise, randf_range(-1, 1), 0.3)
				v = noise * 0.25 * sin(k * PI)
			"hit":  # a short dull thwack when the blade connects
				phase += TAU * lerpf(260.0, 120.0, k) / RATE
				noise = lerpf(noise, randf_range(-1, 1), 0.5)
				v = (sin(phase) * 0.6 + noise * 0.5) * pow(1.0 - k, 2.0)
			"hurt":  # you got hit: a low buzz dropping
				phase += TAU * lerpf(220.0, 90.0, k) / RATE
				v = signf(sin(phase)) * 0.4 * pow(1.0 - k, 1.5)
			"squish":  # an enemy dying
				phase += TAU * lerpf(420.0, 110.0, k) / RATE
				noise = lerpf(noise, randf_range(-1, 1), 0.25)
				v = (sin(phase) * 0.5 + noise * 0.35) * pow(1.0 - k, 1.8)
			"gate":  # stone grinding, then a clunk
				noise = lerpf(noise, randf_range(-1, 1), 0.12)
				phase += TAU * 70.0 / RATE
				var clunk := sin(phase) * maxf(0.0, 1.0 - absf(k - 0.85) * 12.0)
				v = noise * 0.7 * (1.0 - k * 0.5) * (0.6 + 0.4 * sin(t * 55.0)) + clunk * 0.8
			"pickup":  # three rising notes
				var f: float = [523.0, 659.0, 784.0][mini(int(k * 3.0), 2)]
				phase += TAU * f / RATE
				v = sin(phase) * 0.4 * (1.0 - fmod(k * 3.0, 1.0) * 0.5) * (1.0 - k * 0.3)
			"slam":  # a heavy stone impact
				phase += TAU * lerpf(110.0, 30.0, k) / RATE
				noise = lerpf(noise, randf_range(-1, 1), 0.2)
				v = (sin(phase) * 0.9 + noise * 0.6 * (1.0 - k)) * pow(1.0 - k, 1.4)
			"talk":  # one blip per few letters of speech
				phase += TAU * 330.0 / RATE
				v = signf(sin(phase)) * 0.18 * (1.0 - k)
			"rumble":  # the cave shaking
				noise = lerpf(noise, randf_range(-1, 1), 0.05)
				phase += TAU * 42.0 / RATE
				v = (noise * 1.2 + sin(phase) * 0.4) * sin(k * PI)
			"warn":  # an enemy about to strike
				phase += TAU * 880.0 / RATE
				v = signf(sin(phase)) * 0.22 * (1.0 if int(k * 4.0) % 2 == 0 else 0.0)
			"ghost":  # Ghostwield: a hollow, airy shimmer rising (two notes a fifth apart, with breath)
				phase += TAU * lerpf(392.0, 587.0, k * k) / RATE
				noise = lerpf(noise, randf_range(-1, 1), 0.12)
				v = (sin(phase) * 0.3 + sin(phase * 1.5 + 0.7) * 0.2 + noise * 0.25) * sin(k * PI) * (0.7 + 0.3 * sin(t * 46.0))
			"bow":  # the string's snap, then the arrow's hiss
				phase += TAU * lerpf(520.0, 170.0, minf(k * 3.0, 1.0)) / RATE
				noise = lerpf(noise, randf_range(-1, 1), lerpf(0.6, 0.2, k))
				v = sin(phase) * 0.6 * pow(maxf(1.0 - k * 3.0, 0.0), 2.0) + noise * 0.32 * sin(k * PI) * (1.0 - k * 0.5)
			"cast":  # a staff's bolt leaving: a soft, bright note sliding up, with a breath of air
				phase += TAU * lerpf(560.0, 940.0, sqrt(k)) / RATE
				noise = lerpf(noise, randf_range(-1, 1), 0.3)
				v = (sin(phase) * 0.42 + sin(phase * 2.0) * 0.12) * pow(1.0 - k, 1.6) + noise * 0.14 * sin(k * PI)
			"thud":  # a hammer landing on a body: low and blunt, no ring to it
				phase += TAU * lerpf(170.0, 55.0, k) / RATE
				noise = lerpf(noise, randf_range(-1, 1), 0.3)
				v = (sin(phase) * 0.85 + noise * 0.45 * (1.0 - k)) * pow(1.0 - k, 1.7)
			"bark":  # a dog's bark: a rough voice that jumps up and drops, with breath in it
				phase += TAU * (lerpf(330.0, 560.0, minf(k * 5.0, 1.0)) if k < 0.2 else lerpf(560.0, 250.0, (k - 0.2) / 0.8)) / RATE
				noise = lerpf(noise, randf_range(-1, 1), 0.4)
				v = (signf(sin(phase)) * 0.16 + sin(phase) * 0.34 + sin(phase * 2.0) * 0.16 + noise * 0.3) * minf(k * 12.0, 1.0) * pow(1.0 - k, 1.1)
			"dodge":  # a quick whoosh
				noise = lerpf(noise, randf_range(-1, 1), lerpf(0.5, 0.1, k))
				v = noise * 0.3 * sin(k * PI)
			_:
				phase += TAU * 1200.0 / RATE
				v = sin(phase) * 0.3 * (1.0 - k)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s


## The storm in the opening cutscene. These are long, so they have their own
## short loop instead of going through the big match above for every sample.
## "storm" (wind and rain) repeats for as long as it is played.
static func _weather(kind: String) -> AudioStreamWAV:
	var id: int = WEATHER.keys().find(kind)
	var length: float = WEATHER[kind]
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0      # slow noise: rumble and wind
	var mid := 0.0      # quicker noise: water and rain
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / length
		var white := randf_range(-1.0, 1.0)
		var v := 0.0
		if id == 0:    # thunder: a crack, then a long roll that comes and goes
			low = lerpf(low, white, 0.035)
			mid = lerpf(mid, white, 0.5)
			phase += TAU * 38.0 / RATE
			var crack := mid * maxf(0.0, 1.0 - t * 9.0)
			var roll := (low * 3.2 + sin(phase) * 0.35) * (0.55 + 0.45 * sin(t * 11.0 + sin(t * 3.1) * 2.0)) * pow(1.0 - k, 1.4)
			v = crack * 0.8 + roll
		elif id == 1:  # wave: a sea coming aboard, a rush that falls away
			mid = lerpf(mid, white, lerpf(0.5, 0.12, k))
			low = lerpf(low, white, 0.04)
			v = (mid * 0.75 + low * 2.0) * sin(minf(k * 3.5, 1.0) * PI * 0.5) * pow(1.0 - k, 1.3)
		elif id == 2:  # crash: the hull striking rock, a thump and splintering wood
			mid = lerpf(mid, white, 0.3)
			phase += TAU * lerpf(85.0, 32.0, k) / RATE
			var crackle := 1.0 if int(t * 46.0) % 3 != 1 else 0.15
			v = sin(phase) * 0.9 * pow(1.0 - k, 2.2) + mid * 0.9 * crackle * pow(1.0 - k, 1.6)
		elif id == 3:  # rockfall: a rumble with stones landing one after another
			low = lerpf(low, white, 0.07)
			mid = lerpf(mid, white, 0.35)
			phase += TAU * 52.0 / RATE
			var knock := maxf(0.0, 1.0 - fmod(t, 0.21) * 11.0)
			v = (low * 2.6 + sin(phase) * 0.3 + mid * 0.5 * knock) * pow(sin(k * PI), 0.7)
		else:          # storm: wind with one slow gust per loop (so the end meets the start), and rain
			low = lerpf(low, white, 0.02)
			mid = lerpf(mid, white, 0.6)
			v = low * 4.0 * (0.6 + 0.4 * sin(TAU * k)) + mid * 0.16
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	if kind == "storm":
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = n
	return s
