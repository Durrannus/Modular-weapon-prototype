extends RefCounted
## Spoken lines (version 136, Darren: "put what we have in for now"). The voices are the approved ElevenLabs lines from
## the music thread's hand-off (/mnt/project-files/audio/game-handoff-v1/, read only), copied as they are into
## art/voices/<id>.ogg and loaded at runtime like the music (art/ is not imported).
## Usage: Voice.say(node, "pip_caged") plays one line on the Voices bus (the Settings screen's Voices slider) and
## lowers the music under it; a new line stops the one before. Voice.text(id) is the line's words (the Game Bible's,
## word for word), for the box or line that shows them.
## Sound is local to each computer: nothing here touches the game state, so it is safe online.

const Settings := preload("res://scripts/settings.gd")
const Music := preload("res://scripts/music.gd")
const Net := preload("res://scripts/net/net.gd")

const DIR := "res://art/voices/"
## Every line: who says it, its words, and how loud it is played (the hand-off's manifest.json `suggested_volume_db`,
## which brings each to about -18 LUFS). "when" is the Bible's moment; "in" says where the game plays it, or why not yet.
const LINES := {
	"pip_caged": {"who": "Pip", "db": -1.9, "when": "Caged at the Slinger Roost", "in": "folk.gd, the first time the roost is found",
		"text": "Oi! Big one! Get me out of here and I'll make it worth your while."},
	"pip_freed": {"who": "Pip", "db": 7.1, "when": "Freed from his cage at the Slinger Roost", "in": "folk.gd FREED_LINES, the first line, as the cage breaks",
		"text": "Out! At last. You have no idea how long I have hung in that cage."},
	"pip_room": {"who": "Pip", "db": 0.7, "when": "Back at the forge, wanting a room", "in": "folk.gd MET_LINES, the end of meeting him at the cave mouth",
		"text": "I'm not sleeping on stairs. Dig me a room, get a bed in it, and I'll open shop."},
	"pip_bronze": {"who": "Pip", "db": 5.9, "when": "You look at the locked bronze recipe", "in": "folk.gd buy (version 137): bronze picked in his shop without a goat-hide rug",
		"text": "Hands off, that one's for my favourite customers. And you're not one... yet. A nice goat-hide rug for my floor might change my mind."},
	"pip_waystone": {"who": "Pip", "db": 1.2, "when": "Pointing you to the first waystone", "in": "his shop, the second time it opens (folk.gd greeting)",
		"text": "There's an old stone out by the quarry. Fix it and you won't wear your boots out."},
	"pip_rattlecrown_goal": {"who": "Pip", "db": 0.5, "when": "Setting the Rattlecrown goal", "in": "folk.gd MET_LINES, meeting him at the cave mouth",
		"text": "Argh! Rattlecrown had me strung up like a ham! Thinks he's untouchable with that shiny crown of his. Something not right about it. Get his horn off his brutes, blow it in his ugly face... and tell him Pip says hello. Oh, and I'll take my cut of the spoils."},
	"rattlecrown_opening": {"who": "Rattlecrown", "db": 1.9, "when": "As you walk in, before his champions rise", "in": "crown.gd start()",
		"text": "Hrrm... Pip sent you, did he? After my crown? Heh. That little rat can't have it, and neither can you. Get 'em, boys!"},
	"rattlecrown_warcry": {"who": "Rattlecrown", "db": -3.1, "when": "Phase 3: he calls his boys", "in": "crown.gd _on_called",
		"text": "Boys, get in here!"},
	"rattlecrown_phase4": {"who": "Rattlecrown", "db": -0.8, "when": "Phase 4 begins", "in": "crown.gd, as he kneels",
		"text": "Enough of this! Where's my crown?"},
	"rattlecrown_defeat": {"who": "Rattlecrown", "db": 0.5, "when": "He falls (no victory music: he speaks instead)", "in": "crown.gd _on_boss_died",
		"text": "No... not my crown... Pip, you little rat..."},
	"smith_freed": {"who": "The smith", "db": 4.5, "when": "Freed in the tutorial cave", "in": "cave.gd, the first thing he says",
		"text": "...You came from the sea. Then it's started again."},
	"smith_smoke": {"who": "The smith", "db": 1.1, "when": "First out of the cave into a new world", "in": "smoke_word.gd, once the arrival card is put away",
		"text": "See that smoke? Somebody's camped out there, and it isn't anyone friendly. Give me your map, I'll mark it."},
	"smith_tin_parts": {"who": "The smith", "db": 3.3, "when": "Handing over the tin parts", "in": "cave.gd, as he hands them over",
		"text": "The forge woke when you washed ashore. Take these. Make something of them... it'll want to see what you can do."},
	"smith_memory": {"who": "The smith", "db": 7.4, "when": "First time you bank Memory", "in": "folk.gd, as you leave the forge",
		"text": "That's no ordinary fire. It feeds on memory... and it's been hungry a long time."},
	"smith_watchpost": {"who": "The smith", "db": 6.6, "when": "Night hint about the Watchpost", "in": "folk.gd, the first night you come home to him",
		"text": "The old watchtower on the ridge... go after dark. Some things there only show themselves at night."},
	"smith_journal": {"who": "The smith", "db": 3.3, "when": "You bring back his journal", "in": "watchpost.gd, when the keeper's journal is handed to him",
		"text": "...That's my hand. They broke it so he could never have it. I told them one day we'd need it to stop him. They didn't listen."},
	"smith_crown_thread": {"who": "The smith", "db": 0.2, "when": "You bring back Rattlecrown's crown (the Twice thread)", "in": "folk.gd, as you leave the forge after handing it in",
		"text": "Where did you find... that's a thread. One of the forge's own. Bind its essence into your weapon, and its power becomes yours. The keepers tore them out so no one could wield that kind of strength. But there are more out there, and he's searching for them too. Find them first, or this land won't survive."},
	"smith_greenwood": {"who": "The smith", "db": 2.0, "when": "The thread is mended and the light fires", "in": "greenwood_light.gd, as the forge's light rises, once the Twice thread is handed in",
		"text": "Look at it burn. It hasn't burned like that since before they broke it... wait. It's shining toward Hollowoak Forest. I haven't set foot in those woods in years."},
}
## How far the music goes down under a voice, and how quickly it comes back after.
const DUCK_DB := -9.0
const DUCK_AFTER := 0.5

