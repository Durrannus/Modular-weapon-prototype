extends Node
## Background music. Tracks are Ogg files in art/music/, loaded at runtime like the art so they need no import step.
## The cave's two were made from scratch by the Python scripts beside them; since version 136 the approved Highlands
## tracks are there too (ElevenLabs, from the music thread's hand-off /mnt/project-files/audio/game-handoff-v1/, read
## only; made smaller for the tester copy: see the README).
## Two players crossfade, so switching tracks never cuts dead.
## Usage: music.play("cave_calm") / music.play("cave_boss", 1.5) / music.stop()
## THE MOOR (version 136): music.play(Music.MOOR) plays the Highlands' day, night and fight tracks together from one
## start (they are on one 96-beats-a-minute grid, and every loop is a whole number of 2.5 s bars, so they stay in step
## for good); music.moor(night, fight) only changes how loud each is: day and night cross at dusk and dawn, and the
## fight comes in on the next beat and goes again when the fight is over (how Darren heard and approved it).
## Stings: Music.sting(node, "sting_level_up"). Voices lower the music while they speak: Music.duck (scripts/voice.gd).
## Music is local to each screen; it never touches the game state, so it is safe online.

const DIR := "res://art/music/"
const Settings := preload("res://scripts/settings.gd")
## How loud each track sits under the sound effects, in dB. The cave's two as they were; the Highlands tracks (version
## 136, Claude's) are brought to the cave's loudness: about -22.7 LUFS for the calm ones, -21.5 for fights, from the
## hand-off's measured loudness of each (manifest.json "lufs").
const VOLUME := {"cave_calm": -9.0, "cave_boss": -10.0,
	"title_intro": -10.1, "base_forge": -7.1, "highlands_day": -6.7, "highlands_night": -9.3, "highlands_fight": -7.7,
	"underground": -6.1, "scrapyard": -5.8, "rattlecrown_p1-3": -6.1, "rattlecrown_p4_red": -9.4, "shale_wyrm": -9.0,
	"sting_death": 0.9, "sting_level_up": -0.3, "sting_waystone": -2.8}
## Where each Highlands track loops back to, in seconds (the hand-off's loop_offset_s): it plays from its start once,
## then from here to its end again and again (the join is already crossfaded in the file). Others loop whole.
const LOOP_FROM := {"title_intro": 8.57, "base_forge": 5.4, "highlands_day": 5.0, "highlands_night": 5.0,
	"highlands_fight": 2.5, "underground": 5.4, "scrapyard": 5.45, "rattlecrown_p1-3": 1.9, "rattlecrown_p4_red": 4.2, "shale_wyrm": 3.2}
## Played once, never looped.
const STINGS := ["sting_death", "sting_level_up", "sting_waystone"]
const SILENT := -60.0

const MOOR := "moor"
const LAYERS := ["highlands_day", "highlands_night", "highlands_fight"]
const BEAT := 0.625            # 96 beats a minute: the fight comes in from the next of these
static var FIGHT_IN := 0.625   # seconds the fight layer takes to come in (a beat)
static var FIGHT_OUT := 2.5    # and to go (a bar)
static var DUSK := 8.0         # seconds day and night take to cross
const STING_DUCK := -6.0       # the music under a sting

var current := ""
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _tweens: Array = [null, null]
static var _streams := {}

# The moor's layers: how loud each is now and is going to be (dB), and the fight waiting for its beat.
var night := false
var fight := false
var layer_db := [SILENT, SILENT, SILENT]
var _fight_wait := -1.0        # seconds the fight change has waited for its beat (-1: none waiting)
var _last_phase := 0.0
var _moor: AudioStreamSynchronized = null

# Lowering the music under voices and stings (every Music node does it to the one Music bus).
static var _ducks := {}        # source -> [dB, until (msec)]
static var _amp: AudioEffectAmplify = null
static var duck_db := 0.0      # what the music is lowered by now
static var _duck_frame := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps playing under the pause menu
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = SILENT
		p.bus = Settings.bus("Music")   # the Settings screen's Music (version 135)
		add_child(p)
		_players.append(p)
	_amp_effect()


## Fade from whatever is playing to this track over `fade` seconds.
## Asking for the track that is already playing does nothing.
func play(track: String, fade := 2.0) -> void:
	if track == current:
		return
	var stream: AudioStream = _moor_stream() if track == MOOR else _load(track)
	if stream == null:
		return
	current = track
	_fade(_active, SILENT, fade, true)
	_active = 1 - _active
	var p := _players[_active]
	p.stream = stream
	p.volume_db = SILENT
	p.play()
	_last_phase = 0.0
	_fade(_active, 0.0 if track == MOOR else float(VOLUME.get(track, -10.0)), fade, false)


func stop(fade := 2.0) -> void:
	current = ""
	_fade(_active, SILENT, fade, true)


## The moor's mood: night or day, in a fight or not. Day and night cross over DUSK seconds; the fight waits for the
## next beat. Asked every tick by the Highlands (scripts/highlands/tunes.gd); asking the same again does nothing.
func moor(is_night: bool, in_fight: bool) -> void:
	night = is_night
	if in_fight != fight and _fight_wait < 0.0:
		_fight_wait = 0.0
	elif in_fight == fight:
		_fight_wait = -1.0


## Where the moor's layers start: the mood as it is, at once (a world loaded at night starts on the night layer).
func moor_now(is_night: bool, in_fight: bool) -> void:
	night = is_night
	fight = in_fight
	_fight_wait = -1.0
	layer_db = [_want_db(0), _want_db(1), _want_db(2)]
	_put_layers()


