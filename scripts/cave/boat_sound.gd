extends Node
## What the new opening sounds like (boat_intro.gd; Darren, 23 December, on its film: "needs better sound effects and
## visuals. And maybe some background low volume music"). Each shot has its own sounds, over one quiet piece of music.
## The files and their times are the sound thread's (art/sounds/opening/, its cue sheet in CUES): they are mixed already,
## so every one plays at its own loudness (but for SOFTER). The sounds are on the Sounds slider, the music on the Music slider.
##
## cave_ui.gd makes one with the film, tells it the time (`tick`) and lets it go at the end (`leave`): it fades and frees
## itself, so nothing is cut off when somebody skips.

const Settings := preload("res://scripts/settings.gd")
const DIR := "res://art/sounds/opening/"
## [second it starts, file, the second its fade out starts (0: it ends by itself), how long that takes, fade in, loops]
const CUES := [
	[0.0, "music_opening", 0.0, 0.0, 0.0, false],
	[0.0, "fire_anvil", 4.5, 0.5, 0.0, false],
	[1.0, "whisper", 0.0, 0.0, 0.0, false],
	[4.6, "sea_calm_loop", 15.4, 1.0, 0.5, true],
	[10.8, "wind_rise", 0.0, 0.0, 0.0, false],
	[15.4, "storm_loop", 22.6, 1.0, 0.6, true],
	[16.6, "thunder_near", 0.0, 0.0, 0.0, false],
	[18.3, "thunder_far", 0.0, 0.0, 0.0, false],
	[20.9, "wave_break", 0.0, 0.0, 0.0, false],
	[22.13, "hull_crash", 0.0, 0.0, 0.0, false],
	[22.8, "surf_loop", 0.0, 0.0, 1.0, true],
	[26.7, "rockfall", 0.0, 0.0, 0.0, false],
	[29.6, "coals_flare", 0.0, 0.0, 0.0, false],
	[31.8, "chains", 0.0, 0.0, 0.0, false],
]
## Played quieter than its file (decibels): with the storm, the wave and the music under it, the hull's strike touched full
## loudness (the Overseer, 23 December), and could have crackled.
const SOFTER := {"hull_crash": -2.0}
const MUSIC := "music_opening"
const SKIPPED := 1.2           # seconds everything takes to die away when the opening is skipped
const ENDED := 1.0             # ... and what still goes on when it ends by itself (the last sound runs out)

var playing := {}              # file -> its AudioStreamPlayer
var _streams := {}
var _next := 0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# (Read while the screen is still black, not in the middle of a shot.)
	for c in CUES:
		_streams[c[1]] = _load(c[1], c[5])


static func _load(file: String, loops: bool) -> AudioStream:
	var path := DIR + file + ".ogg"
	if not FileAccess.file_exists(path):
		return null
	var s := AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
	if s != null:
		s.loop = loops
	return s


## The film is `t` seconds in.
func tick(t: float) -> void:
	while _next < CUES.size() and t >= float(CUES[_next][0]):
		_start(CUES[_next])
		_next += 1
	for c in CUES:
		if playing.has(c[1]) and is_instance_valid(playing[c[1]]):
			(playing[c[1]] as AudioStreamPlayer).volume_linear = loudness(c, t)


## How loud a cue is `t` seconds into the film, 0 to 1 (its file's own is 1).
static func loudness(c: Array, t: float) -> float:
	var v := db_to_linear(float(SOFTER.get(c[1], 0.0)))
	if float(c[4]) > 0.0:
		v *= clampf((t - float(c[0])) / float(c[4]), 0.0, 1.0)
	if float(c[2]) > 0.0:
		v *= clampf(1.0 - (t - float(c[2])) / float(c[3]), 0.0, 1.0)
	return v


func _start(c: Array) -> void:
	if _streams.get(c[1]) == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = _streams[c[1]]
	p.bus = Settings.bus("Music" if c[1] == MUSIC else "Sounds")
	p.volume_linear = loudness(c, float(c[0]))
	add_child(p)
	p.play()
	playing[c[1]] = p


## The opening is over: what is still heard dies away, and this goes. Not `skipped`: a sound that has an end runs to it.
func leave(skipped: bool) -> void:
	_next = CUES.size()
	var long := SKIPPED if skipped else ENDED
	var quiet := create_tween().set_parallel()
	quiet.tween_interval(long if skipped else 3.0)
	for c in CUES:
		var p = playing.get(c[1])
		if is_instance_valid(p) and (p as AudioStreamPlayer).playing and (skipped or c[5] or c[1] == MUSIC):
			quiet.tween_property(p, "volume_linear", 0.0, long)
	playing = {}
	quiet.chain().tween_callback(queue_free)