static var _streams := {}
static var _now: AudioStreamPlayer = null
static var _now_id := ""
## A check (or the lab) can switch voices off; the words still show.
static var ON := true


## The line's words ("" for an unknown id).
static func text(id: String) -> String:
	return str(LINES.get(id, {}).get("text", ""))


## How long the line is, in seconds (0 when its file is missing).
static func length(id: String) -> float:
	var s := _load(id)
	return s.get_length() if s != null else 0.0


## Plays a line. Returns its player (null if voices are off or the file is missing).
static func say(owner: Node, id: String) -> AudioStreamPlayer:
	if Net.theirs:
		return null            # (online: spoken to the other player, at their own computer)
	stop()
	if not ON or owner == null or not owner.is_inside_tree():
		return null
	var s := _load(id)
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = Settings.bus("Voices")
	p.volume_db = float(LINES.get(id, {}).get("db", 0.0))
	p.process_mode = Node.PROCESS_MODE_ALWAYS     # (on under a paused screen too)
	owner.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	_now = p
	_now_id = id
	Music.duck(DUCK_DB, s.get_length() + DUCK_AFTER)
	return p


## Stops the line that is playing, if any.
static func stop() -> void:
	if _now != null and is_instance_valid(_now):
		_now.stop()
		_now.queue_free()
	_now = null
	_now_id = ""
	Music.duck_off()


## Is this line (or any line, with "") being spoken now?
static func speaking(id := "") -> bool:
	if _now == null or not is_instance_valid(_now) or not _now.playing:
		return false
	return id == "" or id == _now_id


static func _load(id: String) -> AudioStream:
	if _streams.has(id):
		return _streams[id]
	var path := DIR + id + ".ogg"
	var s: AudioStreamOggVorbis = null
	if FileAccess.file_exists(path):
		s = AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
	_streams[id] = s
	return s