func _want_db(k: int) -> float:
	match k:
		0:
			return float(VOLUME["highlands_day"]) if not night else SILENT
		1:
			return float(VOLUME["highlands_night"]) if night else SILENT
	return float(VOLUME["highlands_fight"]) if fight else SILENT


func _process(delta: float) -> void:
	_tick_duck(delta)
	if _moor == null:
		return
	# The fight waits for the next beat of the shared grid (from where the music is; if it can't tell, a beat at most).
	if _fight_wait >= 0.0:
		_fight_wait += delta
		var p := _players[_active]
		var phase := fmod(p.get_playback_position(), BEAT) if current == MOOR and p.playing else 0.0
		if phase < _last_phase or _fight_wait >= BEAT + 0.05:
			fight = not fight
			_fight_wait = -1.0
		_last_phase = phase
	elif current == MOOR and _players[_active].playing:
		_last_phase = fmod(_players[_active].get_playback_position(), BEAT)
	# Each layer moves toward what it should be, in loudness (not in dB, so a cross never dips in the middle).
	var changed := false
	for k in 3:
		var want := _want_db(k)
		if is_equal_approx(float(layer_db[k]), want):
			continue
		var secs := DUSK if k < 2 else (FIGHT_IN if fight else FIGHT_OUT)
		var top := db_to_linear(float(VOLUME[LAYERS[k]]))
		var now := db_to_linear(float(layer_db[k]))
		var to := db_to_linear(want)
		var step := top / maxf(secs, 0.01) * delta
		now = move_toward(now, to, step)
		layer_db[k] = want if is_equal_approx(now, to) else linear_to_db(maxf(now, 0.00001))
		changed = true
	if changed:
		_put_layers()


func _put_layers() -> void:
	if _moor == null:
		return
	for k in 3:
		_moor.set_sync_stream_volume(k, maxf(float(layer_db[k]), SILENT))


func _moor_stream() -> AudioStream:
	if _moor != null:
		return _moor
	var s := AudioStreamSynchronized.new()
	s.stream_count = 3
	for k in 3:
		var one := _load(LAYERS[k])
		if one == null:
			return null
		s.set_sync_stream(k, one)
	_moor = s
	layer_db = [_want_db(0), _want_db(1), _want_db(2)]
	_put_layers()
	return s


func _fade(i: int, to_db: float, seconds: float, stop_after: bool) -> void:
	if _tweens[i] != null:
		_tweens[i].kill()
	var p := _players[i]
	if not p.playing:
		return
	var tw := create_tween()
	# Fade in loudness, not in dB, so the crossfade doesn't dip in the middle.
	tw.tween_method(func(v: float): p.volume_db = linear_to_db(maxf(v, 0.001)),
			db_to_linear(p.volume_db), db_to_linear(to_db), maxf(seconds, 0.01))
	if stop_after:
		tw.tween_callback(p.stop)
	_tweens[i] = tw


static func _load(track: String) -> AudioStream:
	if _streams.has(track):
		return _streams[track]
	var path := DIR + track + ".ogg"
	var s: AudioStreamOggVorbis = null
	if FileAccess.file_exists(path):
		# Through the game's own file system, so it also works packed into one file.
		s = AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
		if s != null:
			s.loop = not (track in STINGS)
			s.loop_offset = float(LOOP_FROM.get(track, 0.0))
	_streams[track] = s
	return s


# --- Stings and ducking ----------------------------------------------------------------------

## A short piece played once over the music (which goes down a little under it). Its player frees itself.
static func sting(owner: Node, name: String) -> AudioStreamPlayer:
	if owner == null or not owner.is_inside_tree():
		return null
	var s := _load(name)
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = Settings.bus("Music")
	p.volume_db = float(VOLUME.get(name, 0.0))
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	owner.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	duck(STING_DUCK, s.get_length(), "sting")
	return p


## Lowers the music by `db` for `seconds` (the lowest of what is asked at once wins).
static func duck(db: float, seconds: float, source := "voice") -> void:
	_ducks[source] = [db, Time.get_ticks_msec() + int(seconds * 1000.0)]


static func duck_off(source := "voice") -> void:
	_ducks.erase(source)


## Moves the music bus's lowering toward what is asked now: down quickly, back up gently.
static func _tick_duck(delta: float) -> void:
	if _duck_frame == Engine.get_process_frames():
		return            # (once a frame, however many Music nodes there are)
	_duck_frame = Engine.get_process_frames()
	var now := Time.get_ticks_msec()
	var want := 0.0
	for k in _ducks.keys():
		if int(_ducks[k][1]) <= now:
			_ducks.erase(k)
		else:
			want = minf(want, float(_ducks[k][0]))
	duck_db = move_toward(duck_db, want, delta * (40.0 if want < duck_db else 8.0))
	if _amp != null:
		_amp.volume_db = duck_db


## The lowering is an Amplify effect on the Music bus, so it never fights the Settings slider or the fades.
static func _amp_effect() -> void:
	var k := AudioServer.get_bus_index(Settings.bus("Music"))
	for e in AudioServer.get_bus_effect_count(k):
		var fx := AudioServer.get_bus_effect(k, e)
		if fx is AudioEffectAmplify:
			_amp = fx
			return
	_amp = AudioEffectAmplify.new()
	AudioServer.add_bus_effect(k, _amp)
