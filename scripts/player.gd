extends CharacterBody2D

const Threat := preload("res://scripts/foes/threat.gd")
const WeaponBuild := preload("res://scripts/weapon/weapon_build.gd")
## The player: movement, dodge, aiming, and running the combo the weapon build
## produced. Each combo step is one move (slash, stab, lunge, spin, overhead).
## Blade elements add effects on hit (fire, water, lightning, steam, electrified).
##
## Feel rules (9 November, measured against Core Keeper and similar games):
## - You face the way you walk. Attacking turns you to the aim for a moment.
## - One press is one swing. A press during a swing queues exactly one more.
##   Holding attack keeps the chain going at a steady beat.
## - Hits never freeze the game. The enemy freezes for a few frames and is knocked
##   back; only a finisher that connects plants you for a moment.

signal knocked_out(player)

const Fx := preload("res://scripts/fx/fx.gd")
const Art := preload("res://scripts/art.gd")
const Look := preload("res://scripts/look.gd")
const SwingBuild := preload("res://scripts/weapon/swing_build.gd")
const SwordArt := preload("res://scripts/weapon/sword_art.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const BowArt := preload("res://scripts/weapon/bow_art.gd")
const HeldArt := preload("res://scripts/weapon/held_art.gd")
const HandArt := preload("res://scripts/weapon/hand_art.gd")
const UniqueFx := preload("res://scripts/weapon/unique_fx.gd")
const Meters := preload("res://scripts/weapon/meters.gd")
const Glint := preload("res://scripts/fx/glint.gd")
const Arrow := preload("res://scripts/arrow.gd")
const Words := preload("res://scripts/fx/words.gd")
const RuneFx := preload("res://scripts/fx/rune_fx.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Sounds := preload("res://scripts/sounds.gd")
const SpriteOnce := preload("res://scripts/fx/sprite_once.gd")
const ForgeSpirit := preload("res://scripts/fx/forge_spirit.gd")
const PlayerInput := preload("res://scripts/player_input.gd")
const Sim := preload("res://scripts/sim.gd")

static var MOVE_SPEED := 220.0      # about 3.7 body heights a second, like Core Keeper
## Version 56 (Darren, 24 November, after playing the Highlands: "player is far too big, bigger than the walls atm",
## "damage is also too high across the board and character speed seems quite fast so kiting is easy"). The
## Highlands set these while they are open and put them back after; the cave and the arena keep 1.
static var SIZE := 1.0              # how big the player is drawn, and how far their swing reaches and their body takes up
static var PACE := 1.0              # how fast they walk, as a share of MOVE_SPEED
static var HURT_SHARE := 1.0        # how much of every blow, trap and fall they take
var body_circle: CircleShape2D
const ACCEL := 3000.0          # full speed in about 4 frames
const DECEL := 4200.0          # stops in about 3
const TURN := 5200.0           # reversing is quicker than starting
## NOT LOCKED TO A SWING (version 166, Darren: "when attacking the player feels kinda lockedd to a direction a little it
## feels slightly awkward"). A blow took its aim as it began and the body then looked that way until 0.28 s after the
## swing was over: 0.4 to 0.5 s from the blow landing (measured), however hard you ran the other way. Now a blow follows
## your aim until just before it lands, and the body turns to a new way you push as soon as the blow has been seen.
## Reach, damage and the time a swing takes are as they were.
static var AIM_UNTIL := 0.05         # a blow follows your aim until this long before it lands
static var FACE_FREE := 0.3          # after it has landed: a new way you walk is looked at after this share of the rest
static var FACE_LINGER := 0.12       # walking on the way you already were: keep facing the swing this long after it ends
const DIAGONAL_GRACE := 0.07   # letting go of two keys a moment apart still ends on the diagonal
const RADIUS := 16.0
const COMBO_WINDOW := 0.5      # stop attacking this long and the combo resets
const FINISHER_RECOVERY := 0.1   # short pause after the finisher, so holding keeps a steady beat

static var DODGE_SPEED := 620.0
static var DODGE_TIME := 0.15
static var DODGE_MAX_CHARGES := 1
static var DODGE_REFILL := 8.0      # seconds per charge (Darren, 23 December: "you just spam dodge to move fast", "Put like 8 seconds"; was 2.0)

## The bow's quiver (the Bible, 1 December; version 107): shots before it must reload, and how long a reload takes.
## Each plain shot takes one (a Recurve's double shot is one shot); runes take none. 0 shots: no quiver at all.
static var QUIVER := 12
static var RELOAD_TIME := 1.5

## The sword moves. A blade's shape picks three of them for its chain
## (SHAPES in swing_build.gd). Times are at attack speed 1.0.
##   windup   time before the hit lands          time    the whole move
##   shape    "arc" (arc: degrees), "line" (width: half-width) or "circle"
##   power    damage, in blade hits               max_hits  a line stops after this many enemies
##   reach    extra reach for this move (1.0 = the blade's)
##   curve    how the sword swings: [start, end, arm at start, arm at end], angles
##            from the aim; a thrust starts and ends on the aim
##   smear    the picture of the swing            mirror  swung the other way
##   alternate  every other one in a chain is mirrored
## Every light move takes the same time and every finisher the same time, and a
## chain is always 1 + 1 + 1.5 hits, so a shape's damage a second is its damage
## times its speed and nothing else.
const LIGHT := 0.36
const HEAVY := 0.45
static var MOVES := {
	# Broadsword (and the wooden and tin blades): slash, slash, overhead.
	"slash": {"windup": 0.055, "time": LIGHT, "shape": "arc", "arc": 120.0, "power": 1.0, "knock": 240.0, "stun": 0.16, "freeze": 0.05,
		"curve": [-0.9, 0.9, 13.0, 16.0], "smear": "slash_smear", "alternate": true},
	"overhead": {"windup": 0.14, "time": HEAVY, "shape": "arc", "arc": 120.0, "power": 1.1, "knock": 400.0, "stun": 0.3, "freeze": 0.1, "shake": 11.0,
		"curve": [-1.4, 0.45, 10.0, 18.0], "smear": "overhead_smear", "big": true},
	# Dagger: stab, slash, stab. Quick pokes at one enemy and a short flick.
	"dagger_stab": {"windup": 0.05, "time": LIGHT, "shape": "line", "width": 12.0, "max_hits": 1, "power": 1.0, "knock": 150.0, "stun": 0.1, "freeze": 0.03,
		"curve": [0.0, 0.0, 4.0, 22.0], "smear": "thrust_smear"},
	"dagger_slash": {"windup": 0.05, "time": LIGHT, "shape": "arc", "arc": 60.0, "power": 1.0, "knock": 170.0, "stun": 0.1, "freeze": 0.03,
		"curve": [-0.56, 0.56, 12.0, 15.0], "smear": "flick_smear"},
	"dagger_finish": {"windup": 0.09, "time": HEAVY, "shape": "line", "width": 14.0, "max_hits": 1, "power": 1.1, "knock": 300.0, "stun": 0.25, "freeze": 0.08, "shake": 7.0,
		"curve": [0.0, 0.0, 2.0, 26.0], "smear": "thrust_smear"},
	# Sabre: slash, backslash, wide sweep. Every cut is wide.
	"sabre_slash": {"windup": 0.055, "time": LIGHT, "shape": "arc", "arc": 160.0, "power": 1.0, "knock": 220.0, "stun": 0.14, "freeze": 0.04,
		"curve": [-1.3, 1.3, 13.0, 16.0], "smear": "sweep_smear"},
	"sabre_back": {"windup": 0.055, "time": LIGHT, "shape": "arc", "arc": 160.0, "power": 1.0, "knock": 220.0, "stun": 0.14, "freeze": 0.04,
		"curve": [-1.3, 1.3, 13.0, 16.0], "smear": "sweep_smear", "mirror": true},
	"sabre_sweep": {"windup": 0.12, "time": HEAVY, "shape": "arc", "arc": 160.0, "power": 1.1, "knock": 340.0, "stun": 0.25, "freeze": 0.08, "shake": 9.0,
		"curve": [-1.48, 1.48, 12.0, 18.0], "smear": "sweep_smear", "big": true},
	# Rapier: thrust, thrust, lunge. A straight line that goes through to a second
	# enemy. The lunge reaches further instead of moving you: attacks never carry
	# you into the enemy (Darren, 9 November).
	"thrust": {"windup": 0.06, "time": LIGHT, "shape": "line", "width": 13.0, "max_hits": 2, "power": 1.0, "knock": 200.0, "stun": 0.12, "freeze": 0.04,
		"curve": [0.0, 0.0, 4.0, 26.0], "smear": "thrust_smear"},
	"long_thrust": {"windup": 0.14, "time": HEAVY, "shape": "line", "width": 15.0, "max_hits": 2, "reach": 1.25, "power": 1.1, "knock": 340.0, "stun": 0.25, "freeze": 0.08, "shake": 8.0,
		"curve": [0.0, 0.0, 0.0, 32.0], "smear": "thrust_smear", "big": true},
	# Falchion: chop, chop, cleave. Everything shoves hard, and the cleave staggers.
	"chop": {"windup": 0.08, "time": LIGHT, "shape": "arc", "arc": 110.0, "power": 1.0, "knock": 430.0, "stun": 0.2, "freeze": 0.06, "shake": 4.0,
		"curve": [-1.05, 0.35, 11.0, 17.0], "smear": "chop_smear"},
	"cleave": {"windup": 0.15, "time": HEAVY, "shape": "arc", "arc": 110.0, "power": 1.1, "knock": 560.0, "stun": 0.8, "freeze": 0.11, "shake": 12.0,
		"curve": [-1.5, 0.4, 10.0, 18.0], "smear": "overhead_smear", "big": true},
	# Greatsword: sweep, backswing, slam. Half a circle each way, then the ground breaks.
	"great_sweep": {"windup": 0.1, "time": LIGHT, "shape": "arc", "arc": 180.0, "power": 1.0, "knock": 320.0, "stun": 0.2, "freeze": 0.06, "shake": 4.0,
		"curve": [-1.48, 1.48, 13.0, 17.0], "smear": "sweep_smear"},
	"great_back": {"windup": 0.1, "time": LIGHT, "shape": "arc", "arc": 180.0, "power": 1.0, "knock": 320.0, "stun": 0.2, "freeze": 0.06, "shake": 4.0,
		"curve": [-1.48, 1.48, 13.0, 17.0], "smear": "sweep_smear", "mirror": true},
	"slam": {"windup": 0.19, "time": HEAVY, "shape": "arc", "arc": 120.0, "power": 1.1, "knock": 480.0, "stun": 0.45, "freeze": 0.12, "shake": 15.0,
		"curve": [-1.5, 0.3, 9.0, 19.0], "smear": "overhead_smear", "big": true, "burst": "slam_burst"},
	# Bow shots (14 November). "windup" is the draw: the arrow leaves as it ends,
	# towards wherever you are aiming at that moment, and the rest of the move is
	# reaching for the next arrow. Same times as the sword's light and heavy moves,
	# so a bow's damage a second is its damage times its speed too.
	#   flight  this arrow's speed (1.0 = the bow's)
	"quick_shot": {"windup": 0.13, "time": LIGHT, "shape": "shot", "power": 1.0, "knock": 130.0, "stun": 0.1, "freeze": 0.03,
		"curve": [0.0, 0.0, 4.0, 22.0]},
	"heavy_shot": {"windup": 0.22, "time": HEAVY, "shape": "shot", "power": 1.1, "knock": 300.0, "stun": 0.25, "freeze": 0.08, "shake": 6.0,
		"curve": [0.0, 0.0, 4.0, 22.0], "big": true, "flight": 1.15},
	# The longbow's last arrow (21 November): it charges for a moment before it
	# goes, then flies fast and lands hard. ("charge": the bow glints when it is drawn.)
	"charged_shot": {"windup": 0.42, "time": 0.62, "shape": "shot", "power": 1.75, "knock": 340.0, "stun": 0.3, "freeze": 0.08, "shake": 6.0,
		"curve": [0.0, 0.0, 4.0, 22.0], "big": true, "flight": 1.25, "charge": true},
	# The recurve's last (version 101): two arrows at once, DOUBLE_SPREAD apart, each worth 0.6 of an arrow. Runes
	# count the first one only, as with a spray.
	#   arrows  how many leave the bow together
	"double_shot": {"windup": 0.2, "time": HEAVY, "shape": "shot", "power": 0.6, "arrows": 2, "knock": 220.0, "stun": 0.2, "freeze": 0.06, "shake": 5.0,
		"curve": [0.0, 0.0, 4.0, 22.0], "big": true},
	# The Hunter's last (version 101): drawn for as long as the button is held, up to SwingBuild.HOLD_TIME past its
	# wind-up, then it goes by itself; let go and it goes. Held all the way it is hold_power more, so 2.5 times.
	#   hold  it waits while the button is held       hold_power  what holding it all the way adds
	"held_shot": {"windup": 0.22, "time": HEAVY, "shape": "shot", "power": 1.1, "knock": 300.0, "stun": 0.25, "freeze": 0.08, "shake": 6.0,
		"curve": [0.0, 0.0, 4.0, 22.0], "big": true, "flight": 1.15, "hold": true, "hold_power": 1.5},
	# (Not on any bow now: the longbow's old move.)
	"long_shot": {"windup": 0.25, "time": HEAVY, "shape": "shot", "power": 1.1, "knock": 340.0, "stun": 0.3, "freeze": 0.08, "shake": 6.0,
		"curve": [0.0, 0.0, 4.0, 22.0], "big": true, "flight": 1.25},
	# Hammer (15 November). A maul's side swing is a short, blunt arc. Its slam, and
	# every blow of a warhammer, lands on a patch of floor in front of you (shape
	# "impact": everything within the head's impact size of where it comes down).
	# A hammer pins what it hits (a long stun and a small shove) where a sword
	# shoves it away, because a hammer has to stay close.
	# Its wind-ups are long (21 November): at the hammer's speed a swing is hauled
	# back for a third of a second and a slam raised for half a second, so you see
	# the weight of it. It is held in both hands: see "The hammer in both hands".
	"maul_swing": {"windup": 0.16, "time": LIGHT, "shape": "arc", "arc": 110.0, "power": 1.0, "knock": 130.0, "stun": 0.3, "freeze": 0.07, "shake": 4.0,
		"curve": [-1.0, 0.9, 12.0, 16.0], "smear": "hammer_smear", "smear_else": "chop_smear", "alternate": true},
	"maul_slam": {"windup": 0.22, "time": HEAVY, "shape": "impact", "power": 1.1, "knock": 180.0, "stun": 0.6, "freeze": 0.12, "shake": 15.0,
		"curve": [-1.5, 0.3, 9.0, 19.0], "smear": "hammer_slam_smear", "smear_else": "overhead_smear", "big": true, "burst": "hammer_impact", "burst_else": "slam_burst"},
	"crush": {"windup": 0.22, "time": HEAVY, "shape": "impact", "power": 1.1, "knock": 150.0, "stun": 0.7, "freeze": 0.12, "shake": 12.0,
		"curve": [-1.5, 0.3, 9.0, 19.0], "smear": "hammer_slam_smear", "smear_else": "overhead_smear", "big": true, "burst": "hammer_impact", "burst_else": "slam_burst"},
	# The spiked head (version 101): a jab with the spike, straight out a quarter further into one enemy; a swing; then a
	# sweep all the way round you (shape "circle": everything within reach). "sweep": how long the head takes going round.
	"spike_jab": {"windup": 0.12, "time": LIGHT, "shape": "line", "width": 11.0, "max_hits": 1, "reach": 1.25, "power": 1.0, "knock": 120.0, "stun": 0.3, "freeze": 0.06, "shake": 3.0,
		"curve": [0.0, 0.0, 4.0, 22.0], "smear": "thrust_smear"},
	"spike_swing": {"windup": 0.14, "time": LIGHT, "shape": "arc", "arc": 110.0, "power": 1.0, "knock": 130.0, "stun": 0.3, "freeze": 0.07, "shake": 4.0,
		"curve": [-1.0, 0.9, 12.0, 16.0], "smear": "hammer_smear", "smear_else": "chop_smear"},
	#   whirl  its smear is the swing's picture this many times round you
	"spin_sweep": {"windup": 0.2, "time": HEAVY, "shape": "circle", "power": 1.1, "knock": 260.0, "stun": 0.45, "freeze": 0.1, "shake": 10.0,
		"curve": [-PI, PI, 12.0, 16.0], "smear": "hammer_smear", "smear_else": "chop_smear", "whirl": 3, "big": true, "sweep": 0.16},
	# The sledge (version 101): every blow is a slam you raise for as long as the button is held (up to
	# SwingBuild.HOLD_TIME more); held all the way it is 1.8 times as hard and its patch hold_size bigger.
	"sledge_slam": {"windup": 0.24, "time": HEAVY, "shape": "impact", "power": 1.1, "knock": 190.0, "stun": 0.7, "freeze": 0.12, "shake": 15.0,
		"curve": [-1.5, 0.3, 9.0, 19.0], "smear": "hammer_slam_smear", "smear_else": "overhead_smear", "big": true, "burst": "hammer_impact", "burst_else": "slam_burst",
		"hold": true, "hold_power": 0.8, "hold_size": 0.35},
	# Staff casts (15 November). Like a bow's shots: "windup" is the gathering, the
	# bolt leaves as it ends, towards wherever you are aiming at that moment.
	#   bolt   what leaves the staff (SwingBuild.CAST_MANA has what each costs)
	"bolt": {"windup": 0.12, "time": LIGHT, "shape": "cast", "bolt": "bolt", "power": 1.0, "knock": 110.0, "stun": 0.1, "freeze": 0.03,
		"curve": [0.0, 0.0, 2.0, 10.0], "smear": ""},
	"burst": {"windup": 0.2, "time": HEAVY, "shape": "cast", "bolt": "burst", "power": 1.1, "knock": 260.0, "stun": 0.25, "freeze": 0.06, "shake": 5.0,
		"curve": [0.0, 0.0, 0.0, 13.0], "smear": "", "big": true},
	"spray": {"windup": 0.12, "time": LIGHT, "shape": "cast", "bolt": "spray", "power": 1.0, "knock": 90.0, "stun": 0.08, "freeze": 0.02,
		"curve": [0.0, 0.0, 2.0, 10.0], "smear": ""},
	"orb": {"windup": 0.22, "time": HEAVY, "shape": "cast", "bolt": "orb", "power": 1.1, "knock": 300.0, "stun": 0.3, "freeze": 0.07, "shake": 6.0,
		"curve": [0.0, 0.0, 0.0, 13.0], "smear": "", "big": true},
	# The old parts-grid moves (weapon_build.gd), kept so that screen still works.
	"stab": {"windup": 0.06, "time": 0.25, "shape": "line", "width": 16.0, "range": 115.0, "power": 1.15, "knock": 320.0,
		"curve": [0.0, 0.0, 4.0, 26.0], "smear": "thrust_smear"},
	"lunge": {"windup": 0.15, "time": 0.38, "shape": "line", "width": 24.0, "range": 85.0, "power": 1.3, "knock": 300.0, "dash": 170.0,
		"curve": [0.0, 0.0, 4.0, 26.0], "smear": "thrust_smear"},
	"spin": {"windup": 0.07, "time": 0.44, "shape": "circle", "range": 72.0, "power": 0.85, "knock": 260.0,
		"curve": [0.0, TAU, 14.0, 14.0], "smear": "slash_smear"},
}

var color := Color(0.35, 0.7, 1.0)
static var MAX_HP := 100.0     # everyone's health (the lab can change it)
var max_hp := MAX_HP
var hp := MAX_HP
var spawn_point := Vector2.ZERO
var fell_at := Vector2.ZERO     # where they last fell (set as they fall, before they wake at spawn_point)
var finishing := false          # a melee finisher's blow is landing (the Striker's Sharp and Execution ask)
var shouldered: Dictionary = {}  # the enemies this dodge has run into (the Warden's Shoulder Charge: once a dodge)
var roles = null                # the Highlands' role trees (scripts/highlands/levels.gd): their perks hook in here. Null anywhere else
var delver = null               # the Delver's own (scripts/highlands/delver.gd): what Ore Knowledge gives. Null anywhere else
var gear = null                 # the Highlands' Accessory Satchel (scripts/highlands/gear.gd): what is worn hooks in here. Null anywhere else
var night = null                # the Highlands' night (scripts/highlands/night.gd, version 73): enemies hit harder in the dark. Null anywhere else
var aim_dir := Vector2.RIGHT   # where an attack goes: the mouse, the right stick, or the way you face
var face_dir := Vector2.DOWN:  # where the body looks
	set(way):
		# (The way the body is seen follows at once, not when it is next drawn: what is put down in front of you goes by
		# it, and two computers playing together draw at different moments.)
		face_dir = way
		facing = _facing_kept(way)
		facing8 = _facing8_of(way)
		body_left = _mirrored(way)
var input: PlayerInput         # this player's controls (set before adding; defaults to every device)
var index := 0                 # 0 = player one
var character := "crew_a"      # body strips: art/body/<character>_*.png
var look := {}:                # the colours and haircut of this body (scripts/look.gd; {}: as the art was approved)
	set(value):
		look = value
		_dressed = {}
		_plain_look = Look.key(value) == ""
		_held_key = ""
		queue_redraw()
var _dressed := {}             # the sheets of this body in its colours, by their names (Look colours each once)
var _plain_look := true
var called := ""               # the character's name ("" before it has one)
var rig = null                 # the shared camera (camera_rig.gd)
var frozen := false            # a dialogue or cutscene has the controls
var is_down := false           # knocked out and waiting to get back up
var down_time := 0.0           # how long they've been down (plays the fall)
var down_flip := false         # fell facing left
var rise_timer := 0.0          # getting back up: the fall played backwards
var auto_respawn := true       # get straight back up at spawn_point (the test arena)
var lies: Callable             # (me) -> do they lie there for a friend to get up instead (highlands/downed.gd)? Unset: no
var unhurt := false            # nothing can hurt them (the test arena's "Invincible" switch)
var show_marker := false       # coloured ring under the feet (two players)
var light: PointLight2D     # the small light the player carries
var interact_ready := false    # standing at something usable: A on a controller uses it and doesn't dodge
var use_on_dodge := true       # false while enemies are after you (the Highlands, version 138): A is only the dodge, Y uses
var note := ""                 # a word over their head ("AT THE FORGE", online, for the other player to read)
## A tool in use (the Highlands, scripts/highlands/tools.gd): while a pickaxe or an axe swings, the body faces the
## work, walks slowly, and the tool is drawn in the hand.
var tool_dir := Vector2.ZERO   # where the tool is swinging (zero: no tool is)
var tool_move := 1.0           # walking speed while it swings
var work_box := Rect2()        # what it swings at (tools.gd `_stand_off`; no size: nothing), and how far from it you stand
var work_gap := 0.0
var tool_draw := Callable()    # draws that tool in the hand, on the weapon's own layer (so it gets the weapon's outline)
var tool_look := {}            # the approved move's frame for the swing now (tools.gd, version 139): {tex, col, cell,
                               # feet}; {}: none (the old crew), the tool is drawn in the hand as before
const TOOL_BREATH := 8.0       # eighths of a breath in a second while a tool is held still (as the standing strips)
const TOOL_STRIDE := 15.0      # the body's real speed above which a swinging tool's frame goes on walking legs
## The weapon on the equipment bar (version 96, tools.gd): while a tool or a thing of the bar is picked, the weapon is
## not in the hand. It is not drawn and does not swing (the attack button is the tool's), but it is not changed
## either: its runes keep their recharge, and a rune's button puts it back in the hand (`unstow`, set by tools.gd)
## and goes off at once (Claude's choice).
var stowed := false
var unstow := Callable()
## Something heavy in both arms (the Old Quarry's blasting kegs, quarry.gd): no blow, no rune, no tool (tools.gd),
## and walking at `burden` of your speed. Whoever hands it to you says so each tick.
var hands_full := false
var burden := 1.0

## Screen shake goes to the shared camera.
var shake: float:
	set(v):
		if rig != null:
			rig.shake = v
	get:
		return rig.shake if rig != null else 0.0

var walk_vel := Vector2.ZERO
var hurt_vel := Vector2.ZERO   # knocked back by a hit
var hit_pause := 0.0           # planted for a moment when a finisher connects
var hurt_flash := 0.0
var face_linger := 0.0
var diag_dir := Vector2.ZERO
var diag_time := -9.0
var walk_phase := 0.0
var settle := 0.0              # 0 = holding the end of the swing, 1 = back at rest
var return_t := 0.0            # easing the sword back to rest after the last swing
var return_from: Array = [0.0, Vector2.ZERO]

var weapon: Dictionary = {}
var weapon_stamp := 0      # goes up every time the weapon changes (an arrow remembers which one loosed it)
var spirit: Node2D         # the forge spirit at your shoulder: it holds the runes, so none are drawn on the weapon
var spirit_lit := -9.0     # when an active rune's sign last landed in the weapon (it lights for a moment)
var with_spirit := true    # false until the spirit has joined you (the tutorial cave: at the forge)
var step_index := 0        # next combo step
## The new look holding its weapon (version 117, HeldArt): when the current blow lands from its start, whether it
## began from standing (its readying frames shown) or straight on from the last blow of a chain, and the look itself.
var step_hit_at := 0.0
var step_ready := true
## The wind-up shown (version 117, Darren 7 Dec: "the readying flashes by"): with the approved animations a blow waits
## until this share of its approved readying and wind-up frames (at their approved times, over the weapon's speed) have
## played before it lands, or the move's own windup when that is longer; 0 = the move's own windup (as at first). The
## wait is a lead-in (`step_lead`: step_elapsed starts below 0, so the move's own wind-up and a held blow's hold come
## after it) taken from the time after the hit, never more than HELD_AFTER_GIVE of it: a blow takes as long as before,
## so blows come as often and do as much a second; each lands later in its swing and the follow-through is quicker.
static var HELD_WINDUP := 0.5
const HELD_AFTER_GIVE := 0.6
## The forged parts themselves drawn in the hand (the hand track, HandArt, version 121; Darren: "make it so that the
## player holds whatever they forge"). Off, a weapon is shown as the nearest of its kind's two drawn examples, as in
## version 117 (kept for the checks that compare the two, and for a weapon with a part that has no turned sheet).
static var HAND_PARTS := true
## The legs keep walking under a blow struck on the move (version 126, Darren: "the character attack animation makes
## them stop walking"): `_stride_step`, HandArt.stride. Off, a blow shows its approved frame whole, feet planted.
static var STRIDE := true
var step_lead := 0.0
var _chained := false
var _held_key := ""
var _held_look := {}
var current_step := -1     # step being played, -1 when idle
var step_timer := 0.0
var step_elapsed := 0.0
var hit_time := -1.0       # when the current move's hit lands (-1 once landed)
## A move you hold (version 101: the Hunter's drawn shot, the sledge's slam): how long it has been held at the top,
## whether that is over, and how much of the most it got (0 to 1).
var hold_t := 0.0
var hold_done := false
var held_share := 0.0
var step_duration := 0.0
var queued := false
var combo_timer := 0.0
var lunge_timer := 0.0
var lunge_dir := Vector2.RIGHT
var lunge_speed := 0.0
var dodge_timer := 0.0
var dodge_dir := Vector2.RIGHT
var dodge_charges := DODGE_MAX_CHARGES
var last_attack := -9.0          # game_time the last step of a chain began (a found part's quicker dodge after it)
var dodge_refill := 0.0
var dodge_back_at := -9.0      # game_time a dodge last came back, and
var dodge_none_at := -9.0      # game_time the button was last pressed with none left (both only for the HUD's pip)
var invuln := 0.0
var anim_move := ""
var anim_dir := Vector2.RIGHT
var knocked_out_timer := 0.0
var facing := "down"       # nearest of 4 directions to the aim: up, down, left, right
var facing8 := "down"      # nearest of 8: adds down_right, up_right, down_left, up_left
var body_left := false     # the new look's picture is drawn mirrored (`_mirrored`)
var looks_away := false    # turned to walk another way before the swing was over: its picture is left (`_free_to_look`)
var swing_way := Vector2.ZERO      # the way you were walking as the blow landed
var landed_at := -9.0              # and when that was
var weapon_layer: Node2D
var weapon_group: CanvasGroup  # holds the sword so it gets one outline
var arms_back: Node2D          # a two-handed hold's far forearm and fist, under the body (version 82)
var arms_mid: Node2D           # forearms over the body but under the weapon (the bow side on)
var arms_front: Node2D         # forearms and fists over the body and the weapon
var anim_time := 0.0

# Swing animation. The sword rests lowered at the side and only swings out on attack.
# The hand orbits the shoulder, so the whole arm and sword sweep round the body.
const SHOULDER := Vector2(0, -18)   # relative to the player's centre
const ARM := 15.0                   # shoulder to hand while swinging
var swing_side := 1.0               # +1 / -1: slashes alternate direction
var pose_angle := PI * 0.4          # what's drawn, smoothed toward the target pose
var pose_hand := Vector2(10, -14)
var pose_from_angle := 0.0          # where the current swing started from
var trail: Array = []               # [hand, angle, time] samples while sweeping
var trail_layer: Node2D
var under_lit: Node2D               # the shadow, behind the body
var under_bright: Node2D            # the who-is-who ring, behind the body and never dimmed
var rim: Node2D                     # the body's lit rim (its _glow image), never dimmed
var quiver_tag: Node2D              # a bow's count of arrows left, drawn over the weapon (version 108)
var quiver_on_hud := false          # the HUD draws the count above the ability bar instead (set by hud.gd, version 121)
## What is worn, drawn on the body (version 95, Art builder 2's sheets in art/body/worn/): place ("legs", "body",
## "head") -> metal ("scrap", "tin", "copper"). The Highlands' gear.gd sets it (set_worn); elsewhere nothing is worn.
var worn_look := {}
var worn_layers: Array = []         # a Node2D per place, in WORN_ORDER: lit by the land like the body
var worn_rims: Array = []           # and each one's lit rim, never dimmed (drawn just after its piece)
const WORN_ORDER := ["legs", "body", "head"]
const WORN_FRAME := 56.0            # a worn sheet's frame: the body's own, row r for the body's strip r (worn.json)
static var _worn_rows := {}         # strip name -> its row in a worn sheet
var squash := Vector2.ONE           # body squash and stretch
var lean := 0.0                     # body lean in radians
var stepped := false                # has this swing's step forward happened
var trail_te := -1.0                # step time of the last trail sample

# Swing path runes
const REPEAT_GAP := 0.16      # Twice: the second go comes this long after the first
var game_time := 0.0
var hounds_due := 0.0         # no hound begins a lunge at this player before this game_time (hound.gd, TURNS)
var rune_queue: Array = []    # [{at, effect, size, power, hits}]
var slot_flash := {}          # slot index -> game_time it last fired
var last_kill_pos := Vector2.ZERO
var sweep_flash := {}         # slot index -> game_time the swing passes it
var dodge_started := -9.0     # game_time the last dodge began
var attack_buffered := false  # attack pressed mid-dodge, swung as the dodge ends
var rune_counts := {}         # effect index -> triggers seen (Saved Up fires every third)

# Leap (active since 11 November): a press jumps you to an enemy and lands you at
# your blade's full reach from it, with a strike as you land. It used to land on
# top of the enemy, which got you hit every time.
static var LEAP_RANGE := 260.0     # how far away an enemy can be
const LEAP_TIME := 0.14       # the jump itself
const LEAP_AIM := 1.0         # prefers an enemy within this many radians of the aim
static var LEAP_DAMAGE := 1.0      # the landing strike, in blade hits
static var LEAP_STUN := 0.3
const LEAP_EMPTY := 130.0     # with nobody in range, it jumps this far the way you aim
var leap_targets: Array = []  # enemies already leapt to in this burst
var leap_burst := -9.0        # game_time the last leap of a burst began
var leap_landing: Dictionary = {}   # the strike waiting for the jump to end: {at, dir, size, power, target}

# Weak Point (passive, 11 November): the finisher marks the enemy it hit, and the
# next sword hit on the mark is a big crit. Only so many marks at a time.
static var WEAK_CRIT := 1.5        # a full-strength mark's hit, in normal hits (Darren's lab, version 57; was 2.5)
const WEAK_DODGE_REACH := 70.0  # On Dodge: how close the dodge must pass
var weak_marks: Array = []    # this player's marks, oldest first: [[enemy, mark]]

# Ghostwield (active, 11 November afternoon): a see-through copy of your sword in
# your other hand. While it is out, every swing you make is copied a moment
# later from the other side at a share of its strength, and the copy's hits set
# your passive runes off again as ghosted effects (the same share, ghost-coloured).
const GHOST_DELAY := 0.15        # a copy lands this long after your swing
const GHOST_GAP := 0.1           # Twice: the next copy comes this long after the one before
const GHOST_SHOVE := 0.5         # a copy knocks back and stuns this much as hard
const GHOST_DODGE_WIDTH := 30.0  # On Dodge: how far to each side of the dodge the ghost cuts
const GHOST_COLOR := Color("#c8f0c4")   # pale verdigris (it was a blue-violet until 21 November)
var ghost_left := 0.0            # seconds the ghost sword has left (0: it isn't out)
var ghost_total := 1.0           # how long this one was called for (the HUD's bar)
var ghost_power := 0.5           # its copies, as a share of your swing
var ghost_count := 1             # copies of each swing (Twice: two)
var ghost_button := -1           # the button that called it
var ghost_swings: Array = []     # copies on their way: [{at, move, dir, side, finisher, fired}]
var ghost_born := -9.0           # game_time it appeared, and went (for the pictures)
var ghost_gone := -9.0
var ghost_show: Dictionary = {}  # the copy on screen now: {t0, dir, side, move}
var ghost_smears: Array = []     # its smears: [{t0, a0, a1, center, dir, side, move}]
var ghost_fx := false            # what is being put on screen right now is a ghosted effect
var dodge_from := Vector2.ZERO   # where the last dodge began
var ghost_group: CanvasGroup     # the ghost sword, recoloured as one picture
var ghost_layer: Node2D
var ghost_trail: Node2D

# Active runes (Whirlwind, Hook, Leap) wait for their ability button instead of firing
# by themselves. Each button has a meter from 0 (used up) to 1 (full) that refills
# over the rune's recharge time. A press rune needs a full meter and empties it.
# A hold rune spends one turn's worth of meter for every turn, and keeps going
# while the button stays down and there is meter left.
const ABILITY_WAIT := 0.35      # a hold rune's meter starts to refill this long after it stops
const HOLD_MOVE := 0.75         # walking speed while a hold rune is going
const HOLD_KNOCK := 0.35        # a held Whirlwind shoves this much as hard, so enemies stay in reach
var ability_charge: Array = [1.0, 1.0, 1.0]
var ability_wait: Array = [0.0, 0.0, 0.0]
var ability_denied: Array = [-9.0, -9.0, -9.0]  # game_time of the last press that wasn't ready
var ability_used: Array = [-9.0, -9.0, -9.0]    # game_time it last went off
var ability_refunded: Array = [-9.0, -9.0, -9.0]  # game_time a landed swing last brought it back sooner (Every Hit)
var hold_button := -1           # which button's hold rune is going right now (-1: none)
var hold_left := 0.0            # time left in its current turn
var hold_turn := 0.28           # how long that turn takes
var hold_turns := 0             # turns so far in this hold
var hold_angle := 0.0           # where the spin started (and where every turn starts)
var hold_side := 1.0            # +1 clockwise, -1 the other way
var hold_fx: Array = []         # what the current turn put on screen, removed if it's cut short

## Where the body sprite's feet sit, relative to the player's centre.
const FEET := Vector2(0, 14)
const OUTLINE_SHADER := preload("res://shaders/outline.gdshader")
const GHOST_SHADER := preload("res://shaders/ghost.gdshader")
const GHOST_GLOW_SHADER := preload("res://shaders/ghost_glow.gdshader")


func _ready() -> void:
	unique_fx.p = self
	meters.p = self
	add_to_group("player")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 1
	collision_mask = 4
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS * SIZE
	shape.shape = circle
	body_circle = circle
	add_child(shape)
	if input == null:
		input = PlayerInput.new()
	if Art.texture("body/%s_idle_down.png" % character) == null:
		character = "crew_a"
	spawn_point = global_position
	# The sword is its own layer so it can sit behind the body when facing up.
	# All sword parts and the hand go in one CanvasGroup so the outline shader
	# draws one outline round the assembled sword.
	# Under the body: its shadow (lit like the floor), then the ring that says who
	# is who (kept bright). On top of the body: its lit rim, also kept bright.
	under_lit = Node2D.new()
	under_lit.show_behind_parent = true
	add_child(under_lit)
	under_lit.draw.connect(_draw_shadow)
	under_bright = Node2D.new()
	under_bright.show_behind_parent = true
	under_bright.material = Art.unshaded()
	add_child(under_bright)
	under_bright.draw.connect(_draw_ring)
	# Orbit's orbs go round you: behind the body on one layer, in front on another.
	staff_back = _glow_layer()
	staff_back.show_behind_parent = true
	staff_back.draw.connect(_draw_orbs.bind(staff_back, false))
	# A Spectre: your body and weapon again, beside you (see "The staff's runes").
	spectre_group = CanvasGroup.new()
	spectre_group.name = "Spectre"
	var spectre_mat := ShaderMaterial.new()
	spectre_mat.shader = GHOST_SHADER
	spectre_group.material = spectre_mat
	spectre_group.fit_margin = 24.0
	spectre_group.visible = false
	add_child(spectre_group)
	spectre_layer = Node2D.new()
	spectre_group.add_child(spectre_layer)
	spectre_layer.draw.connect(_draw_spectre)
	rim = Node2D.new()
	rim.material = Art.unshaded()
	add_child(rim)
	rim.draw.connect(_draw_rim)
	# What is worn (version 95): over the body and its lit rim, the legs, then the body piece, then the helm, each
	# followed by its own lit rim (Art builder 2's order, so a hair-coloured rim never shows on top of a helm).
	for slot in WORN_ORDER:
		var layer := Node2D.new()
		layer.name = "Worn_%s" % slot
		add_child(layer)
		layer.draw.connect(_draw_worn.bind(layer, slot, false))
		worn_layers.append(layer)
		var shine := Node2D.new()
		shine.name = "Worn_%s_rim" % slot
		shine.material = Art.unshaded()
		add_child(shine)
		shine.draw.connect(_draw_worn.bind(shine, slot, true))
		worn_rims.append(shine)
	# The swing's smear glows: added on top of the picture and never dimmed.
	trail_layer = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	trail_layer.material = add
	add_child(trail_layer)
	trail_layer.draw.connect(_draw_trail)
	# Ghostwield's sword and its smears, under the real sword.
	ghost_trail = Node2D.new()
	ghost_trail.material = _ghost_glow()
	add_child(ghost_trail)
	ghost_trail.draw.connect(_draw_ghost_trail)
	ghost_group = CanvasGroup.new()
	ghost_group.name = "Ghost"
	var ghost_mat := ShaderMaterial.new()
	ghost_mat.shader = GHOST_SHADER
	ghost_group.material = ghost_mat
	ghost_group.visible = false
	add_child(ghost_group)
	ghost_layer = Node2D.new()
	ghost_group.add_child(ghost_layer)
	ghost_layer.draw.connect(_draw_ghost)
	# The forearms of a hold (version 82) on three layers round the weapon: under it, over it, and (added after it,
	# so over it when it is behind the body too) under the body.
	arms_mid = _arms_layer("ArmsUnder", "mid")
	weapon_group = CanvasGroup.new()
	weapon_group.name = "Weapon"
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE_SHADER
	weapon_group.material = mat
	add_child(weapon_group)
	weapon_layer = Node2D.new()
	weapon_group.add_child(weapon_layer)
	weapon_layer.draw.connect(_draw_weapon)
	arms_back = _arms_layer("ArmsBehind", "back")
	arms_back.show_behind_parent = true
	arms_front = _arms_layer("ArmsOver", "front")
	staff_front = _glow_layer()
	staff_front.draw.connect(_draw_orbs.bind(staff_front, true))
	spirit = ForgeSpirit.new()
	spirit.name = "Spirit"
	spirit.player = self
	add_child(spirit)
	# A small cool light that follows the player, so they read in the darkest corner.
	light = PointLight2D.new()
	var stepped := Art.stepped_light(64)
	light.texture = stepped if stepped != null else Art.light_texture()
	light.texture_scale = Art.PIXEL if stepped != null else 2.4
	light.energy = 0.55
	light.color = Color(0.85, 0.92, 1.0)
	light.position = Vector2(0, -10)
	add_child(light)
	# A bow's arrows left (version 107), over everything else of yours so the bow never hides it (version 108).
	quiver_tag = Node2D.new()
	quiver_tag.name = "Quiver"
	quiver_tag.material = Art.unshaded()
	add_child(quiver_tag)
	quiver_tag.draw.connect(_draw_quiver)
	_size_look()


## SIZE: everything the player is drawn with is drawn that much smaller round their middle (the body in _draw, the
## rest on its layers), and their swing reaches that much less (_hit_reach), so what is seen and what hits agree.
## Drawn smaller than one art pixel to one screen pixel, the pictures are smoothed rather than stepped, so they do
## not shimmer as the player walks. (A stand-in until the Art builder draws the player at the new size.)
func _size_look() -> void:
	if body_circle != null:
		body_circle.radius = RADIUS * SIZE
	# (The new look's body and weapon are drawn one picture pixel to a window pixel whatever SIZE is, so they stay
	# stepped: version 115.)
	texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE if is_equal_approx(SIZE, 1.0) or _new_body() else CanvasItem.TEXTURE_FILTER_LINEAR
	for n in [under_lit, under_bright, staff_back, spectre_group, rim, trail_layer, ghost_trail, ghost_group, arms_mid, weapon_group, arms_back, arms_front, staff_front, spirit]:
		if n != null:
			n.scale = Vector2(SIZE, SIZE)
	queue_redraw()


## SIZE was changed (the lab): the body and the look follow.
func resized() -> void:
	_size_look()


## A layer of your own that glows: added on top of the picture and never dimmed.
func _glow_layer() -> Node2D:
	var n := Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	n.material = add
	add_child(n)
	return n


func set_weapon(stats: Dictionary) -> void:
	weapon = stats
	weapon_stamp += 1
	bow_draw = 0.0
	bow_nocked = false
	rune_queue.clear()
	slot_flash.clear()
	sweep_flash.clear()
	rune_counts.clear()
	leap_landing = {}
	_clear_marks()
	_stop_hold(true)
	_end_ghost(true)
	steady_rune = _steady_rune()
	_drop_steady()
	momentum_rune = _momentum_rune()
	stagger_rune = _stagger_rune()
	_drop_momentum()
	rumbles.clear()
	quakes.clear()
	_end_bulwark(true)
	overflow_rune = _overflow_rune()
	_drop_overflow()
	orbs.clear()
	spectre_swings.clear()
	spectre_shots.clear()
	cast_weak = false
	dodge_arrow = false
	snipe_button = -1
	rune_shot = {}
	rune_loosed = -9.0
	ability_charge = [1.0, 1.0, 1.0]
	ability_wait = [0.0, 0.0, 0.0]
	_reset_combo()


## A dodge with Keep the Chain (version 53): the swing it cuts short is over, but the combo is not. A swing whose
## blow had landed counts, and the next swing is the one after it; a swing cut short before its blow is swung again.
## The chain waits out the dodge and then the usual moment for the next press.
func _keep_chain() -> void:
	if current_step >= 0:
		var landed := hit_time < 0.0
		step_index = (current_step + 1 if landed else current_step) % maxi(_steps().size(), 1)
	cast_weak = false
	current_step = -1
	hit_time = -1.0
	queued = false
	lunge_timer = 0.0
	combo_timer = COMBO_WINDOW + DODGE_TIME


func _reset_combo() -> void:
	cast_weak = false
	step_index = 0
	current_step = -1
	hit_time = -1.0
	queued = false
	combo_timer = 0.0
	lunge_timer = 0.0


func _input(event: InputEvent) -> void:
	input.feed(event)


func _physics_process(delta: float) -> void:
	input.poll()
	invuln = maxf(invuln - delta, 0.0)
	hurt_flash = maxf(hurt_flash - delta, 0.0)
	game_time += delta
	# (Counted in the tick, not as it is drawn: the enemies ask it.)
	knocked_out_timer = maxf(knocked_out_timer - delta, 0.0)
	# (This one too: a blow struck while getting up has no lead-in, `_held_lead`, so the rules read it.)
	rise_timer = maxf(rise_timer - delta, 0.0)
	_run_rune_queue()
	_run_shards()
	_run_leap()
	_run_ghost(delta)
	_run_rains()
	_run_rumbles()
	_run_quakes(delta)
	_run_split_later()
	_update_momentum(delta)
	_update_bulwark(delta)
	_update_mana(delta)
	unique_fx.tick(delta)
	meters.tick(delta)
	_update_quiver(delta)
	_update_quirk()
	_run_orbs()
	_run_spectre(delta)
	if is_down:
		_stop_hold(true)
		snipe_button = -1
		rune_shot = {}
		_drop_steady()
		_drop_momentum()
		_end_bulwark(true)
		_drop_overflow()
		orbs.clear()
		_refill_abilities(delta)
		walk_vel = Vector2.ZERO
		hurt_vel = hurt_vel.move_toward(Vector2.ZERO, 1800.0 * delta)
		velocity = hurt_vel
		move_and_slide()
		return
	if carried != "":
		_tick_carried(delta)
		return

	var move := Vector2.ZERO if frozen else input.move
	_update_facing(delta, move)
	_update_dodge(delta, move)
	_update_abilities(delta)
	_update_lance()
	# A held Whirlwind goes after the mouse (version 126, Darren: "it follows your mouse rather than direction keys
	# although it's overridden by direction keys if pressed but goes back to mouse direction if let go").
	if move.length() <= 0.2 and not frozen and _whirling():
		move = _whirl_way()

	# Walking: a few frames to get going and to stop, so it has weight without lag.
	var speed: float = MOVE_SPEED * PACE * (1.0 + float(weapon.get("move_speed", 0.0))) * burden * (gear.pace(self) if gear != null else 1.0)
	var target := move * speed
	if hold_button >= 0:
		target *= SwingBuild.LANCE_MOVE if _beaming() else HOLD_MOVE
	elif snipe_button >= 0:
		target *= SwingBuild.SNIPE_MOVE
	elif not rune_shot.is_empty():
		target *= float(weapon.get("swing_move", SwingBuild.SWING_MOVE))
	elif current_step >= 0:
		# Barely slowed while swinging; the blade's shape can change that.
		target *= float(weapon.get("swing_move", SwingBuild.SWING_MOVE))
	elif tool_dir != Vector2.ZERO:
		target *= tool_move
	var rate := ACCEL
	if move == Vector2.ZERO:
		rate = DECEL
	elif walk_vel.dot(target) < 0.0:
		rate = TURN
	walk_vel = walk_vel.move_toward(target, rate * delta)
	var vel := walk_vel
	if hit_pause > 0.0:
		vel = Vector2.ZERO
	if dodge_timer > 0.0:
		dodge_timer -= delta
		vel = dodge_dir * dodge_pace()
		walk_vel = dodge_dir * speed if move != Vector2.ZERO else Vector2.ZERO
	elif lunge_timer > 0.0:
		lunge_timer -= delta
		vel = lunge_dir * lunge_speed
	elif work_gap > 0.0 and tool_dir != Vector2.ZERO:
		vel = _kept_from_work(vel, delta)
	hurt_vel = hurt_vel.move_toward(Vector2.ZERO, 1800.0 * delta)
	velocity = vel + hurt_vel
	move_and_slide()
	if dodge_timer > 0.0 and roles != null:
		roles.shoulder(self)      # (Shoulder Charge: what the dodge runs into is shoved and Challenged)
	if rig != null:
		var kept: Vector2 = rig.leash(self, global_position)
		if kept != global_position:
			global_position = kept
	if hit_pause <= 0.0:      # (planted for a landed finisher: the legs hold the step they are on)
		walk_phase += delta * 14.0 * clampf(velocity.length() / MOVE_SPEED, 0.55, 1.3)

	_update_steady(delta, move)
	_update_combat(delta)


## ROOM TO SWING A TOOL (version 166, Darren: "player still looks a little in the wall when mining and holding a direction
## to walk", "chopping trees has same problem"). What stops the body is smaller than the body is drawn, and a swing leans
## half a tile forward, so pushing on while working put him in the rock. While a tool swings at something the body keeps
## `work_gap` from it, along the swing: pushing on brings it no nearer, and whoever stands nearer takes a step back.
const STEP_BACK := 70.0


func _kept_from_work(vel: Vector2, delta: float) -> Vector2:
	var way := _way_to(work_box, global_position, tool_dir)
	if way < 0.0:
		return vel
	var most := maxf((way - work_gap) / maxf(delta, 0.001), -STEP_BACK)
	return vel - tool_dir * maxf(vel.dot(tool_dir) - most, 0.0)


## How far from `from` a box begins, going along `dir`: -1 from inside it, or when the way misses it.
static func _way_to(box: Rect2, from: Vector2, dir: Vector2) -> float:
	var near := 0.0
	var far := INF
	for k in 2:
		if absf(dir[k]) < 0.0001:
			if from[k] < box.position[k] or from[k] > box.end[k]:
				return -1.0
			continue
		var a := (box.position[k] - from[k]) / dir[k]
		var b := (box.end[k] - from[k]) / dir[k]
		near = maxf(near, minf(a, b))
		far = minf(far, maxf(a, b))
	return near if near > 0.0 and near <= far else -1.0


## Where the body looks and where an attack would go.
## Looking: the way you walk (or the right stick). Attacking: the mouse, the right
## stick, or straight ahead.
func _update_facing(delta: float, move: Vector2) -> void:
	face_linger = maxf(face_linger - delta, 0.0)
	var stick := input.stick_aim
	if hold_button >= 0:
		face_dir = Vector2.RIGHT.rotated(_hold_angle_now())   # the body turns with the spin
		face_linger = 0.0
	elif current_step >= 0 and not _free_to_look(stick if stick.length() > 0.3 and not input.uses_mouse() else move):
		face_dir = anim_dir
		face_linger = FACE_LINGER
	elif dodge_timer > 0.0:
		face_dir = dodge_dir
	elif tool_dir != Vector2.ZERO:
		face_dir = tool_dir
		face_linger = FACE_LINGER
		swing_way = move
	elif not input.uses_mouse() and stick.length() > 0.3:
		face_dir = stick.normalized()
	elif move.length() > 0.2 and (face_linger <= 0.0 or _new_way(move)):
		if face_linger > 0.0:
			return_t = 0.0      # (the weapon eases back in the way they were looking: no more of that)
		var diagonal := absf(move.x) > 0.3 and absf(move.y) > 0.3
		if diagonal:
			diag_dir = move.normalized()
			diag_time = game_time
			face_dir = diag_dir
		elif game_time - diag_time > DIAGONAL_GRACE:
			face_dir = move.normalized()
	if frozen:
		return
	if input.uses_mouse():
		# Online the mouse arrives with the rest of this player's controls, as an
		# offset from the player; here it is read straight from the screen.
		var to_mouse: Vector2 = input.aim_offset if input.kind == "net" else get_global_mouse_position() - global_position
		if to_mouse.length() > 4.0:
			aim_dir = to_mouse.normalized()
	elif stick.length() > 0.3:
		aim_dir = stick.normalized()
	elif move.length() > 0.2:
		aim_dir = move.normalized()
	elif current_step < 0:
		aim_dir = face_dir
	# A blow follows your aim until just before it lands (AIM_UNTIL), a bow or a staff until the arrow or the bolt leaves.
	if current_step >= 0 and hit_time >= 0.0 and (_ranged() or hit_time - step_elapsed > AIM_UNTIL):
		anim_dir = aim_dir
		face_dir = aim_dir
		if lunge_timer > 0.0 and _move_info().has("dash"):
			lunge_dir = aim_dir      # (a stab's step goes with it)
	if _drawing_rune():
		anim_dir = aim_dir
		face_dir = aim_dir
		face_linger = FACE_LINGER
		swing_way = move


## Is this another way to walk than the one they were walking as the blow landed?
func _new_way(way: Vector2) -> bool:
	return swing_way.length() <= 0.2 or way.normalized().dot(swing_way.normalized()) < 0.8


## The blow has landed and been seen (FACE_FREE of what is left of the swing: a hammer's longer), no other is asked for, and `way` (where they walk, or look with the
## right stick) is a new one: the body turns to it and its picture walks off, while the swing runs out its time in the
## rules. Once let go it stays so until the next swing. (The old crew's weapon is swung by its own pose: not for them.)
func _free_to_look(way: Vector2) -> bool:
	if hit_time >= 0.0:
		swing_way = way
		return false
	if looks_away:
		return true
	var more := queued or (input.attack_held and not need_release)
	if more or way.length() <= 0.2 or hit_pause > 0.0 or game_time - landed_at < (step_duration - step_hit_at) * FACE_FREE or not _new_way(way) or not _holding_art():
		return false
	looks_away = _facing_of(way) != facing
	return looks_away


# --- Dodge ------------------------------------------------------------------
# Everyone has a short step. One charge that refills. Cancels the swing and
# resets the combo. It goes the way you're pushing, or the way you face.

## A found part's quicker dodge right after an attack (version 105: the Hare-Hide Grip, the Hound-Leather Haft): the
## dodge refills this much faster while attacking and for DODGE_AFTER seconds after a step begins.
const DODGE_AFTER := 1.0


func _dodge_after() -> float:
	var k := float(weapon.get("dodge_after", 0.0))
	return 1.0 + k if k > 0.0 and game_time - last_attack < DODGE_AFTER else 1.0


## What the armour worn adds (armour_gifts.gd; nothing outside the Highlands).
func _gift(what: String) -> float:
	return (gear.gift(self, what) if gear != null else 0.0) + (delver.gift(self, what) if delver != null else 0.0)


## How many dodges in a row this player has: what is worn may give more (nothing does now).
func dodge_most() -> int:
	return DODGE_MAX_CHARGES + int(_gift("dodges"))


## How fast a dodge goes: as long as ever, so whatever makes it faster makes it go further (nothing does now).
func dodge_pace() -> float:
	return DODGE_SPEED * (1.0 + _gift("dodge_far"))


func _update_dodge(delta: float, move: Vector2) -> void:
	if dodge_charges > dodge_most():
		dodge_charges = dodge_most()      # (what gave the other was taken off)
	if dodge_charges < dodge_most():
		dodge_refill += delta * (gear.dodge_speed(self) if gear != null else 1.0) * _dodge_after()      # (the Tinker's Thimble)
		if dodge_refill >= DODGE_REFILL:
			dodge_refill = 0.0
			dodge_charges += 1
			dodge_back_at = game_time
	if input.dash_pressed and interact_ready and use_on_dodge and input.using_pad:
		return
	if input.dash_pressed and not frozen and dodge_charges <= 0 and dodge_timer <= 0.0:
		dodge_none_at = game_time
	if input.dash_pressed and not frozen and dodge_charges > 0 and dodge_timer <= 0.0:
		dodge_charges -= 1
		dodge_refill = 0.0
		# (Mid-spin the body faces anywhere, so a standing dodge goes where you aim.)
		dodge_dir = move.normalized() if move.length() > 0.1 else (aim_dir if hold_button >= 0 else face_dir)
		dodge_timer = DODGE_TIME
		invuln = maxf(invuln, DODGE_TIME + 0.06)
		hit_pause = 0.0
		face_linger = 0.0
		# (Keep the Chain, a Striker's perk: the combo carries on after the dodge.)
		if roles != null and roles.keeps_chain(self):
			_keep_chain()
			if step_index > 0:
				roles.worked_p(self, "keep_the_chain")
		else:
			_reset_combo()
		dodge_started = game_time
		shouldered = {}
		dodge_from = global_position
		dodge_arrow = true
		_overflow_dodge()
		_spectre_dodge()
		_dust(global_position + FEET)
		Sfx.play(self, "dodge", -12.0)
		Sounds.body(self, "dodge")
		_trigger("dodge", [])
		_dodge_counts()


# --- Combo ------------------------------------------------------------------

func _steps() -> Array:
	return weapon.get("steps", [])


func _speed() -> float:
	# (Steady Aim's build-up is extra attack speed: nothing unless the bow has the rune.
	# A staff's cast without the mana for it is a slow one.)
	# (A found part's quicker finisher, version 105: the Goathair String, the Scrap Spiked Head.)
	var last := (1.0 + float(weapon.get("finisher_speed", 0.0))) if _on_finisher() else 1.0
	return maxf(float(weapon.get("speed", 1.0)) * (1.0 + steady) * (SwingBuild.MANA_SLOW if cast_weak else 1.0) * last * meters.pace() * (1.0 + _gift("quicker")), 0.2)      # (Ore Knowledge's tin: delver.gd)


## Is the step being made (or about to be) the chain's last, its finisher?
func _on_finisher() -> bool:
	var n := _steps().size()
	var at := current_step if current_step >= 0 else step_index
	return n > 1 and at == n - 1


## How hard a move shoves: its own knock, times the weapon's (found parts, version 105), more on a finisher with a
## part that shoves harder there.
func _knock_of(info: Dictionary) -> float:
	var k := float(info["knock"]) * float(weapon.get("knock", 1.0))
	if _on_finisher():
		k *= 1.0 + float(weapon.get("finisher_knock", 0.0))
	return k * (1.0 + _gift("knock"))      # (the bronze hammer helm)


## How weighty this weapon's type is to swing or shoot (SwingBuild.heft: 1.0 for its kind's middle type, 0.67 for a
## dagger, 1.5 for a greatsword): a heavy one sounds lower, shakes the screen more and stops what it hits for longer.
func _heft() -> float:
	return maxf(float(weapon.get("heft", 1.0)), 0.1)


func armed() -> bool:
	return weapon.has("blade") and not _steps().is_empty()


func _is_bow() -> bool:
	return weapon.get("weapon", "sword") == "bow"


func _is_staff() -> bool:
	return weapon.get("weapon", "sword") == "staff"


func _is_hammer() -> bool:
	return weapon.get("weapon", "sword") == "hammer"


## A bow or a staff: what it does leaves the hand and flies.
func _ranged() -> bool:
	return _is_bow() or _is_staff()


func _update_combat(delta: float) -> void:
	if frozen or not armed() or stowed or hands_full:
		attack_buffered = false
		queued = false
		if current_step >= 0:
			_reset_combo()
		if not frozen and need_release:
			need_release = input.attack_held      # (the tool in the hand waits for the button to come up too)
		return
	# One press, one swing. A press during a swing (or a dodge) queues the next one;
	# holding the button keeps the chain going.
	if input.attack_pressed:
		if dodge_timer > 0.0 or hold_button >= 0 or _drawing_rune() or not leap_landing.is_empty():
			attack_buffered = true
		elif current_step >= 0:
			queued = true
	var held := input.attack_held
	if need_release:
		# A click that closed a menu shouldn't also swing: wait for the button to come up.
		need_release = held
		held = false
	# (No swinging in the middle of a Whirlwind or a Leap: the swing starts as it ends.)
	# (A bow reloading can't shoot: version 107.)
	if current_step < 0 and dodge_timer <= 0.0 and hold_button < 0 and not _drawing_rune() and leap_landing.is_empty() and not _reloading_bow() and (input.attack_pressed or attack_buffered or held):
		attack_buffered = false
		_start_step()

	if hit_pause > 0.0:
		hit_pause -= delta
		return
	if current_step >= 0:
		var before := step_elapsed
		step_elapsed += delta
		# A charged shot: the bow glints when the string is all the way back.
		if hit_time >= 0.0 and _move_info().get("charge", false):
			var full := hit_time * 0.7
			if before < full and step_elapsed >= full:
				var glint := _strip("snipe_sweet", global_position + pose_hand + anim_dir * 14.0)
				if glint != null:
					glint.scale = Vector2(0.5, 0.5)
					glint.follow = self
					glint.follow_offset = pose_hand + anim_dir * 14.0
				Sfx.play(self, "click", -9.0, 1.7)
		if hit_time >= 0.0 and not hold_done and _move_info().get("hold", false):
			_hold(delta)
		if hit_time >= 0.0 and step_elapsed >= hit_time:
			hit_time = -1.0
			landed_at = game_time
			_do_move(_steps()[current_step]["move"])
		if step_elapsed >= step_duration:
			_end_step()
	elif combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			step_index = 0


var need_release := false


## A move you hold (version 101): at the top of its wind-up (just before the blow comes round) it waits while the
## attack button is held, up to SwingBuild.HOLD_TIME, then goes. The bow glints and clicks when it is drawn all the way.
func _hold(delta: float) -> void:
	var top: float = _swing_times()[0]
	if step_elapsed < top:
		return
	if input.attack_held and not need_release and hold_t < SwingBuild.HOLD_TIME:
		var was := hold_t
		hold_t = minf(hold_t + delta, SwingBuild.HOLD_TIME)
		step_elapsed = top
		if hold_t >= SwingBuild.HOLD_TIME and was < SwingBuild.HOLD_TIME:
			var at := pose_hand + anim_dir * 14.0
			if not _is_bow() and weapon.has("blade"):
				# (On the sledge's head, up over you: version 102.)
				var hs: String = _head_look()[0]
				at = pose_hand + Vector2.RIGHT.rotated(pose_angle) * SwordArt.pivot(str(weapon["blade"]), str(weapon["grip"]), hs).y * SwordArt.hand_px(SIZE) * 0.8
			var glint := _strip("snipe_sweet", global_position + at)
			if glint != null:
				glint.scale = Vector2(0.5, 0.5)
				glint.follow = self
				glint.follow_offset = at
			Sfx.play(self, "click", -9.0, 1.7)
		return
	hold_done = true
	held_share = clampf(hold_t / maxf(SwingBuild.HOLD_TIME, 0.001), 0.0, 1.0)


## A small warm glint on the weapon's head (a full Focus or Force: weapon/meters.gd). Never a tool's or a stowed weapon's.
## Where the weapon's own parts are laid in the hand it is drawn with the body, right after the head (`_draw_body_on`):
## what of the body is in front of the head then is in front of the glint too (version 147: facing away it lay on the
## back, once the new blows took the weapon behind it). Else it is a thing of its own over the hand.
func weapon_glint(size: float) -> void:
	if head_spot() == Vector2.INF:
		return
	if _head_layer(_body_now()) >= 0:
		head_glint = [0.0, size]
		return
	var n := Glint.new()
	n.size = size
	n.where = head_spot
	_fx_root().add_child(n)


var head_glint: Array = []       # the glint drawn with the body: [seconds since it began, its size]; empty without one


## Which of the body's layers is the weapon's head (the last of them: its colours, over its dark line); -1: none is to be seen.
func _head_layer(b: Dictionary) -> int:
	if stowed or is_down or not b.has("layers"):
		return -1
	var hand: Dictionary = _held().get("hand", {})
	if hand.is_empty() or not hand.has("parts"):
		return -1
	var tex: Texture2D = hand["parts"][2 if _is_hammer() else 0]["tex"]
	var layers: Array = b["layers"]
	for k in range(layers.size() - 1, -1, -1):
		if layers[k][0] == tex:
			return k
	return -1


## Where the head of the weapon in the hand is now (Vector2.INF: there is none to see): the middle of what is drawn of it.
func head_spot() -> Vector2:
	if stowed or is_down or not weapon.has("blade"):
		return Vector2.INF
	if not _held().is_empty():
		var b := _body_now()
		var k := _head_layer(b)
		if k < 0:
			return Vector2.INF
		var rel: Vector2 = HandArt.middle_of(b["layers"][k], _is_hammer()) - (b["origin"] as Vector2)
		return global_position + FEET * SIZE + rel * (b["scale"] as Vector2).sign() * Art.NEW_PX
	var pose := _sword_pose()
	var hs: String = _head_look()[0]
	return global_position + pose[1] + Vector2.RIGHT.rotated(float(pose[0])) * SwordArt.pivot(str(weapon["blade"]), str(weapon["grip"]), hs).y * SwordArt.hand_px(SIZE) * 0.8


## Waiting at the top of a held blow (the button still down): the pose stays wound up and the sweep has not begun.
func _held_now() -> bool:
	return hold_t > 0.0 and not hold_done


## What holding has added to this move's blow (1.0 for a move that isn't held).
func _hold_power(info: Dictionary) -> float:
	return 1.0 + float(info.get("hold_power", 0.0)) * held_share


## How big a hammer's patch is for this blow: a held sledge's grows.
func _impact_size(info: Dictionary) -> float:
	return float(weapon.get("impact", SwingBuild.HAMMER_IMPACT)) * (1.0 + float(info.get("hold_size", 0.0)) * held_share)


func _start_step() -> void:
	last_attack = game_time
	var steps := _steps()
	if steps.is_empty():
		return
	if step_index >= steps.size():
		step_index = 0
	current_step = step_index
	looks_away = false
	var move: String = steps[current_step]["move"]
	var info: Dictionary = MOVES.get(move, MOVES["slash"])
	# A cast the staff has no mana for is a weak, slow one (decided as it starts).
	cast_weak = str(info["shape"]) == "cast" and mana < _cast_cost(info)
	var speed := _speed()
	step_elapsed = 0.0
	hold_t = 0.0
	hold_done = false
	held_share = 0.0
	hit_time = float(info["windup"]) / speed
	step_hit_at = hit_time
	step_ready = not _chained
	_chained = false
	step_duration = float(info["time"]) / speed
	if current_step == steps.size() - 1 and steps.size() > 1:
		step_duration += FINISHER_RECOVERY / speed
	# (The new look's wind-up shown first, taken from after the hit, so a blow takes as long as before: version 117.)
	step_lead = _held_lead(info, speed, step_duration)
	step_elapsed = -step_lead
	step_duration -= step_lead
	queued = false
	anim_move = move
	anim_dir = aim_dir
	face_dir = anim_dir
	face_linger = FACE_LINGER
	swing_side = 1.0
	if info.get("mirror", false) or (info.get("alternate", false) and current_step % 2 == 1):
		swing_side = -1.0
	pose_from_angle = wrapf(pose_angle - anim_dir.angle(), -PI, PI)
	bow_from = [pose_angle, pose_hand]
	stepped = false
	settle = 0.0
	return_t = 0.0
	smear_t0 = -1.0
	# The swing travels up the sword: each slot lights for a moment, grip to tip.
	for i in weapon.get("line", []).size():
		sweep_flash[i] = game_time + float(i) * 0.04
	if info.has("dash"):
		lunge_dir = aim_dir
		lunge_timer = hit_time
		lunge_speed = float(info["dash"]) / maxf(hit_time, 0.01)


func _end_step() -> void:
	var steps := _steps()
	var was_last := current_step >= steps.size() - 1
	step_index = 0 if was_last else current_step + 1
	current_step = -1
	cast_weak = false
	# (A bow that has started to reload stops its chain there: version 107.)
	if (queued or (input.attack_held and not need_release)) and not _reloading_bow():
		queued = false
		_chained = true
		_start_step()
	else:
		queued = false
		combo_timer = COMBO_WINDOW
		# Ease the sword back to rest from wherever the swing left it.
		return_from = [pose_angle, pose_hand]
		return_t = 0.0 if looks_away else RETURN_TIME


const RETURN_TIME := 0.12


func _do_move(move: String) -> void:
	var info: Dictionary = MOVES.get(move, MOVES["slash"])
	if str(info["shape"]) == "shot":
		_loose(info)
		return
	if str(info["shape"]) == "cast":
		_cast(info)
		return
	var area := 1.0 + float(weapon.get("area", 0.0))
	# (Momentum: each step built up makes the swing hit harder.)
	var dmg: float = float(weapon.get("damage", 4.0)) * float(info["power"]) * _hold_power(info) * (1.0 + momentum_bonus())
	var knock: float = _knock_of(info) * (1.0 + 0.5 * held_share)
	var stun: float = float(info.get("stun", 0.12)) * ((1.0 + float(weapon.get("finisher_stun", 0.0))) if _on_finisher() else 1.0)
	var freeze: float = float(info.get("freeze", 0.05)) * _heft()
	var dir := anim_dir
	var hit_list: Array = []

	# One shape in front, tested once on the hit frame (like Core Keeper): reach is
	# the blade's length plus a little margin, so it matches the sword you hold.
	var reach := _move_reach(info)
	var shape := str(info["shape"])
	var swing := {"shape": shape, "dir": dir, "reach": reach,
		"half_arc": deg_to_rad(float(info.get("arc", 120.0)) * 0.5), "width": float(info.get("width", 16.0))}
	# Where it lands: an Aftershock rumbles there.
	last_impact = global_position + dir * reach * (IMPACT_AT if shape == "impact" else 0.7)
	var found := _swing_hits(info, dir, reach)
	finishing = current_step == _steps().size() - 1 and _steps().size() > 1
	for f in found:
		_hit_enemy(f[1], dmg * meters.blow(f[1]), f[2], knock, stun, freeze, swing)      # (a full Force on a boss)
		hit_list.append(f[1])
		_add_stagger(f[1], float(info["power"]))
	finishing = false
	var hits := hit_list.size()
	_add_momentum(hits)
	_momentum_split(hit_list, dmg, dir)
	unique_fx.landed(hit_list, dmg)      # (the Faultline Blade's rocks)
	meters.landed(hit_list)

	if _holding_art():
		pass      # (the new bodies' approved frames draw the hit's own dust and slash: the old burst came out a white blob)
	elif shape == "impact":
		# Where a hammer lands: the floor takes it, and the patch it hit shows.
		var patch := _impact_size(info)
		var burst := str(info.get("burst", ""))
		if Art.piece_texture(burst) != null:
			Art.play_piece(self, burst, global_position + dir * reach * IMPACT_AT + Vector2(0, 8), 0.0, patch / 44.0)
		else:
			Art.play_piece(self, str(info.get("burst_else", "slam_burst")), global_position + dir * reach * IMPACT_AT + Vector2(0, 8), 0.0, patch / 62.0)
	elif info.has("burst"):
		# Where a slam lands: the ground breaks at the end of the blade. Seen from
		# above, so it is never turned.
		Art.play_piece(self, str(info["burst"]), global_position + dir * reach * 0.72 + Vector2(0, 8), 0.0, reach / 137.0)

	var fx := Fx.new()
	fx.kind = shape
	if shape == "arc" or shape == "impact" or (shape in ["line", "circle"] and Art.piece_texture(_smear_piece(info)) != null):
		fx.kind = "none"  # the sword's own smear shows the swing (a spinning sweep's whirl, version 101)
	fx.dir = dir
	fx.radius = reach
	fx.arc = float(info.get("arc", 120.0))
	fx.width = float(info.get("width", 16.0)) * area
	fx.color = weapon.get("hit_color", Color.WHITE)
	fx.thick = info.get("big", false)
	_fx_root().add_child(fx)
	fx.global_position = global_position

	Sfx.play(self, "swing", -14.0, (0.55 if _is_hammer() else 1.0) / _heft())
	var finisher := current_step == _steps().size() - 1 and _steps().size() > 1
	Sounds.swung(self, finisher)
	if _is_hammer() and not finisher:
		# Every blow of a hammer is felt, not only the last.
		shake = maxf(shake, (5.0 if hits > 0 else 2.0) * _heft())
	var fired: Array = []   # the runes this swing set off
	if finisher:
		# A finisher that connects lands loud: you plant for a moment, the screen
		# shakes and it thumps. A miss is just a swing. Nothing else in the game stops.
		if hits > 0:
			shake = maxf(shake, maxf(10.0, float(info.get("shake", 0.0))) * _heft())
			# (Shorter on a fast blade, longer on a slow one, so the pause never
			# changes how one shape's damage a second compares with another's.)
			hit_pause = FINISHER_PAUSE / _speed()
			Sfx.play(self, "finisher", -4.0, 1.0 / _heft())
		else:
			# (A hammer's slam still lands on the floor.)
			shake = maxf(shake, 5.0 if shape == "impact" else 2.5)
			Sfx.play(self, "finisher", -12.0)
		fired.append_array(_trigger("finisher", hit_list))
		# The role trees' perks that hang on a finisher that lands (Challenge, Kindle).
		if roles != null and hits > 0:
			roles.finisher(self, hit_list)
	if hits > 0:
		Sfx.play(self, "thud" if _is_hammer() else "hit", -5.0 if _is_hammer() else -8.0, 1.0 / _heft())
		fired.append_array(_trigger("hit", hit_list))
		_hit_refund()
	# Ghostwield: the ghost sword copies this swing a moment later, from the other side.
	if ghost_left > 0.0:
		for n in ghost_count:
			ghost_swings.append({"at": game_time + GHOST_DELAY + n * GHOST_GAP, "move": move, "dir": dir,
				"side": -swing_side if n % 2 == 0 else swing_side, "finisher": finisher, "fired": fired})
	# A Spectre with you does the same, whatever you swing (see "The staff's runes").
	if spectre_left > 0.0:
		for n in spectre_count:
			spectre_swings.append({"at": game_time + SwingBuild.SPECTRE_DELAY + float(n) * SwingBuild.SPECTRE_GAP, "move": move, "dir": _spectre_turn(dir, n),
				"side": -swing_side if n % 2 == 0 else swing_side, "finisher": finisher, "fired": fired,
				"power": spectre_power, "dmg": dmg, "spectre": true})


const FINISHER_PAUSE := 0.07


# --- The bow --------------------------------------------------------------------
# A shot is a move like a swing: the draw is its wind-up, and where a swing would
# land the arrow leaves (scripts/arrow.gd). What the arrow hits comes back here.

## The arrow leaves the bow, towards the aim.
func _loose(info: Dictionary) -> void:
	var dir := aim_dir
	anim_dir = dir
	var finisher := current_step == _steps().size() - 1 and _steps().size() > 1
	# (A double shot, version 101: two arrows a little apart. Runes and perks go by the first one.)
	var n := maxi(int(info.get("arrows", 1)), 1)
	var made: Array = []
	for k in n:
		var a := Arrow.new()
		a.shooter = self
		a.stamp = weapon_stamp
		a.dir = dir.rotated((float(k) - float(n - 1) * 0.5) * SwingBuild.DOUBLE_SPREAD)
		a.speed = float(weapon.get("flight", SwingBuild.BOW_FLIGHT)) * float(info.get("flight", 1.0))
		a.left = float(weapon.get("range", SwingBuild.BOW_RANGE))
		a.damage = float(weapon.get("damage", 4.0)) * float(info["power"]) * _hold_power(info)
		a.knock = _knock_of(info) * (1.0 + 0.5 * held_share)
		a.stun = float(info.get("stun", 0.1))
		a.freeze = float(info.get("freeze", 0.03)) * _heft()
		a.heavy = info.get("big", false) or _heft() > 1.4
		a.finisher = finisher
		a.kind = str(weapon.get("arrows", "wooden_arrows"))
		a.crit = float(weapon.get("crit", 0.05)) + _gift("crit")
		a.crit_damage = float(weapon.get("crit_damage", 1.5))
		# The arrowhead (version 101): a bodkin goes through one enemy, a barbed head slows what it hits.
		a.pierce = int(weapon.get("pierce", 0))
		a.slow = float(weapon.get("slow", 0.0))
		a.slow_time = float(weapon.get("slow_time", 0.0))
		if k == 0:
			_fit_arrow(a, finisher)
		else:
			var first = made[0]
			a.pierce = first.pierce
			a.pierce_power = first.pierce_power
			a.half_width = first.half_width
			a.streak = first.streak
			a.damage = float(first.damage)
			a.quiet = true
		get_parent().add_child(a)
		a.global_position = global_position
		a.reset_physics_interpolation()
		made.append(a)
	# Split on Steady Aim (version 110): once it is full, each arrow splits into three weaker ones in a fan.
	if steady_rune.get("split", false) and steady >= float(steady_rune["cap"]) - 0.001:
		for b in made.duplicate():
			b.damage = float(b.damage) * SwingBuild.SPLIT_POWER
			for d: Vector2 in _split_dirs(b.dir).slice(1):
				var c := _copy_arrow(b, d)
				c.quiet = true
				c.finisher = false
				made.append(c)
	var a = made[0]
	bow_loosed = game_time
	_spend_arrow()
	var snap := _strip("bow_loose", global_position + pose_hand, dir.angle())
	if snap != null:
		snap.follow = self
		snap.follow_offset = pose_hand
	Sfx.play(self, "bow", -5.0 if a.heavy else -9.0, (0.8 if a.heavy else 1.0) / _heft())
	squash = Vector2(1.06, 0.95) if a.heavy else Vector2(1.03, 0.98)
	var fired: Array = []
	if finisher:
		shake = maxf(shake, 2.5)
		fired = _trigger("finisher", [])
	for each in made:
		_spectre_copies(each, fired)


## The quiver (version 107) ------------------------------------------------------------------------------------------
## How many arrows this bow has before a reload: QUIVER for a shortbow, more for a quick bow and fewer for a slow one
## (its shape's "quiver", 22 December 2026), so each spends the same share of a fight reloading.
func quiver_most() -> int:
	var most := maxi(roundi(float(QUIVER) * float(weapon.get("quiver", 1.0))), 1) if QUIVER > 0 else 0
	return most + spark_arrows * spark_each(most) if most > 0 else 0


# What Forge Sparks chosen at this world's forge do for this player (forge_sparks.gd sets them).
var spark_mana := 0.0       # more mana, as a share of a plain bar
var spark_arrows := 0       # how many times more arrows was chosen
var spark_arrow_share := 0.1     # what each is worth: this share of the bow's own quiver, one arrow at least


## How many arrows one such boost is for a quiver of `most` (0: not a bow in hand).
func spark_each(most := -1) -> int:
	if most < 0:
		if not _is_bow() or QUIVER <= 0:
			return 0
		most = maxi(roundi(float(QUIVER) * float(weapon.get("quiver", 1.0))), 1)
	return maxi(roundi(float(most) * spark_arrow_share), 1)


var quiver_of := 0          # ... out of this many (another bow's quiver holds another number: the same share is left)
var quiver := -1            # shots left (-1: full, worked out from QUIVER when first asked)
var reload_t := 0.0         # seconds of the reload still to go (0: not reloading)
var reload_queued := false  # the reload button pressed mid-shot: it starts when the shot ends


## Shots left in the quiver.
func quiver_left() -> int:
	var most := quiver_most()
	if _is_bow() and quiver_of != most:
		if quiver > 0 and quiver_of > 0:
			quiver = maxi(roundi(float(quiver) * float(most) / float(quiver_of)), 1)
		quiver_of = most
	if quiver < 0 or quiver > most:
		quiver = maxi(most, 0)
	return quiver


## Is a reload going on (the bow in the hand or not: it carries on while you hold something else)?
func reloading() -> bool:
	return reload_t > 0.0


func _reloading_bow() -> bool:
	return _is_bow() and reload_t > 0.0 and quiver_most() > 0


## A plain shot takes one from the quiver; the last one starts the reload.
func _spend_arrow() -> void:
	if quiver_most() <= 0:
		return
	quiver = maxi(quiver_left() - 1, 0)
	if quiver == 0 and reload_t <= 0.0:
		_start_reload()


## How long a reload takes: RELOAD_TIME, less with a part that reloads faster (a found string "of the Quiver", version 121).
func reload_time() -> float:
	return maxf(float(RELOAD_TIME) / (1.0 + float(weapon.get("reload", 0.0)) + _gift("reload")), 0.01)


## How much mana a full bar is: SwingBuild.MANA, more with a part that deepens it (a found cap "of Depth", version 121).
func mana_cap() -> float:
	return SwingBuild.MANA * (1.0 + float(weapon.get("max_mana", 0.0)) + spark_mana)


## An epic grip's seat quirk (version 121): the rune it is on is QUIRK stronger while you stand still ("anchor"), while
## you move ("restless") or while you are below half health ("grit"). The rune's power in `weapon` is kept at what it
## is worth right now, so everything that reads it gets it.
const QUIRK_STILL := 6.0      # slower than this (world units a second) is standing still

func _update_quirk() -> void:
	for e in weapon.get("effects", []):
		var q := str(e.get("quirk", ""))
		if q == "" or q == "quickened":
			continue
		if not e.has("power_base"):
			e["power_base"] = float(e["power"])
		var on := false
		match q:
			"anchor": on = velocity.length() < QUIRK_STILL
			"restless": on = velocity.length() >= QUIRK_STILL
			"grit": on = hp < max_hp * 0.5
		e["power"] = float(e["power_base"]) * ((1.0 + SwingBuild.QUIRK) if on else 1.0)


func _start_reload() -> void:
	reload_t = reload_time()
	reload_queued = false
	Sfx.play(self, "click", -10.0, 0.7)


## Each tick: the reload runs down and fills the quiver; the reload button (G, or Y on a controller when there is
## nothing there to use) starts one early, when the shot being made has gone.
func _update_quiver(delta: float) -> void:
	if reload_t > 0.0:
		reload_t -= delta
		if reload_t <= 0.0:
			reload_t = 0.0
			quiver = maxi(quiver_most(), 0)
			Sfx.play(self, "click", -8.0, 1.25)
	if quiver_most() <= 0 or not _is_bow() or stowed or is_down:
		reload_queued = false
		return
	# (On a controller Y also uses what you stand at: then it is that, not a reload.)
	if input.reload_pressed and not (interact_ready and input.using_pad) and reload_t <= 0.0 and quiver_left() < quiver_most():
		reload_queued = true
	if reload_queued and current_step < 0 and reload_t <= 0.0:
		_start_reload()


## One of your arrows hit an enemy (called by the arrow, on the tick it lands).
func arrow_hit(a, e) -> void:
	if a.bolt != "":
		_bolt_hit(a, e)
		return
	if a.split == "pierce" and a.through == 0 and int(a.pierce) > 0 and a.stamp == weapon_stamp:
		_split_pierce(a)
	var dmg: float = a.damage
	# Pierce: what is behind the first enemy may take less.
	if a.through > 0:
		dmg *= float(a.pierce_power)
	if a.rune != "":
		_rune_arrow_hit(a, e, dmg)
		return
	# (copied: a Spectre's copy of an arrow. It hits in the ghost's colour and sets
	# your passive runes off at its share, but it is no arrow of yours: no time off
	# a recharge for it, and nothing for Steady Aim.)
	var copied: bool = float(a.copy) > 0.0
	_hit_enemy(e, dmg, a.dir, a.knock, a.stun, a.freeze, {}, copied, a)
	if float(a.slow) > 0.0 and is_instance_valid(e) and e.has_method("apply_slow"):
		e.apply_slow(float(a.slow), float(a.slow_time))     # (barbed arrows, version 101)
	Sfx.play(self, "hit", -6.0 if a.heavy else -9.0, 1.0 if a.heavy else 1.25)
	if a.quiet:
		return      # (a double shot's second arrow: runes and perks go by the first)
	# A bow's finisher is its last, heavy shot: the role trees' perks hang on it where it lands.
	if a.finisher and not copied and roles != null:
		roles.finisher(self, [e], a)
	if a.heavy and not copied:
		shake = maxf(shake, float(MOVES["heavy_shot"].get("shake", 6.0)))
	# Runes belong to the bow that loosed it: an arrow still in the air when you
	# changed weapon is only an arrow.
	if a.stamp != weapon_stamp:
		return
	if a.through == 0 and not copied:
		# Once for each arrow, however many enemies it goes on through.
		if a.pierce > 0 and a.streak == "pierce_trail":
			_word_up("PIERCE!", SwingBuild.FITTINGS["pierce"]["color"])
		_hit_refund()
		if steady_rune.get("per_hit", false):
			_add_steady(SwingBuild.STEADY_HIT)
	_trigger("hit", [e], _copy_ghost(a))
	_ricochet(a, e, dmg)


## One of your arrows stopped in a wall or on the floor without hitting anyone.
func arrow_spent(a) -> void:
	if a.bolt != "":
		_bolt_spent(a)
	elif a.boulder > 0.0:
		unique_fx.burst(a, a.global_position, {})


# --- The staff --------------------------------------------------------------------
# A cast is a move like a bow's shot: the gathering is its wind-up, and where a
# swing would land a bolt leaves the crystal (scripts/arrow.gd flies it, as it
# flies arrows). Mana (Darren, 21 November): the basic casts cost none; the
# staff's runes do (see ability_mana and _spend_passive), and it comes back
# slowly. (A cast can still be given a cost in the lab: with too little mana
# for it, it is a weak, slow one that costs nothing.)

const IMPACT_AT := 0.6           # a hammer's head comes down this far along its reach
var unique_fx := UniqueFx.new()  # what the Highlands' unique weapon parts do (weapon/unique_fx.gd)
var meters := Meters.new()       # the sword's Focus and the hammer's Force (weapon/meters.gd)
var mana := SwingBuild.MANA
var mana_rest := 0.0             # seconds since the last cast
var mana_denied := -9.0          # game_time a cast last found too little mana (the HUD blinks)
var cast_weak := false           # the cast being made is a weak one


func _update_mana(delta: float) -> void:
	mana_rest += delta
	var rate := SwingBuild.MANA_REGEN + (SwingBuild.MANA_REST_REGEN if mana_rest >= SwingBuild.MANA_REST else 0.0)
	rate *= 1.0 + float(weapon.get("mana_regen", 0.0)) + _gift("mana_regen")      # (the Goathorn Shaft, version 105)
	# (None comes back while a Lance is burning it.)
	if _beaming():
		rate = 0.0
	mana = minf(mana + rate * delta, mana_cap())
	# (Saved Up on Overflow counts how long it has stayed full.)
	var was_ready := overflow_charged()
	overflow_charge = overflow_charge + delta if mana_full() else 0.0
	if overflow_charged() and not was_ready and _is_staff():
		Sfx.play(self, "click", -6.0, 1.6)


func _cast_cost(info: Dictionary) -> float:
	return float(SwingBuild.CAST_MANA.get(str(info.get("bolt", "")), 0.0))


## One of the staff's passive runes is about to go off: it costs a little mana,
## and without it the rune doesn't happen (the mana bar blinks). Any other
## weapon's runes cost nothing.
func _spend_passive() -> bool:
	if not _is_staff():
		return true
	var cost := SwingBuild.PASSIVE_MANA * float(weapon.get("rune_mana", 1.0))     # (a ring crystal's runes cost less)
	if mana < cost - 0.0001:
		mana_denied = game_time
		return false
	mana = maxf(mana - cost, 0.0)
	mana_rest = 0.0
	return true


## The cast leaves the staff, towards the aim.
func _cast(info: Dictionary) -> void:
	var dir := aim_dir
	anim_dir = dir
	var finisher := current_step == _steps().size() - 1 and _steps().size() > 1
	var weak := cast_weak
	# Overflow: a cast made on full mana (before it is paid for) is a bigger one.
	var over := _overflow_cast(mana_full())
	if weak:
		mana_denied = game_time
	elif _cast_cost(info) > 0.0:
		mana = maxf(mana - _cast_cost(info), 0.0)
		mana_rest = 0.0
	var power := float(info["power"]) * (SwingBuild.MANA_WEAK if weak else 1.0) * float(over["damage"])
	var kind := "spark" if weak else str(info["bolt"])
	var made: Array = []
	if kind == "spray":
		# Three sparks in a fan. The middle one is the cast as far as runes go.
		for i in 3:
			var spark := _bolt("spark", dir.rotated(float(i - 1) * SwingBuild.SPRAY_SPREAD), power * SwingBuild.SPRAY_DAMAGE, info, finisher, over)
			spark.quiet = i != 1
			made.append(spark)
	else:
		made.append(_bolt(kind, dir, power, info, finisher, over))
	# Twice on Overflow: this one is cast again (see _run_overflow_echoes).
	for n in int(over.get("again", 0)):
		for b in made:
			overflow_echoes.append({"at": game_time + SwingBuild.OVERFLOW_ECHO * float(n + 1), "kind": b.bolt, "dir": b.dir, "power": power * (SwingBuild.SPRAY_DAMAGE if kind == "spray" else 1.0),
				"info": info, "over": over, "stamp": weapon_stamp})
	if over.get("split", false):
		# Split on Overflow (version 110): the big bolt splits into three weaker ones in a spread.
		for b in made.duplicate():
			b.damage = float(b.damage) * SwingBuild.SPLIT_POWER
			for d: Vector2 in _split_dirs(b.dir).slice(1):
				var c := _copy_arrow(b, d)
				c.quiet = true
				c.finisher = false
				made.append(c)
	var heavy: bool = info.get("big", false) and not weak
	var flash := _strip("cast_flash", _crystal_world(), dir.angle(), 1.4 if heavy else 1.0)
	if flash != null:
		flash.modulate = weapon.get("hit_color", Color.WHITE)
	Sfx.play(self, "cast", -7.0 if heavy else -11.0, (0.75 if heavy else 1.0) * (1.3 if weak else 1.0) / _heft())
	squash = Vector2(1.05, 0.96) if heavy else Vector2(1.02, 0.99)
	var fired: Array = []
	if finisher:
		shake = maxf(shake, 2.5)
		fired = _trigger("finisher", [])
	for b in made:
		_spectre_copies(b, fired)


## One bolt on its way. kind: "bolt", "burst" (it bursts where it lands), "spark"
## (small and weak) or "orb" (slow, and it bursts wide).
## over: what Overflow does to it (see _overflow_cast).
func _bolt(kind: String, dir: Vector2, power: float, info: Dictionary, finisher: bool, over: Dictionary = {}) -> Node2D:
	var size := float(weapon.get("size", 1.0)) * float(over.get("size", 1.0))
	var a := Arrow.new()
	a.shooter = self
	a.stamp = weapon_stamp
	a.dir = dir
	a.bolt = kind
	a.speed = float(weapon.get("flight", SwingBuild.STAFF_FLIGHT)) * (SwingBuild.ORB_FLIGHT if kind == "orb" else 1.0)
	a.left = float(weapon.get("range", SwingBuild.STAFF_RANGE))
	a.damage = float(weapon.get("damage", 4.0)) * power
	a.knock = _knock_of(info)
	a.stun = float(info.get("stun", 0.1))
	a.freeze = float(info.get("freeze", 0.03))
	a.heavy = kind == "burst" or kind == "orb"
	a.finisher = finisher
	a.crit = float(weapon.get("crit", 0.05)) + _gift("crit")
	a.crit_damage = float(weapon.get("crit_damage", 1.5))
	a.color = weapon.get("hit_color", Color.WHITE)
	a.half_width = SwingBuild.BOLT_WIDTH * size * (0.6 if kind == "spark" else (1.5 if a.heavy else 1.0))
	if kind == "burst":
		a.splash = SwingBuild.BURST_RADIUS * size
	elif kind == "orb":
		a.splash = SwingBuild.ORB_RADIUS * size
	elif kind == "bolt":
		# A plain bolt hurts whatever stands right against the enemy it hits: a
		# very small area (Darren, 21 November), where an arrow hits one enemy.
		a.splash = SwingBuild.BOLT_SPLASH * size
	# (Overflow with Wider, or its blast: it bursts where it lands, at least this wide.)
	a.splash = maxf(a.splash, float(over.get("splash", 0.0)))
	a.small = kind == "bolt" and a.splash <= SwingBuild.BOLT_SPLASH * size + 0.01
	if kind == "bolt" or kind == "spark":
		a.pierce = int(weapon.get("pierce", 0))     # (a spike crystal's bolt goes on through one enemy, version 101)
	a.big = size                                  # (drawn as big as it hits)
	if over.get("glow", false):
		a.halo = "overflow_glow"
	get_parent().add_child(a)
	a.global_position = global_position
	a.reset_physics_interpolation()
	return a


## One of your bolts hit an enemy.
func _bolt_hit(a, e) -> void:
	var at: Vector2 = e.global_position
	var copied: bool = float(a.copy) > 0.0   # a Spectre's copy of a bolt (see arrow_hit)
	_hit_enemy(e, a.damage, a.dir, a.knock, a.stun, a.freeze, {}, copied, a)
	Sfx.play(self, "hit", -6.0 if a.heavy else -10.0, 1.1 if a.heavy else 1.4)
	var hits: Array = [e]
	if a.splash > 0.0:
		hits.append_array(_bolt_burst(a, at, {e.get_instance_id(): true}))
	# A staff's finisher is the last cast of its chain: the role trees' perks hang on it where it lands.
	if a.finisher and not copied and a.rune == "" and not a.quiet and roles != null:
		roles.finisher(self, hits, a)
	# Runes belong to the staff that cast it, and a spray counts once.
	if a.stamp != weapon_stamp or a.rune != "" or a.quiet:
		return
	if not copied:
		_hit_refund()
		_overflow_refund()
	_trigger("hit", hits, _copy_ghost(a))
	_chain_bolt(a, at, hits)


## One of your bolts stopped in a wall or at the end of its reach.
func _bolt_spent(a) -> void:
	if a.splash > 0.0:
		var hits := _bolt_burst(a, a.global_position, {})
		if not hits.is_empty() and a.stamp == weapon_stamp and a.rune == "" and not a.quiet:
			var first: Vector2 = hits[0].global_position
			if a.finisher and float(a.copy) <= 0.0 and roles != null:
				roles.finisher(self, hits, a)
			if float(a.copy) <= 0.0:
				_hit_refund()
				_overflow_refund()
			_trigger("hit", hits, _copy_ghost(a))
			_chain_bolt(a, first, hits)
		return
	var fizz := _strip("bolt_hit", a.global_position + Arrow.HEIGHT, a.dir.angle(), 0.7)
	if fizz != null:
		fizz.modulate = a.color


## A burst (or an orb) goes off at `at`: everything within its reach is hit,
## except `skip` (the enemy it landed on, which the bolt itself has hit). Returns
## the enemies it caught.
func _bolt_burst(a, at: Vector2, skip: Dictionary) -> Array:
	var caught: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.immune or skip.has(e.get_instance_id()):
			continue
		var rel: Vector2 = e.global_position - at
		if rel.length() > float(a.splash) + float(e.radius):
			continue
		_hit_enemy(e, a.damage, rel.normalized() if rel.length() > 1.0 else a.dir, a.knock, a.stun, a.freeze, {}, float(a.copy) > 0.0, a)
		caught.append(e)
	if a.small:
		# A plain bolt's small splash: a pop the size of it, and nothing louder.
		var fizz := _strip("bolt_hit", at + Arrow.HEIGHT * 0.5, a.dir.angle(), maxf(float(a.splash) / 20.0, 0.7))
		if fizz != null:
			fizz.modulate = a.color
		return caught
	var orb: bool = a.bolt == "orb"
	var name := "orb_hit" if orb else "burst_hit"
	# (The pictures are drawn for a burst of 28 art pixels and an orb's of 44.)
	var pop := _strip(name, at + Arrow.HEIGHT * 0.5, 0.0, float(a.splash) / (88.0 if orb else 56.0))
	if pop != null:
		pop.modulate = a.color
	shake = maxf(shake, 7.0 if orb else 5.0)
	Sfx.play(self, "finisher", -9.0, 1.5 if orb else 1.9)
	return caught


## Where the staff's crystal is, in the world: bolts and the cast's flash start there.
func _crystal_world() -> Vector2:
	var h := _held()
	if not h.is_empty() and not (h["tip"] as Dictionary).is_empty():
		# The new look's staff (version 117): its tip on the thrust, as the approved frames draw it; the forged staff's
		# own crystal when its parts are drawn in the hand (version 121).
		var d := HeldArt.dir_name(facing)
		var tip: Vector2 = h["tip"][d]
		if not (h["hand"] as Dictionary).is_empty():
			var row := int(HeldArt.DIRS.get(facing, 0))
			tip = HandArt.point(h["hand"], row, int(h["hit"]))
			var step := _stride_step(h, row, int(h["hit"]))
			if step >= 0:           # (cast on the move: the staff rides the walking hips)
				tip += HandArt.stride_shift(h["hand"], row, int(h["hit"]), step)
		var rel: Vector2 = tip - (h["feet"][d] as Vector2)
		if body_left:
			rel.x = -rel.x
		return global_position + FEET * SIZE + rel * Art.NEW_PX
	var pose := _sword_pose()
	var blade: String = weapon.get("blade", "wooden_apprentice")
	var grip: String = weapon.get("grip", "wooden_shaft")
	var look := _head_look()
	var hs: String = look[0]
	var c := SwordArt.crystal_at(blade, hs)
	if look[1]:
		c.x = SwordArt.blade_size(blade, hs).x - c.x   # (a three-quarter view mirrored for the left)
	var seat := Vector2(SwordArt.blade_x(blade, hs), 0) + c - SwordArt.pivot(blade, grip, hs)
	return global_position + (pose[1] as Vector2) + (seat * SwordArt.hand_px(SIZE)).rotated(float(pose[0]) + PI * 0.5)


# --- The bow's runes ----------------------------------------------------------------
# Pierce, Ricochet and Steady Aim are passive; Volley, Snipe and Arrow Rain go on
# the ability buttons. An arrow that a rune looses (a Volley's, a Snipe's, a
# Ricochet's jump) is a real arrow in the rune's colour. It never crits and sets
# no other rune off, like the strike at the end of the sword's Leap.

var steady := 0.0             # Steady Aim: the attack speed built up so far (0.3 is +30%)
var steady_rune := {}         # what the bow's Steady Aim runes come to ({} with none): see _steady_rune
var steady_full := false      # it is at its most (said once, when it gets there)
var steady_arrows := 0        # Saved Up on Steady Aim: arrows loosed at full speed
var dodge_arrow := false      # the next arrow is the first one after a dodge (Pierce with On Dodge)
## A BOW RUNE IS DRAWN AND SHOT (22 December 2026, Darren: "no shoot animation on some bow skills"): Volley and Arrow
## Rain used to leave the bow the moment their button went down while the body just stood there. Now the press draws
## the bow (the approved shot's own frames) for RUNE_DRAW seconds and the arrows leave on its hit frame, wherever you
## aim then. As with Snipe, a dodge drops the shot and it isn't used up. {b: the button, t: how long it has been drawn}.
static var RUNE_DRAW := 0.26
var rune_shot := {}
## And whatever a rune looses (a Snipe let go, an arrow of a dodge's, the two above) shows the shot's own follow-through
## for RUNE_AFTER seconds, unless a blow of your own takes over.
const RUNE_AFTER := 0.34
## With a bow the first RUNE_RELEASE of it is the release: he still aims, the arrow gone and the string straight. Then
## the approved frames after the shot, each until its time here (the first of them is the bow coming down).
const RUNE_RELEASE := 0.1
const RUNE_COMES_DOWN := [0.24, 0.28, 0.31, 0.34]
const RUNE_SHOWS := ["quake", "nova", "spectre"]      # a hammer's and a staff's runes that show their blow's end as they go off
var _blow_shown := ""       # the drawn blow of the last step (BLOW_ART), kept while it eases back to standing
var rune_loosed := -9.0


## A bow being drawn for a rune: Snipe's long draw, or the short one of a Volley or an Arrow Rain.
func _drawing_rune() -> bool:
	return snipe_button >= 0 or not rune_shot.is_empty()


var snipe_button := -1        # the button whose Snipe is being drawn (-1: none)
var snipe_t := 0.0            # how long it has been held
var snipe_perfect := false    # the last one was let go in the sweet spot
var rains: Array = []         # Arrow Rain's showers that are falling: [{at, ticks, next, scale, dmg, col, pin}]
const SNIPE_RING := Vector2(0, -8)   # where Snipe's closing ring is drawn, from the player's centre


## Saved Up: true on every third time rune `i` would fire (always, without it).
func _counts(i: int) -> bool:
	var every := int(weapon["effects"][i].get("every", 1))
	if every <= 1:
		return true
	rune_counts[i] = int(rune_counts.get(i, 0)) + 1
	return int(rune_counts[i]) % every == 0


## How long after one firing of a rune its Twice comes.
func _repeat_gap(id: String, why: String) -> float:
	match id:
		"leap":
			return LEAP_TIME + 0.12 if why == "" else REPEAT_GAP   # one leap has to land before the next sets off
		"arrow_rain":
			# The second shower comes as the first one ends.
			return SwingBuild.RAIN_DODGE_TIME if why == "dodge" else float(SwingBuild.FITTINGS[id]["time"])
		"aftershock":
			return SwingBuild.AFTERSHOCK_GAP
		"quake":
			return SwingBuild.QUAKE_GAP
		"nova":
			return SwingBuild.NOVA_GAP
	return REPEAT_GAP


## Runes whose Twice is one bigger firing, not two firings: Weak Point (two marks),
## Ricochet (two jumps), Bulwark (its burst stuns twice as long), Chain (twice as
## many jumps), Spectre (two copies of each attack).
static func _fires_once(id: String) -> bool:
	return id in ["weak_point", "ricochet", "bulwark", "chain", "spectre"]


## Pierce and Steady Aim's burst change an arrow of the chain as it leaves the bow.
## Pierce is on the finisher's arrow (Every Hit: on every arrow; On Dodge: also on
## the first arrow after a dodge).
func _fit_arrow(a, finisher: bool) -> void:
	var after_dodge := dodge_arrow
	dodge_arrow = false
	var effects: Array = weapon.get("effects", [])
	for i in effects.size():
		var e: Dictionary = effects[i]
		if e["id"] != "pierce":
			continue
		var on: bool = e["trigger"] == "hit" or (finisher and e["trigger"] == "finisher") or (after_dodge and "dodge" in e.get("also", []))
		if not on or not _counts(i):
			continue
		a.pierce = mini(int(a.pierce) + SwingBuild.pierce_count(e), SwingBuild.PIERCE_MAX)
		a.pierce_power = minf(float(e.get("power", 1.0)), 1.0)
		a.half_width = maxf(float(a.half_width), Arrow.HALF_WIDTH + SwingBuild.PIERCE_WIDTH * (float(e["size"]) - 1.0))
		a.streak = "pierce_trail"
		if e.get("split", false):
			a.split = "pierce"     # (Split, version 110: three that fan out after the first enemy)
		_flash_effect(i)
	# Saved Up on Steady Aim: once it is full, every third arrow is three times as heavy.
	if steady_rune.get("burst", false) and steady >= float(steady_rune["cap"]) - 0.001:
		steady_arrows += 1
		if steady_arrows % SwingBuild.SAVED_UP_EVERY == 0:
			a.damage = float(a.damage) * SwingBuild.SAVED_UP_POWER
			a.knock = float(a.knock) * 1.3
			a.heavy = true
			for i in steady_rune["effects"]:
				_flash_effect(i)
			_word_up("STEADY AIM x3!", SwingBuild.FITTINGS["steady_aim"]["color"])


## One of a rune's own arrows hit an enemy.
func _rune_arrow_hit(a, e, dmg: float) -> void:
	var at: Vector2 = e.global_position - a.dir * float(e.radius) * 0.4 + Arrow.HEIGHT * 0.5
	if a.rune == "snipe":
		# The farther it flew, the harder it lands.
		dmg *= lerpf(SwingBuild.SNIPE_NEAR, SwingBuild.SNIPE_FAR, clampf(float(a.hit_flown) / SwingBuild.SNIPE_DISTANCE, 0.0, 1.0))
	_dealt()
	# A Snipe goes through a shield (version 75; Darren: "hit through the brutes shield for half damage"): half of it
	# lands, with a spark off the metal and a clang, neither the full hit's burst nor a block's dull knock.
	if a.rune == "snipe" and e.has_method("pierced") and e.blocks(a.dir) and float(e.get("warded")) <= 0.0:
		e.pierced(dmg * SwingBuild.SNIPE_SHIELD, a.dir, a.knock * 0.5, a.color)
		Art.play_piece(self, "hit_spark", at, a.dir.angle(), 1.4)
		shake = maxf(shake, 5.0)
		return
	e.take_hit(dmg, a.dir, a.knock, false, a.color, a.stun, a.freeze)
	if a.rune == "snipe":
		_strip("snipe_hit", at, a.dir.angle())
		shake = maxf(shake, 9.0)
		Sfx.play(self, "finisher", -5.0, 1.3)
	else:
		if _strip("arrow_hit", at, a.dir.angle()) == null:
			Art.play_piece(self, "hit_spark", at, a.dir.angle())
		Sfx.play(self, "hit", -10.0, 1.35)
	if a.rune == "ricochet" and int(a.bounce.get("jumps", 0)) > 0:
		_bounce(e.global_position, a.struck, float(a.damage), int(a.bounce["jumps"]), float(a.bounce["range"]), a.bounce.get("splinter", false), a.color, str(a.kind))
	if a.rune == "volley" and a.stamp == weapon_stamp:
		if a.split == "volley":
			_split_volley(a, e)
	if a.boulder > 0.0:
		unique_fx.burst(a, e.global_position, {e.get_instance_id(): true})      # (the Cliffstone Limbs)


## Ricochet: an arrow of the chain that hit `e` jumps on to the nearest other enemy.
func _ricochet(a, e, dmg: float) -> void:
	var effects: Array = weapon.get("effects", [])
	var fired: Array = []
	var jumps := 0
	var share := 0.0
	var reach := 0.0
	var splinter := false
	var split := false
	for i in effects.size():
		var f: Dictionary = effects[i]
		if f["id"] != "ricochet" or not _counts(i):
			continue
		fired.append(i)
		jumps += int(f["count"])
		share = maxf(share, SwingBuild.RICOCHET_DAMAGE * float(f.get("power", 1.0)))
		reach = maxf(reach, SwingBuild.RICOCHET_RANGE * float(f["size"]))
		splinter = splinter or f.get("splinter", false)
		split = split or f.get("split", false)
	if fired.is_empty():
		return
	var col: Color = SwingBuild.FITTINGS["ricochet"]["color"]
	# (Split, version 110: the bounce splits into three weaker ones, at three enemies.)
	if _bounce(e.global_position, a.struck, dmg * share * (SwingBuild.SPLIT_POWER if split else 1.0), mini(jumps, SwingBuild.MAX_COUNT), reach, splinter, col,
			str(a.kind), SwingBuild.SPLIT_WAYS if split else 0) > 0:
		for i in fired:
			_flash_effect(i)
		_word_up("RICOCHET!", col)


## Sends a Ricochet arrow from `from` to the nearest enemy that isn't in `struck`
## (two of them, to the two nearest, when it splits). Returns how many went.
func _bounce(from: Vector2, struck: Dictionary, dmg: float, jumps: int, reach: float, splinter: bool, col: Color, kind: String, ways := 0) -> int:
	var taken := struck.duplicate()
	var made := 0
	for k in (ways if ways > 0 else (2 if splinter else 1)):
		var best = null
		var best_d := reach
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or e.dead or e.immune or taken.has(e.get_instance_id()):
				continue
			var d: float = e.global_position.distance_to(from) - float(e.radius)
			if d < best_d:
				best_d = d
				best = e
		if best == null:
			break
		taken[best.get_instance_id()] = true
		var to: Vector2 = best.global_position - from
		var b := _rune_arrow("ricochet", to.normalized() if to.length() > 0.5 else aim_dir, dmg, col)
		b.global_position = from
		b.reset_physics_interpolation()
		b.kind = kind
		b.left = to.length() + 24.0
		b.knock = 90.0
		b.stun = 0.08
		b.freeze = 0.02
		b.struck = struck.duplicate()
		b.flown = Arrow.HIDE_FIRST   # it is drawn from where it turns
		b.bounce = {"jumps": jumps - 1, "range": reach, "splinter": splinter}
		made += 1
	if made > 0:
		_strip("ricochet_spark", from + Arrow.HEIGHT * 0.5)
		Sfx.play(self, "click", -9.0, 1.5)
	return made


## An arrow loosed by a rune, from the bow in the hand.
func _rune_arrow(rune: String, dir: Vector2, dmg: float, col: Color) -> Node2D:
	var a := Arrow.new()
	a.shooter = self
	a.stamp = weapon_stamp
	a.rune = rune
	a.color = col
	a.dir = dir
	a.speed = float(weapon.get("flight", SwingBuild.BOW_FLIGHT))
	a.left = float(weapon.get("range", SwingBuild.BOW_RANGE))
	a.damage = dmg
	a.knock = 180.0
	a.stun = 0.12
	a.freeze = 0.04
	a.kind = str(weapon.get("arrows", "wooden_arrows"))
	get_parent().add_child(a)
	a.global_position = global_position
	a.reset_physics_interpolation()
	return a


## What the bow's Steady Aim runes come to: how fast it builds, how far, and
## what the bands add. Empty when the bow has none.
func _steady_rune() -> Dictionary:
	var out := {}
	var effects: Array = weapon.get("effects", [])
	for i in effects.size():
		var e: Dictionary = effects[i]
		if e["id"] != "steady_aim":
			continue
		if out.is_empty():
			out = {"rate": 0.0, "cap": 0.0, "per_hit": false, "burst": false, "keep": false, "split": false, "effects": []}
		out["rate"] = float(out["rate"]) + SwingBuild.steady_rate(e)
		out["cap"] = maxf(float(out["cap"]), SwingBuild.steady_cap(e))
		out["per_hit"] = out["per_hit"] or e.get("per_hit", false)
		out["burst"] = out["burst"] or int(e.get("every", 1)) > 1
		out["keep"] = out["keep"] or "dodge" in e.get("also", [])
		out["split"] = out["split"] or e.get("split", false)
		out["effects"].append(i)
	return out


func _drop_steady() -> void:
	steady = 0.0
	steady_full = false
	steady_arrows = 0


## Steady Aim: stand still while you shoot and the bow gets faster and faster.
## Walking empties it at once. So does a dodge, unless the rune has On Dodge.
func _update_steady(delta: float, move: Vector2) -> void:
	if steady_rune.is_empty():
		return
	var keep: bool = steady_rune["keep"]
	var dodging := dodge_timer > 0.0 or game_time - dodge_started < DODGE_TIME + 0.12
	if (dodging and not keep) or (move.length() > 0.2 and not (dodging and keep)):
		_drop_steady()
		return
	# It only builds while you are shooting (drawing a Snipe counts).
	if current_step >= 0 or _drawing_rune():
		_add_steady(float(steady_rune["rate"]) * delta)


## More Steady Aim. Each fifth of the way lights a step of the ring at your feet.
func _add_steady(more: float) -> void:
	if steady_rune.is_empty():
		return
	var cap := float(steady_rune["cap"])
	var before := steady_step()
	steady = minf(steady + more, cap)
	if steady_step() > before:
		for i in steady_rune["effects"]:
			_flash_effect(i)
		Sfx.play(self, "click", -15.0, 1.0 + 0.12 * float(steady_step()))
	if steady >= cap - 0.0001 and not steady_full:
		steady_full = true
		_word_up("STEADY AIM +%d%%!" % roundi(cap * 100.0), SwingBuild.FITTINGS["steady_aim"]["color"])


## How many of the ring's five steps are lit.
func steady_step() -> int:
	if steady_rune.is_empty():
		return 0
	return clampi(int(steady / maxf(float(steady_rune["cap"]), 0.01) * 5.0 + 0.001), 0, 5)


## Volley: a fan of arrows from the bow. Up close all of them hit one enemy.
func _volley(size: float, power: float, col: Color, split := false) -> void:
	var n := SwingBuild.volley_arrows(size)
	var dmg := _rune_worth("volley") * SwingBuild.VOLLEY_DAMAGE * power
	for k in n:
		var a := _rune_arrow("volley", aim_dir.rotated((float(k) - float(n - 1) * 0.5) * SwingBuild.VOLLEY_SPREAD), dmg, col)
		a.knock = 200.0
		a.stun = 0.15
		if unique_fx.has("cliffstone_limbs"):
			unique_fx.boulder(a)
		if split:
			a.split = "volley"     # (Split, version 110: each splits into three weaker ones when it hits)
	_loosed_by_rune(aim_dir)
	var fan := _strip("volley_fan", global_position + pose_hand, aim_dir.angle(), 1.0 + 0.25 * float(n - 3) * 0.5)
	if fan != null:
		fan.follow = self
		fan.follow_offset = pose_hand
	Sfx.play(self, "bow", -3.0, 0.85)
	shake = maxf(shake, 4.0)
	squash = Vector2(1.07, 0.94)


## Snipe: one heavy arrow that flies fast and far, and lands harder the farther
## it flew (see _rune_arrow_hit).
func _snipe_shot(power: float, col: Color, dir := Vector2.ZERO, fast := 1.0) -> void:
	var d := aim_dir if dir == Vector2.ZERO else dir      # (Split's later shots keep the first one's line, version 110)
	var a := _rune_arrow("snipe", d, _rune_worth("snipe") * power, col)
	a.speed = float(a.speed) * 1.6 * fast
	a.left = float(a.left) * SwingBuild.SNIPE_RANGE
	a.knock = 380.0
	a.stun = 0.35
	a.freeze = 0.09
	a.heavy = true
	a.streak = "snipe_trail"
	_loosed_by_rune(d)
	var snap := _strip("bow_loose", global_position + pose_hand, d.angle(), 1.4)
	if snap != null:
		snap.follow = self
		snap.follow_offset = pose_hand
	Sfx.play(self, "bow", -2.0, 0.6)
	shake = maxf(shake, 5.0)
	squash = Vector2(1.1, 0.92)


## A rune's arrow just left the bow: the string snaps and the body looks that way.
func _loosed_by_rune(dir: Vector2) -> void:
	bow_loosed = game_time
	if current_step < 0:
		rune_loosed = game_time
		face_dir = dir
		face_linger = FACE_LINGER
		return_from = [dir.angle(), _bow_aim_hand(dir)]
		return_t = RETURN_TIME


## The button's Snipe is let go: how long it was drawn says how good it is.
func _loose_snipe() -> void:
	var b := snipe_button
	var held := snipe_t
	snipe_button = -1
	var list := _abilities()
	if b < 0 or b >= list.size():
		return
	var a: Dictionary = list[b]
	ability_charge[b] = 0.0
	ability_used[b] = game_time
	# Wider gives a longer sweet spot.
	var sweet := 0.0
	for i in a["effects"]:
		sweet = maxf(sweet, SwingBuild.SNIPE_SWEET * float(weapon["effects"][i]["size"]))
	var quality := 1.0
	if held < SwingBuild.SNIPE_CHARGE:
		quality = SwingBuild.SNIPE_EARLY
	elif held <= SwingBuild.SNIPE_CHARGE + sweet:
		quality = SwingBuild.SNIPE_PERFECT
	snipe_perfect = quality > 1.0
	for i in a["effects"]:
		var e: Dictionary = weapon["effects"][i]
		for n in int(e["count"]):
			_queue_rune(i, game_time + n * REPEAT_GAP, float(e["size"]), [], float(e.get("power", 1.0)) * quality)
	_run_rune_queue()   # this tick: the arrow leaves as the button comes up


## Where this player's mouse points, in the world. (Online it is the offset that
## came with their controls, so both computers get the same place.)
func mouse_point() -> Vector2:
	var off: Vector2 = input.aim_offset if input.kind == "net" else get_global_mouse_position() - global_position
	return global_position + off


## Where a rune that needs a place lands. With a mouse it is the pointer, no
## further than `reach`. Without one it is the enemy nearest your aim, or else a
## fixed way ahead.
func _aim_point(reach: float) -> Vector2:
	if input.uses_mouse():
		var off: Vector2 = input.aim_offset if input.kind == "net" else get_global_mouse_position() - global_position
		return global_position + off.limit_length(reach)
	var best = null
	var best_d := reach
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.immune:
			continue
		var rel: Vector2 = e.global_position - global_position
		if rel.length() < best_d and absf(aim_dir.angle_to(rel)) <= 0.6:
			best_d = rel.length()
			best = e
	return best.global_position if best != null else global_position + aim_dir * minf(200.0, reach)


## Arrow Rain: marks the ground at `at`, and arrows pour down on it. Counted in
## game ticks, so every computer has the same arrows land on the same tick.
func _rain(at: Vector2, time: float, scale: float, dmg: float, col: Color, pin: bool) -> void:
	var tps := float(Engine.physics_ticks_per_second)
	rains.append({"at": at, "ticks": maxi(roundi(time * tps), 1), "next": maxi(roundi(SwingBuild.RAIN_TICK * tps), 1),
		"scale": scale, "dmg": dmg, "col": col, "pin": pin})
	var mark := _strip("rain_mark", at, 0.0, scale)
	if mark != null:
		mark.life = time + 0.15
		mark.fade_tail = 0.3
	_loosed_by_rune(aim_dir)
	Sfx.play(self, "bow", -5.0, 0.7)


func _run_rains() -> void:
	var tick := maxi(roundi(SwingBuild.RAIN_TICK * float(Engine.physics_ticks_per_second)), 1)
	for r in rains.duplicate():
		r["ticks"] = int(r["ticks"]) - 1
		r["next"] = int(r["next"]) - 1
		if int(r["next"]) <= 0:
			r["next"] = tick
			_rain_falls(r)
		if int(r["ticks"]) <= 0:
			rains.erase(r)


## One fall of a shower: every enemy standing on the marked ground is hit.
func _rain_falls(r: Dictionary) -> void:
	var at: Vector2 = r["at"]
	var rad: Vector2 = SwingBuild.RAIN_RADIUS * float(r["scale"])
	_rune_over(func(q): return ((q.global_position - at) / (rad + Vector2.ONE * RADIUS)).length_squared() <= 1.0)
	var hits := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.immune:
			continue
		var rel: Vector2 = (e.global_position - at) / (rad + Vector2.ONE * float(e.radius))
		if rel.length_squared() > 1.0:
			continue
		_dealt()
		e.take_hit(float(r["dmg"]), Vector2.ZERO, 0.0, false, r["col"], SwingBuild.RAIN_PIN if r["pin"] else 0.0, 0.0)
		if r["pin"]:
			e.apply_stun(SwingBuild.RAIN_PIN)
		_rain_arrow(e.global_position + Vector2(randf_range(-4.0, 4.0), randf_range(-2.0, 4.0)), true)
		hits += 1
	# More arrows where nobody stands. (Only for the eye: they are thrown with the
	# picture's dice, not the game's.)
	for k in 4:
		var turn := randf() * TAU
		_rain_arrow(at + Vector2(cos(turn) * rad.x, sin(turn) * rad.y) * sqrt(randf()) * 0.92, false)
	Sfx.play(self, "hit" if hits > 0 else "swing", -13.0 if hits > 0 else -20.0, 1.5)


## One arrow of the rain coming down at `where`. landed: it is already there (it
## hit someone this tick), so the fall is skipped.
func _rain_arrow(where: Vector2, landed: bool) -> void:
	var a := _strip("rain_arrow", where)
	if a != null:
		a.hold = 0.35
		if landed:
			a.t = 2.0 / maxf(a.fps, 1.0)
		else:
			a.wait = randf() * 0.2
	if landed:
		_strip("rain_hit", where)


# --- The hammer's runes --------------------------------------------------------------
# Momentum, Stagger and Aftershock are passive; Quake, Bulwark and Hook go on the
# ability buttons. Momentum and Stagger don't "fire": Momentum builds on you with
# every swing that lands, and Stagger fills a meter on each enemy you hit. What a
# rune hits (a rumble, an eruption, a break) never crits and sets nothing else off.

var momentum := 0             # Momentum: how many of its five steps are lit
var momentum_rune := {}       # what the hammer's Momentum runes come to ({} with none): see _momentum_rune
var momentum_count := 0       # Saved Up on Momentum: hits counted towards the next step
var momentum_idle := 0.0      # seconds since a hit last landed
var momentum_full := false    # it is at its most (said once, when it gets there)
var stagger_rune := {}        # the same for Stagger: see _stagger_rune
var last_impact := Vector2.ZERO   # where the last swing landed
var rumbles: Array = []       # Aftershock's rumbles on their way: [{at, where, scale, dmg, col}]
var quakes: Array = []        # Quake's cracks running out from you (version 75): [{from, dir, length, front, half, dmg, col, size, struck, stun}]
var quake_lines := {}         # where each Quake's first crack began and its line, for Twice's echo (version 107): "effect" -> {at, dir}
var hook_targets: Array = []  # enemies this press's chains already have hold of (Twice: the second takes another)
var bulwark_left := 0.0       # seconds of Bulwark's shield left (0: it isn't up)
var bulwark_total := 1.0      # how long this one was put up for (the HUD's bar)
var bulwark_stun := 1.5       # how long its burst stuns, when enemies break it
var bulwark_hits := 0         # hits it can still take: the last one breaks it
var bulwark_blocked := -9.0   # game_time it last stopped a hit
var bulwark_fx: Node2D = null # the shield's picture (since version 77 the Spectral Bulwark's shields in front of you)
var bulwark_back: Node2D = null # and their half behind you, drawn under your body
var bulwark_split := false    # Split (version 110): three small shields go round you instead ...
var bulwark_shields: Array = []   # ... the hits each can still take
var bulwark_born := 0.0       # ... game_time they went up (they turn from then)
const BULWARK_BLOCK_GAP := 0.3   # an enemy leaning on the shield counts as a hit this often at most
var stagger_said := -9.0         # game_time "STAGGER!" was last written (one swing can break several meters)


## What the hammer's Momentum runes come to together ({} with none).
##   gain: steps for each swing that lands   every: Saved Up, a step for every so many
##   step: what one step adds to a swing     per_hit: every enemy a swing catches counts
##   dodge: a dodge counts as a hit
func _momentum_rune() -> Dictionary:
	var out := {}
	var effects: Array = weapon.get("effects", [])
	for i in effects.size():
		var e: Dictionary = effects[i]
		if e["id"] != "momentum":
			continue
		if out.is_empty():
			out = {"gain": 0, "every": 1, "step": 0.0, "per_hit": false, "dodge": false, "split": false, "effects": []}
		out["gain"] = int(out["gain"]) + int(e["count"])
		out["every"] = maxi(int(out["every"]), int(e.get("every", 1)))
		out["step"] = maxf(float(out["step"]), SwingBuild.momentum_step(e))
		out["per_hit"] = out["per_hit"] or e.get("per_hit", false)
		out["dodge"] = out["dodge"] or "dodge" in e.get("also", [])
		out["split"] = out["split"] or e.get("split", false)
		out["effects"].append(i)
	return out


## How much harder a swing hits for the Momentum built up (0.4 is +40%).
func momentum_bonus() -> float:
	return 0.0 if momentum_rune.is_empty() else float(momentum) * float(momentum_rune["step"])


## A swing landed on `landed` enemies (or a dodge counted as one): more Momentum.
## One swing is one step however many it catches, unless the rune has Every Hit.
func _add_momentum(landed: int) -> void:
	if momentum_rune.is_empty() or landed <= 0 or is_down:
		return
	momentum_idle = 0.0
	var gain := int(momentum_rune["gain"]) * (landed if momentum_rune["per_hit"] else 1)
	var every := int(momentum_rune["every"])
	if every > 1:
		momentum_count += gain
		@warning_ignore("integer_division")
		gain = momentum_count / every
		momentum_count %= every
	if gain <= 0 or momentum >= SwingBuild.MOMENTUM_STEPS:
		return
	momentum = mini(momentum + gain, SwingBuild.MOMENTUM_STEPS)
	for i in momentum_rune["effects"]:
		_flash_effect(i)
	Sfx.play(self, "click", -14.0, 0.9 + 0.12 * float(momentum))
	if momentum >= SwingBuild.MOMENTUM_STEPS and not momentum_full:
		momentum_full = true
		_word_up("MOMENTUM +%d%%!" % roundi(momentum_bonus() * 100.0), SwingBuild.FITTINGS["momentum"]["color"])


func _drop_momentum() -> void:
	momentum = 0
	momentum_count = 0
	momentum_idle = 0.0
	momentum_full = false


## Stop hitting and Momentum drains away: after a wait, a step at a time.
func _update_momentum(delta: float) -> void:
	if momentum <= 0:
		return
	momentum_idle += delta
	if momentum_idle >= SwingBuild.MOMENTUM_HOLD + SwingBuild.MOMENTUM_DRAIN:
		momentum_idle -= SwingBuild.MOMENTUM_DRAIN
		momentum -= 1
		momentum_full = false


## Momentum's chevrons round the feet: one lit for each step.
func _draw_momentum_ring() -> void:
	if momentum_rune.is_empty() or is_down or (momentum <= 0 and current_step < 0):
		return
	var col: Color = SwingBuild.FITTINGS["momentum"]["color"]
	var tex := BowArt.fx_texture("momentum_ring")
	var info := BowArt.fx("momentum_ring")
	if tex == null or info.is_empty():
		under_bright.draw_set_transform(FEET, 0.0, Vector2(1.0, 0.45))
		under_bright.draw_arc(Vector2.ZERO, 22.0, -PI * 0.5, -PI * 0.5 + TAU * float(momentum) / float(SwingBuild.MOMENTUM_STEPS), 24, col, 2.0)
		under_bright.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var size: Array = info.get("frame", [48, 24])
	var o: Array = info.get("origin", [24, 12])
	under_bright.draw_set_transform(FEET, 0.0, Vector2(Art.PIXEL, Art.PIXEL))
	under_bright.draw_texture_rect_region(tex, Rect2(-float(o[0]), -float(o[1]), float(size[0]), float(size[1])),
		Rect2(float(momentum) * float(size[0]), 0, float(size[0]), float(size[1])))
	under_bright.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## What the hammer's Stagger runes come to together ({} with none).
##   gain: how much of a swing each swing adds to the meter (Twice: 2; Saved Up: a third)
##   power: Saved Up's break is three times the blow and the stun
##   size: Wider, the break also stuns what is near   dodge: a dodge past an enemy counts as a hit
func _stagger_rune() -> Dictionary:
	var out := {}
	var effects: Array = weapon.get("effects", [])
	for i in effects.size():
		var e: Dictionary = effects[i]
		if e["id"] != "stagger":
			continue
		if out.is_empty():
			out = {"gain": 0.0, "power": 1.0, "size": 1.0, "dodge": false, "split": false, "effects": []}
		out["gain"] = float(out["gain"]) + float(e["count"]) / float(maxi(int(e.get("every", 1)), 1))
		out["power"] = maxf(float(out["power"]), float(e.get("power", 1.0)))
		out["size"] = maxf(float(out["size"]), float(e["size"]))
		out["dodge"] = out["dodge"] or "dodge" in e.get("also", [])
		out["split"] = out["split"] or e.get("split", false)
		out["effects"].append(i)
	return out


## A swing of yours landed on `e` (points: 1 for a swing, 1.5 for a slam): its
## Stagger meter fills. Full, it breaks: a heavy blow, and the enemy is stunned.
func _add_stagger(e, points: float) -> void:
	if stagger_rune.is_empty() or not is_instance_valid(e) or e.dead:
		return
	if not e.add_stagger(points * float(stagger_rune["gain"])):
		return
	var power := maxf(float(stagger_rune["power"]), 1.0)
	var size := float(stagger_rune["size"])
	var col: Color = SwingBuild.FITTINGS["stagger"]["color"]
	var time := SwingBuild.STAGGER_STUN * power
	var at: Vector2 = e.global_position
	for i in stagger_rune["effects"]:
		_flash_effect(i)
	_strip("stagger_break", at + Vector2(0, -float(e.radius) * 0.3), 0.0, 1.0 + 0.3 * (power - 1.0) / 2.0)
	e.stagger_break(time)
	# (The blow keeps the shove the swing just gave it.)
	var kept: Vector2 = e.knock
	_dealt()
	e.take_hit(float(weapon.get("damage", 8.0)) * SwingBuild.STAGGER_DAMAGE * power, (at - global_position).normalized(), 0.0, false, col, 0.0, 0.08)
	if is_instance_valid(e) and not e.dead:
		e.knock = kept
	# Wider: the break stuns what stands near it too.
	if size > 1.0:
		var ring := RuneFx.new()
		ring.kind = "ring"
		ring.size = SwingBuild.STAGGER_REACH * size
		ring.color = col
		ring.life = 0.25
		_fx_root().add_child(ring)
		ring.global_position = at
		for o in get_tree().get_nodes_in_group("enemies"):
			if o == e or not is_instance_valid(o) or o.dead or o.immune:
				continue
			if o.global_position.distance_to(at) <= SwingBuild.STAGGER_REACH * size + float(o.radius):
				o.stagger_break(time)
	if stagger_rune.get("split", false):
		# Split (version 110): the stun spreads to the three enemies nearest, each a shorter one.
		for o in _nearest_enemies(at, SwingBuild.SPLIT_WAYS, SwingBuild.SPLIT_STAGGER_REACH, [e]):
			o.stagger_break(time * SwingBuild.SPLIT_STUN)
			_strip("stagger_break", o.global_position + Vector2(0, -float(o.radius) * 0.3), 0.0, 0.7)
	shake = maxf(shake, 8.0)
	Sfx.play(self, "finisher", -5.0, 1.6)
	if game_time - stagger_said > 0.3:
		stagger_said = game_time
		_word_up("STAGGER!" if power <= 1.0 else "STAGGER x3!", col)


## On Dodge on Momentum and Stagger: a dodge counts as a hit (for Stagger, on the
## enemy the dodge passes).
func _dodge_counts() -> void:
	if momentum_rune.get("dodge", false):
		_add_momentum(1)
	if stagger_rune.get("dodge", false):
		var passed = _dodge_passes()
		if passed != null:
			_add_stagger(passed, 1.0)


## Aftershock: the ground at `where` trembles, and a moment later it rumbles and
## hurts whatever is still near.
func _rumble(where: Vector2, patch: float, dmg: float, col: Color) -> void:
	rumbles.append({"at": game_time + SwingBuild.AFTERSHOCK_DELAY, "where": where, "scale": patch, "dmg": dmg, "col": col})
	var crack := _strip("aftershock_crack", where, 0.0, patch)
	if crack != null:
		crack.life = SwingBuild.AFTERSHOCK_DELAY
		crack.z_index = 0
	Sfx.play(self, "rumble", -16.0, 1.5)


func _run_rumbles() -> void:
	var due: Array = []
	for r in rumbles:
		if float(r["at"]) <= game_time:
			due.append(r)
	for r in due:
		rumbles.erase(r)
		var where: Vector2 = r["where"]
		var patch := float(r["scale"])
		var burst := _strip("aftershock_burst", where, 0.0, patch)
		if burst == null:
			var ring := RuneFx.new()
			ring.kind = "ring"
			ring.size = SwingBuild.AFTERSHOCK_RADIUS * patch
			ring.color = r["col"]
			ring.life = 0.25
			_fx_root().add_child(ring)
			ring.global_position = where
		var struck := 0
		_rune_over(func(q): return q.global_position.distance_to(where) <= SwingBuild.AFTERSHOCK_RADIUS * patch + RADIUS)
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or e.dead:
				continue
			var rel: Vector2 = e.global_position - where
			if rel.length() > SwingBuild.AFTERSHOCK_RADIUS * patch + float(e.radius):
				continue
			_dealt()
			e.take_hit(float(r["dmg"]), rel.normalized() if rel.length() > 1.0 else Vector2.UP, 110.0, false, r["col"], SwingBuild.AFTERSHOCK_STUN, 0.05)
			struck += 1
		shake = maxf(shake, (6.0 if struck > 0 else 3.0) * minf(patch, 2.0))
		Sfx.play(self, "slam", -9.0 if struck > 0 else -15.0, 1.3 / sqrt(maxf(patch, 0.5)))


## Quake: a crack runs along the ground from you, the way you aim (Darren, 21
## November: it was an eruption under one enemy, "too similar to aftershock").
## Since version 75 it RUNS OUT from you (Darren, 28 November: "less instant, and
## the crack to travel out from the character"), QUAKE_SPEED a second: an enemy is
## hurt, stunned and thrown off the line to the side when the crack's front gets
## to it, so one farther out is hit a moment later. A wall stops it. Wider: a
## longer and wider crack. (`_run_quakes` moves the fronts on, every tick.)
## at, dir: where it starts (a body's place: the feet are FEET below) and which way
## it runs; you and your aim unless said (version 107: Twice's echo runs from where
## the first crack began, On Dodge's from where the dodge began). stun: how long
## whoever it reaches is stunned (QUAKE_STUN unless said; Saved Up's is longer).
func _quake(size: float, power: float, col: Color, at := Vector2.INF, dir := Vector2.ZERO, stun := -1.0) -> void:
	if at == Vector2.INF:
		at = global_position
	if dir == Vector2.ZERO:
		dir = aim_dir
	if stun < 0.0:
		stun = SwingBuild.QUAKE_STUN
	var from := at + FEET
	var length := SwingBuild.QUAKE_RANGE * size
	var q := PhysicsRayQueryParameters2D.create(at, at + dir * length, Arrow.WALLS)
	var stop := get_world_2d().direct_space_state.intersect_ray(q)
	if not stop.is_empty():
		length = at.distance_to(stop["position"])
	var run := length / maxf(SwingBuild.QUAKE_SPEED, 1.0)
	quakes.append({"from": from, "dir": dir, "length": length, "front": 0.0, "half": SwingBuild.QUAKE_WIDTH * size,
		"dmg": _rune_worth("quake") * SwingBuild.QUAKE_DAMAGE * power, "col": col, "size": size, "struck": {}, "stun": stun})
	# The crack itself, cut into the floor as it runs, and rock thrown up along it as the front passes.
	var crack := RuneFx.new()
	crack.kind = "crack"
	crack.dir = dir
	crack.size = size
	crack.reach = length
	crack.color = col
	crack.run = run
	crack.life = run + 0.45
	_fx_root().add_child(crack)
	crack.z_index = 0
	crack.global_position = from
	var rocks := maxi(int(length / 70.0), 1)
	for k in rocks:
		var small := BowArt.fx_texture("quake_rock") != null
		var along := length * (float(k) + 0.6) / float(rocks)
		var rock := _strip("quake_rock" if small else "quake_erupt", from + dir * along, 0.0, size * (1.0 if small else 0.45))
		if rock != null:
			rock.wait = run * along / maxf(length, 1.0)
	shake = maxf(shake, 3.0 * minf(size, 1.6))
	Sfx.play(self, "slam", -10.0, 1.1 / sqrt(size))
	Sfx.play(self, "rumble", -12.0, 1.6)


## Quake's cracks running out (version 75): each front moves on, and whoever it reaches is hit, once.
func _run_quakes(delta: float) -> void:
	for q in quakes.duplicate():
		var was := float(q["front"])
		var length := float(q["length"])
		q["front"] = minf(was + SwingBuild.QUAKE_SPEED * delta, length)
		var front := float(q["front"])
		var from: Vector2 = q["from"]
		var dir: Vector2 = q["dir"]
		var across := dir.orthogonal()
		var half := float(q["half"])
		var struck: Dictionary = q["struck"]
		var hit := 0
		_rune_along(from - FEET + dir * was, from - FEET + dir * front, half)
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or e.dead or struck.has(e.get_instance_id()):
				continue
			var rel: Vector2 = e.global_position + e._feet() - from
			var along := rel.dot(dir)
			var side := rel.dot(across)
			var r := float(e.radius)
			# Where the front is now, or has just passed (it moves several pixels a tick).
			if along < was - r or along > front + r or absf(side) > half + r:
				continue
			struck[e.get_instance_id()] = true
			_dealt()
			var stun := float(q.get("stun", SwingBuild.QUAKE_STUN))
			e.take_hit(float(q["dmg"]), across * (1.0 if side >= 0.0 else -1.0), 150.0, false, q["col"], stun, 0.08)
			e.apply_stun(stun)
			hit += 1
		if hit > 0:
			shake = maxf(shake, 9.0 * minf(float(q["size"]), 1.6))
			Sfx.play(self, "slam", -5.0, 1.1 / sqrt(float(q["size"])))
		if front >= length:
			quakes.erase(q)


## Hook: one chain takes hold of one enemy and drags it to you (Darren, 19
## November; until version 33 it pulled in everyone near). It goes for the enemy
## nearest your aim within reach; On Dodge's quick chain (`quick`) for the one
## nearest you. A second chain of the same press (Twice, `again`) takes another
## enemy, never the same one, and does nothing if there is no other. A boss, like
## anything else that can't be moved, is too heavy: the chain pulls you a little
## way towards it instead. With nobody in reach the chain flies out the way you
## aim and comes back empty. `hit`: what the chain's bite does. `saved`: Saved Up,
## the enemy arrives stunned. Returns whether to write the rune's name.
func _hook(size: float, hit: float, saved: bool, col: Color, quick := false, again := false) -> bool:
	if not again:
		hook_targets.clear()
	var reach := HOOK_REACH * size
	var best = null
	var best_score := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.immune or e in hook_targets:
			continue
		var rel: Vector2 = e.global_position - global_position
		var d := rel.length()
		if d > reach + float(e.radius):
			continue
		# The one you are pointing at: how far off your aim counts for more than how
		# far away, and anyone behind you comes last. (A dodge's chain: the nearest.)
		var score := d
		if not quick:
			var off := absf(aim_dir.angle_to(rel)) if d > 1.0 else 0.0
			score += off * HOOK_AIM + (1000.0 if off > PI * 0.5 else 0.0)
		if score < best_score:
			best_score = score
			best = e
	var tip := _tip_world()
	if best == null:
		if again:
			return false
		_hook_chain(tip, null, global_position + aim_dir * reach, col)
		Sfx.play(self, "hook", -9.0, 1.3)
		return true
	hook_targets.append(best)
	var rel: Vector2 = global_position - best.global_position
	var d := rel.length()
	var toward := rel / d if d > 0.5 else -aim_dir
	_hook_chain(tip, best, Vector2.INF, col)
	_strip("hook_snag", best.global_position)
	Sfx.play(self, "hook", -4.0)
	_dealt()
	best.take_hit(hit, toward, 0.0, false, col)
	if best.is_boss() or float(best.knock_resist) <= 0.0:
		# Too heavy: you go to it. Never right up against it.
		var travel := clampf(d - float(best.radius) - HOOK_KEEP, 0.0, HOOK_TUG)
		if travel > 1.0 and not is_down and not frozen:
			var tick := 1.0 / float(Engine.physics_ticks_per_second)
			var ticks := maxi(roundi(HOOK_TUG_TIME / tick), 1)
			lunge_dir = -toward
			lunge_timer = (float(ticks) - 0.5) * tick
			lunge_speed = travel / (float(ticks) * tick)
			_dust(global_position + FEET)
		_word_up("TOO HEAVY!", col)
		return false
	if best.dead:
		return true
	# Dragged all the way, however hard it is to shove: the speed that the ground
	# takes off again (1300 a second, see enemy.gd) over just that distance.
	best.knock = toward * sqrt(2.0 * 1300.0 * maxf(d - float(best.radius) - HOOK_STOP, 0.0))
	best.apply_stun(HOOK_STUN + (SwingBuild.HOOK_SAVED_STUN if saved else 0.0))
	var yank := _strip("hook_yank", best.global_position, toward.angle())
	if yank != null:
		yank.follow = best
		yank.life = 0.35
	return true


## The chain on screen: from the hammer to the enemy it has hold of, or out to
## `to` and back with nobody on it.
func _hook_chain(tip: Vector2, e, to: Vector2, col: Color) -> void:
	var chain := RuneFx.new()
	chain.kind = "chain"
	chain.from_node = self
	chain.from_offset = tip - global_position
	chain.to_node = e
	chain.to_at = to
	chain.color = col
	chain.life = 0.4 if e != null else 0.3
	_fx_root().add_child(chain)


## Bulwark: a shield for `time` seconds that blocks what comes from somewhere
## (Darren, 19 November: it only blocks; until version 33 it also stunned
## whoever hit it). It takes so many hits, one for each second it was put up
## for, and the last one breaks it: then it bursts, and the enemies around you
## are stunned for `stun` seconds. If it just runs out, nothing bursts.
func _bulwark(time: float, stun: float, col: Color, split := false) -> void:
	if is_down:
		return
	if is_instance_valid(bulwark_fx):
		bulwark_fx.queue_free()
	if is_instance_valid(bulwark_back):
		bulwark_back.queue_free()
	bulwark_back = null
	var was_up := bulwark_left > 0.0
	if split:
		# Split (version 110): three small shields go round you, each blocking hits from its own side and taking as
		# many as a whole shield would. (Drawn by Claude for now: see _draw_split_shields.)
		var each := SwingBuild.bulwark_hits(time)
		if not (was_up and bulwark_split):
			bulwark_shields = [0, 0, 0]
			bulwark_born = game_time
		for k in SwingBuild.SPLIT_WAYS:
			bulwark_shields[k] = maxi(int(bulwark_shields[k]), each)
		bulwark_split = true
		bulwark_hits = 0
		for h in bulwark_shields:
			bulwark_hits += int(h)
		bulwark_left = maxf(bulwark_left, time)
		bulwark_total = bulwark_left
		bulwark_stun = maxf(stun, bulwark_stun if was_up else 0.0)
		var n := Node2D.new()
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_fx_root().add_child(n)
		n.z_index = 21
		n.global_position = global_position
		n.draw.connect(_draw_split_shields)
		bulwark_fx = n
		_strip_round("bulwark_rise", 0.6, SwingBuild.BULWARK_LOOK)
		Sfx.play(self, "ghost", -6.0, 1.8)
		return
	bulwark_split = false
	bulwark_hits = maxi(SwingBuild.bulwark_hits(time), bulwark_hits if was_up else 0)
	bulwark_left = maxf(bulwark_left, time)
	bulwark_total = bulwark_left
	bulwark_stun = maxf(stun, bulwark_stun if was_up else 0.0)
	# Spectral Bulwark (version 77, Darren 28 November: "small shields spectral"): the shields rise round you, then
	# go round you while it lasts, the half behind you under your body. (Put up again while up: no new rise.)
	var rise := 0.0
	if not was_up:
		var up := _strip_round("bulwark_rise", 1.0, SwingBuild.BULWARK_LOOK)
		if not up.is_empty():
			rise = float(up[0].frames) / maxf(float(up[0].fps), 1.0)
	bulwark_fx = _strip("bulwark_shield", global_position)
	if bulwark_fx != null:
		bulwark_fx.follow = self
		bulwark_fx.wait = rise
		bulwark_fx.life = maxf(bulwark_left - rise, 0.05)
		bulwark_fx.modulate.a = SwingBuild.BULWARK_LOOK
		bulwark_back = _strip_behind("bulwark_shield_back")
		if bulwark_back != null:
			bulwark_back.wait = rise
			bulwark_back.life = bulwark_fx.life
			bulwark_back.modulate.a = SwingBuild.BULWARK_LOOK
	else:
		bulwark_fx = RuneFx.new()
		bulwark_fx.kind = "ring"
		bulwark_fx.size = 30.0
		bulwark_fx.color = col
		bulwark_fx.life = bulwark_left
		bulwark_fx.from_node = self
		_fx_root().add_child(bulwark_fx)
		bulwark_fx.global_position = global_position
	Sfx.play(self, "ghost", -6.0, 1.5)


func _update_bulwark(delta: float) -> void:
	if bulwark_left <= 0.0:
		return
	if bulwark_split and is_instance_valid(bulwark_fx):
		bulwark_fx.global_position = global_position
		bulwark_fx.queue_redraw()
	bulwark_left -= delta
	if bulwark_left <= 0.0:
		_end_bulwark()


## quiet: it is taken away (a new weapon, a knock-out) or broken, not run out.
func _end_bulwark(quiet := false) -> void:
	var was := bulwark_left > 0.0 or is_instance_valid(bulwark_fx)
	bulwark_left = 0.0
	bulwark_hits = 0
	bulwark_split = false
	bulwark_shields = []
	if is_instance_valid(bulwark_fx):
		bulwark_fx.queue_free()
	bulwark_fx = null
	if is_instance_valid(bulwark_back):
		bulwark_back.queue_free()
	bulwark_back = null
	if was and not quiet:
		_strip_round("bulwark_end", 1.0, SwingBuild.BULWARK_LOOK)
		Sfx.play(self, "ghost", -12.0, 0.8)


## The shield stops a hit that came from `from`, and that is all it does to
## whoever dealt it. Each hit it stops is one it can take no more: the last
## breaks it. (An enemy leaning on it is stopped all the time, and counted once
## every BULWARK_BLOCK_GAP.)
func _bulwark_block(from: Vector2, shield := -1, amount := 0.0, by = null) -> void:
	if game_time - bulwark_blocked < BULWARK_BLOCK_GAP:
		return
	bulwark_blocked = game_time
	unique_fx.blocked(amount, by)      # (the Cairn Head sends some of it back)
	if shield >= 0 and shield < bulwark_shields.size():
		# (Split: the small shield on that side takes it. The last hit on the last of them breaks them all.)
		bulwark_shields[shield] = int(bulwark_shields[shield]) - 1
		bulwark_hits = 0
		for h in bulwark_shields:
			bulwark_hits += maxi(int(h), 0)
	else:
		bulwark_hits -= 1
	var col: Color = SwingBuild.FITTINGS["bulwark"]["color"]
	var away := (from - global_position).normalized() if from.distance_to(global_position) > 0.5 else Vector2.RIGHT
	var met := _strip("bulwark_block", global_position + away * 20.0 + Vector2(0, -8), away.angle())
	if met != null:
		met.modulate.a = SwingBuild.BULWARK_LOOK
	shake = maxf(shake, 5.0)
	Sfx.play(self, "anvil", -10.0, 1.6)
	if bulwark_hits <= 0:
		_bulwark_burst(col)
	else:
		_word_up("BLOCKED!", col)


## Enemies broke the shield: it bursts. Everything near you is stunned and
## shoved back a step; nothing is hurt.
## Split on Bulwark: where small shield k is, as an angle round you (they turn together, a third of a turn apart).
func split_shield_angle(k: int) -> float:
	return TAU * (game_time - bulwark_born) / maxf(SwingBuild.SPLIT_SHIELD_TURN, 0.1) + TAU * float(k) / float(SwingBuild.SPLIT_WAYS) - PI * 0.5


## The small shield (still standing) on the side a hit from `from` comes from, or -1 if none is there.
func split_shield_for(from: Vector2) -> int:
	if from.distance_to(global_position) < 0.5:
		return -1
	var ang := (from - global_position).angle()
	var best := -1
	var best_off := deg_to_rad(SwingBuild.SPLIT_SHIELD_ARC) * 0.5
	for k in bulwark_shields.size():
		if int(bulwark_shields[k]) <= 0:
			continue
		var off := absf(angle_difference(split_shield_angle(k), ang))
		if off <= best_off:
			best_off = off
			best = k
	return best


## The three small shields: Claude's stand-in drawing (little kite shields in the rune's colour) until they are drawn.
func _draw_split_shields() -> void:
	if not is_instance_valid(bulwark_fx):
		return
	var col: Color = SwingBuild.FITTINGS["bulwark"]["color"]
	var kite := [Vector2(-5, -6), Vector2(5, -6), Vector2(5, 1), Vector2(0, 7), Vector2(-5, 1)]
	for k in bulwark_shields.size():
		if int(bulwark_shields[k]) <= 0:
			continue
		var a := split_shield_angle(k)
		var at := Vector2(cos(a) * 26.0, sin(a) * 26.0 * 0.7) + Vector2(0, -10)
		var c := col
		c.a = (0.45 if sin(a) < 0.0 else 0.8) * SwingBuild.BULWARK_LOOK
		var pts := PackedVector2Array()
		for v: Vector2 in kite:
			pts.append(at + v)
		bulwark_fx.draw_colored_polygon(pts, c)
		pts.append(pts[0])
		bulwark_fx.draw_polyline(pts, Color(1.0, 1.0, 1.0, c.a), 1.0)


func _bulwark_burst(col: Color) -> void:
	var stun := bulwark_stun
	_end_bulwark(true)
	var reach := SwingBuild.BULWARK_BURST
	var ring := RuneFx.new()
	ring.kind = "pulse"
	ring.size = reach / 140.0
	ring.color = col
	ring.life = 0.35
	_fx_root().add_child(ring)
	ring.global_position = global_position
	_strip_round("bulwark_end", 1.5, SwingBuild.BULWARK_LOOK)
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var rel: Vector2 = e.global_position - global_position
		if rel.length() > reach + float(e.radius):
			continue
		e.apply_stun(stun)
		e.knock = (rel.normalized() if rel.length() > 0.5 else Vector2.RIGHT) * 220.0 * float(e.knock_resist)
	shake = maxf(shake, 10.0)
	Sfx.play(self, "slam", -6.0, 1.5)
	_word_up("SHIELD BURST!", col)


# --- The staff's runes ---------------------------------------------------------------
# Orbit, Chain and Overflow are passive; Nova, Lance and Spectre go on the ability
# buttons. Overflow doesn't "fire": it changes the bolts you cast on full mana.
# Chain goes off where the finisher's bolt lands, not as it is cast. What a rune
# hits (an orb's strike, a jump of lightning, a ring, the beam) never crits and
# sets nothing else off. The buttons run on their own recharge, not on mana.

var overflow_rune := {}       # what the staff's Overflow runes come to ({} with none): see _overflow_rune
var overflow_count := 0       # Overflow bolts cast with this staff so far (Twice: every other one is cast again)
var overflow_charge := 0.0    # seconds your mana has been full in a row (Saved Up: the blast is ready after a few)
var overflow_echoes: Array = []   # Twice: the second casts on their way: [{at, kind, dir, power, info, over}]
var overflow_said := -9.0     # game_time "OVERFLOW!" was last written
var overflow_aura: Node2D = null   # the sign at the crystal while mana is full
var orbs: Array = []          # Orbit's orbs circling you, oldest first: [{until, dmg, reach, col}]
var orb_struck := -9.0        # game_time an orb last struck
var chain_jumps := 0          # Chain: every jump its lightning has made (both computers must count the same)
var lance_at := Vector2.ZERO  # where the beam ends this tick, in the world
var lance_on = null           # the enemy it is burning into (null: a wall, or nothing)
var lance_wall := false       # it ends on a wall
var lance_stage := 1          # its strength: 1 to 3
var lance_size := 1.0         # Wider: a thicker beam
var lance_fx: Node2D = null   # the beam's picture
var lance_split := false      # Split (version 110): two more, thinner beams either side of it ...
var lance_sides: Array = []   # ... where they end this tick: [{end, enemy, wall}]
var spectre_left := 0.0       # seconds a Spectre has left with you (0: none)
var spectre_total := 1.0      # how long this one was called for (the HUD's bar)
var spectre_power := 0.5      # what its copies do, as a share of the attack they copy
var spectre_count := 1        # ghosts with you: each copies every attack (Twice: two)
var spectre_burst := 0.0      # On Dodge: what one ghost's burst does when you dodge (0: it has none)
var spectre_by: Node2D = null # whose rune it is: you, or a teammate with a staff
var spectre_stamp := 0        # that player's weapon when they called it
var spectre_on: Node2D = null # the caster's side: who has your Spectre now
var spectre_shots: Array = [] # its copies of your arrows and bolts, on their way: [{at, arrow, fired, power, stamp}]
var spectre_swings: Array = []   # its copies of your swings, on their way (as ghost_swings, with their own "power")
var spectre_born := -9.0
var spectre_gone := -9.0
var spectre_group: CanvasGroup   # the ghost's picture: your body and weapon again, see-through
var spectre_layer: Node2D
var spectre_offset := Vector2(-20, -8)   # where the ghost stands, from you (what is on screen)
var spectre_offset2 := Vector2(20, -8)   # and a second one, at your other shoulder
var spectre_offset3 := Vector2(0, -16)   # and Split's third, behind you (version 110)
var spectre_split := false    # Split: three ghosts that spread out, each copying a little to its own side
var staff_back: Node2D        # the orbs when they pass behind you...
var staff_front: Node2D       # ...and in front
const ORBIT_CENTRE := Vector2(0, -4)
const MANA_FULL := 0.01       # mana within this of the top counts as full


## What the staff's Overflow runes come to together ({} with none). The bands are
## Darren's (11 November): see "Overflow bands" in the Game Bible.
##   bonus: how much harder a bolt cast on full mana hits (0.3 is +30%)
##   wide: Wider, the bolt bursts where it lands (how many times OVERFLOW_SPLASH)
##   casts: Twice, every other Overflow bolt is cast this many times
##   refund: Every Hit, mana back for each bolt that lands
##   blast: Saved Up, a rune that gives no steady bonus but turns the next bolt
##          into a blast once mana has stayed full for OVERFLOW_CHARGE seconds
##   dodge_mana: On Dodge, mana back for each dodge
func _overflow_rune() -> Dictionary:
	var out := {}
	var effects: Array = weapon.get("effects", [])
	for i in effects.size():
		var e: Dictionary = effects[i]
		if e["id"] != "overflow":
			continue
		if out.is_empty():
			out = {"bonus": 0.0, "wide": 0.0, "casts": 1, "refund": 0.0, "blast": false, "dodge_mana": 0.0, "split": false, "effects": []}
		if int(e.get("every", 1)) > 1:
			out["blast"] = true
		else:
			out["bonus"] = float(out["bonus"]) + SwingBuild.OVERFLOW_DAMAGE
		if float(e["size"]) > 1.0:
			out["wide"] = maxf(float(out["wide"]), float(e["size"]) / SwingBuild.wider_size(1))
		if e.get("per_hit", false):
			out["refund"] = float(out["refund"]) + SwingBuild.OVERFLOW_REFUND
		if "dodge" in e.get("also", []):
			out["dodge_mana"] = float(out["dodge_mana"]) + SwingBuild.OVERFLOW_DODGE_MANA
		out["casts"] = maxi(int(out["casts"]), int(e["count"]))
		out["split"] = out["split"] or e.get("split", false)
		out["effects"].append(i)
	return out


func mana_full() -> bool:
	return mana >= mana_cap() - MANA_FULL


## Saved Up on Overflow: the blast is ready (mana has stayed full long enough).
func overflow_charged() -> bool:
	return not overflow_rune.is_empty() and overflow_rune["blast"] and mana_full() and overflow_charge >= SwingBuild.OVERFLOW_CHARGE


## A cast is leaving the staff. full: mana was full before it was paid for.
## Returns what Overflow does to it: {damage, size (both to multiply by), glow,
## splash (0: as the bolt has it), again (how many more times it is cast)}.
func _overflow_cast(full: bool) -> Dictionary:
	var out := {"damage": 1.0, "size": 1.0, "glow": false, "splash": 0.0, "again": 0}
	if overflow_rune.is_empty() or not full:
		return out
	var blast := overflow_charged()
	var bonus := float(overflow_rune["bonus"])
	if not blast and bonus <= 0.0:
		return out   # (Saved Up alone: nothing until the blast is ready)
	var wide := float(overflow_rune["wide"])
	out["damage"] = (1.0 + bonus) * (SwingBuild.OVERFLOW_BLAST if blast else 1.0)
	out["size"] = 1.0 + SwingBuild.OVERFLOW_SIZE + (SwingBuild.OVERFLOW_BLAST_SIZE if blast else 0.0)
	out["glow"] = true
	out["split"] = overflow_rune.get("split", false)
	if blast:
		out["splash"] = SwingBuild.OVERFLOW_BLAST_SPLASH * maxf(wide * SwingBuild.wider_size(1), 1.0)
	elif wide > 0.0:
		out["splash"] = SwingBuild.OVERFLOW_SPLASH * wide
	# It costs a little mana, like every passive rune of the staff's: so the bolt
	# after this one is a plain bolt, until the bar is full again.
	mana = maxf(mana - SwingBuild.PASSIVE_MANA * float(weapon.get("rune_mana", 1.0)), 0.0)
	mana_rest = 0.0
	# Twice: the first Overflow bolt, the third, the fifth... is cast again.
	overflow_count += 1
	if int(overflow_rune["casts"]) > 1 and overflow_count % 2 == 1:
		out["again"] = int(overflow_rune["casts"]) - 1
	overflow_charge = 0.0
	for i in overflow_rune["effects"]:
		_flash_effect(i)
	if blast:
		overflow_said = game_time
		_word_up("OVERFLOW BLAST!", SwingBuild.FITTINGS["overflow"]["color"])
		shake = maxf(shake, 4.0)
	elif game_time - overflow_said > 1.5:
		overflow_said = game_time
		_word_up("OVERFLOW +%d%%!" % roundi(bonus * 100.0), SwingBuild.FITTINGS["overflow"]["color"])
	return out


## Twice on Overflow: the same bolt again a moment later, free of mana. It is the
## rune's own bolt, so it never crits and sets nothing else off.
func _run_overflow_echoes() -> void:
	var due: Array = []
	for o in overflow_echoes:
		if float(o["at"]) <= game_time:
			due.append(o)
	for o in due:
		overflow_echoes.erase(o)
		if int(o["stamp"]) != weapon_stamp or is_down:
			continue
		var b := _bolt(str(o["kind"]), o["dir"], float(o["power"]), o["info"], false, o["over"])
		b.quiet = true
		b.crit = 0.0
		var flash := _strip("cast_flash", _crystal_world(), (o["dir"] as Vector2).angle(), 0.8)
		if flash != null:
			flash.modulate = SwingBuild.FITTINGS["overflow"]["color"]
		Sfx.play(self, "cast", -14.0, 1.25)


## Every Hit on Overflow: a bolt of yours has landed, and a little mana comes back.
func _overflow_refund() -> void:
	if overflow_rune.is_empty() or float(overflow_rune["refund"]) <= 0.0:
		return
	mana = minf(mana + float(overflow_rune["refund"]), mana_cap())


## On Dodge on Overflow: each dodge gives a little mana back.
func _overflow_dodge() -> void:
	if overflow_rune.is_empty() or float(overflow_rune["dodge_mana"]) <= 0.0 or not _is_staff():
		return
	mana = minf(mana + float(overflow_rune["dodge_mana"]), mana_cap())
	for i in overflow_rune["effects"]:
		_flash_effect(i)


func _drop_overflow() -> void:
	overflow_count = 0
	overflow_charge = 0.0
	overflow_echoes.clear()


## The sign at the crystal: it says the next bolt is an Overflow one. It shows
## while mana is full (with Saved Up alone, only once the blast is ready, and
## bigger for a blast).
func _update_overflow_aura() -> void:
	var ready := not overflow_rune.is_empty() and (float(overflow_rune["bonus"]) > 0.0 or overflow_charged())
	var on := ready and _is_staff() and mana_full() and not is_down and weapon_group.visible and visible and not stowed
	if on and not is_instance_valid(overflow_aura):
		overflow_aura = _strip("overflow_aura", _crystal_world())
		if overflow_aura != null:
			overflow_aura.life = 100000.0
			overflow_aura.follow = self
	elif not on and is_instance_valid(overflow_aura):
		overflow_aura.queue_free()
		overflow_aura = null
	if is_instance_valid(overflow_aura):
		overflow_aura.follow_offset = _crystal_world() - global_position
		overflow_aura.scale = Vector2.ONE * (1.6 if overflow_charged() else 1.0)


## Orbit: one more orb circles you. It waits for an enemy to come near (see
## _run_orbs). Only so many at once: a new one takes the oldest one's place.
func _orbit(size: float, power: float, col: Color, split := false) -> void:
	if is_down:
		return
	while orbs.size() >= SwingBuild.ORBIT_MAX:
		orbs.pop_front()
	orbs.append({"until": game_time + SwingBuild.ORBIT_TIME, "dmg": float(weapon.get("damage", 8.0)) * SwingBuild.ORBIT_DAMAGE * power,
		"reach": SwingBuild.ORBIT_REACH * size, "col": col, "split": split})
	Sfx.play(self, "click", -11.0, 1.8)


## Where orb `k` of `n` is right now, from your centre. They share one circle,
## evenly spaced, and go round together.
func _orb_place(k: int, n: int) -> Vector2:
	var turn := _orb_turn(k, n)
	return ORBIT_CENTRE + Vector2(cos(turn) * SwingBuild.ORBIT_RADIUS, sin(turn) * SwingBuild.ORBIT_RADIUS * SwingBuild.ORBIT_FLAT)


func _orb_turn(k: int, n: int) -> float:
	return TAU * game_time / SwingBuild.ORBIT_PERIOD + TAU * float(k) / float(maxi(n, 1))


## Every tick: an orb whose time is up goes, and the oldest one strikes the
## nearest enemy that has come within its reach.
func _run_orbs() -> void:
	while not orbs.is_empty() and float(orbs[0]["until"]) <= game_time:
		orbs.pop_front()
	if orbs.is_empty():
		return
	var o: Dictionary = orbs[0]
	_rune_over(func(q): return q.global_position.distance_to(global_position) <= float(o["reach"]) + RADIUS)
	if game_time - orb_struck < SwingBuild.ORBIT_GAP:
		return
	var best = null
	var best_d := float(o["reach"])
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.immune:
			continue
		var d: float = e.global_position.distance_to(global_position) - float(e.radius)
		if d < best_d:
			best_d = d
			best = e
	if best == null:
		return
	var from := global_position + _orb_place(0, orbs.size())
	orbs.pop_front()
	orb_struck = game_time
	var to: Vector2 = best.global_position
	var rel := to - global_position
	_dealt()
	best.take_hit(float(o["dmg"]), rel.normalized() if rel.length() > 1.0 else aim_dir, SwingBuild.ORBIT_KNOCK, false, o["col"], SwingBuild.ORBIT_STUN, 0.04)
	# The orb darts across and bursts on them. (The hit has landed already: this
	# is only what you see.)
	var zip := _strip("orbit_orb", from)
	if zip != null:
		zip.life = 0.07
		zip.velocity = (to + Arrow.HEIGHT * 0.5 - from) / 0.07
	var pop := _strip("orbit_hit", to + Arrow.HEIGHT * 0.5)
	if pop != null:
		pop.wait = 0.06
	if o.get("split", false):
		_split_orb(best, o)      # (Split, version 110)
	shake = maxf(shake, 3.0)
	Sfx.play(self, "hit", -9.0, 1.6)


## The orbs, drawn on the layer behind you while they pass behind and on the one
## in front while they pass in front.
func _draw_orbs(layer: Node2D, front: bool) -> void:
	if orbs.is_empty() or is_down:
		return
	var tex := BowArt.fx_texture("orbit_orb")
	var info := BowArt.fx("orbit_orb")
	var n := orbs.size()
	for k in n:
		if (sin(_orb_turn(k, n)) >= 0.0) != front:
			continue
		var at := _orb_place(k, n)
		# It blinks through its last second and a half, so you see it going.
		var left := float(orbs[k]["until"]) - game_time
		var tint := Color.WHITE
		if left < 1.5 and int(left * 8.0) % 2 == 1:
			tint.a = 0.35
		if tex == null or info.is_empty():
			var col: Color = orbs[k]["col"]
			layer.draw_circle(at, 5.0, Color(col.r, col.g, col.b, tint.a))
			continue
		var frames := maxi(int(info.get("frames", 6)), 1)
		var frame := int(anim_time * float(info.get("fps", 12)) + k * 2) % frames
		var fw := float(tex.get_width()) / frames
		var o: Array = info.get("origin", [fw * 0.5, tex.get_height() * 0.5])
		layer.draw_set_transform(at, 0.0, Vector2(Art.PIXEL, Art.PIXEL))
		layer.draw_texture_rect_region(tex, Rect2(-float(o[0]), -float(o[1]), fw, tex.get_height()), Rect2(frame * fw, 0, fw, tex.get_height()), tint)
	layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Chain: one of your bolts landed at `at` and caught `hits`. With the rune, a
## finisher's forks into lightning there (Every Hit: any bolt's).
func _chain_bolt(a, at: Vector2, hits: Array) -> void:
	var effects: Array = weapon.get("effects", [])
	var fired: Array = []
	var jumps := 0
	var power := 0.0
	var reach := 0.0
	var split := false
	for i in effects.size():
		var f: Dictionary = effects[i]
		if f["id"] != "chain" or not (f["trigger"] == "hit" or (a.finisher and f["trigger"] == "finisher")):
			continue
		if not _counts(i):
			continue
		fired.append(i)
		split = split or f.get("split", false)
		jumps += SwingBuild.CHAIN_JUMPS * int(f["count"])
		power = maxf(power, float(f.get("power", 1.0)))
		reach = maxf(reach, SwingBuild.CHAIN_RANGE * float(f["size"]))
	if fired.is_empty():
		return
	# (A Spectre's copy of the bolt forks too, at its share, in the ghost's colour.)
	var copied: bool = float(a.copy) > 0.0
	# (It costs a little mana, like every passive rune of the staff's.)
	if not copied and not _spend_passive():
		return
	var col: Color = GHOST_COLOR if copied else SwingBuild.FITTINGS["chain"]["color"]
	var skip := {}
	for h in hits:
		if is_instance_valid(h):
			skip[h.get_instance_id()] = true
			break   # only the one it struck: the lightning may go on to the rest of the burst
	ghost_fx = copied
	var made := _chain_lightning(at, skip, mini(jumps, SwingBuild.CHAIN_JUMPS * SwingBuild.MAX_COUNT), reach,
		float(weapon.get("damage", 8.0)) * SwingBuild.CHAIN_DAMAGE * power * (float(a.copy) if copied else 1.0) * (SwingBuild.SPLIT_POWER if split else 1.0), col,
		SwingBuild.SPLIT_WAYS if split else 1)
	ghost_fx = false
	if made > 0 and not copied:
		for i in fired:
			_flash_effect(i)
		_word_up("CHAIN!" if power <= 1.0 else "CHAIN x%s!" % str(snappedf(power, 0.5)).trim_suffix(".0"), col)


## Lightning from `from` to the nearest enemy that isn't in `struck`, then on to
## the next nearest from there, `jumps` times. Returns how many it reached.
func _chain_lightning(from: Vector2, struck: Dictionary, jumps: int, reach: float, dmg: float, col: Color, branches := 1) -> int:
	var taken := struck.duplicate()
	var made := 0
	var heads: Array = [from]
	if branches > 1 and jumps > 0:
		# (Split, version 110: the first jump forks into three branches, and each goes on jumping.)
		heads = []
		for b in branches:
			var to := _chain_jump(from, taken, reach, dmg, col, made)
			if to == Vector2.INF:
				break
			heads.append(to)
			made += 1
		jumps -= 1
	for h: Vector2 in heads:
		var at := h
		for k in jumps:
			var to := _chain_jump(at, taken, reach, dmg, col, made)
			if to == Vector2.INF:
				break
			at = to
			made += 1
	if made > 0:
		chain_jumps += made
		shake = maxf(shake, 4.0)
		Sfx.play(self, "cast", -6.0, 1.8)
	return made


## One jump of the lightning from `at` to the nearest enemy not yet `taken`. Returns where it went (INF: nowhere).
## made: the jumps before it (each is drawn a moment after the one before).
func _chain_jump(at: Vector2, taken: Dictionary, reach: float, dmg: float, col: Color, made: int) -> Vector2:
	var best = null
	var best_d := reach
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.immune or taken.has(e.get_instance_id()):
			continue
		var d: float = e.global_position.distance_to(at) - float(e.radius)
		if d < best_d:
			best_d = d
			best = e
	if best == null:
		return Vector2.INF
	taken[best.get_instance_id()] = true
	var to: Vector2 = best.global_position
	var gap := to - at
	_dealt()
	best.take_hit(dmg, gap.normalized() if gap.length() > 1.0 else Vector2.UP, 70.0, false, col, 0.15, 0.02)
	var arc := _strip("chain_arc", at + Arrow.HEIGHT * 0.5)
	if arc != null:
		arc.rotation = gap.angle()
		arc.scale = Vector2(maxf(gap.length(), 12.0) / (96.0 * Art.PIXEL), 1.0)
		arc.wait = 0.04 * float(made)
	else:
		var line := Fx.new()
		line.kind = "chain"
		line.to = gap
		line.color = col
		line.life = 0.18
		_fx_root().add_child(line)
		line.global_position = at
	var pop := _strip("chain_hit", to + Arrow.HEIGHT * 0.5)
	if pop != null:
		pop.wait = 0.04 * float(made)
	return to


## Nova: a ring bursts out from `at`. Everything inside it is hit and thrown
## outwards. It is an oval, like everything that lies on the floor.
func _nova(size: float, power: float, col: Color, at: Vector2) -> void:
	var rad := Vector2(SwingBuild.NOVA_RADIUS, SwingBuild.NOVA_RADIUS * SwingBuild.NOVA_FLAT) * size
	var centre := at + FEET
	# (The picture is drawn for a ring that reaches 60 art pixels to the sides.)
	if _strip("nova_ring", centre, 0.0, rad.x / (60.0 * Art.PIXEL)) == null:
		var ring := RuneFx.new()
		ring.kind = "ring"
		ring.size = rad.x
		ring.color = col
		ring.life = 0.3
		_fx_root().add_child(ring)
		ring.global_position = centre
	var dmg := _rune_worth("nova") * SwingBuild.NOVA_DAMAGE * power
	_rune_over(func(q): return ((q.global_position + FEET - centre) / (rad + Vector2.ONE * RADIUS)).length_squared() <= 1.0)
	var struck := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var rel: Vector2 = e.global_position + e._feet() - centre
		if (rel / (rad + Vector2.ONE * float(e.radius))).length_squared() > 1.0:
			continue
		_dealt()
		e.take_hit(dmg, rel.normalized() if rel.length() > 4.0 else aim_dir, SwingBuild.NOVA_KNOCK, false, col, SwingBuild.NOVA_STUN, 0.06)
		struck += 1
	shake = maxf(shake, (8.0 if struck > 0 else 4.0) * minf(size, 1.6))
	squash = Vector2(1.08, 0.93)
	Sfx.play(self, "shockwave", -4.0 if struck > 0 else -9.0, 1.3 / sqrt(size))


## Is a Whirlwind being held?
func _whirling() -> bool:
	var list := _abilities()
	return hold_button >= 0 and hold_button < list.size() and str(list[hold_button]["id"]) == "whirlwind"


## The way a held Whirlwind walks with no direction pressed (version 126): toward the mouse, slowing to a stop as it
## comes onto it; on a controller, the way the aim stick is pushed (it stands in for the mouse there), and standing
## where it is with the stick let go.
const WHIRL_STOP := 14.0        # nearer the mouse than this it stands
const WHIRL_FULL := 64.0        # and from this far it goes at its whole speed
func _whirl_way() -> Vector2:
	if input.uses_mouse():
		var to: Vector2 = input.aim_offset if input.kind == "net" else get_global_mouse_position() - global_position
		var far := to.length()
		if far <= WHIRL_STOP:
			return Vector2.ZERO
		return to / far * clampf((far - WHIRL_STOP) / (WHIRL_FULL - WHIRL_STOP), 0.3, 1.0)
	var stick: Vector2 = input.stick_aim
	return stick.normalized() if stick.length() > 0.3 else Vector2.ZERO


## Is Lance's beam being held?
func _beaming() -> bool:
	var list := _abilities()
	return hold_button >= 0 and hold_button < list.size() and str(list[hold_button]["id"]) == "lance"


## Where a beam from here along `dir` stops: at the first enemy on its line, at a
## wall, or at the end of the staff's range. {end, enemy (or null), wall}
func _lance_scan(dir: Vector2, size: float) -> Dictionary:
	var from := global_position
	var reach := float(weapon.get("range", SwingBuild.STAFF_RANGE))
	var wall := false
	var q := PhysicsRayQueryParameters2D.create(from, from + dir * reach, Arrow.WALLS)
	var stop := get_world_2d().direct_space_state.intersect_ray(q)
	if not stop.is_empty():
		reach = from.distance_to(stop["position"])
		wall = true
	var best = null
	var half := SwingBuild.LANCE_WIDTH * size
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.immune:
			continue
		var rel: Vector2 = e.global_position - from
		var along := rel.dot(dir)
		var side := absf(rel.dot(dir.orthogonal()))
		var r: float = float(e.radius) + half
		if side > r or along + r < 0.0:
			continue
		var enter := maxf(along - sqrt(r * r - side * side), 0.0)
		if enter < reach:
			reach = enter
			best = e
	return {"end": from + dir * reach, "enemy": best, "wall": wall and best == null}


## One pulse of the beam along your aim: whoever it is burning into is hurt.
## stage: its strength, 1 to 3. Returns whether it hit someone.
func _lance_pulse(size: float, power: float, col: Color, stage: int, split := false) -> bool:
	# (Split, version 110: three thinner beams in a fan, each weaker.)
	lance_split = split
	if split:
		size *= SwingBuild.SPLIT_SIZE
		power *= SwingBuild.SPLIT_POWER
	var scan := _lance_scan(aim_dir, size)
	lance_at = scan["end"]
	lance_on = scan["enemy"]
	lance_wall = scan["wall"]
	lance_stage = stage
	lance_size = size
	lance_sides = []
	_rune_along(global_position, lance_at, SwingBuild.LANCE_WIDTH * size)
	if split:
		for d: Vector2 in _split_dirs(aim_dir).slice(1):
			var side := _lance_scan(d, size)
			lance_sides.append(side)
			_rune_along(global_position, side["end"], SwingBuild.LANCE_WIDTH * size)
			var o = side["enemy"]
			if o != null:
				_dealt()
				o.take_hit(_rune_worth("lance") * SwingBuild.LANCE_DAMAGE * float(stage) * power, d, 30.0 * float(stage), false, col, 0.12, 0.0)
	var e = scan["enemy"]
	if e == null:
		Sfx.play(self, "cast", -15.0, 0.7 + 0.15 * float(stage))
		return false
	_dealt()
	e.take_hit(_rune_worth("lance") * SwingBuild.LANCE_DAMAGE * float(stage) * power, aim_dir, 30.0 * float(stage), false, col, 0.12, 0.0)
	shake = maxf(shake, 1.5 + 1.5 * float(stage))
	Sfx.play(self, "cast", -10.0, 0.7 + 0.15 * float(stage))
	return true


## Every tick while the beam is held: it follows your aim, so its picture ends
## where it would hit now. When the hold is over the picture goes.
func _update_lance() -> void:
	if not _beaming():
		_end_lance()
		return
	var scan := _lance_scan(aim_dir, lance_size)
	lance_at = scan["end"]
	lance_on = scan["enemy"]
	lance_wall = scan["wall"]
	if lance_split:
		lance_sides = []
		for d: Vector2 in _split_dirs(aim_dir).slice(1):
			lance_sides.append(_lance_scan(d, lance_size))
	if not is_instance_valid(lance_fx):
		lance_fx = _beam_node()
		lance_fx.draw.connect(_draw_lance)


func _end_lance() -> void:
	if is_instance_valid(lance_fx):
		lance_fx.queue_free()
	lance_fx = null


## A layer for a beam's picture: above everything and never dimmed, like the
## other effects. It sits at the world's origin, so it is drawn on in world places.
func _beam_node() -> Node2D:
	var n := Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	n.material = add
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_fx_root().add_child(n)
	n.z_index = 30
	n.global_position = Vector2.ZERO
	return n


func _draw_lance() -> void:
	if not is_instance_valid(lance_fx):
		return
	_draw_beam(lance_fx, _crystal_world(), lance_at + Arrow.HEIGHT * 0.6, lance_stage, lance_size, lance_on != null or lance_wall)
	if lance_split:
		for side: Dictionary in lance_sides:
			_draw_beam(lance_fx, _crystal_world(), (side["end"] as Vector2) + Arrow.HEIGHT * 0.6, lance_stage, lance_size, side["enemy"] != null or side["wall"])


## A beam from `from` to `to`: the art's strip for its strength laid end to end,
## a flare where it starts and (capped) where it burns in.
func _draw_beam(layer: Node2D, from: Vector2, to: Vector2, stage: int, size: float, capped: bool) -> void:
	var d := to - from
	var length := d.length()
	if length < 2.0:
		return
	var name := "lance_beam_%d" % clampi(stage, 1, SwingBuild.LANCE_STAGES)
	var tex := BowArt.fx_texture(name)
	var info := BowArt.fx(name)
	if tex == null or info.is_empty():
		var col: Color = SwingBuild.FITTINGS["lance"]["color"]
		layer.draw_line(from, to, col, (2.0 + 2.0 * float(stage)) * size)
	else:
		var n := maxi(int(info.get("frames", 4)), 1)
		var frame := int(anim_time * float(info.get("fps", 16))) % n
		var fw := float(tex.get_width()) / n
		var fh := float(tex.get_height())
		var o: Array = info.get("origin", [0, fh * 0.5])
		var art_len := length / Art.PIXEL
		layer.draw_set_transform(from, d.angle(), Vector2(Art.PIXEL, Art.PIXEL * size))
		var x := 0.0
		while x < art_len:
			var w := minf(fw, art_len - x)
			layer.draw_texture_rect_region(tex, Rect2(x, -float(o[1]), w, fh), Rect2(frame * fw, 0, w, fh))
			x += fw
		layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_fx_frame(layer, "lance_start", from, 0.8 + 0.2 * float(stage))
	if capped:
		_draw_fx_frame(layer, "lance_end", to, (0.6 + 0.2 * float(stage)) * sqrt(size))


## The frame a looping effect strip is on right now, drawn on `layer` at `at`.
func _draw_fx_frame(layer: Node2D, name: String, at: Vector2, size := 1.0) -> void:
	var tex := BowArt.fx_texture(name)
	var info := BowArt.fx(name)
	if tex == null or info.is_empty():
		return
	var n := maxi(int(info.get("frames", 4)), 1)
	var frame := int(anim_time * float(info.get("fps", 16))) % n
	var fw := float(tex.get_width()) / n
	var o: Array = info.get("origin", [fw * 0.5, tex.get_height() * 0.5])
	layer.draw_set_transform(at, 0.0, Vector2(Art.PIXEL, Art.PIXEL) * size)
	layer.draw_texture_rect_region(tex, Rect2(-float(o[0]), -float(o[1]), fw, tex.get_height()), Rect2(frame * fw, 0, fw, tex.get_height()))
	layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## On Dodge on Lance: one flash of the beam at full strength, there and gone.
func _lance_flash(size: float, power: float, col: Color) -> void:
	var kept := [lance_at, lance_on, lance_wall, lance_stage, lance_size, lance_split, lance_sides]
	var struck := _lance_pulse(size, power * SwingBuild.LANCE_DODGE, col, SwingBuild.LANCE_STAGES)
	var from := global_position + Arrow.HEIGHT
	var to: Vector2 = lance_at + Arrow.HEIGHT * 0.6
	var capped: bool = struck or lance_wall
	# (A beam that is being held keeps its own end.)
	lance_at = kept[0]
	lance_on = kept[1]
	lance_wall = kept[2]
	lance_stage = kept[3]
	lance_size = kept[4]
	lance_split = kept[5]
	lance_sides = kept[6]
	var n := _beam_node()
	n.draw.connect(func() -> void: _draw_beam(n, from, to, SwingBuild.LANCE_STAGES, size, capped))
	var fade := n.create_tween()
	fade.tween_property(n, "modulate:a", 0.0, 0.2)
	fade.tween_callback(n.queue_free)


## Who a Spectre goes to: the teammate you are aiming at, if one is near enough
## and close enough to your aim; otherwise you.
func _spectre_target() -> Node2D:
	var best: Node2D = self
	var best_off := SwingBuild.SPECTRE_CONE
	for p in get_tree().get_nodes_in_group("player"):
		if p == self or not is_instance_valid(p) or p.is_down:
			continue
		var rel: Vector2 = p.global_position - global_position
		if rel.length() > SwingBuild.SPECTRE_AIM or rel.length() < 1.0:
			continue
		var off := absf(aim_dir.angle_to(rel))
		if off < best_off:
			best_off = off
			best = p
	return best


## Calls the Spectre from its button. Every Spectre rune on the staff is one copy
## of each attack: a second rune counts like a Twice, and the longest and
## strongest of them win.
func _summon_spectre(effects: Array) -> void:
	var count := 0
	var time := 0.0
	var power := 0.0
	var bursts := false
	var split := false
	for i in effects:
		var e: Dictionary = weapon["effects"][i]
		count += int(e["count"])
		time = maxf(time, SwingBuild.spectre_time(float(e["size"])))
		power = maxf(power, SwingBuild.spectre_power(float(e.get("power", 1.0))))
		bursts = bursts or "dodge" in e.get("also", [])
		split = split or e.get("split", false)
		_flash_effect(i)
	if split:
		# (Split, version 110: three ghosts, each a third of the attack, spreading out. The Bible: "leave Split off for
		# bosses"; Twice gives two at the usual strength.)
		count = SwingBuild.SPLIT_WAYS
		power *= SwingBuild.SPECTRE_SPLIT
	# On Dodge: a burst worth a bolt of this staff from a half-strength ghost, two from a whole one.
	var burst := _rune_worth("spectre") * SwingBuild.SPECTRE_BURST * power / SwingBuild.SPECTRE_POWER if bursts else 0.0
	var who := _spectre_target()
	who.take_spectre(self, time, power, SwingBuild.SPLIT_WAYS if split else clampi(count, 1, SwingBuild.MAX_COUNT), burst, split)
	_word_up("SPECTRE!" if power < 1.0 else "SPECTRE x2!", GHOST_COLOR)


## A Spectre comes to stand with you, called by `by` (yourself, or a teammate):
## for `time` seconds it copies your basic attacks at `power` of their strength.
## count: how many ghosts (Twice: two).  burst: On Dodge, what each one's burst
## does when you dodge (0: none).
func take_spectre(by: Node2D, time: float, power: float, count: int, burst := 0.0, split := false) -> void:
	if is_down:
		return
	var fresh := spectre_left <= 0.0
	if not fresh and is_instance_valid(spectre_by) and spectre_by != by and spectre_by.spectre_on == self:
		spectre_by.spectre_on = null   # one ghost each: the new one takes the old one's place
	spectre_power = power if fresh or time >= spectre_left else maxf(spectre_power, power)
	spectre_count = count if fresh or time >= spectre_left else maxi(spectre_count, count)
	spectre_burst = burst if fresh or time >= spectre_left else maxf(spectre_burst, burst)
	spectre_split = split if fresh or time >= spectre_left else (spectre_split or split)
	spectre_left = maxf(spectre_left, time)
	spectre_total = spectre_left
	spectre_by = by
	spectre_stamp = by.weapon_stamp
	by.spectre_on = self
	if fresh:
		spectre_born = game_time
		spectre_gone = -9.0
		for off in _spectre_places():
			var arrive := _strip("spectre_appear", global_position + off + FEET)
			if arrive != null:
				arrive.follow = self
				arrive.follow_offset = off + FEET
	Sfx.play(self, "ghost", -5.0, 1.25)


## The Spectre goes: its time is up, you were knocked out, or the staff it came
## from was changed. quiet: no picture or sound.
func _end_spectre(quiet := false) -> void:
	var was := spectre_left > 0.0
	spectre_left = 0.0
	spectre_burst = 0.0
	if is_instance_valid(spectre_by) and spectre_by.spectre_on == self:
		spectre_by.spectre_on = null
	spectre_by = null
	if not was or quiet:
		spectre_gone = -9.0
		return
	spectre_gone = game_time
	for off in _spectre_places():
		var leave := _strip("spectre_appear", global_position + off + FEET)
		if leave != null:
			leave.backwards = true
			leave.follow = self
			leave.follow_offset = off + FEET
	Sfx.play(self, "ghost", -11.0, 0.8)


## How much of its time the Spectre you called has left, 0 to 1 (0: it isn't out).
func spectre_out() -> float:
	if not is_instance_valid(spectre_on) or spectre_on.spectre_by != self or float(spectre_on.spectre_left) <= 0.0:
		return 0.0
	return clampf(float(spectre_on.spectre_left) / maxf(float(spectre_on.spectre_total), 0.1), 0.0, 1.0)


## Where the ghosts stand, from you: one at your shoulder, a second at the other.
func _spectre_places() -> Array:
	if spectre_split and spectre_count >= 3:
		return [spectre_offset, spectre_offset2, spectre_offset3]
	return [spectre_offset, spectre_offset2] if spectre_count > 1 else [spectre_offset]


## On Dodge on Spectre (Darren, 11 November): the ghost dodges with you and
## leaves a burst of ghostly damage where it stood. Two ghosts leave two.
func _spectre_dodge() -> void:
	if spectre_left <= 0.0 or spectre_burst <= 0.0 or is_down:
		return
	var at := global_position
	var dmg := spectre_burst * float(mini(spectre_count, 2))
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.immune:
			continue
		var rel: Vector2 = e.global_position - at
		if rel.length() > SwingBuild.SPECTRE_BURST_RADIUS + float(e.radius):
			continue
		_dealt()
		e.take_hit(dmg, rel.normalized() if rel.length() > 1.0 else Vector2.UP, 260.0, false, GHOST_COLOR, 0.3, 0.03)
	var pop := _strip("burst_hit", at + Arrow.HEIGHT * 0.5, 0.0, SwingBuild.SPECTRE_BURST_RADIUS / 56.0)
	if pop != null:
		pop.modulate = GHOST_COLOR
	var gone := _strip("spectre_appear", at + FEET)
	if gone != null:
		gone.backwards = true
	shake = maxf(shake, 4.0)
	Sfx.play(self, "ghost", -8.0, 1.5)
	if is_instance_valid(spectre_by) and spectre_by.has_method("_spectre_said"):
		spectre_by._spectre_said()


## Your ghost has burst behind a dodge: the rune's slots light up on your staff.
func _spectre_said() -> void:
	var effects: Array = weapon.get("effects", [])
	for i in effects.size():
		if effects[i]["id"] == "spectre" and "dodge" in effects[i].get("also", []):
			_flash_effect(i)


## Every tick: the Spectre's time runs down and its copies that are due go off.
func _run_spectre(delta: float) -> void:
	_run_overflow_echoes()
	if spectre_left > 0.0:
		if spectre_left <= delta or is_down or not is_instance_valid(spectre_by) or int(spectre_by.weapon_stamp) != spectre_stamp:
			_end_spectre()
		else:
			spectre_left -= delta
	if is_down:
		spectre_swings.clear()
		spectre_shots.clear()
		return
	var due: Array = []
	for g in spectre_swings:
		if float(g["at"]) <= game_time:
			due.append(g)
	for g in due:
		spectre_swings.erase(g)
		_ghost_swing(g)
	due = []
	for s in spectre_shots:
		if float(s["at"]) <= game_time:
			due.append(s)
	for s in due:
		spectre_shots.erase(s)
		_spectre_shot(s)


## An arrow or a bolt of yours has just left: a Spectre with you looses it again
## a moment later. fired: the runes its leaving set off (a finisher's).
func _spectre_copies(a, fired: Array) -> void:
	if spectre_left <= 0.0:
		return
	var props := {}
	for k in ["dir", "speed", "left", "damage", "knock", "stun", "freeze", "heavy", "finisher", "kind", "crit", "crit_damage",
			"pierce", "pierce_power", "half_width", "streak", "bolt", "splash", "quiet", "halo", "big"]:
		props[k] = a.get(k)
	for n in spectre_count:
		var one := props.duplicate()
		one["dir"] = _spectre_turn(props["dir"], n)
		spectre_shots.append({"at": game_time + SwingBuild.SPECTRE_DELAY + float(n) * SwingBuild.SPECTRE_GAP, "arrow": one,
			"fired": fired, "power": spectre_power, "stamp": weapon_stamp})


## The Spectre's copy of one arrow or bolt: the same one again along the same
## line, in the ghost's colour, at its share of the damage. It costs no mana.
func _spectre_shot(s: Dictionary) -> void:
	if int(s["stamp"]) != weapon_stamp:
		return
	var props: Dictionary = s["arrow"]
	var share := float(s["power"])
	var a := Arrow.new()
	a.shooter = self
	a.stamp = weapon_stamp
	for k in props:
		a.set(k, props[k])
	a.damage = float(props["damage"]) * share
	a.knock = float(props["knock"]) * GHOST_SHOVE
	a.stun = float(props["stun"]) * GHOST_SHOVE
	a.freeze = float(props["freeze"]) * GHOST_SHOVE
	a.copy = share
	a.color = GHOST_COLOR
	get_parent().add_child(a)
	if str(props["bolt"]) == "":
		a.material = _ghost_glow()
	a.global_position = global_position
	a.reset_physics_interpolation()
	Sfx.play(self, "cast" if str(props["bolt"]) != "" else "bow", -17.0, 1.5)
	if props["finisher"] and not props["quiet"]:
		_trigger("finisher", [], {"power": share, "fired": s["fired"]})


## What _trigger is told when a Spectre's arrow or bolt is doing the triggering.
## (Its copies of runes with Saved Up keep their own count.)
func _copy_ghost(a) -> Dictionary:
	if float(a.copy) <= 0.0:
		return {}
	return {"power": float(a.copy), "fired": [], "counts": true}


## Is the Spectre on screen? It appears partway through its arriving picture
## and stays for the first moments of its leaving one.
func _spectre_shown() -> bool:
	if spectre_left > 0.0:
		return game_time - spectre_born >= 3.0 / 16.0
	return game_time - spectre_gone < 2.0 / 16.0


## Where the Spectre stands: at your shoulder, a little behind, whichever way you
## face. It eases there as you turn.
func _update_spectre(delta: float) -> void:
	var shown := _spectre_shown() and not is_down and rise_timer <= 0.0
	spectre_group.visible = shown
	if spectre_left <= 0.0 and not shown:
		return
	# (Two ghosts stand a little wider apart, one at each shoulder.)
	var side := 30.0 if spectre_count > 1 else 24.0
	var want := (face_dir.orthogonal() * side - face_dir * 9.0) * Vector2(1.0, 0.75)
	spectre_offset = spectre_offset.lerp(want, 1.0 - exp(-9.0 * delta))
	var want2 := (-face_dir.orthogonal() * side - face_dir * 9.0) * Vector2(1.0, 0.75)
	spectre_offset2 = spectre_offset2.lerp(want2, 1.0 - exp(-9.0 * delta))
	var want3 := (-face_dir * 24.0) * Vector2(1.0, 0.75) + Vector2(0, -4)
	spectre_offset3 = spectre_offset3.lerp(want3, 1.0 - exp(-9.0 * delta))
	if not shown:
		return
	spectre_group.show_behind_parent = spectre_offset.y < 0.0
	# It shimmers, and blinks through its last second and a half so you see it going.
	var solid := 0.85 + 0.15 * sin(anim_time * 5.0)
	if spectre_left > 0.0 and spectre_left < 1.5:
		solid = 0.95 if int(spectre_left * 8.0) % 2 == 0 else 0.45
	var scale_px := maxf(floorf(float(get_window().size.y) / 360.0), 1.0)
	(spectre_group.material as ShaderMaterial).set_shader_parameter("px", scale_px)
	(spectre_group.material as ShaderMaterial).set_shader_parameter("strength", solid)
	spectre_layer.queue_redraw()


## The Spectre: your own body and weapon drawn again beside you, once for each
## ghost. (Its CanvasGroup's material turns the whole picture see-through and
## ghost-coloured.)
func _draw_spectre() -> void:
	var b := _body_now()
	var behind: bool = weapon_group.show_behind_parent
	for off in _spectre_places():
		if behind:
			_draw_weapon_on(spectre_layer, off, {})
		_draw_arms_on(spectre_layer, off, "back", Color.WHITE)
		if b.is_empty():
			spectre_layer.draw_circle(off, RADIUS, Color.WHITE)
		else:
			spectre_layer.draw_set_transform((off as Vector2) + (b["at"] as Vector2), b["angle"], b["scale"])
			_draw_body_on(spectre_layer, b, Color.WHITE)
			spectre_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			for slot in WORN_ORDER:      # (what you wear, version 95: its shape is yours)
				_draw_worn_on(spectre_layer, off, b, slot, false, Color.WHITE)
		_draw_arms_on(spectre_layer, off, "mid", Color.WHITE)
		if not behind:
			_draw_weapon_on(spectre_layer, off, {})
		_draw_arms_on(spectre_layer, off, "front", Color.WHITE)


## How far this move reaches from the player's centre.
func _move_reach(info: Dictionary) -> float:
	if not weapon.has("blade"):
		return float(info.get("range", 74.0)) * float(weapon.get("reach", 1.0)) * (1.0 + float(weapon.get("area", 0.0)))
	return _hit_reach() * float(info.get("reach", 1.0))


## The enemies a move catches when swung from here towards `dir`:
## [[distance along the swing, enemy, knock direction]].
func _swing_hits(info: Dictionary, dir: Vector2, reach: float) -> Array:
	var shape := str(info["shape"])
	var half_arc := deg_to_rad(float(info.get("arc", 120.0)) * 0.5)
	var found: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var rel: Vector2 = e.global_position - global_position
		var r: float = e.radius
		var hit := false
		match shape:
			"line":
				var along := rel.dot(dir)
				var side_d := absf(rel.dot(dir.orthogonal()))
				hit = along > -r and along <= reach + r and side_d <= float(info["width"]) + r
			"circle":
				hit = rel.length() <= reach + r
			"impact":
				hit = (rel - dir * reach * IMPACT_AT).length() <= _impact_size(info) + r
			_:
				# The arc only has to touch the enemy's body, not reach its middle.
				var d := rel.length()
				var body := asin(minf(r / maxf(d, 1.0), 1.0))
				hit = d <= reach + r and (d < r + RADIUS or absf(dir.angle_to(rel)) <= half_arc + body)
		if hit:
			var kdir := rel.normalized() if rel.length() > 0.01 else dir
			if shape == "line":
				kdir = dir
			elif shape == "impact":
				# Thrown out from where the head came down.
				var from_patch := rel - dir * reach * IMPACT_AT
				kdir = from_patch.normalized() if from_patch.length() > 6.0 else dir
			found.append([rel.dot(dir) if shape == "line" else rel.length(), e, kdir])
	# A thrust stops after so many enemies, nearest first (the rapier goes through
	# to a second one, the dagger's stab stays in the first).
	if info.has("max_hits") and found.size() > int(info["max_hits"]):
		found.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
		found.resize(int(info["max_hits"]))
	return found


## swing: the swing's shape ({shape, dir, reach, half_arc, width}), to tell whether
## it reaches a Weak Point mark on the enemy. Empty for anything that isn't a swing.
## ghost: Ghostwield's copy of a hit, in the ghost's colour (it leaves marks alone:
## a mark is for your own sword).
## spark: an effect strip to show where it lands in place of the blade's spark
## (an arrow's). A crit always gets the crit spark.
func _hit_enemy(e, dmg: float, kdir: Vector2, knock: float, stun := 0.12, freeze := 0.05, swing := {}, ghost := false, shot = null) -> void:
	if gear != null:
		gear.dealt(self)      # (the Hearthstone Pebble warms only out of the fight)
	unique_fx.hitting(e)
	Threat.dealer = self          # (threat.gd: who hurt it)
	if "last_hit_by" in e:
		e.last_hit_by = self      # (whose kill it is, if this is the blow that kills it)
	# What this hit counts for against a brute's shield (version 130, the Bible: any weapon hit 1, a hammer's finisher
	# 2; a rune's effect is counted by the brute, once a use).
	if "blow_weight" in e:
		e.blow_weight = _blow_weight(shot)
	# A blow of a combo (version 127, Darren: enemies "running away constantly"): it holds an ordinary enemy at least
	# HIT_HOLD and pushes it only HIT_PUSH of the way, so it stays in reach for the next one; the finisher pushes it the
	# whole way. Arrows and bolts keep their own. Every hit keeps it from backing off for a moment (`pressed`).
	if shot == null:
		stun = maxf(stun, EnemyScript.HIT_HOLD)
		if not finishing:
			knock *= EnemyScript.HIT_PUSH
	if "pressed" in e:
		e.pressed = EnemyScript.PRESSED
	# The role trees' perks that change what this hit is worth: only your own (a ghost's and a rune's are not). A melee
	# finisher is told by `finishing`; an arrow or a bolt carries whether it is one.
	var mine: bool = roles != null and not ghost and (shot == null or str(shot.rune) == "")
	var fin: bool = mine and (finishing if shot == null else (bool(shot.finisher) and not ("quiet" in shot and bool(shot.quiet))))
	if mine:
		dmg *= roles.worth(self, e, fin)
	# An epic main part's element (version 121): "of Stone" hits what carries a shield harder, "of Wind" what flies.
	if float(weapon.get("vs_shield", 0.0)) > 0.0 and e.has_method("carries_shield") and e.carries_shield():
		dmg *= 1.0 + float(weapon["vs_shield"])
	if float(weapon.get("vs_flying", 0.0)) > 0.0 and e.has_method("flies") and e.flies():
		dmg *= 1.0 + float(weapon["vs_flying"])
	var was_hp: float = float(e.hp) if "hp" in e else 0.0
	# A Weak Point mark turns this hit into a big crit, whoever's mark it is.
	var mark: Dictionary = {}
	if not swing.is_empty() and not e.weak_marks.is_empty():
		var spot_at: Vector2 = e.global_position
		for m in e.weak_marks:
			if e.weak_reached(m, global_position, swing):
				spot_at = e.global_position + (e.weak_spot_drawn(m) if e.weak_big() else Vector2(0, -e.radius * 0.5))
				break
		mark = e.pop_weak_mark(global_position, swing)
		if not mark.is_empty():
			_forget_mark(mark)
			var bonus := (WEAK_CRIT - 1.0) * float(mark["power"]) + maxf(float(weapon.get("crit_damage", SwingBuild.BASE_CRIT_DAMAGE)) - SwingBuild.BASE_CRIT_DAMAGE, 0.0)
			var col: Color = SwingBuild.FITTINGS["weak_point"]["color"]
			e.take_hit(dmg * (1.0 + bonus), kdir, knock, true, col, maxf(stun, 0.3), maxf(freeze, 0.09))
			# (The break is the hit's spark: it plays in place of the usual crit spark.)
			Art.play_piece(self, "weak_break", spot_at, 0.0, 1.0 + 0.25 * minf(float(mark["power"]), 3.0))
			shake = maxf(shake, 9.0 + 2.0 * minf(float(mark["power"]), 3.0))
			hit_pause = maxf(hit_pause, 0.05)
			Sfx.play(self, "finisher", -3.0, 1.5)
			_word_up("WEAK POINT!", col)
			_apply_elements(e, dmg * (1.0 + bonus))
			if mine:
				roles.landed(self, e, true, fin, was_hp)
			return
	# An arrow carries its bow's luck with it (`shot` is the arrow): the weapon in
	# the hand may have changed while it flew.
	var crit_chance := float(shot.crit) if shot != null else float(weapon.get("crit", 0.05)) + _gift("crit")
	var crit_times := float(shot.crit_damage) if shot != null else float(weapon.get("crit_damage", 1.5))
	var punish: float = roles.crit_more(self, e, shot) if mine else 0.0      # (Punish)
	var luck := Sim.chance()
	var crit := luck < crit_chance + punish
	if crit and luck >= crit_chance:
		roles.worked_p(self, "punish")      # (it is Punish that made this one a crit)
	var final := dmg * (crit_times if crit else 1.0)
	e.take_hit(final, kdir, knock, crit, GHOST_COLOR if ghost else weapon.get("hit_color", Color.WHITE), stun, freeze)
	# (Hot Streak, Achilles Heel and Execution, once it has landed.)
	if mine:
		roles.landed(self, e, crit, fin, was_hp)
	# A spark where the blade lands, thrown the way the hit goes.
	var spark_at: Vector2 = e.global_position - kdir * float(e.radius) * 0.4
	var spark: Node2D = null
	if shot != null and not crit:
		spark = _strip("bolt_hit" if shot.bolt != "" else "arrow_hit", spark_at + Arrow.HEIGHT * 0.5, kdir.angle())
		if spark != null and shot.bolt != "":
			spark.modulate = shot.color
	elif _is_hammer() and not crit and not ghost:
		spark = Art.play_piece(self, "hammer_hit", spark_at, kdir.angle())
	if spark == null:
		spark = Art.play_piece(self, "hit_spark_crit" if crit else "hit_spark", spark_at, kdir.angle())
	if ghost and spark != null:
		spark.material = _ghost_glow()
	_apply_elements(e, final)


# --- Swing path runes -----------------------------------------------------------
# A rune fires on its trigger (finisher, hit, kill). Twice queues repeats a beat
# apart. Identical runes firing at the same moment merge into one bigger effect.

## Returns the runes it set off (their places in the sword's effects).
## ghost: Ghostwield's copy of a swing is doing the triggering, {power, fired}:
## the runes go off again at that share of their strength, as ghosted effects.
func _trigger(trigger: String, hits: Array, ghost: Dictionary = {}) -> Array:
	var fired: Array = []
	var effects: Array = weapon.get("effects", [])
	for i in effects.size():
		var e: Dictionary = effects[i]
		if e["trigger"] != trigger and not (trigger in e.get("also", [])):
			continue
		# The bow's passive runes don't fire like this (see "The bow's runes"): only
		# a dodge sends a Ricochet through here.
		# Nor do Momentum and Stagger, which build hit by hit (see "The hammer's runes").
		# Nor does Overflow, and a Chain forks where a bolt lands (see "The staff's runes").
		if e["id"] in ["pierce", "steady_aim", "momentum", "stagger", "overflow"] or (e["id"] in ["ricochet", "chain"] and trigger != "dodge"):
			continue
		# Saved Up: count the triggers and only fire on every third one. The ghost
		# doesn't count: it copies a saved-up rune when the swing it copies set it off.
		# (A Spectre's arrow or bolt lands in its own time, so those keep their own count.)
		var every := int(e.get("every", 1))
		if every > 1:
			if not ghost.is_empty() and not ghost.get("counts", false):
				if not (i in ghost.get("fired", [])):
					continue
			else:
				var key := i if ghost.is_empty() else -1 - i
				rune_counts[key] = int(rune_counts.get(key, 0)) + 1
				if int(rune_counts[key]) % every != 0:
					continue
		# A staff's passive rune costs a little mana each time it goes off, and
		# without the mana it doesn't (Darren, 21 November). An active rune's On
		# Dodge and a Spectre's copy are free.
		if ghost.is_empty() and str(FITTINGS_TRIGGER(e)) != "active" and not _spend_passive():
			continue
		fired.append(i)
		var power := float(e.get("power", 1.0)) * (1.0 if ghost.is_empty() else float(ghost["power"]))
		# (Twice on Weak Point is two marks from one firing, not two firings.)
		# (And on Ricochet it is two jumps, not two arrows.)
		# (On Dodge on Hook: its quick chain goes out as the dodge ends, so what it
		# drags comes to where you now stand.)
		var wait := DODGE_TIME if trigger == "dodge" and str(e["id"]) == "hook" else 0.0
		for n in (1 if _fires_once(str(e["id"])) else int(e["count"])):
			_queue_rune(i, game_time + wait + n * _repeat_gap(str(e["id"]), trigger), float(e["size"]), hits, power, false, trigger, not ghost.is_empty(), n)
	return fired


## held: one turn of a hold rune (it follows the spin, and only the first turn is named).
## why: what set it off ("finisher", "hit", "kill", "dodge", or "" for its button).
## ghost: Ghostwield's copy of the rune (kept apart from the real one).
## nth: which go of a Twice this is, from 0 (Hook's second chain takes another enemy).
## What sets a rune off as it is made ("active" for one that sits on a button,
## whatever a thread has added to it).
static func FITTINGS_TRIGGER(e: Dictionary) -> String:
	return str(SwingBuild.FITTINGS[str(e["id"])]["trigger"])


func _queue_rune(effect: int, at: float, size: float, hits: Array, power := 1.0, held := false, why := "", ghost := false, nth := 0) -> void:
	var id: String = weapon["effects"][effect]["id"]
	# (where: the place the swing that set it off landed, for an Aftershock.)
	for q in rune_queue:
		if q["effect"] != effect and weapon["effects"][q["effect"]]["id"] == id and absf(float(q["at"]) - at) < 0.03 and q["held"] == held and q["ghost"] == ghost:
			q["size"] = minf(maxf(float(q["size"]), size) * 1.3, SwingBuild.MAX_SIZE)
			q["power"] = float(q["power"]) + power
			q["merged"].append(effect)
			return
	rune_queue.append({"at": at, "effect": effect, "size": size, "power": power, "hits": hits.duplicate(), "merged": [], "held": held, "why": why, "ghost": ghost, "where": last_impact, "nth": nth})


func _run_rune_queue() -> void:
	var due: Array = []
	for q in rune_queue:
		if float(q["at"]) <= game_time:
			due.append(q)
	for q in due:
		rune_queue.erase(q)
		_fire_rune(q)


## Called by main whenever an enemy dies.
## A number was changed in the lab: take the new health (the same share of it
## as before), and no more mana or dodges than there now are.
func lab_changed() -> void:
	var frac := hp / max_hp if max_hp > 0.0 else 1.0
	max_hp = MAX_HP
	hp = max_hp * frac
	mana = minf(mana, mana_cap())
	dodge_charges = mini(dodge_charges, dodge_most())


func on_kill(where: Vector2 = Vector2.INF) -> void:
	last_kill_pos = where if where != Vector2.INF else global_position
	_trigger("kill", [])


## The dodge back now, all of it (a Striker's Third Wind, a Warden's Tempered).
func dodge_full() -> void:
	if dodge_charges < dodge_most():
		dodge_charges = dodge_most()
		dodge_refill = 0.0
		dodge_back_at = game_time


func _flash_effect(effect: int) -> void:
	var e: Dictionary = weapon["effects"][effect]
	if roles != null:
		roles.rune_off(self, str(e["id"]))      # (Mending Runes: a rune that covers no ground)
	slot_flash[int(e["slot"])] = game_time
	for s in e["band_slots"] + e.get("relayed", []):
		slot_flash[int(s)] = game_time
		var spark := _strip("band_spark", _slot_world(int(s)))
		if spark != null:
			spark.follow = self
			spark.follow_offset = spark.global_position - global_position


## Shockwave is a light hit that shoves (Darren, 10 November: a strong wave would
## have everyone fighting from range). It was 1.1 times the blade's damage.
static var SHOCKWAVE_DAMAGE := 0.4
static var HOOK_DAMAGE := 0.3
static var HOOK_REACH := 260.0     # how far away its chain takes hold of an enemy
static var HOOK_STUN := 0.5          # the enemy it drags can't act for this long: about as long as the drag takes
static var HOOK_TUG := 60.0          # a boss is too heavy to drag: the chain pulls you this far towards it instead
const HOOK_AIM := 300.0              # picking its enemy: being a radian off the aim counts as this many px further away
const HOOK_STOP := 31.0              # the dragged enemy stops with its edge about this far from your middle
const HOOK_KEEP := 34.0              # a tug never brings you nearer than this to the boss's edge
const HOOK_TUG_TIME := 0.15          # how long a tug takes
static var WHIRLWIND_DAMAGE := 0.6   # for each turn (Darren's lab, version 57; was 0.9)


func _fire_rune(q: Dictionary) -> void:
	if int(q["effect"]) >= weapon.get("effects", []).size():
		return
	# A ghosted effect (Ghostwield's copy of a passive rune) is the same effect in
	# the ghost's colour: everything put on screen while this is set gets tinted.
	ghost_fx = q.get("ghost", false)
	_fire_rune_now(q)
	ghost_fx = false


# --- Split (version 110) -----------------------------------------------------------------------------------------
# The thread found in the Old Quarry. It splits a rune's effect, never the swing, into three weaker copies that fan out;
# each rune does it its own way (the Bible's lines of 19 November, Quake's of 1 December), so each rune's own code
# asks _split(effect). The numbers are SwingBuild's SPLIT_* (the lab's Threads page).

const SPLIT_SHARDS := 60.0       # Shards: the three bursts spray this many degrees apart
var split_later: Array = []      # Split's pieces still to come: Snipe's later shots, a Whirlwind's small ones [{at, kind, ...}]


## What one hit of this weapon is worth to a rune. An active rune comes round by its own clock, not by how fast you
## swing, so it asks "rune_damage" (SwingBuild.compute): with the types' damage a hit so far apart (22 December 2026) a
## greatsword's Leap would otherwise hit five times as hard as a dagger's. A passive rune goes off as your blows land,
## so it stays a share of the blow.
func _rune_worth(id: String) -> float:
	var hit := float(weapon.get("damage", 8.0))
	return float(weapon.get("rune_damage", hit)) if str(SwingBuild.FITTINGS.get(id, {}).get("trigger", "")) == "active" else hit


## Is the rune at `effect` split?
func _split(effect: int) -> bool:
	var effects: Array = weapon.get("effects", [])
	return effect >= 0 and effect < effects.size() and effects[effect].get("split", false)


## The three ways a split effect fans out along `dir`, the middle one first, `step` apart (SPLIT_SPREAD's degrees).
func _split_dirs(dir: Vector2, step := -1.0) -> Array:
	var turn := deg_to_rad(SwingBuild.SPLIT_SPREAD) if step < 0.0 else step
	return [dir, dir.rotated(-turn), dir.rotated(turn)]


## Three spots round `at`, a third of a turn apart, `reach` (across, down) from it, the first the way you aim.
func _split_spots(at: Vector2, reach: Vector2) -> Array:
	var out: Array = []
	for k in SwingBuild.SPLIT_WAYS:
		var d := aim_dir.rotated(TAU * float(k) / float(SwingBuild.SPLIT_WAYS))
		out.append(at + Vector2(d.x * reach.x, d.y * reach.y))
	return out


## The `n` enemies nearest `at` whose edge is within `reach` of it, nearest first, leaving out those in `skip`.
func _nearest_enemies(at: Vector2, n: int, reach: float, skip: Array = []) -> Array:
	var found: Array = []
	if n <= 0:
		return found
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.immune or e in skip:
			continue
		var d: float = e.global_position.distance_to(at) - float(e.radius)
		if d <= reach:
			found.append([d, e])
	found.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var out: Array = []
	for f in found.slice(0, n):
		out.append(f[1])
	return out


## Another arrow or bolt like `a`, going `dir` from where `a` is now (it has hit what `a` has hit).
const ARROW_KEYS := ["speed", "left", "damage", "knock", "stun", "freeze", "heavy", "finisher", "kind", "crit", "crit_damage", "pierce",
	"pierce_power", "half_width", "streak", "bolt", "splash", "small", "quiet", "halo", "big", "rune", "color", "slow", "slow_time", "through",
	"flown", "hit_flown", "copy"]

func _copy_arrow(a, dir: Vector2) -> Node2D:
	var c := Arrow.new()
	c.shooter = self
	c.stamp = a.stamp
	for k in ARROW_KEYS:
		c.set(k, a.get(k))
	c.dir = dir
	c.struck = (a.struck as Dictionary).duplicate()
	get_parent().add_child(c)
	c.global_position = a.global_position
	c.reset_physics_interpolation()
	return c


## Split's pieces that come a moment later.
func _run_split_later() -> void:
	var due: Array = []
	for x in split_later:
		if float(x["at"]) <= game_time:
			due.append(x)
	for x in due:
		split_later.erase(x)
		if int(x["stamp"]) != weapon_stamp or is_down:
			continue
		match str(x["kind"]):
			"snipe":
				_snipe_shot(float(x["power"]), x["col"], x["dir"], SwingBuild.SPLIT_SPEED)
			"shed":
				_shed_whirlwinds(float(x["size"]), float(x["power"]), x["col"], x.get("ghost", false))


## Split on Whirlwind: as the spin ends, three small whirlwinds drift out from you, each weaker.
func _shed_whirlwinds(size: float, power: float, col: Color, ghost := false) -> void:
	for d: Vector2 in _split_dirs(aim_dir, TAU / 3.0):
		var w := RuneFx.new()
		w.kind = "spin"
		w.by = self
		w.dir = d
		w.spin_side = 1.0 if swing_side <= 0.0 else -1.0
		w.size = 78.0 * float(weapon.get("reach", 1.0)) * size * SwingBuild.SPLIT_SIZE * 0.5
		w.life = SwingBuild.SPLIT_DRIFT_TIME
		w.drift = d * SwingBuild.SPLIT_DRIFT
		w.color = col
		w.damage = _rune_worth("whirlwind") * WHIRLWIND_DAMAGE * power * SwingBuild.SPLIT_POWER
		w.knock = 160.0 * size
		_fx_root().add_child(w)
		if ghost:
			w.material = _ghost_glow()
		w.global_position = global_position
	Sfx.play(self, "cleave", -11.0 if ghost else -7.0, 1.35)


## Snipe's shot, or with Split three faster, weaker ones in quick succession along the same line.
func _snipe_shots(power: float, col: Color, split: bool) -> void:
	if not split:
		_snipe_shot(power, col)
		return
	_snipe_shot(power * SwingBuild.SPLIT_POWER, col, aim_dir, SwingBuild.SPLIT_SPEED)
	for k in range(1, SwingBuild.SPLIT_WAYS):
		split_later.append({"at": game_time + SwingBuild.SPLIT_GAP * float(k), "kind": "snipe", "power": power * SwingBuild.SPLIT_POWER,
			"col": col, "dir": aim_dir, "stamp": weapon_stamp})


## Split on Pierce: at the first enemy the arrow splits into three that fan out, each weaker.
func _split_pierce(a) -> void:
	a.split = ""
	a.pierce_power = float(a.pierce_power) * SwingBuild.SPLIT_POWER
	for d: Vector2 in _split_dirs(a.dir).slice(1):
		var c := _copy_arrow(a, d)
		c.quiet = true
		c.finisher = false
		c.through = 1               # (what it hits is behind the first, so it does what Pierce gives those)
		c.pierce = int(a.pierce) - 1
		c.flown = maxf(float(a.flown), Arrow.HIDE_FIRST)


## Split on Volley: an arrow that hits splits into three weaker ones that fan out past the enemy.
func _split_volley(a, e) -> void:
	for d: Vector2 in _split_dirs(a.dir):
		var b := _rune_arrow("volley_split", d, float(a.damage) * SwingBuild.SPLIT_POWER, a.color)
		b.global_position = e.global_position
		b.reset_physics_interpolation()
		b.kind = a.kind
		b.left = SwingBuild.SPLIT_REACH
		b.knock = 120.0
		b.stun = 0.08
		if a.boulder > 0.0:
			unique_fx.boulder(b, 0.5)
		b.struck = {e.get_instance_id(): true}
		b.flown = Arrow.HIDE_FIRST   # it is drawn from where it splits


## Split on Momentum: at its most, a swing that lands also hits the two enemies nearest what it hit, for a third.
func _momentum_split(hit_list: Array, dmg: float, dir: Vector2) -> void:
	if hit_list.is_empty() or not momentum_rune.get("split", false) or momentum < SwingBuild.MOMENTUM_STEPS:
		return
	var first = hit_list[0]
	if not is_instance_valid(first):
		return
	var col: Color = SwingBuild.FITTINGS["momentum"]["color"]
	for e in _nearest_enemies(first.global_position, SwingBuild.SPLIT_WAYS - 1, SwingBuild.SPLIT_NEARBY, hit_list):
		var gap: Vector2 = e.global_position - first.global_position
		_dealt()
		e.take_hit(dmg * SwingBuild.SPLIT_MOMENTUM, gap.normalized() if gap.length() > 1.0 else dir, 90.0, false, col, 0.08, 0.02)
		var line := Fx.new()
		line.kind = "chain"
		line.to = gap
		line.color = col
		line.life = 0.16
		_fx_root().add_child(line)
		line.global_position = first.global_position
		Art.play_piece(self, "hit_spark", e.global_position, gap.angle())


## Split on Orbit: an orb that strikes splits into three small ones that fly on to the enemies nearest it, each weaker.
func _split_orb(struck, o: Dictionary) -> void:
	var at: Vector2 = struck.global_position
	var near := _nearest_enemies(at, SwingBuild.SPLIT_WAYS, SwingBuild.SPLIT_REACH, [struck])
	var away := at - global_position
	var dirs := _split_dirs(away.normalized() if away.length() > 1.0 else aim_dir, TAU / 3.0)
	for k in SwingBuild.SPLIT_WAYS:
		var to: Vector2 = near[k].global_position if k < near.size() else at + (dirs[k] as Vector2) * SwingBuild.SPLIT_REACH * 0.5
		var zip := _strip("orbit_orb", at + Arrow.HEIGHT * 0.5, 0.0, SwingBuild.SPLIT_SIZE)
		if zip != null:
			zip.life = 0.1
			zip.velocity = (to - at) / 0.1
		if k >= near.size():
			continue
		var e = near[k]
		_dealt()
		e.take_hit(float(o["dmg"]) * SwingBuild.SPLIT_POWER, (to - at).normalized() if to.distance_to(at) > 1.0 else aim_dir, SwingBuild.ORBIT_KNOCK * 0.5,
			false, o["col"], SwingBuild.ORBIT_STUN, 0.03)
		var pop := _strip("orbit_hit", to + Arrow.HEIGHT * 0.5, 0.0, SwingBuild.SPLIT_SIZE)
		if pop != null:
			pop.wait = 0.08


## Split on Spectre: three ghosts spread out, each copying a little to its own side.
func _spectre_turn(dir: Vector2, n: int) -> Vector2:
	if not spectre_split:
		return dir
	return dir.rotated([0.0, -1.0, 1.0][n % 3] * deg_to_rad(SwingBuild.SPLIT_SPREAD))


func _fire_rune_now(q: Dictionary) -> void:
	var effect: int = q["effect"]
	var ghost: bool = q.get("ghost", false)
	if not ghost:
		_flash_effect(effect)
		for m in q["merged"]:
			_flash_effect(m)
	var id: String = weapon["effects"][effect]["id"]
	var size: float = q["size"]
	var power: float = q["power"]
	var col: Color = GHOST_COLOR if ghost else SwingBuild.FITTINGS[id]["color"]
	var dmg := _rune_worth(id)
	match id:
		"shockwave":
			# (Split, version 110: three smaller waves in a spread, each weaker.)
			var split := _split(effect)
			for d: Vector2 in (_split_dirs(aim_dir) if split else [aim_dir]):
				var w := RuneFx.new()
				w.kind = "wave"
				w.by = self
				w.dir = d
				w.size = size * (SwingBuild.SPLIT_SIZE if split else 1.0)
				w.color = col
				w.damage = dmg * SHOCKWAVE_DAMAGE * power * (SwingBuild.SPLIT_POWER if split else 1.0)
				w.knock = 380.0 * w.size
				_fx_root().add_child(w)
				if ghost:
					w.material = _ghost_glow()
				w.global_position = global_position + d * 30.0
				_strip("shockwave_burst", global_position + d * 40.0, 0.0, w.size)
			shake = maxf(shake, (4.0 if ghost else 9.0) * size)
			Sfx.play(self, "shockwave", -10.0 if ghost else -2.0, (1.4 if ghost else 1.0) / sqrt(size))
		"hook":
			# One chain, one enemy (Darren, 19 November). Saved Up doesn't make the
			# chain's own hit stronger: what it drags in arrives stunned. On Dodge's
			# is a quick one, at half strength.
			var dodged: bool = q.get("why", "") == "dodge"
			var saved := int(weapon["effects"][effect].get("every", 1)) > 1
			var share := (power / SwingBuild.SAVED_UP_POWER if saved else power) * (SwingBuild.DODGE_SHARE if dodged else 1.0)
			# (Split, version 110: three chains at three enemies, each bite weaker.)
			var split := _split(effect)
			var bite := dmg * HOOK_DAMAGE * share * (SwingBuild.SPLIT_POWER if split else 1.0)
			var went := _hook(size, bite, saved, col, dodged, int(q.get("nth", 0)) > 0)
			if split:
				for k in SwingBuild.SPLIT_WAYS - 1:
					_hook(size, bite, saved, col, dodged, true)
			if not went:
				return
		"shards":
			# Out of the back of each enemy hit (or from you the way you aim, on a
			# dodge), a cone of metal shards that fly straight.
			var starts: Array = []
			for h in q["hits"]:
				if is_instance_valid(h):
					starts.append(h)
			if starts.is_empty():
				starts.append(self)
			var splinter: bool = weapon["effects"][effect].get("splinter", false)
			# (Split, version 110: they spray three ways, each burst weaker.)
			var split := _split(effect)
			for s in starts:
				for turn: float in ([0.0, -SPLIT_SHARDS, SPLIT_SHARDS] if split else [0.0]):
					_shards(s, size, power * (SwingBuild.SPLIT_POWER if split else 1.0), dmg, col, splinter, turn)
			Sfx.play(self, "cleave", -13.0 if ghost else -6.0, 1.5 if ghost else 1.2)
		"leap":
			if not _leap(size, power, col, _split(effect)):
				return
		"weak_point":
			var count: int = int(weapon["effects"][effect]["count"]) + (q["merged"] as Array).size()
			if not _weak_point(q["hits"], count, size, power, col, ghost, _split(effect)):
				return
		"ghostwield":
			# (Its button calls the ghost straight away, so this is On Dodge.)
			_ghost_dodge_cut(power)
			return
		"ricochet":
			# (An arrow's hit sends its own on, see _ricochet. This is On Dodge: one
			# leaps from you to the nearest enemy.)
			var f: Dictionary = weapon["effects"][effect]
			var split := _split(effect)
			if _bounce(global_position, {}, dmg * SwingBuild.RICOCHET_DAMAGE * power * (SwingBuild.SPLIT_POWER if split else 1.0), mini(int(f["count"]) + (q["merged"] as Array).size(), SwingBuild.MAX_COUNT),
					SwingBuild.RICOCHET_RANGE * size, f.get("splinter", false), col, str(weapon.get("arrows", "wooden_arrows")), SwingBuild.SPLIT_WAYS if split else 0) == 0:
				return
		"volley":
			_volley(size, power * (SwingBuild.DODGE_SHARE if q.get("why", "") == "dodge" else 1.0), col, _split(effect))
		"snipe":
			# On a dodge it is a quick one: not drawn at all, and half of that.
			# (Split, version 110: three faster, weaker shots in quick succession, along the same line.)
			if q.get("why", "") == "dodge":
				_snipe_shots(power * SwingBuild.SNIPE_EARLY * SwingBuild.DODGE_SHARE, col, _split(effect))
			else:
				_snipe_shots(power, col, _split(effect))
				if snipe_perfect:
					_word_up("PERFECT SNIPE!", col)
					return
		"aftershock":
			# Where the swing landed (On Dodge: where the dodge began). Every Hit's are
			# small ones, Saved Up's huge.
			var f: Dictionary = weapon["effects"][effect]
			var dodged: bool = q.get("why", "") == "dodge"
			var patch := size * (SwingBuild.AFTERSHOCK_HUGE if power >= SwingBuild.SAVED_UP_POWER else 1.0)
			if f["trigger"] == "hit" and not dodged:
				patch *= SwingBuild.AFTERSHOCK_SMALL
			var where: Vector2 = dodge_from + FEET if dodged else q.get("where", last_impact)
			if _split(effect):
				# (Split, version 110: three smaller rumbles round the hit, each weaker.)
				for spot: Vector2 in _split_spots(where, Vector2.ONE * SwingBuild.AFTERSHOCK_RADIUS * patch * SwingBuild.SPLIT_SPOT):
					_rumble(spot, patch * SwingBuild.SPLIT_SIZE, dmg * SwingBuild.AFTERSHOCK_DAMAGE * power * SwingBuild.SPLIT_POWER, col)
			else:
				_rumble(where, patch, dmg * SwingBuild.AFTERSHOCK_DAMAGE * power, col)
		"quake":
			# To the 1 December lines (version 107): Twice's echo runs from where the
			# first crack began and along the same line, even if you have moved since;
			# Saved Up's is a huge crack that stuns for longer; On Dodge's is a small
			# one from where the dodge began, at half strength.
			var dodged: bool = q.get("why", "") == "dodge"
			var key := "%d%s" % [effect, " ghost" if ghost else ""]
			var line: Dictionary = quake_lines.get(key, {}) if int(q.get("nth", 0)) > 0 else {}
			if line.is_empty():
				line = {"at": dodge_from if dodged else global_position, "dir": aim_dir}
				quake_lines[key] = line
			var huge := not dodged and int(weapon["effects"][effect].get("every", 1)) > 1
			var grow := SwingBuild.QUAKE_HUGE if huge else (SwingBuild.QUAKE_DODGE_SIZE if dodged else 1.0)
			# (Split, version 110, the 1 December line: the crack forks three ways, fanning out in front, each at about 60%.)
			var split := _split(effect)
			for d: Vector2 in (_split_dirs(line["dir"]) if split else [line["dir"]]):
				_quake(minf(size * grow, SwingBuild.MAX_SIZE * SwingBuild.QUAKE_HUGE), power * (SwingBuild.DODGE_SHARE if dodged else 1.0) * (SwingBuild.SPLIT_POWER if split else 1.0),
					col, line["at"], d, SwingBuild.QUAKE_STUN * (SwingBuild.QUAKE_HUGE_STUN if huge else 1.0))
		"bulwark":
			# (Twice: its burst stuns twice as long.)
			var f: Dictionary = weapon["effects"][effect]
			var times := mini(int(f["count"]) + (q["merged"] as Array).size(), SwingBuild.MAX_COUNT)
			_bulwark(SwingBuild.bulwark_time(size, power, SwingBuild.BULWARK_DODGE if q.get("why", "") == "dodge" else -1.0), SwingBuild.BULWARK_STUN * times, col, _split(effect))
		"orbit":
			_orbit(size, power, col, _split(effect))
		"chain":
			# (A bolt that lands forks by itself, see _chain_bolt. This is On Dodge: the
			# lightning goes out from you.)
			var f: Dictionary = weapon["effects"][effect]
			var jumps := SwingBuild.CHAIN_JUMPS * mini(int(f["count"]) + (q["merged"] as Array).size(), SwingBuild.MAX_COUNT)
			var split := _split(effect)
			if _chain_lightning(global_position, {}, jumps, SwingBuild.CHAIN_RANGE * size, dmg * SwingBuild.CHAIN_DAMAGE * power * (SwingBuild.SPLIT_POWER if split else 1.0), col,
					SwingBuild.SPLIT_WAYS if split else 1) == 0:
				return
		"nova":
			# (On Dodge: a half one where the dodge began.)
			var dodged: bool = q.get("why", "") == "dodge"
			var at: Vector2 = dodge_from if dodged else global_position
			if _split(effect):
				# (Split, version 110: three smaller bursts round you instead of one ring, each weaker.)
				var rad := Vector2(SwingBuild.NOVA_RADIUS, SwingBuild.NOVA_RADIUS * SwingBuild.NOVA_FLAT) * size * SwingBuild.SPLIT_SPOT
				for spot: Vector2 in _split_spots(at, rad):
					_nova(size * SwingBuild.SPLIT_SIZE, power * (SwingBuild.DODGE_SHARE if dodged else 1.0) * SwingBuild.SPLIT_POWER, col, spot)
			else:
				_nova(size, power * (SwingBuild.DODGE_SHARE if dodged else 1.0), col, at)
		"lance":
			if q.get("why", "") == "dodge":
				_lance_flash(size, power, col)
			else:
				# One pulse of the beam. It grows a step for each third of what a full
				# bar of mana pays for, so it builds for as long as the mana lasts.
				var turns := int(_abilities()[hold_button]["turns"]) if _beaming() else int(SwingBuild.FITTINGS["lance"]["turns"])
				var stage := SwingBuild.lance_stage(hold_turns, turns)
				var grew := hold_turns > 1 and stage > lance_stage
				_lance_pulse(size, power, col, stage, _split(effect))
				if hold_turns > 1:
					# (Only the first pulse of a hold is named, and each time it grows.)
					if grew:
						_word_up("LANCE x%d!" % stage, col)
					return
		"spectre":
			# (Its button calls it straight away, so this is On Dodge. That belongs to
			# the ghost, not to this dodge: whoever has it leaves a burst behind when
			# they dodge. See _spectre_dodge.)
			return
		"arrow_rain":
			var wide := SwingBuild.rain_scale(size)
			# (Saved Up: much heavier arrows, and they pin what they hit.)
			var dodged: bool = q.get("why", "") == "dodge"
			var spot: Vector2 = dodge_from if dodged else _aim_point(SwingBuild.RAIN_REACH)
			var time := SwingBuild.RAIN_DODGE_TIME if dodged else float(SwingBuild.FITTINGS[id]["time"])
			if dodged:
				wide *= SwingBuild.RAIN_DODGE_SIZE
			if _split(effect):
				# (Split, version 110: three smaller showers round the marked spot, each weaker.)
				for at: Vector2 in _split_spots(spot, SwingBuild.RAIN_RADIUS * wide * SwingBuild.SPLIT_SPOT):
					_rain(at, time, wide * SwingBuild.SPLIT_SIZE, dmg * SwingBuild.RAIN_DAMAGE * power * SwingBuild.SPLIT_POWER, col, power >= 3.0)
			else:
				_rain(spot, time, wide, dmg * SwingBuild.RAIN_DAMAGE * power, col, power >= 3.0)
		"whirlwind":
			# One full turn. Held on its button, each turn starts where the spin began
			# and turns the same way; fired by a band (Every Hit, On Dodge) it starts
			# at the aim. A held turn shoves less, so enemies stay inside the spin.
			var held: bool = q.get("held", false)
			var start := Vector2.RIGHT.rotated(hold_angle) if held else aim_dir
			var side := hold_side if held else -swing_side
			var w := RuneFx.new()
			w.kind = "spin"
			w.by = self
			w.dir = start
			w.spin_side = side
			w.size = 78.0 * float(weapon.get("reach", 1.0)) * size
			w.life = hold_turn if held else 0.26
			w.color = col
			w.damage = dmg * WHIRLWIND_DAMAGE * power
			w.knock = 300.0 * size * (HOLD_KNOCK if held else 1.0)
			w.from_node = self
			var spin := _strip("whirlwind_spin", global_position, start.angle(), w.size / (36.0 * Art.PIXEL))
			if spin != null:
				spin.follow = self
				spin.fps = float(spin.frames) / w.life   # the strip takes exactly one turn
				# Mirrored, the strip would start behind you: turn it half round so it
				# starts at the aim, the same place the hits start.
				spin.flip = side < 0.0
				if spin.flip:
					spin.angle += PI
				w.drawn = false
			_fx_root().add_child(w)
			w.global_position = global_position
			if held:
				hold_fx = [w, spin]
			elif _split(effect):
				# (Split, version 110: as the spin ends, three small whirlwinds drift out from you. A held one sheds them
				# when the hold ends: see _stop_hold.)
				split_later.append({"at": game_time + w.life, "kind": "shed", "size": size, "power": power, "col": col, "ghost": ghost,
					"stamp": weapon_stamp})
			shake = maxf(shake, (3.5 if held and hold_turns > 1 else 7.0) * size)
			Sfx.play(self, "cleave", -4.0 if not held or hold_turns <= 1 else -9.0, 0.8 if not held else 0.8 + 0.06 * minf(float(hold_turns), 6.0))
			if held and hold_turns > 1:
				return   # only the first turn of a hold is named
	# Name what fired above the player, so it's obvious which rune did what. (A
	# ghosted copy isn't named: the real one just was.)
	if ghost:
		return
	if id == "weak_point":
		_word_up("MARKED", col)
	else:
		# (A Snipe's strength also says how well it was let go, so only Saved Up is named.)
		var shown := power
		if id == "snipe":
			shown = 3.0 if int(weapon["effects"][effect].get("every", 1)) > 1 else 1.0
		elif id in ["quake", "nova", "lance"] and q.get("why", "") == "dodge":
			shown = 1.0   # (a dodge's is a half one: not worth a number)
		_word_up(str(SwingBuild.FITTINGS[id]["name"]).to_upper() + ("!" if shown <= 1.0 else " x%s!" % str(snappedf(shown, 0.5)).trim_suffix(".0")), col)


# --- Active runes ---------------------------------------------------------------

func _abilities() -> Array:
	return weapon.get("abilities", [])


## How much of a button's meter one use takes: all of it for a press rune, one
## turn's worth for a hold rune.
func ability_cost(b: int) -> float:
	var list := _abilities()
	if b >= list.size():
		return 1.0
	return 1.0 / maxf(float(list[b]["turns"]), 1.0) if list[b]["use"] == "hold" else 1.0


## What using this button costs in mana: a staff's active runes (Lance: each
## pulse of the beam). Nothing for any other weapon.
func ability_mana(b: int) -> float:
	var list := _abilities()
	return float(list[b].get("mana", 0.0)) if b < list.size() else 0.0


## Completely recharged? (The meter must be full to START any rune: Darren, 21
## November, "not be usable until they are fully off cooldown, as getting half a
## second of use feels bad".)
func ability_charged(b: int) -> bool:
	return b < _abilities().size() and float(ability_charge[b]) >= 1.0 - 0.0001


## Ready to use: completely recharged, and with the mana for it.
func ability_ready(b: int) -> bool:
	return ability_charged(b) and mana >= ability_mana(b) - 0.0001


## A hold rune that is going can go on for another turn: there is meter left for
## it (Whirlwind) or mana (Lance, which runs on mana and not on a meter).
func _hold_more(b: int) -> bool:
	var list := _abilities()
	if b >= list.size():
		return false
	if list[b].get("drain", false):
		return mana >= ability_mana(b) - 0.0001
	return float(ability_charge[b]) >= ability_cost(b) - 0.0001


## Bulwark's button while its shield is up: like a spin that's going it is in use,
## and only starts to recharge when the shield drops.
func _shield_up(ability: Dictionary) -> bool:
	return bulwark_left > 0.0 and str(ability.get("id", "")) == "bulwark"


## The meters fill back up (not the one whose rune is going, and a hold rune's
## only after a short wait).
func _refill_abilities(delta: float) -> void:
	var list := _abilities()
	for b in ability_charge.size():
		if b >= list.size():
			ability_charge[b] = 1.0
			ability_wait[b] = 0.0
		elif b != hold_button and not _shield_up(list[b]):
			ability_wait[b] = maxf(float(ability_wait[b]) - delta, 0.0)
			if float(ability_wait[b]) <= 0.0:
				ability_charge[b] = minf(float(ability_charge[b]) + delta * (gear.rune_speed(self) if gear != null else 1.0) / float(list[b]["recharge"]), 1.0)      # (the Bandolier)


func _update_abilities(delta: float) -> void:
	var list := _abilities()
	_refill_abilities(delta)
	# The turn that's going: when it ends, the next one starts if the button is
	# still down and there's meter for it.
	if hold_button >= 0:
		if hold_button >= list.size() or frozen or dodge_timer > 0.0 or not armed() or stowed:
			_stop_hold(true)
		else:
			hold_left -= delta
			if hold_left <= 0.0:
				if input.ability_held[hold_button] and _hold_more(hold_button):
					_start_turn(hold_button)
				else:
					_stop_hold(false)
	# A Snipe being drawn: it goes when its button comes up (or has been held too
	# long). A dodge drops it, and it isn't used up.
	if snipe_button >= 0:
		if snipe_button >= list.size() or frozen or dodge_timer > 0.0 or not armed() or stowed:
			snipe_button = -1
		else:
			var before := snipe_t
			snipe_t += delta
			if before < SwingBuild.SNIPE_CHARGE and snipe_t >= SwingBuild.SNIPE_CHARGE:
				# The ring has closed: now is the moment.
				var blink := _strip("snipe_sweet", global_position + SNIPE_RING)
				if blink != null:
					blink.follow = self
					blink.follow_offset = SNIPE_RING
				Sfx.play(self, "click", -6.0, 1.8)
			if not input.ability_held[snipe_button] or snipe_t >= SwingBuild.SNIPE_HOLD:
				_loose_snipe()
	if not rune_shot.is_empty():
		if int(rune_shot["b"]) >= list.size() or frozen or dodge_timer > 0.0 or not armed() or stowed or hands_full:
			rune_shot = {}
		else:
			rune_shot["t"] = float(rune_shot["t"]) + delta
			if float(rune_shot["t"]) >= RUNE_DRAW - 0.0001:
				var b: int = rune_shot["b"]
				rune_shot = {}
				if ability_ready(b):
					_rune_off(b)
					_run_rune_queue()      # this tick: the arrows leave as the string does
	if frozen or not armed() or dodge_timer > 0.0 or hands_full:
		return
	# A rune's button while a tool is in the hand: the weapon comes back to the hand, and the rune goes off.
	if stowed:
		for b in mini(list.size(), ability_charge.size()):
			if input.ability_pressed[b]:
				if unstow.is_valid():
					unstow.call()
				stowed = false
				break
		if stowed:
			return
	for b in mini(list.size(), ability_charge.size()):
		if not input.ability_pressed[b] or hold_button == b or snipe_button == b:
			continue
		if not ability_ready(b):
			ability_denied[b] = game_time
			if ability_charged(b):
				mana_denied = game_time   # recharged, but not the mana for it: the mana bar blinks
			Sfx.play(self, "dodge", -20.0, 0.6)
			continue
		var a: Dictionary = list[b]
		if a["use"] == "charge":
			# Drawing a Snipe drops the shot you were in the middle of.
			if snipe_button < 0:
				rune_shot = {}
				_stop_hold(true)
				_reset_combo()
				hit_pause = 0.0
				snipe_button = b
				snipe_t = 0.0
				bow_from = [pose_angle, pose_hand]
				Sfx.play(self, "swing", -12.0, 0.6)
			continue
		if a["use"] == "hold":
			# Starting a spin drops the swing you were in the middle of.
			_stop_hold(true)
			_reset_combo()
			hit_pause = 0.0
			hold_angle = aim_dir.angle()
			hold_side = -swing_side
			hold_turns = 0
			_start_turn(b)
		elif _is_bow() and RUNE_DRAW > 0.0:
			# The bow is drawn first, then it goes (`rune_shot`). It drops the shot you were in the middle of.
			if not _drawing_rune():
				_reset_combo()
				hit_pause = 0.0
				rune_shot = {"b": b, "t": 0.0}
				bow_from = [pose_angle, pose_hand]
				Sfx.play(self, "swing", -14.0, 0.8)
		else:
			_rune_off(b)


## A press rune goes off: its button's meter and mana are spent and its runes are set going.
func _rune_off(b: int) -> void:
	var a: Dictionary = _abilities()[b]
	ability_charge[b] = 0.0
	ability_used[b] = game_time
	if ability_mana(b) > 0.0:
		mana = maxf(mana - ability_mana(b), 0.0)
		mana_rest = 0.0
	if str(a["id"]) in RUNE_SHOWS and current_step < 0:
		# (These go off at once, as they always did; the body now shows the blow that sends them. Claude's.)
		rune_loosed = game_time
		face_dir = aim_dir
		face_linger = FACE_LINGER
	if a["id"] == "ghostwield":
		_summon_ghost(b, a["effects"])
		return
	if a["id"] == "spectre":
		_summon_spectre(a["effects"])
		return
	for i in a["effects"]:
		var e: Dictionary = weapon["effects"][i]
		var gap := _repeat_gap(str(e["id"]), "")
		for n in (1 if _fires_once(str(e["id"])) else int(e["count"])):
			_queue_rune(i, game_time + n * gap, float(e["size"]), [], float(e.get("power", 1.0)), false, "", false, n)


## Every Hit on an active rune (Darren, 11 November): a swing that lands takes a
## bit off that rune's recharge. One swing counts once, however many enemies it
## catches, so a crowd doesn't hand the ability straight back. Only your own
## swings count, not the ghost sword's copies of them.
func _hit_refund() -> void:
	var list := _abilities()
	for b in mini(list.size(), ability_charge.size()):
		var seconds := float(list[b].get("refund", 0.0))
		if seconds <= 0.0 or b == hold_button or float(ability_charge[b]) >= 1.0:
			continue
		# (Nor for a ghost that is still out: like a spin that's going, it is in use.)
		if b == ghost_button and ghost_left > 0.0:
			continue
		if _shield_up(list[b]) or (str(list[b]["id"]) == "spectre" and spectre_out() > 0.0):
			continue
		ability_charge[b] = minf(float(ability_charge[b]) + seconds / float(list[b]["recharge"]), 1.0)
		ability_refunded[b] = game_time


## One more turn of a hold rune: spends a turn's worth of meter and fires its runes once.
func _start_turn(b: int) -> void:
	var a: Dictionary = _abilities()[b]
	if a.get("drain", false):
		# Lance: each pulse burns mana, and its meter stays full until it stops.
		mana = maxf(mana - ability_mana(b), 0.0)
		mana_rest = 0.0
	else:
		ability_charge[b] = maxf(float(ability_charge[b]) - ability_cost(b), 0.0)
	ability_used[b] = game_time
	hold_button = b
	hold_turn = maxf(float(a["turn"]), 0.05)
	hold_left += hold_turn
	hold_turns += 1
	hold_fx = []
	for i in a["effects"]:
		var e: Dictionary = weapon["effects"][i]
		_queue_rune(i, game_time, float(e["size"]), [], float(e.get("power", 1.0)), true)
	_run_rune_queue()   # this tick, so the blade and the body turn together


## Ends a hold rune. cut: it was stopped mid-turn (a dodge, a knock-out, a new
## sword), so what that turn put on screen goes too.
func _stop_hold(cut: bool) -> void:
	if hold_button < 0:
		return
	_end_lance()
	# (Split on Whirlwind, version 110: a held spin sheds its three small whirlwinds as the hold ends.)
	if hold_button < _abilities().size() and not is_down and not frozen:
		for i in _abilities()[hold_button]["effects"]:
			if int(i) < (weapon.get("effects", []) as Array).size():
				var e: Dictionary = weapon["effects"][i]
				if e["id"] == "whirlwind" and e.get("split", false):
					_shed_whirlwinds(float(e["size"]), float(e.get("power", 1.0)), SwingBuild.FITTINGS["whirlwind"]["color"])
	ability_wait[hold_button] = ABILITY_WAIT
	if hold_button < _abilities().size() and _abilities()[hold_button].get("drain", false):
		# Lance: once the beam stops it needs its whole recharge again.
		ability_charge[hold_button] = 0.0
	hold_button = -1
	hold_left = 0.0
	hold_turns = 0
	if cut:
		for n in hold_fx:
			if is_instance_valid(n):
				n.queue_free()
	hold_fx = []
	# The sword eases back to rest from wherever the spin left it.
	return_from = [pose_angle, pose_hand]
	return_t = RETURN_TIME


## Which way the spin points right now, as an angle.
## (Lance's beam isn't a spin: it points wherever you aim.)
func _hold_angle_now() -> float:
	if _beaming():
		return aim_dir.angle()
	return hold_angle + hold_side * TAU * clampf(1.0 - hold_left / hold_turn, 0.0, 1.0)


# --- Ghostwield -------------------------------------------------------------------

## Calls the ghost sword. Every Ghostwield rune on the sword is one ghost: a
## second rune counts like a Twice, and the longest and strongest of them win.
func _summon_ghost(b: int, effects: Array) -> void:
	var count := 0
	var time := 0.0
	var power := 0.0
	for i in effects:
		var e: Dictionary = weapon["effects"][i]
		count += int(e["count"])
		time = maxf(time, SwingBuild.ghost_time(float(e["size"])))
		power = maxf(power, SwingBuild.ghost_power(float(e.get("power", 1.0))))
		_flash_effect(i)
	ghost_count = clampi(count, 1, SwingBuild.MAX_COUNT)
	ghost_power = power
	ghost_total = maxf(time, 0.1)
	ghost_left = ghost_total
	ghost_button = b
	ghost_born = game_time
	ghost_gone = -9.0
	ghost_swings.clear()
	ghost_show = {}
	var arrive := Art.play_piece(self, "ghost_summon", global_position + _off_hand_point(), _ghost_rest_angle() + PI * 0.5, _ghost_piece_size())
	if arrive != null:
		arrive.follow = self
		arrive.follow_offset = _off_hand_point()
	Sfx.play(self, "ghost", -5.0)
	_word_up("GHOSTWIELD!" if power < 1.0 else "GHOSTWIELD x2!", GHOST_COLOR)


## The ghost sword goes: its time is up, you were knocked out, or the sword
## changed. quiet: no picture or sound (the sword was changed at the forge).
func _end_ghost(quiet := false) -> void:
	if ghost_left <= 0.0 and ghost_swings.is_empty():
		return
	var was_out := ghost_left > 0.0
	ghost_left = 0.0
	ghost_swings.clear()
	ghost_show = {}
	if not was_out or quiet:
		ghost_gone = -9.0
		return
	ghost_gone = game_time
	var leave := Art.play_piece(self, "ghost_fade", global_position + _off_hand_point(), _ghost_rest_angle() + PI * 0.5, _ghost_piece_size())
	if leave != null:
		leave.follow = self
		leave.follow_offset = _off_hand_point()
	Sfx.play(self, "ghost", -11.0, 0.7)


## Every tick: the ghost's time runs down and the copies that are due land.
func _run_ghost(delta: float) -> void:
	if ghost_left > 0.0:
		if ghost_left <= delta or is_down or not armed():
			_end_ghost()
		else:
			ghost_left -= delta
	while not ghost_smears.is_empty() and game_time - float(ghost_smears[0]["t0"]) > SMEAR_LIFE:
		ghost_smears.pop_front()
	var due: Array = []
	for g in ghost_swings:
		if float(g["at"]) <= game_time:
			due.append(g)
	for g in due:
		ghost_swings.erase(g)
		_ghost_swing(g)


## One copy of a swing lands: the same cut from the other side, from where you
## stand now, at the ghost's share of its strength. Then your passive runes go
## off again, as that swing's ghost.
func _ghost_swing(g: Dictionary) -> void:
	var move: String = g["move"]
	var info: Dictionary = MOVES.get(move, MOVES["slash"])
	var dir: Vector2 = g["dir"]
	var side: float = g["side"]
	# (A Spectre's copy comes through here too: it has its own share of the swing
	# it copies, and it is the figure beside you that swings, not a second sword.)
	var spectre: bool = g.get("spectre", false)
	var share := float(g.get("power", ghost_power))
	var dmg := (float(g["dmg"]) if g.has("dmg") else float(weapon.get("damage", 4.0)) * float(info["power"])) * share
	var hit_list: Array = []
	for f in _swing_hits(info, dir, _move_reach(info)):
		_hit_enemy(f[1], dmg, f[2], float(info["knock"]) * GHOST_SHOVE, float(info.get("stun", 0.12)) * GHOST_SHOVE,
			float(info.get("freeze", 0.05)) * GHOST_SHOVE, {}, true)
		hit_list.append(f[1])
		if spectre:
			_add_stagger(f[1], float(info["power"]) * share)
	var curve: Array = info["curve"]
	if not spectre:
		ghost_show = {"t0": game_time, "dir": dir, "side": side, "move": move}
	ghost_smears.append({"t0": game_time, "a0": dir.angle() + float(curve[0]) * side, "a1": dir.angle() + float(curve[1]) * side,
		"center": spectre_offset + _hand_point() if spectre else _off_hand_point(), "dir": dir.angle(), "side": side, "move": move})
	Sfx.play(self, "swing", -19.0, 1.5)
	var ghost := {"power": share, "fired": g["fired"]}
	if g["finisher"]:
		_trigger("finisher", hit_list, ghost)
	if not hit_list.is_empty():
		Sfx.play(self, "hit", -14.0, 1.35)
		_trigger("hit", hit_list, ghost)


## On Dodge on Ghostwield: the ghost cuts along the dodge, through everything
## you pass, whether or not it is out. power: the rune's (Saved Up: a full hit).
func _ghost_dodge_cut(power: float) -> void:
	var a := dodge_from
	var b := dodge_from + dodge_dir * dodge_pace() * DODGE_TIME
	var dmg := _rune_worth("ghostwield") * SwingBuild.ghost_power(power)
	var struck := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var d: float = Geometry2D.get_closest_point_to_segment(e.global_position, a, b).distance_to(e.global_position) - float(e.radius)
		if d <= GHOST_DODGE_WIDTH:
			_hit_enemy(e, dmg, dodge_dir, 120.0, 0.1, 0.03, {}, true)
			struck += 1
	# The cut shows as a streak the length of the dodge with a slash across its
	# middle, in the ghost's colour.
	for piece in [["thrust_smear", a.distance_to(b) / 80.0], ["slash_smear", 0.8]]:
		var cut := Art.play_piece(self, str(piece[0]), a + Vector2(0, -12), dodge_dir.angle(), float(piece[1]))
		if cut != null:
			cut.material = _ghost_glow()
	Sfx.play(self, "swing", -15.0, 1.5)
	if struck > 0:
		Sfx.play(self, "hit", -12.0, 1.35)


static var _ghost_glow_material: ShaderMaterial

## The material that redraws a glowing effect in the ghost's colour.
static func _ghost_glow() -> ShaderMaterial:
	if _ghost_glow_material == null:
		_ghost_glow_material = ShaderMaterial.new()
		_ghost_glow_material.shader = GHOST_GLOW_SHADER
	return _ghost_glow_material


## The arriving and leaving pictures are drawn for a blade about 30 pixels long:
## scaled to the blade in your hand, a little over its size so they flash round it.
func _ghost_piece_size() -> float:
	if not weapon.has("blade"):
		return 1.0
	return clampf(SwordArt.blade_size(str(weapon["blade"]), "hand").y / 26.0, 0.5, 1.3)


## Is the ghost sword on screen? It appears partway through its arriving
## picture and stays for the first moments of its leaving one.
func _ghost_shown() -> bool:
	if ghost_left > 0.0:
		return game_time - ghost_born >= 4.0 / 18.0
	return game_time - ghost_gone < 2.0 / 14.0


## Shards (as Darren set it out on 19 November): when a hit lands, shards burst
## out of the back of the enemy in a cone and fly straight, with no homing, into
## whoever stands behind it. (Until version 33 they jumped to the closest enemy
## and then the next.) Each shard cuts the first enemy on its line, and one burst
## cuts an enemy once however many of its shards reach it: the others fly on
## past. A wall stops a shard. Its line is fixed as it sets off and the cut lands
## when it arrives, counted in game ticks (not a timer), so it lands on the same
## tick on every computer.
static var SHARD_COUNT := 3        # shards in one burst (Every Hit: twice as many, at half strength)
static var SHARD_CONE := 44.0      # how wide a burst fans out, in degrees
static var SHARD_RANGE := 130.0    # how far a shard flies (Wider: further)
static var SHARD_DAMAGE := 0.6    # each shard, in blade hits
const SHARD_SPEED := 1100.0       # px a second
const SHARD_WIDTH := 6.0          # a shard cuts an enemy whose edge it passes this near
var shard_queue: Array = []   # shards in the air that will cut someone: [{at, enemy, dir, dmg, size, col, ghost}]

## from: the enemy that was hit, or you (On Dodge: the burst leaves you the way you aim).
func _shards(from: Node2D, size: float, power: float, dmg: float, col: Color, splinter := false, turn := 0.0) -> void:
	var dir := aim_dir.rotated(deg_to_rad(turn))       # (turn: Split's bursts spray three ways, version 110)
	var start := global_position + dir * 14.0
	var cut := {}
	if from != self:
		var back: Vector2 = from.global_position - global_position
		if back.length() > 0.5:
			dir = back.normalized().rotated(deg_to_rad(turn))
		start = from.global_position + dir * float(from.radius)
		cut[from.get_instance_id()] = true
	var n := maxi(SHARD_COUNT, 1) * (2 if splinter else 1)
	var reach := SHARD_RANGE * size
	var space := get_world_2d().direct_space_state
	# The middle shards first: the ones that fly straightest get first pick.
	var mid := float(n - 1) * 0.5
	var order: Array = range(n)
	order.sort_custom(func(a, b):
		var ka := absf(float(a) - mid)
		var kb := absf(float(b) - mid)
		return ka < kb or (ka == kb and a < b))
	for k in order:
		var d := dir if n == 1 else dir.rotated(deg_to_rad(SHARD_CONE) * (float(k) / float(n - 1) - 0.5))
		var far := reach
		# (The wall is looked for from the middle of whoever was hit: the edge the
		# shard leaves from can already be against it.)
		var wall := space.intersect_ray(PhysicsRayQueryParameters2D.create(from.global_position, start + d * reach, Arrow.WALLS))
		if not wall.is_empty():
			far = clampf((wall["position"] - start).dot(d), 0.0, reach)
		var best = null
		var best_at := INF
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or e.dead or e.immune or cut.has(e.get_instance_id()):
				continue
			var rel: Vector2 = e.global_position - start
			var r := float(e.radius) + SHARD_WIDTH
			var off := absf(rel.cross(d))
			var along := rel.dot(d)
			if off > r or (along < 0.0 and rel.length() > r):
				continue
			var meet := maxf(along - sqrt(r * r - off * off), 0.0)   # where the shard reaches its edge
			if meet <= far and meet < best_at:
				best_at = meet
				best = e
		if best == null:
			_shard_fly(start, start + d * far, col)
			_rune_along(start, start + d * far, SHARD_WIDTH)
			continue
		cut[best.get_instance_id()] = true
		_shard_fly(start, start + d * best_at, col)
		_rune_along(start, start + d * best_at, SHARD_WIDTH)
		shard_queue.append({"at": game_time + best_at / SHARD_SPEED, "enemy": best, "dir": d, "dmg": dmg * SHARD_DAMAGE * power,
			"size": size, "col": col, "ghost": ghost_fx})


## Lands the shards that have arrived.
func _run_shards() -> void:
	var due: Array = []
	for s in shard_queue:
		if float(s["at"]) <= game_time:
			due.append(s)
	for s in due:
		shard_queue.erase(s)
		var e = s["enemy"]
		if not is_instance_valid(e) or e.dead:
			continue
		ghost_fx = s.get("ghost", false)
		_dealt()
		e.take_hit(float(s["dmg"]), s["dir"], 140.0, false, s["col"])
		if _strip("shards_hit", e.global_position, 0.0, float(s["size"])) == null:
			_strip("cleave_echo", e.global_position, 0.0, float(s["size"]))
	ghost_fx = false


## A spinning shard sprite flying from a to b (a plain streak if the art is missing).
func _shard_fly(a: Vector2, b: Vector2, col: Color) -> void:
	var time := maxf(a.distance_to(b) / SHARD_SPEED, 0.03)
	var shard := _strip("shards_shard", a)
	if shard != null:
		shard.life = time
		shard.velocity = (b - a) / time
		return
	var line := Fx.new()
	line.kind = "chain"
	line.to = b - a
	line.color = col
	line.life = 0.16
	_fx_root().add_child(line)
	line.global_position = a


## Leap: jump to an enemy and land at the blade's full reach from it, striking as
## you land. It picks the nearest enemy near your aim, or else the nearest one,
## and not one already leapt to in this burst if there is another (Twice). With nobody in range it
## jumps a short way where you aim. Returns false if it couldn't go at all.
func _leap(size: float, power: float, col: Color, split := false) -> bool:
	if is_down or frozen:
		return false
	if game_time - leap_burst > 1.0:
		leap_targets.clear()
	leap_burst = game_time
	var best = null
	var best_score := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.immune:
			continue
		var rel: Vector2 = e.global_position - global_position
		var d := rel.length()
		if d > LEAP_RANGE * size + float(e.radius):
			continue
		# Someone new beats someone already leapt to in this burst; anyone near the
		# aim beats anyone who isn't; then the nearest.
		var score := d + (0.0 if absf(aim_dir.angle_to(rel)) <= LEAP_AIM else 1000.0) + (5000.0 if e in leap_targets else 0.0)
		if score < best_score:
			best_score = score
			best = e
	var dir := aim_dir
	var travel := LEAP_EMPTY
	if best != null:
		leap_targets.append(best)
		var rel: Vector2 = best.global_position - global_position
		if rel.length() > 0.5:
			dir = rel.normalized()
		# Land so the enemy sits just inside the blade's reach. Already closer than
		# that: hop back out to it.
		var stand := _hit_reach() + float(best.radius) - 12.0
		travel = rel.length() - stand
	_stop_hold(true)
	_reset_combo()
	hit_pause = 0.0
	dodge_timer = 0.0  # a Leap on a dodge takes over the dodge
	# A whole number of ticks, so the jump covers exactly the distance.
	var tick := 1.0 / float(Engine.physics_ticks_per_second)
	var ticks := maxi(roundi(LEAP_TIME / tick), 1)
	lunge_dir = dir * signf(travel) if travel != 0.0 else dir
	lunge_timer = (float(ticks) - 0.5) * tick
	lunge_speed = absf(travel) / (float(ticks) * tick)
	aim_dir = dir
	face_dir = dir
	invuln = maxf(invuln, LEAP_TIME + 0.1)
	leap_landing = {"at": game_time + (float(ticks) - 0.5) * tick, "dir": dir, "size": size, "power": power, "col": col, "hit": best != null, "split": split}
	var trail := _strip("leap_trail", global_position, lunge_dir.angle(), size)
	if trail != null:
		trail.follow = self
	_dust(global_position + FEET)
	Sfx.play(self, "dodge", -8.0, 1.3)
	return true


## The strike at the end of a Leap: one cut in front of you at the blade's reach.
func _run_leap() -> void:
	if leap_landing.is_empty() or game_time < float(leap_landing["at"]):
		return
	var l := leap_landing
	leap_landing = {}
	var dir: Vector2 = l["dir"]
	var size: float = l["size"]
	var col: Color = l["col"]
	_strip("leap_land", global_position + FEET, 0.0, size)
	shake = maxf(shake, 5.0)
	Sfx.play(self, "cleave", -6.0, 1.3)
	if is_down or not l["hit"]:
		return
	var reach := _hit_reach() * (1.0 + 0.25 * (size - 1.0))
	var half_arc := deg_to_rad(70.0)
	var dmg := _rune_worth("leap") * LEAP_DAMAGE * float(l["power"])
	_rune_over(func(q):
		var gap: Vector2 = q.global_position - global_position
		return gap.length() <= reach + RADIUS and (gap.length() < RADIUS * 2.0 or absf(dir.angle_to(gap)) <= half_arc))
	var struck := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var rel: Vector2 = e.global_position - global_position
		if rel.length() <= reach + float(e.radius) and (rel.length() < float(e.radius) + RADIUS or absf(dir.angle_to(rel)) <= half_arc):
			_dealt()
			e.take_hit(dmg, dir, 160.0, false, col, LEAP_STUN, 0.06)
			e.apply_stun(LEAP_STUN)
			Art.play_piece(self, "hit_spark", e.global_position - dir * float(e.radius) * 0.4, dir.angle())
			struck += 1
	if l.get("split", false):
		# Split (version 110): the landing bursts out three ways, a third of a turn apart, each weaker. (Shockwave's
		# wave for now: Leap's own burst is still to be drawn.)
		for d: Vector2 in _split_dirs(dir, TAU / 3.0):
			var w := RuneFx.new()
			w.kind = "wave"
			w.by = self
			w.dir = d
			w.size = size * SwingBuild.SPLIT_SIZE
			w.color = col
			w.damage = dmg * SwingBuild.SPLIT_POWER
			w.knock = 300.0 * w.size
			w.life = 0.3
			_fx_root().add_child(w)
			w.global_position = global_position + d * 20.0
	# The cut shows as a swing: the sword snaps across in front of you.
	if current_step < 0:
		anim_dir = dir
		anim_move = "slash"
		swing_side = 1.0
		_start_smear()
		return_from = [dir.angle() + 0.9, _hand_point()]
		return_t = RETURN_TIME
	if struck > 0:
		shake = maxf(shake, 8.0)
		Sfx.play(self, "hit", -6.0)


## How far a swing reaches from the player's centre (see _do_move).
func _hit_reach() -> float:
	return (_reach_px() + REACH_MARGIN) * SIZE


# --- Weak Point -------------------------------------------------------------------

## Marks enemies: the ones the swing hit, nearest first, or (On Dodge, no hits) the
## enemy the dodge passes closest to. count: how many marks this player can have
## out at once (Twice: two). With marks to spare and one enemy, a big enemy gets a
## second spot. An enemy whose mark was struck by this very swing isn't marked
## again by it. Returns false if nothing was marked.
## ghost: Ghostwield's copy of the rune only marks when you have a mark to spare,
## so its weaker mark never takes the place of a real one.
func _weak_point(hits: Array, count: int, size: float, power: float, col: Color, ghost := false, split := false) -> bool:
	# (Split, version 110: it marks three enemies, the ones nearest the first, each with a smaller crit.)
	var most := clampi(count, 1, SwingBuild.MAX_COUNT) * (SwingBuild.SPLIT_WAYS if split else 1)
	if split:
		power *= SwingBuild.SPLIT_POWER
	if ghost:
		_prune_marks()
		if weak_marks.size() >= most:
			return false
	var targets: Array = []
	for h in hits:
		if is_instance_valid(h) and not h.dead and not h.immune and h.weak_popped > 0.05:
			targets.append(h)
	if hits.is_empty() and game_time - dodge_started < 0.05:
		var passed = _dodge_passes()
		if passed != null:
			targets.append(passed)
	if targets.is_empty():
		return false
	if split:
		for o in _nearest_enemies(targets[0].global_position, SwingBuild.SPLIT_WAYS - targets.size(), SwingBuild.SPLIT_NEARBY, targets):
			if o.weak_popped > 0.05:
				targets.append(o)
	targets.sort_custom(func(a, b): return a.global_position.distance_squared_to(global_position) < b.global_position.distance_squared_to(global_position))
	count = most
	var placed := 0
	var slot := 0
	while placed < count and slot < count:
		var e = targets[slot % targets.size()]
		slot += 1
		var mine := 0
		for pair in weak_marks:
			if pair[0] == e:
				mine += 1
				pair[1]["left"] = e.WEAK_LIFE   # still there: it just lasts longer
		# One mark on a small enemy; a big one can carry a spot for each mark.
		if mine >= (count if e.weak_big() else 1):
			continue
		if slot > targets.size() and not e.weak_big():
			continue
		# The spot is never right in front of you: you have to step round to it.
		var from_enemy: Vector2 = global_position - e.global_position
		var turn := deg_to_rad(Sim.between(80.0, 140.0)) * (1.0 if Sim.chance() < 0.5 else -1.0)
		var m: Dictionary = e.add_weak_mark(index, power, size, from_enemy.angle() + turn)
		weak_marks.append([e, m])
		placed += 1
		Art.play_piece(self, "weak_mark_on", e.global_position + (e.weak_spot_drawn(m) if e.weak_big() else Vector2(0, -e.radius * 0.5)), 0.0, 1.5 if size > 1.0 else 1.0)
	# Only `count` marks at a time: the oldest go.
	_prune_marks()
	while weak_marks.size() > count:
		var old: Array = weak_marks.pop_front()
		if is_instance_valid(old[0]):
			old[0].weak_marks.erase(old[1])
	if placed > 0:
		Sfx.play(self, "hook", -10.0, 1.8)
	return placed > 0


## The enemy a dodge that starts now will pass closest to (null if none is near).
func _dodge_passes():
	var a := global_position
	var b := a + dodge_dir * dodge_pace() * DODGE_TIME
	var best = null
	var best_d := WEAK_DODGE_REACH
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e.immune:
			continue
		var d: float = Geometry2D.get_closest_point_to_segment(e.global_position, a, b).distance_to(e.global_position) - float(e.radius)
		if d < best_d:
			best_d = d
			best = e
	return best


func _prune_marks() -> void:
	for pair in weak_marks.duplicate():
		if not is_instance_valid(pair[0]) or pair[0].dead or not (pair[1] in pair[0].weak_marks):
			weak_marks.erase(pair)


## A mark was struck (by anyone): its owner stops counting it.
func _forget_mark(mark: Dictionary) -> void:
	for p in get_tree().get_nodes_in_group("player"):
		for pair in p.weak_marks.duplicate():
			if is_same(pair[1], mark):
				p.weak_marks.erase(pair)


func _clear_marks() -> void:
	for pair in weak_marks:
		if is_instance_valid(pair[0]):
			pair[0].weak_marks.erase(pair[1])
	weak_marks.clear()


## Plays one of the art's effect strips (art/swing/fx/) at a world position.
func _strip(name: String, where: Vector2, angle := 0.0, size := 1.0) -> Node2D:
	var info := BowArt.fx(name)
	var tex := BowArt.fx_texture(name)
	if tex == null or info.is_empty():
		return null
	var n := SpriteOnce.new()
	n.texture = tex
	n.frames = int(info.get("frames", 1))
	n.fps = float(info.get("fps", 12))
	var o: Array = info.get("origin", [0, 0])
	n.origin = Vector2(o[0], o[1])
	n.angle = angle
	n.size = size
	n.additive = not Art.blends_normal(str(info.get("folder", "swing/fx")), name)
	_fx_root().add_child(n)
	if ghost_fx:
		n.material = _ghost_glow()
	n.global_position = where
	return n


## A strip that goes round you (version 77: the Spectral Bulwark's): its front half on the effects layer, following
## you, and its half behind you (`name`_back, if there is one) under your body. `look`: how strong it is drawn (its
## see-through times this). Returns [front, back or null], or [] if there is no picture.
func _strip_round(name: String, size := 1.0, look := 1.0) -> Array:
	var front := _strip(name, global_position, 0.0, size)
	if front == null:
		return []
	front.follow = self
	front.modulate.a = look
	var back := _strip_behind(name + "_back", size)
	if back != null:
		back.modulate.a = look
	return [front, back]


## A strip drawn under your body, where you are (the half of something round you that is behind you). It is yours,
## so it goes where you go, and like the effects layer it is never dimmed by the dark.
func _strip_behind(name: String, size := 1.0) -> Node2D:
	var info := BowArt.fx(name)
	var tex := BowArt.fx_texture(name)
	if tex == null or info.is_empty():
		return null
	var n := SpriteOnce.new()
	n.texture = tex
	n.frames = int(info.get("frames", 1))
	n.fps = float(info.get("fps", 12))
	var o: Array = info.get("origin", [0, 0])
	n.origin = Vector2(o[0], o[1])
	n.size = size
	n.additive = not Art.blends_normal(str(info.get("folder", "swing/fx")), name)
	n.show_behind_parent = true
	add_child(n)
	n.z_index = 0
	n.material = _ghost_glow() if ghost_fx else (n.material if n.additive else Art.unshaded())
	n.position = Vector2.ZERO
	return n


## Rune effects go on their own layer above the lighting, so they stay bright.
var fx_parent: Node = null

func _fx_root() -> Node:
	return fx_parent if is_instance_valid(fx_parent) else get_parent()


## A word that floats up over the player. Two at once (PAYBACK and MARKED off one finisher) never sit on top of
## each other, nor on a word over an enemy: scripts/fx/words.gd finds each its room.
## Words floating up over the player (a rune's name or what it did, a perk's word, a tool's note): only with the
## lab's switch on (`Words.SHOWN`, versions 113 and 114).
func _word_up(text: String, col: Color) -> void:
	if Words.SHOWN > 0:
		_label(text, col)


## Words floating up over the player, always: only what a potion shows calls it straight (version 114).
func _label(text: String, col: Color) -> void:
	var l := RuneFx.new()
	l.kind = "text"
	l.text = text
	l.color = col
	l.life = 0.7
	_fx_root().add_child(l)
	l.global_position = global_position + Vector2(randf_range(-20, 20), -70.0 * SIZE)


# --- Elements ---------------------------------------------------------------

func _apply_elements(target, dmg: float) -> void:
	var elements: Array = weapon.get("elements", [])
	var combos: Array = weapon.get("combos", [])
	if "fire" in elements:
		target.apply_burn(maxf(1.0, dmg * 0.12), 2.5)
	if "water" in elements:
		target.apply_slow(0.45, 2.0)
	if "lightning" in elements:
		var electrified := "electrified" in combos
		_chain(target, dmg * 0.5, 3 if electrified else 1, electrified)
	if "steam" in combos:
		_steam(target, dmg * 0.4)


## Lightning jumps to the nearest enemy nearby. Electrified jumps further and stuns.
func _chain(from_enemy, dmg: float, jumps: int, stun: bool) -> void:
	var color_key := "electrified" if stun else "lightning"
	var col: Color = WeaponBuild.ELEMENT_COLORS[color_key]
	var hit_ids := {from_enemy.get_instance_id(): true}
	var current = from_enemy
	if stun and is_instance_valid(current) and not current.dead:
		current.apply_stun(0.35)
	for i in jumps:
		var best = null
		var best_d := 150.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or e.dead or hit_ids.has(e.get_instance_id()):
				continue
			var d: float = e.global_position.distance_to(current.global_position)
			if d < best_d:
				best_d = d
				best = e
		if best == null:
			return
		hit_ids[best.get_instance_id()] = true
		var line := Fx.new()
		line.kind = "chain"
		line.to = best.global_position - current.global_position
		line.color = col
		line.life = 0.18
		get_parent().add_child(line)
		line.global_position = current.global_position
		var dir: Vector2 = (best.global_position - current.global_position).normalized()
		_dealt()
		best.take_hit(dmg, dir, 60.0, false, col)
		if stun:
			best.apply_stun(0.5)
		current = best


## Steam bursts around the target and scalds enemies next to it.
func _steam(target, dmg: float) -> void:
	var col: Color = WeaponBuild.ELEMENT_COLORS["steam"]
	var radius := 64.0 * (1.0 + float(weapon.get("area", 0.0)))
	var burst := Fx.new()
	burst.kind = "burst"
	burst.radius = radius
	burst.color = col
	burst.life = 0.3
	get_parent().add_child(burst)
	burst.global_position = target.global_position
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead or e == target:
			continue
		if e.global_position.distance_to(target.global_position) <= radius + e.radius:
			var dir: Vector2 = (e.global_position - target.global_position).normalized()
			_dealt()
			e.take_hit(dmg, dir, 140.0, false, col)


# --- Taking damage ------------------------------------------------------------

## Something of this player's has hurt an enemy (a rune's hit, which does not go through _hit_enemy()).
func _dealt() -> void:
	Threat.dealer = self
	if gear != null:
		gear.dealt(self)
	if roles != null:
		roles.rune_hit(self)


## A rune of this player's covers some ground at this moment (`inside`: does this player stand in it?). A Mender's
## Mending Runes heals the friends who do.
func _rune_over(inside: Callable) -> void:
	if roles != null:
		roles.rune_over(self, inside)


## The same for a strip of ground from `from` along `to`, `half` wide to either side.
func _rune_along(from: Vector2, to: Vector2, half: float) -> void:
	_rune_over(func(q): return Geometry2D.get_closest_point_to_segment(q.global_position, from, to).distance_to(q.global_position) <= half + RADIUS)


## Can an attack hurt this player now? Not while they are untouchable (enemies ask before they strike). An attack
## that finds them in the middle of a dodge has been dodged through: `by`, the enemy whose attack it is (Close Call, a
## Striker's perk).
func can_be_hit(by = null) -> bool:
	if is_down:
		return false
	if invuln <= 0.0:
		return true
	_dodged_through(by)
	return false


## In a dodge's untouchable moment right now (not the moment after a hurt or a landing)? Rattlecrown's grab asks
## (version 126): a dodge during his dive is a miss for the whole of it.
func dodging() -> bool:
	return invuln > 0.0 and game_time - dodge_started <= DODGE_TIME + 0.06


func _dodged_through(by) -> void:
	if roles != null and by != null and game_time - dodge_started <= DODGE_TIME + 0.06:
		roles.dodged(self, by)


## from: where the hit came from (you're knocked away from it).
## by: the enemy whose hit it is, where that is known (a Challenged enemy does less to whoever Challenged it).
## afar: it flew here (a stone, a gob, a ring): not a blow struck up close (Payback counts those).
func take_damage(amount: float, from: Vector2 = Vector2.INF, by = null, afar := false) -> void:
	if is_down:
		return
	if invuln > 0.0:
		_dodged_through(by)
		return
	# Bulwark stops a hit that comes from somewhere. Enough of them break it.
	# (Also with the arena's Invincible switch on, so the rune can be tried there.)
	# (Split, version 110: only a hit from a side one of its three small shields is on.)
	if bulwark_left > 0.0 and from != Vector2.INF:
		var shield := split_shield_for(from) if bulwark_split else -1
		if not bulwark_split or shield >= 0:
			_bulwark_block(from, shield, amount * HURT_SHARE, by)
			return
	if unhurt:
		return
	amount *= HURT_SHARE
	if night != null:
		amount = night.harder(amount, by)      # (in the dark the land's enemies hit harder: version 73)
	if roles != null:
		amount = roles.softened(self, amount, by)
	if gear != null:
		amount = gear.softened(self, amount)      # (the Banner Pin)
		amount = gear.armoured(self, amount)      # (what they wear: version 71)
	if roles != null:
		amount = roles.guarded(self, amount)      # (a Warden's Bodyguard takes some of it)
		amount = roles.through(self, amount)      # (a banked Spark's shield takes the rest while it lasts)
	hp -= amount
	if roles != null:
		roles.struck(self, by, afar)      # (Payback counts it)
	meters.hurt()
	invuln = 0.8
	hurt_flash = 0.12
	shake = maxf(shake, 7.0)
	if hp > 0.0:
		Sounds.body(self, "hurt")
	var away := Vector2.UP
	if from != Vector2.INF and from.distance_to(global_position) > 0.5:
		away = (global_position - from).normalized()
		# (Unmoved: in the middle of a swing or a held rune nothing knocks the Warden back.)
		shove(away * 330.0 * (gear.knock(self) if gear != null else 1.0))      # (the Iron Bracer)
	Art.play_piece(self, "hurt_burst", global_position + Vector2(0, -8), away.angle())
	if gear != null:
		gear.struck(self, by)      # (the Thorn Charm answers; the Hearthstone Pebble goes cold)
	if hp <= 0.0:
		_fall()


## Thrown back at this speed: by a hit, or by a blow that throws harder than most (the brute's bash, the boar's rush,
## Rattlecrown's shockwave). Not a Warden with Unmoved in the middle of a swing or a rune.
func shove(speed: Vector2) -> void:
	if roles == null or not roles.unmoved(self):
		hurt_vel = speed
	else:
		roles.worked_p(self, "unmoved")


## Bodyguard: a share of a teammate's hit lands on this Warden. It hurts as a hit does (Unbroken can save them) but
## knocks nothing back and comes through a dodge.
func take_share(amount: float) -> void:
	if is_down or unhurt or amount <= 0.0:
		return
	if roles != null:
		amount = roles.through(self, amount)
	hp -= amount
	hurt_flash = 0.12
	if hp <= 0.0:
		_fall()


## Health gone: knocked down (or, where that is the rule, straight back at the start). A Warden's Unbroken may
## leave them on 1 health instead.
func _fall() -> void:
	if roles != null and roles.unbroken(self):
		Sounds.body(self, "hurt")
		hp = 1.0      # (and untouchable for a moment: levels.gd's unbroken() sees to it)
		hurt_vel = Vector2.ZERO
		return
	hp = 0.0
	fell_at = global_position
	Sounds.body(self, "down")
	_reset_combo()
	dodge_timer = 0.0
	_end_ghost()
	if carried != "":            # (knocked out in Rattlecrown's hand, or by his throw: nobody has hold of you any more)
		carry("", false, null)
	if auto_respawn and not (lies.is_valid() and bool(lies.call(self))):
		wake()
	else:
		is_down = true
		down_time = 0.0
		down_flip = face_dir.x < 0.0
	knocked_out.emit(self)


## Awake again at spawn_point, whole.
func wake() -> void:
	hp = max_hp
	global_position = spawn_point
	hurt_vel = Vector2.ZERO
	reset_physics_interpolation()
	knocked_out_timer = 2.0
	invuln = 2.0
	if rig != null:
		rig.snap()


## Back on your feet (after a room is cleared, or a restart).
func get_up(at: Vector2 = Vector2.INF, hp_frac := 1.0) -> void:
	if is_down:
		rise_timer = 3.0 / 8.0
	is_down = false
	hp = maxf(hp, max_hp * hp_frac)
	invuln = 1.5
	hurt_vel = Vector2.ZERO
	walk_vel = Vector2.ZERO
	_reset_combo()
	if at != Vector2.INF:
		global_position = at
		reset_physics_interpolation()


func _process(delta: float) -> void:
	# Behind the body when facing away, or when the hand is above the body's centre.
	weapon_group.show_behind_parent = facing8 in ["up", "up_left", "up_right", "left"]
	weapon_group.visible = not is_down and rise_timer <= 0.0
	# The ghost sword is in the other hand: behind the body when that hand is on the far side.
	ghost_group.show_behind_parent = facing8 in ["up", "up_left", "up_right", "right"]
	_keep_ghost_frame()
	if not ghost_frames.is_empty():       # (the new look's replay: behind the body when facing away or side on)
		ghost_group.show_behind_parent = facing8 in ["up", "up_left", "up_right", "left", "right"]
	ghost_group.visible = _ghost_shown() and weapon_group.visible and tool_dir == Vector2.ZERO and not stowed
	anim_time += delta
	if is_down:
		down_time += delta
	_update_pose(delta)
	_update_hold()
	_update_worn()
	if not head_glint.is_empty():
		head_glint[0] += delta
		if head_glint[0] >= Glint.LASTS:
			head_glint = []
	_update_overflow_aura()
	_update_spectre(delta)
	staff_back.queue_redraw()
	staff_front.queue_redraw()
	if is_instance_valid(lance_fx):
		lance_fx.queue_redraw()
	trail_layer.queue_redraw()
	# The outline is one game pixel: as many screen pixels as the window's scale.
	var scale_px := maxf(floorf(float(get_window().size.y) / 360.0), 1.0)
	(weapon_group.material as ShaderMaterial).set_shader_parameter("px", scale_px)
	# The weapons' pictures carry their own outline (version 80), and the agreed holds have no dark ring round them
	# (version 82); a tool's picture still gets one.
	(weapon_group.material as ShaderMaterial).set_shader_parameter("ring", tool_dir != Vector2.ZERO)
	if ghost_group.visible:
		# It shimmers, and blinks through its last two seconds so you see it going.
		var solid := 0.85 + 0.15 * sin(anim_time * 5.0)
		if ghost_left > 0.0 and ghost_left < 2.0:
			solid = 0.95 if int(ghost_left * 8.0) % 2 == 0 else 0.45
		(ghost_group.material as ShaderMaterial).set_shader_parameter("px", scale_px)
		(ghost_group.material as ShaderMaterial).set_shader_parameter("strength", solid)
		ghost_layer.queue_redraw()
	ghost_trail.queue_redraw()
	queue_redraw()
	weapon_layer.queue_redraw()
	under_bright.queue_redraw()
	rim.queue_redraw()
	quiver_tag.queue_redraw()


## A puff of dust at the feet (dodging).
func _dust(where: Vector2) -> void:
	var tex := Art.texture("cave/dust_puff.png")
	if tex == null:
		return
	var n := SpriteOnce.new()
	n.texture = tex
	n.frames = 4
	n.fps = 14.0
	n.origin = Vector2(8, 10)
	get_parent().add_child(n)
	n.z_index = 0
	n.global_position = where


## The nearest of the 4 ways for a new way to look. On the slant between two of them the front and back views are kept
## until the side is clearly nearer (SIDE_MORE), so a thumb held there on a stick doesn't flick the body to and fro.
const SIDE_MORE := 1.12


func _facing_kept(way: Vector2) -> String:
	var near := _facing_of(way)
	if near in ["left", "right"] and facing in ["up", "down"] and absf(way.x) < absf(way.y) * SIDE_MORE:
		return "down" if way.y > 0.0 else "up"
	return near


## Is the new look's picture mirrored for this way to look? (Version 166, Darren: "player doesnt walk visually correct
## when moving down left and up right".) The approved art has three views: from the front, turned a little to the RIGHT
## of the screen; from the side, looking right; and from behind, turned a little to the LEFT. So walking down-left and
## up-right he was turned away from where he went. The front view is mirrored for down-left and the back view for
## up-right, as the side view always was for left. It turns at LEAN_ON off straight and back at LEAN_OFF.
const LEAN_ON := 0.38
const LEAN_OFF := 0.2


func _mirrored(way: Vector2) -> bool:
	if facing == "left" or facing == "right":
		return facing == "left"
	var slant := way.normalized().x * (-1.0 if facing == "down" else 1.0)
	return slant > (LEAN_OFF if body_left else LEAN_ON)


## The nearest of 8 directions. Diagonals cover the middle 45 degrees between axes.
static func _facing8_of(d: Vector2) -> String:
	var a := fposmod(d.angle(), TAU)
	var i := int(roundf(a / (PI / 4.0))) % 8
	return ["right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right"][i]


static func _facing_of(d: Vector2) -> String:
	if absf(d.x) > absf(d.y):
		return "right" if d.x > 0.0 else "left"
	return "down" if d.y > 0.0 else "up"


# --- Drawing ------------------------------------------------------------------



func _draw() -> void:
	var blink := invuln > 0.0 and dodge_timer <= 0.0 and int(invuln * 20.0) % 2 == 0
	var b := _body_now()
	if not b.is_empty():
		var tint := Color(0.55, 0.55, 0.62) if b.get("grey", false) else _flash_tint()
		draw_set_transform(b["at"] * SIZE, b["angle"], b["scale"] * SIZE)
		_draw_body_on(self, b, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if carried == "grabbed" and carried_grip != null and b.get("anim", "") == "carried":
			# His fingers round the waist, over the body (the art's hand layer, centred on his fist).
			var px := _body_px() * SIZE
			var mid: Vector2 = (b["at"] as Vector2) * SIZE - Vector2((5.0 if carried_flip else -5.0) * px, 0.0)
			draw_set_transform(mid, 0.0, Vector2(px if carried_flip else -px, px))
			draw_texture(carried_grip, -carried_grip.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# Stand-in body: a circle with eyes showing which way it faces.
	var body := Color(1, 1, 1) if blink else color
	if dodge_timer > 0.0:
		body = color.lightened(0.4)
		body.a = 0.6
	draw_circle(Vector2.ZERO, RADIUS, body)
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 28, color.darkened(0.45), 2.5)
	if facing != "up":
		var eye := Color(0.08, 0.1, 0.16)
		if facing == "down":
			draw_rect(Rect2(Vector2(-6, 2), Vector2(3, 5)), eye)
			draw_rect(Rect2(Vector2(3, 2), Vector2(3, 5)), eye)
		else:
			var x := 7.0 if facing == "right" else -10.0
			draw_rect(Rect2(Vector2(x, -3), Vector2(3, 5)), eye)


# --- Carried (version 122): Rattlecrown has hold of this player, has thrown them, or they are getting up ---------
# rattlecrown.gd says so with `carry`, puts the player with `carried_at` each tick and ends the flight with `land`.
# While `carried` is set the controls do nothing, nothing hurts, and the body is drawn from the art thread's
# approved frames (art/body/grabbed/, tools/new_art/cut_grabbed.py): no weapon, as approved.

const GRABBED := "body/grabbed/grabbed.json"
const LAND_UP := 0.5                   # after the stun: getting up, which walking cuts short
static var LAND_STUN := 0.5            # seconds on the floor after being thrown

var carried := ""                      # "", "grabbed", "thrown" or "landing"
var carried_t := 0.0                   # seconds into it
var carried_flip := false              # drawn mirrored (the frames face right; a held player faces him)
var carried_lift := 0.0                # how far above the ground point the body is drawn (world units)
var carried_grip: Texture2D            # his fingers, drawn over the body while he holds it
var _carried_seen := 0.0               # seconds since whoever carries this player last said where


## A sheet of this body ("body/man_walk_down.png") in this character's colours and haircut.
func dressed(rel: String) -> Texture2D:
	if _plain_look:
		return Art.texture(rel)
	var tex = _dressed.get(rel)
	if tex == null:
		tex = Look.texture(rel, look)
		_dressed[rel] = tex
	return tex


## Whose frames this character is drawn with while carried (the old crew borrow the man's).
func carried_who() -> String:
	return character if Art.json(GRABBED).get("strips", {}).has("%s_grabbed_east" % character) else "man"


func carry(how: String, flip: bool, grip: Texture2D) -> void:
	if how != "" and carried == "":
		_stop_hold(true)
		snipe_button = -1
		rune_shot = {}
		current_step = -1
		dodge_timer = 0.0
		lunge_timer = 0.0
	carried = how
	carried_t = 0.0
	carried_flip = flip
	carried_grip = grip
	_carried_seen = 0.0
	if how == "":
		carried_lift = 0.0
	walk_vel = Vector2.ZERO
	hurt_vel = Vector2.ZERO
	queue_redraw()


## Whoever carries this player puts their ground point here, the body `lift` above it, `age` seconds in.
func carried_at(ground: Vector2, lift: float, age: float) -> void:
	global_position = ground - FEET * SIZE
	carried_lift = lift
	carried_t = age
	_carried_seen = 0.0
	reset_physics_interpolation()


## Thrown, and down on the floor: the landing's hurt, then LAND_STUN seconds before the controls come back.
func land(damage: float, from: Vector2, by) -> void:
	carried = "landing"
	carried_t = 0.0
	carried_lift = 0.0
	carried_grip = null
	invuln = 0.0
	take_damage(damage, from, by)
	hurt_vel = Vector2.ZERO
	if is_down:
		carried = ""


func _tick_carried(delta: float) -> void:
	walk_vel = Vector2.ZERO
	hurt_vel = Vector2.ZERO
	velocity = Vector2.ZERO
	invuln = maxf(invuln, 0.12)
	if carried == "landing":
		carried_t += delta
		if carried_t >= float(LAND_STUN) + LAND_UP or (carried_t >= float(LAND_STUN) and input != null and input.move.length() > 0.3):
			carried = ""
	else:
		_carried_seen += delta
		if _carried_seen > 0.6:            # (whoever held this player is gone)
			carry("", false, null)
	queue_redraw()


func _carried_now() -> Dictionary:
	var book: Dictionary = Art.json(GRABBED)
	var s: Dictionary = book.get("strips", {}).get("%s_%s_east" % [carried_who(), carried], {})
	var tex := dressed(str(s.get("file", ""))) if not s.is_empty() else null
	if tex == null:
		return {}
	var n := int(s["frames"])
	var frame := 0
	match carried:
		"grabbed":                         # snatched up (0 to 3), then dangling (4 to 7, looped)
			var k := int(carried_t / 0.12)
			frame = mini(1 + k, 3) if k < 3 else 4 + (k - 3) % 4
		"thrown":
			frame = int(carried_t / 0.06) % n
		_:                                 # the first eight frames over the stun, the last four getting up
			frame = mini(int(carried_t / float(LAND_STUN) * 8.0), 7) if carried_t < float(LAND_STUN) else mini(8 + int((carried_t - float(LAND_STUN)) / LAND_UP * 4.0), n - 1)
	var cell := float(book.get("cell", 96))
	var pt: Array = s["pts"][frame]
	var px := _body_px()
	return {"tex": tex, "glow": null, "anim": "carried", "frame": frame, "src": Rect2(float(frame) * cell, 0.0, cell, cell),
		"origin": Vector2(float(pt[0]), float(pt[1])), "at": FEET - Vector2(0, carried_lift / maxf(SIZE, 0.05)), "angle": 0.0,
		"scale": Vector2(-px if carried_flip else px, px)}


## The body's flash: red when hurt, and dimmed by turns for the moment nothing can hurt it again (the forearms of a hold
## flash with it). It went a glaring white by turns until version 142 (Darren: "player has some sort of glow on them").
func _flash_tint() -> Color:
	if hurt_flash > 0.0:
		return Color(3.0, 1.2, 1.2)
	if invuln > 0.0 and dodge_timer <= 0.0 and int(invuln * 20.0) % 2 == 0:
		return Color(0.60, 0.60, 0.68) if carried == "" else Color.WHITE
	return Color.WHITE


func _draw_shadow() -> void:
	if Art.draw_piece(under_lit, "shadow_m", 0, FEET):
		return
	under_lit.draw_set_transform(FEET, 0.0, Vector2(1.0, 0.45))
	under_lit.draw_circle(Vector2.ZERO, 15.0, Color(0, 0, 0, 0.3))
	under_lit.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Two players: a coloured ring under the feet says who is who.
func _draw_ring() -> void:
	_draw_steady_ring()
	_draw_momentum_ring()
	if not show_marker:
		return
	var fade := Color(1, 1, 1, 0.45 if is_down else 1.0)
	if Art.draw_piece(under_bright, "ring_%s" % ("a" if index % 2 == 0 else "b"), 0, FEET, 0.0, false, fade):
		return
	var mc: Color = Art.PLAYER_COLORS[index % Art.PLAYER_COLORS.size()]
	mc.a = 0.45 if is_down else 0.9
	under_bright.draw_set_transform(FEET, 0.0, Vector2(1.0, 0.45))
	under_bright.draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 24, mc, 2.0)
	under_bright.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Steady Aim's ring at the feet: five steps, one lit for each fifth of the way.
func _draw_steady_ring() -> void:
	if steady_rune.is_empty() or is_down or (steady <= 0.0 and current_step < 0):
		return
	var tex := BowArt.fx_texture("steady_ring")
	var info := BowArt.fx("steady_ring")
	if tex == null or info.is_empty():
		under_bright.draw_set_transform(FEET, 0.0, Vector2(1.0, 0.45))
		under_bright.draw_arc(Vector2.ZERO, 22.0, -PI * 0.5, -PI * 0.5 + TAU * float(steady_step()) / 5.0, 24, SwingBuild.FITTINGS["steady_aim"]["color"], 2.0)
		under_bright.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var size: Array = info.get("frame", [48, 24])
	var o: Array = info.get("origin", [24, 12])
	under_bright.draw_set_transform(FEET, 0.0, Vector2(Art.PIXEL, Art.PIXEL))
	under_bright.draw_texture_rect_region(tex, Rect2(-float(o[0]), -float(o[1]), float(size[0]), float(size[1])),
		Rect2(float(steady_step()) * float(size[0]), 0, float(size[0]), float(size[1])))
	under_bright.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Snipe's ring, closing on you as you draw. It is closed when the shot is at its
## best, and dims once that moment has gone.
func _draw_snipe_ring() -> void:
	if snipe_button < 0:
		return
	var tex := BowArt.fx_texture("snipe_charge")
	var info := BowArt.fx("snipe_charge")
	var full := snipe_t >= SwingBuild.SNIPE_CHARGE
	var late := full and not _snipe_sweet_now()
	var tint := Color(1, 1, 1, 0.55 if late else 1.0)
	if tex == null or info.is_empty():
		var col: Color = SwingBuild.FITTINGS["snipe"]["color"]
		trail_layer.draw_arc(SNIPE_RING, lerpf(56.0, 14.0, clampf(snipe_t / SwingBuild.SNIPE_CHARGE, 0.0, 1.0)), 0.0, TAU, 32, Color(col, tint.a), 2.0)
		return
	var n := maxi(int(info.get("frames", 8)), 1)
	var size: Array = info.get("frame", [64, 64])
	var o: Array = info.get("origin", [32, 32])
	var f := clampi(int(snipe_t / SwingBuild.SNIPE_CHARGE * float(n - 1)), 0, n - 1)
	trail_layer.draw_set_transform(SNIPE_RING, 0.0, Vector2(Art.PIXEL, Art.PIXEL))
	trail_layer.draw_texture_rect_region(tex, Rect2(-float(o[0]), -float(o[1]), float(size[0]), float(size[1])),
		Rect2(float(f) * float(size[0]), 0, float(size[0]), float(size[1])), tint)
	trail_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## True while a Snipe let go right now would be a perfect one.
func _snipe_sweet_now() -> bool:
	if snipe_button < 0 or snipe_button >= _abilities().size():
		return false
	var sweet := 0.0
	for i in _abilities()[snipe_button]["effects"]:
		sweet = maxf(sweet, SwingBuild.SNIPE_SWEET * float(weapon["effects"][i]["size"]))
	return snipe_t >= SwingBuild.SNIPE_CHARGE and snipe_t <= SwingBuild.SNIPE_CHARGE + sweet


## The quiver's counter by the character (version 107), while the bow is in the hand: the shots left, or a small bar
## filling while it reloads.
## Version 108: on a layer of its own over the weapon, and on the side away from the bow (behind you when you face
## left or right; facing down the bow is held on your right, so it is on the left of the screen and the count on
## the right; facing up the other way round), so the bow never covers it.
func quiver_side() -> float:
	return -1.0 if facing == "right" or (facing == "up") != (body_left and facing != "left") else 1.0

## Is a bow's count of arrows to be shown (by the character, or on the HUD above the ability bar)?
func quiver_shown() -> bool:
	return quiver_most() > 0 and _is_bow() and not stowed and not is_down and armed()


func _draw_quiver() -> void:
	if quiver_on_hud or not quiver_shown():
		return
	var side := quiver_side()
	var near := 13.0 * SIZE
	var dark := Color(0.06, 0.04, 0.09)
	if reload_t > 0.0:
		var share := clampf(1.0 - reload_t / reload_time(), 0.0, 1.0)
		var w := 16.0
		var bar := Rect2(Vector2(near if side > 0.0 else -near - w, -16.0 * SIZE), Vector2(w, 4.0))
		quiver_tag.draw_rect(bar.grow(2.0), dark)
		quiver_tag.draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), QUIVER_INK)
		return
	var font := Art.font("Silkscreen-Regular")
	var text := str(quiver_left())
	var wide := 24.0
	var at := Vector2(near if side > 0.0 else -near - wide, -9.0 * SIZE)
	var align := HORIZONTAL_ALIGNMENT_LEFT if side > 0.0 else HORIZONTAL_ALIGNMENT_RIGHT
	quiver_tag.draw_string_outline(font, at, text, align, wide, 16, 6, dark)
	quiver_tag.draw_string(font, at, text, align, wide, 16, QUIVER_INK)


const QUIVER_INK := Color("#e8dcc0")   # the counter: pale linen


## The thin lit edge along the top of the body (the strip's _glow image).
func _draw_rim() -> void:
	if note != "":
		var font := Art.font("Silkscreen-Regular")
		var at := Vector2(-80.0, -64.0)
		rim.draw_string_outline(font, at, note, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 16, 8, Color(0.06, 0.04, 0.09))
		rim.draw_string(font, at, note, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 16, Color("#ffc850"))
	var b := _body_now()
	if b.is_empty() or b["glow"] == null or hurt_flash > 0.0 or b.get("grey", false):
		return
	rim.draw_set_transform(b["at"], b["angle"], b["scale"])
	rim.draw_texture_rect_region(b["glow"], Rect2(-(b["origin"] as Vector2), b["src"].size), b["src"])
	rim.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- What is worn (version 95) --------------------------------------------------------------

## The Highlands say what this player wears (gear.gd): place -> metal. Nothing else changes.
func set_worn(look: Dictionary) -> void:
	if look == worn_look:
		return
	worn_look = look.duplicate()
	for n in worn_layers + worn_rims:
		n.queue_redraw()


## Each frame: the worn layers take the land's light on the body, as the forearms do.
func _update_worn() -> void:
	if worn_look.is_empty():
		return
	for n in worn_layers:
		n.self_modulate = self_modulate
		n.queue_redraw()
	for n in worn_rims:
		n.queue_redraw()


## The worn sheet's row for a body strip (-1 if it has none).
static func worn_row(strip: String) -> int:
	if _worn_rows.is_empty():
		var rows: Array = Art.json("body/worn/worn.json").get("rows", [])
		for r in rows.size():
			_worn_rows[str(rows[r])] = r
	return int(_worn_rows.get(strip, -1))


## The picture of the piece worn in this place on this player, or its lit rim (null if nothing is worn there).
func worn_texture(slot: String, lit := false) -> Texture2D:
	var make := str(worn_look.get(slot, ""))
	if make == "":
		return null
	var rel := "body/worn/%s_%s_%s.png" % [character, slot, make]
	return Art.glow_texture(rel) if lit else Art.texture(rel)


func _draw_worn(n: Node2D, slot: String, lit: bool) -> void:
	if worn_look.is_empty():
		return
	if lit and hurt_flash > 0.0:
		return      # (as the body's own lit rim: none while the body flashes red)
	_draw_worn_on(n, Vector2.ZERO, _body_now(), slot, lit, Color.WHITE if lit else _flash_tint())


## The piece worn in `slot` (or its lit rim) drawn on `ci` over the body `b` (from _body_now), moved by `off`: the
## body's own frame, place, turn, squash and tint. Nothing for the greyed stand-in body.
func _draw_worn_on(ci: CanvasItem, off: Vector2, b: Dictionary, slot: String, lit: bool, tint: Color) -> void:
	if b.is_empty() or b.get("grey", false):
		return
	var tex := worn_texture(slot, lit)
	var row := worn_row(str(b.get("anim", "")))
	if tex == null or row < 0:
		return
	var src := Rect2(float(int(b.get("frame", 0))) * WORN_FRAME, float(row) * WORN_FRAME, WORN_FRAME, WORN_FRAME)
	ci.draw_set_transform(off + (b["at"] as Vector2) * SIZE, b["angle"], (b["scale"] as Vector2) * SIZE)
	ci.draw_texture_rect_region(tex, Rect2(-(b.get("origin", _body_origin()) as Vector2), src.size), src, tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The body's picture drawn on `ci`, whose place, turn and size are already set: its one frame, or (the hand track,
## version 121) its layers: the body under the weapon, the forged parts, the hand over them, the slash.
func _draw_body_on(ci: CanvasItem, b: Dictionary, tint: Color) -> void:
	var origin: Vector2 = b["origin"]
	if b.has("layers"):
		var head := _head_layer(b) if ci == self and not head_glint.is_empty() else -1
		var k := 0
		for l in b["layers"]:
			ci.draw_texture_rect_region(l[0], Rect2((l[2] as Vector2) - origin, (l[1] as Rect2).size), l[1], tint)
			if k == head:
				Glint.lay(ci, HandArt.middle_of(l, _is_hammer()) - origin, head_glint[0], head_glint[1], Glint.BODY_DOT, 8.75, 3.25)
			k += 1
		return
	ci.draw_texture_rect_region(b["tex"], Rect2(-origin, b["src"].size), b["src"], tint)


## What the body looks like right now: {tex, glow, anim, frame, src, origin, at, angle, scale}, or
## empty when there is no art for this character. The new look holding its weapon is drawn from HeldArt (version 117),
## and with "layers" when its own parts are laid in its hand (HandArt, version 121: `_draw_body_on` draws either).
func _body_now() -> Dictionary:
	if carried != "":
		var c := _carried_now()
		if not c.is_empty():
			return c
	var tf := _tool_frame()
	if not tf.is_empty():
		return tf
	var h := _held()
	if not h.is_empty():
		# A STEADY BODY (22 December 2026, Darren: "the character wobbles when attacking with the hammer"): the approved
		# frames are drawn as they are. The lean and the squash of the old crew's blows (the hammer rocked the whole
		# picture 9 degrees back and forward and pulled it a tenth taller and wider, blow after blow) are not laid on them.
		h = _blow_look(h)
		var hf := _held_frame(h)
		var row := int(hf[0])
		var col := int(hf[1])
		var cell: Vector2 = h["cell"]
		var hpx := _body_px()
		var out := {"tex": h["tex"], "glow": null, "anim": "held", "frame": col,
			"src": Rect2(float(col) * cell.x, float(row) * cell.y, cell.x, cell.y),
			"origin": h["feet"][HeldArt.dir_name(facing)], "at": FEET, "angle": 0.0,
			"scale": Vector2(hpx * (-1.0 if hf[2] else 1.0), hpx)}
		var step := -1
		if not (h["hand"] as Dictionary).is_empty():
			step = _stride_step(h, row, col)
			out["layers"] = HandArt.layers(h["hand"], row, col) if step < 0 else HandArt.stride(h["hand"], row, col, step)
		if step < 0 and str(h.get("blow", "")) == "":
			out["origin"] = (out["origin"] as Vector2) - HeldArt.steady(character, str(h["kind"]), row, col)
		return out
	var anim := ""
	var frames := 1
	var frame := 0
	var mirrored := false
	if (is_down or rise_timer > 0.0) and Art.texture("body/%s_down.png" % character) != null:
		# Knocked out: reeling, hitting the floor, lying. Getting up is the same strip backwards.
		anim = "down"
		frames = 3
		frame = mini(int(down_time * 8.0), 2) if is_down else clampi(int(rise_timer * 8.0), 0, 2)
		mirrored = down_flip
	else:
		var strip := _body_strip()
		anim = strip[0]
		frames = int(strip[1])
		frame = int(strip[2])
		mirrored = strip[3]
	var rel := "body/%s_%s.png" % [character, anim]
	var tex := dressed(rel)
	if tex == null:
		return {}
	var fw := tex.get_width() / maxi(frames, 1)
	var out := {"tex": tex, "glow": Art.glow_texture(rel), "anim": anim, "frame": posmod(frame, frames),
		"src": Rect2(float(posmod(frame, frames) * fw), 0.0, float(fw), float(tex.get_height())), "origin": _body_origin()}
	var px := _body_px()
	if is_down and anim != "down":
		# No knocked-out strip for this character: lying on their side, greyed.
		out["at"] = FEET + Vector2(-14, -8)
		out["angle"] = PI * 0.5
		out["scale"] = Vector2(px, px)
		out["grey"] = true
	else:
		out["at"] = FEET
		out["angle"] = lean
		out["scale"] = Vector2(px * squash.x * (-1.0 if mirrored else 1.0), px * squash.y)
	return out


## The approved mining, chopping or mallet frame for now (version 139; tools.gd's `tool_look`, Darren 22 December 2026:
## "that's great for the axe and pick"): the WHOLE picture, body, both hands and the tool, so nothing else is drawn for
## them, as with the held weapon's frames. Its row by the way the body faces (seen from the south, east, north; facing
## left is the east row mirrored about the feet). {} for a character without the sheets, and while down. Version 142
## (Darren: "tools dont show in hand untill swinging"): a tool that is only held (`rest`) shows too, the move's first
## frame ("ready") on standing or walking legs.
func _tool_frame() -> Dictionary:
	var rest := bool(tool_look.get("rest", false))
	if tool_look.is_empty() or (tool_dir == Vector2.ZERO and not (rest and stowed)) or is_down or rise_timer > 0.0:
		return {}
	var cell: Vector2 = tool_look["cell"]
	var col := int(tool_look["col"])
	var row := int({"down": 0, "right": 1, "left": 1, "up": 2}.get(facing, 0))
	var px := _body_px()
	var out := {"tex": tool_look["tex"], "glow": null, "anim": "tool", "frame": col,
		"src": Rect2(float(col) * cell.x, float(row) * cell.y, cell.x, cell.y), "origin": tool_look["feet"], "at": FEET, "angle": lean,
		"scale": Vector2(px * squash.x * (-1.0 if body_left else 1.0), px * squash.y)}
	var step := _tool_step()
	if step >= 0:
		# Really walking: the frame without its legs, set on the hips of this step's walking legs (tools.gd, MOVE_STRIDE).
		var s: Dictionary = tool_look["stride"]
		var lc: Array = s["legs"]["cell"]
		var off: Array = s["off"][row]
		var hips: Array = s["legs"]["at"][row][step]
		var waist: Array = s["at"][row][col]
		var at := Vector2(float(off[0]), float(off[1]))
		out["layers"] = [[tool_look["legs"], Rect2(float(step) * float(lc[0]), float(row) * float(lc[1]), float(lc[0]), float(lc[1])), at],
			[tool_look["up"], out["src"], at + Vector2(float(hips[0]) - float(waist[0]), float(hips[1]) - float(waist[1]))]]
	elif rest and tool_look.has("up") and int(anim_time * TOOL_BREATH) % 8 >= 4:
		# Standing with it: a breath, the body a pixel lower on the same legs.
		var belt := float(tool_look["stride"]["at"][row][col][1])
		var src: Rect2 = out["src"]
		out["layers"] = [[tool_look["tex"], Rect2(src.position + Vector2(0, belt), src.size - Vector2(0, belt)), Vector2(0, belt)],
			[tool_look["up"], src, Vector2(0, 1)]]
	return out


## The walking step whose legs go under the tool's frame (version 139, as `_stride_step` for a weapon's blow), or -1
## when the approved frame is drawn whole: standing still, dodging, hurt's pause, and walking into what stops you
## (digging at the rock you push against: it is the body's REAL speed that counts here, not the stick's). Walking
## against the way the body faces, the stride runs backwards.
func _tool_step() -> int:
	if bool(tool_look.get("rest", false)):
		# Carried (version 142): the same walking steps as with the weapon in hand, and through a dodge as well.
		if not tool_look.has("up"):
			return -1
		if dodge_timer > 0.0:
			return clampi(int((1.0 - dodge_timer / DODGE_TIME) * 8.0), 0, 7)
		return int(walk_phase * 8.0 / 6.0) % 8 if walk_vel.length() > 30.0 and hit_pause <= 0.0 else -1
	var real := get_real_velocity()      # (`velocity` stays what was asked for when rock stops the body)
	if not STRIDE or not tool_look.has("up") or dodge_timer > 0.0 or hit_pause > 0.0 or walk_vel.length() <= 30.0 or real.length() <= TOOL_STRIDE:
		return -1
	var step := int(walk_phase * 8.0 / 6.0) % 8
	var way: Vector2 = {"right": Vector2.RIGHT, "left": Vector2.LEFT, "up": Vector2.UP}.get(facing, Vector2.DOWN)
	if real.normalized().dot(way) < -0.35:
		step = 7 - step
	return step


## Where in the world a point of the body's picture is, given from its feet in the picture's pixels (the approved tool
## moves' "strike", where the chips fly from: tools.gd `_tip`).
func tool_point(from_feet: Vector2) -> Vector2:
	return global_position + (FEET + from_feet * _body_px()) * SIZE


## The new look's body holding its weapon (version 117: Darren's approved animations, HeldArt): its look, or {} when it
## is not shown (the old crew, empty hands, the weapon on the bar while a tool is picked or swinging, knocked out).
## Then the weapon, the fists and the smear are not drawn by the code: they are in the frames.
func _held() -> Dictionary:
	if not _holding_art():
		return {}
	var key := "%s|%d|%s|%s|%s|%s" % [character, weapon_stamp, str(weapon.get("weapon", "sword")), str(weapon["blade"]), str(weapon.get("grip", "")),
		str(weapon.get("pommel", ""))]
	if key != _held_key:
		_held_key = key
		_held_look = HeldArt.look(character, weapon)
		if not _held_look.is_empty():
			# The forged parts themselves in the hand (the hand track, version 121); {} keeps the drawn example.
			_held_look["hand"] = HandArt.look(character, weapon, "", look) if HAND_PARTS else {}
	return _held_look


## THE BLOW'S OWN FRAMES (22 December 2026, Darren: "check this for all weapons and fix it"). Which drawn blow each move
## is shown with: "" is the kind's approved one (a sword's overhead cut, a hammer's slam); two names are taken by turns
## along a chain. A blow whose pictures are not there yet (HandArt.blow_info) is drawn with the approved one.
const BLOW_ART := {
	"slash": ["", "back"], "dagger_stab": ["thrust"], "dagger_finish": ["thrust"], "thrust": ["thrust"], "long_thrust": ["lunge"],
	"sabre_slash": ["sweep"], "sabre_back": ["back"], "sabre_sweep": ["sweep"], "great_sweep": ["sweep"], "great_back": ["back"],
	"maul_swing": ["swing", "back"], "spike_jab": ["jab"], "spike_swing": ["swing"], "spin_sweep": ["spin"],
}


## The name of the drawn blow for step `k` of this weapon's chain, "" for the kind's approved one.
func _blow_name(k: int, stats := weapon) -> String:
	var steps: Array = stats.get("steps", [])
	if k < 0 or k >= steps.size():
		return ""
	var names: Array = BLOW_ART.get(str(steps[k]["move"]), [""])
	return str(names[k % names.size()])


## The sheets every blow of a weapon is drawn from (`stats` as `set_weapon` has them): [the body's, the streaks].
## game_base.gd `ahead` has them ready before they are needed.
func blow_sheets(stats: Dictionary) -> Array:
	var out: Array = [[], []]
	if not HAND_PARTS or stats.is_empty():
		return out
	var names := {"": true}
	for k in (stats.get("steps", []) as Array).size():
		names[_blow_name(k, stats)] = true
	for blow in names:
		var got := HandArt.sheets(character, stats, blow)
		out[0].append_array(got[0])
		out[1].append_array(got[1])
	var held := HeldArt.sheet_of(character, stats)
	if held != "":
		out[1].append(held)
	return out


## The held look for now: the blow's own frames while a blow of its own is on (and as it eases back), else `h` itself.
func _blow_look(h: Dictionary) -> Dictionary:
	if (h["hand"] as Dictionary).is_empty():
		return h
	if current_step < 0 and _is_bow() and not _drawing_rune() and game_time - rune_loosed < RUNE_RELEASE:
		if not h.has("release"):
			h["release"] = h.duplicate()
			h["release"].merge({"hand": HandArt.loosed(h["hand"], int(h["hit"]) - 1), "loosed": true}, true)
		return h["release"]
	if current_step >= 0 and looks_away:
		return h
	if current_step >= 0:
		_blow_shown = _blow_name(current_step)
	elif return_t <= 0.0 or _drawing_rune() or game_time - rune_loosed < RUNE_AFTER:
		return h
	if _blow_shown == "":
		return h
	var own: Dictionary = h.get_or_add("blows", {})
	if not own.has(_blow_shown):
		own[_blow_shown] = _make_blow_look(h, _blow_shown)
	return own[_blow_shown] if not (own[_blow_shown] as Dictionary).is_empty() else h


func _make_blow_look(h: Dictionary, blow: String) -> Dictionary:
	var hand := HandArt.look(character, weapon, blow, look)
	if hand.is_empty():
		return {}
	var info := HandArt.blow_info(character, str(h["kind"]), blow)
	var out := h.duplicate()
	var feet := {}
	for d in info["feet"]:
		feet[d] = Vector2(float(info["feet"][d][0]), float(info["feet"][d][1]))
	out.merge({"hand": hand, "cell": hand["cell"], "feet": feet, "hit": int(info.get("hit", h["hit"])), "blow": blow,
		"ms": HandArt.blow_ms(info, h["ms"])}, true)
	return out


## The walking step whose legs go under this held frame (version 126, Darren: "the character attack animation makes
## them stop walking"), or -1 when the frame is drawn as it is: not a blow's frame, standing still, dodging, or the
## like. (The pause of a landed hit keeps the step it is on, since 22 December 2026: dropping to the planted frame for it
## and back threw the body up and down by up to 9 pixels at every finisher that landed.) The body always kept moving through a blow; now its legs do too (HandArt.stride). Walking
## against the way the body faces, the stride runs backwards.
func _stride_step(h: Dictionary, row: int, col: int) -> int:
	if not STRIDE or dodge_timer > 0.0 or walk_vel.length() <= 30.0:
		return -1
	if (h["hand"] as Dictionary).is_empty() or not HandArt.strides(h["hand"], row, col):
		return -1
	var step := int(walk_phase * 8.0 / 6.0) % 8
	var way: Vector2 = {"right": Vector2.RIGHT, "left": Vector2.LEFT, "up": Vector2.UP}.get(facing, Vector2.DOWN)
	if walk_vel.normalized().dot(way) < -0.35:
		step = 7 - step
	return step


## Is the new look drawn holding its weapon now (the held art: Darren's approved animations, version 117)?
func _holding_art() -> bool:
	return _new_body() and weapon.has("blade") and not stowed and tool_dir == Vector2.ZERO and not is_down and rise_timer <= 0.0


## The lead-in before a blow whose wind-up the held art shows (HELD_WINDUP): what the approved readying (unless the blow
## follows on in a chain) and wind-up frames take at HELD_WINDUP of their times, beyond the move's own windup, and at
## most HELD_AFTER_GIVE of the time after the hit (`duration` is the whole blow). Worked out from the book's numbers
## only (never whether a picture loaded), so it is the same for every player online.
func _held_lead(info: Dictionary, speed: float, duration: float) -> float:
	if HELD_WINDUP <= 0.0 or info.has("dash") or not _holding_art() or HeldArt.pick(weapon).is_empty():
		return 0.0
	var k: Dictionary = HeldArt.book().get("kinds", {}).get(str(weapon.get("weapon", "sword")), {})
	if k.is_empty():
		return 0.0
	# (A blow with frames of its own may land on another column: its book's number, the same for everybody online too.)
	var own := HandArt.blow_info(character, str(weapon.get("weapon", "sword")), _blow_name(current_step)) if HAND_PARTS else {}
	var want := HeldArt.windup_ms(HandArt.blow_ms(own, k.get("ms", [])), int(own.get("hit", k.get("hit", 13))), HeldArt.FLOW_READY if step_ready else HeldArt.FLOW_BLOW)
	var lead := want * 0.001 * HELD_WINDUP / maxf(speed, 0.05) - hit_time
	# (What is left after the hit is never less than its own picture needs, and one more tick: the quickest bow's shot.)
	var after := maxf(duration - hit_time, 0.0)
	return clampf(lead, 0.0, minf(after * HELD_AFTER_GIVE, maxf(after - HeldArt.HIT_SHOWS - 0.017, 0.0)))


## [row, column, mirrored] of the held sheet for now: the blow (its columns timed by HeldArt.blow_column so the blow
## lands, or the arrow or bolt leaves, as the approved hit column starts), back to standing, a Snipe drawn at the jaw,
## dodging and walking (the walk's steps keep pace with the ground), else standing. Facing left is right mirrored.
func _held_frame(h: Dictionary) -> Array:
	var row := int(HeldArt.DIRS.get(facing, 0))
	var ms: Array = h["ms"]
	var col := 0
	if current_step >= 0 and not looks_away:
		col = HeldArt.blow_column(ms, int(h["hit"]), HeldArt.FLOW_READY if step_ready else HeldArt.FLOW_BLOW,
			step_elapsed + step_lead, step_hit_at + step_lead, step_duration + step_lead)
	elif _drawing_rune() and _is_bow():
		# The readying and the draw, then the long hold at the jaw (a Snipe), or on to the shot (`rune_shot`).
		var hold := int(h["hit"]) - 2
		if snipe_button >= 0:
			col = HeldArt.share_column(ms, HeldArt.FLOW_READY, hold, clampf(snipe_t / SNIPE_RAISE, 0.0, 0.9999)) if snipe_t < SNIPE_RAISE else hold
		else:
			col = HeldArt.share_column(ms, HeldArt.FLOW_READY, int(h["hit"]), clampf(float(rune_shot["t"]) / maxf(RUNE_DRAW, 0.001), 0.0, 0.9999))
	elif game_time - rune_loosed < RUNE_AFTER and _is_bow() and h.get("loosed", false):
		col = int(h["hit"]) - 1
	elif game_time - rune_loosed < RUNE_AFTER and _is_bow():
		col = int(h["hit"])
		for until in RUNE_COMES_DOWN:
			col += 1 if game_time - rune_loosed >= float(until) else 0
		col = mini(col, HeldArt.FLOW_BACK + 1)
	elif game_time - rune_loosed < RUNE_AFTER:
		# What a rune has just loosed: the shot's own follow-through, and back to standing.
		col = HeldArt.share_column(ms, int(h["hit"]), HeldArt.FLOW_BACK + 2, clampf((game_time - rune_loosed) / RUNE_AFTER, 0.0, 0.9999))
	elif _beaming():
		col = int(h["hit"])           # (Lance: the staff held out along the beam)
	elif return_t > 0.0:
		col = HeldArt.FLOW_BACK + (0 if return_t > RETURN_TIME * 0.5 else 1)
	elif dodge_timer > 0.0:
		row += int(HeldArt.ROWS["walk"])
		col = clampi(int((1.0 - dodge_timer / DODGE_TIME) * 8.0), 0, 7)
	elif walk_vel.length() > 30.0 and hit_pause <= 0.0:
		row += int(HeldArt.ROWS["walk"])
		col = int(walk_phase * 8.0 / 6.0) % 8
	else:
		col = int(anim_time * 1000.0 / maxf(float(ms[0]) if not ms.is_empty() else 120.0, 1.0)) % HeldArt.FLOW_STAND
	return [row, col, body_left]


const SNIPE_RAISE := 0.22      # a Snipe's bow comes up and back to the jaw over this long


## Is this character drawn in the new look (version 115)? Its book gives its own size of pixel ("px").
func _new_body() -> bool:
	return _body_data().has("px")


## World units to one of the body's picture pixels, before SIZE (which _draw and every layer scale by): the old crew
## Art.PIXEL; the new look's bodies so that one of their pixels is one window pixel whatever SIZE is (version 115:
## the Highlands' SIZE stays for the reach and the old pictures; the new body is drawn at the size it was drawn).
func _body_px() -> float:
	var d := _body_data()
	if not d.has("px"):
		return Art.PIXEL
	return float(d["px"]) / maxf(SIZE, 0.05)


## [animation name, frame count, current frame, mirrored] for the body sprite.
## Diagonals use the *_down_right / *_up_right strips (mirrored for the left side)
## when the art has them, otherwise the nearest of the 4 main directions.
func _body_strip() -> Array:
	var anim := "idle"
	var frame := 0
	var frames := 4
	var fresh := _new_body()       # the new look (version 115): eight frames to a walk and a stand
	if dodge_timer > 0.0:
		anim = "dodge"
		frames = 8 if fresh else 3
		frame = clampi(int((1.0 - dodge_timer / DODGE_TIME) * float(frames)), 0, frames - 1)
	elif is_down:
		frame = 0
	elif walk_vel.length() > 30.0 and hit_pause <= 0.0:
		# The legs keep pace with the ground: faster when running, slower when easing off.
		anim = "walk"
		frames = 6
		frame = int(walk_phase) % frames
		if fresh:
			frames = 8
			frame = int(walk_phase * 8.0 / 6.0) % frames
	else:
		frame = int(anim_time * 6.0) % frames
		if fresh:
			frames = 8
			frame = int(anim_time * 8.0) % frames
	# Both hands on a hammer or a staff, or the bow held out side on: the body without those lower arms (version 82).
	var suffix := _strip_suffix()
	if "_" in facing8:
		var base := facing8.replace("left", "right")
		if Art.texture("body/%s_%s_%s.png" % [character, anim, base]) != null:
			var n := int((_body_data().get("strips", {}) as Dictionary).get("%s_%s" % [anim, base], {}).get("frames", frames)) if fresh else frames
			return ["%s_%s%s" % [anim, base, _if_drawn("%s_%s" % [anim, base], suffix)], n, frame % maxi(n, 1), facing8.ends_with("left")]
	return ["%s_%s%s" % [anim, facing, _if_drawn("%s_%s" % [anim, facing], suffix)], frames, frame, fresh and body_left and facing != "left"]


## The body strip's ending for the hold: "_two" (both lower arms off) for a hammer or a staff, "_bow" (the near one
## off) for the bow side on, "" otherwise.
func _strip_suffix() -> String:
	match _hold_kind():
		"hammer", "staff":
			return "_two"
		"bow":
			return "_bow" if facing8 in ["right", "left"] else ""
	return ""


func _if_drawn(strip: String, suffix: String) -> String:
	return suffix if suffix != "" and Art.texture("body/%s_%s%s.png" % [character, strip, suffix]) != null else ""


func _body_data() -> Dictionary:
	var d: Dictionary = Art.json("body/%s.json" % character)
	return d if not d.is_empty() else Art.anchors().get("body", {})


func _body_origin() -> Vector2:
	var o: Array = _body_data().get("origin_feet", [28, 52])
	return Vector2(o[0], o[1])


## Where the hand is (the sword's pivot), relative to the player's centre.
func _hand_point() -> Vector2:
	var strip := _body_strip()
	var strips: Dictionary = _body_data().get("strips", {})
	var info: Dictionary = strips.get(strip[0], {})
	var hands: Array = info.get("hand", [])
	if hands.is_empty():
		return FEET + Vector2(0, -12)
	var h: Array = hands[posmod(int(strip[2]), hands.size())]
	var hx: float = float(h[0])
	if strip[3]:
		hx = float(_body_data().get("frame", [56, 56])[0]) - 1.0 - hx  # mirrored strip
	var off := (Vector2(hx, h[1]) - _body_origin()) * _body_px()
	return FEET + off


# --- Weapon layer --------------------------------------------------------------
# The sword is assembled from the parts on the grid: each part is drawn on its
# own grid cells (5 art pixels per cell), the whole thing is rotated to point at
# the aim and held at the hand. The grid's top row is the tip.

## The sword's pose: [angle, hand position relative to the player's centre].
func _sword_pose() -> Array:
	return [pose_angle, pose_hand]


## How far the sword reaches from the hand, in world units, and what the smear
## shows. The broadsword reaches 73 (a little past the drawn blade: Darren, 7 Nov,
## drew the blades a third shorter to suit the small crew and kept the range). A
## shape's reach multiplies the whole hit range, margin and all, so a rapier hits
## at 1.4 times the distance a broadsword does.
static var BASE_REACH := 73.0
const REACH_MARGIN := 18.0     # the hit lands this far past the smear

func _reach_px() -> float:
	return (BASE_REACH + REACH_MARGIN) * float(weapon.get("reach", 1.0)) - REACH_MARGIN


## Where the sword should be right now, during a swing. Returns [angle, hand, sweeping].
## Snappy, like comparable top-down games: hold the wind-up, jump across in ~30 ms
## (the sword is hidden and a crescent smear shows the arc), hold the end, ease to rest.
## The hand moves on a short arc round the body's centre, sword pointing outward.
const SWING_PIVOT := Vector2(0, -14)
const SWING_RADIUS := 9.0
const SWEEP_TIME := 0.03

## The move being swung (or the last one).
func _move_info() -> Dictionary:
	return MOVES.get(anim_move, MOVES["slash"])


## A thrust goes straight out along the aim instead of round in an arc.
static func _is_thrust(curve: Array) -> bool:
	return absf(float(curve[1]) - float(curve[0])) < 0.05


func _swing_times() -> Array:
	var info := _move_info()
	var hit_at := float(info["windup"]) / _speed()
	# (A spinning sweep takes longer going round: "sweep", version 101.)
	var sweep := float(info.get("sweep", SWEEP_TIME))
	var sweep_start := maxf(hit_at - sweep * 0.5, 0.0)
	return [sweep_start, sweep_start + sweep]


func _attack_pose() -> Array:
	if _is_hammer():
		return _hammer_pose()
	var curve: Array = _move_info()["curve"]
	var side := swing_side
	var times := _swing_times()
	var sweep_start: float = times[0]
	var sweep_end: float = times[1]
	var start_a: float = float(curve[0]) * side
	var end_a: float = float(curve[1]) * side
	var thrust := _is_thrust(curve)
	var te := step_elapsed
	var rel := end_a
	var radius := SWING_RADIUS
	var sweeping := false
	if te < sweep_start:
		# Wind up: get to the start pose quickly, then hold it.
		var k := clampf(te / maxf(sweep_start * 0.4, 0.001), 0.0, 1.0)
		rel = lerp_angle(pose_from_angle, start_a, k)
		radius = SWING_RADIUS * (0.4 if thrust else 1.0)
	elif te < sweep_end:
		var k := (te - sweep_start) / maxf(sweep_end - sweep_start, 0.001)
		rel = lerpf(start_a, end_a, k)
		radius = SWING_RADIUS * (lerpf(0.4, 1.6, k) if thrust else 1.0)
		sweeping = true
	else:
		radius = SWING_RADIUS * (1.6 if thrust else 1.0)
	var angle := anim_dir.angle() + rel
	# The sword stays in his right hand: the hand only reaches a little toward the swing.
	var hand := _hand_point() + Vector2.RIGHT.rotated(angle) * (radius - SWING_RADIUS + 3.0)
	# Both hands on a staff (version 82): `hand` is where the hands are, and the staff is put so they hold it there
	# (pushed out along the cast), brought from where it rested.
	var mid := _grip_mid() if _is_staff() else 0.0
	if mid != 0.0 and te < sweep_start:
		var from_hands: Vector2 = (bow_from[1] as Vector2) + Vector2.RIGHT.rotated(float(bow_from[0])) * mid
		hand = from_hands.lerp(hand, clampf(te / maxf(sweep_start * 0.4, 0.001), 0.0, 1.0))
	# The end pose is held while the chain keeps going (the next swing starts from
	# it). If no next swing is coming, it eases back to the resting pose.
	if settle > 0.0:
		var r := _rest_pose()
		var e := settle * settle * (3.0 - 2.0 * settle)
		angle = lerp_angle(angle, r[0], e)
		hand = hand.lerp((r[1] as Vector2) + Vector2.RIGHT.rotated(float(r[0])) * mid, e)
	return [angle, hand - Vector2.RIGHT.rotated(angle) * mid, sweeping]


# --- The hammer in both hands ------------------------------------------------------
# (Darren, 21 November: "better animations as it just loks like sword, need to be
# two handed look and slow but good damage".) A hammer is carried across the chest
# with both fists on the haft. A swing is hauled right back behind the shoulder
# and swung through past the aim; a slam is raised straight up over the head and
# brought down along the aim. After a blow the head stays down where it landed
# for a moment before it is lifted again. Still key poses and a smear: swinging
# never moves you.

## The hammer at rest, by facing: across the chest, its head up over one shoulder.
const HAMMER_READY := {"right": -1.0, "down_right": -0.9, "down": -0.8, "down_left": -(PI - 0.9),
	"left": -(PI - 1.0), "up_left": -(PI - 1.15), "up": -(PI - 0.8), "up_right": -1.15}
const HAMMER_CHEST := Vector2(0, -11)   # where the lower fist holds it, from the player's centre
const HAMMER_HANDS := 5.0              # art pixels from the lower fist to the upper one, along the haft
const HAMMER_BACK := 2.2               # a swing is hauled this far round from the aim, in radians...
const HAMMER_THROUGH := 1.1            # ...and swung through this far past it
const HAMMER_LINGER := 0.22            # after a blow the head stays down this long before it is lifted


func _hammer_rest() -> Array:
	var a: float = HAMMER_READY.get(facing8, HAMMER_READY.get(facing, -1.0))
	return [a, HAMMER_CHEST + Vector2(-4.0 * signf(cos(a)), 1.0)]


## Where the hammer is during a blow: [angle, lower fist, sweeping].
func _hammer_pose() -> Array:
	var info := _move_info()
	var times := _swing_times()
	var sweep_start: float = times[0]
	var sweep_end: float = times[1]
	var aim := anim_dir.angle()
	var te := step_elapsed
	if _held_now():
		te = minf(te, sweep_start - 0.0001)   # held up at the top, shaking a little with the weight
	var from_a := aim + pose_from_angle
	# (Version 82: the places below are where the two hands are; the hammer is put so they hold it there.)
	var mid := _grip_mid()
	var from_hand: Vector2 = (bow_from[1] as Vector2) + Vector2.RIGHT.rotated(from_a) * mid
	var angle := aim
	var hand := HAMMER_CHEST
	var sweeping := false
	if str(info.get("shape", "")) == "impact":
		# A slam. Up the screen is also up off the floor, so "over the head" is
		# straight up, tipped back a little away from the aim.
		var top_a := -PI * 0.5 - 0.3 * (1.0 if cos(aim) >= 0.0 else -1.0)
		var top := HAMMER_CHEST + Vector2(0, -9)
		var down := HAMMER_CHEST + anim_dir * 7.0 + Vector2(0, 3)
		if te < sweep_start:
			var k := clampf(te / maxf(sweep_start * 0.6, 0.001), 0.0, 1.0)
			k = 1.0 - (1.0 - k) * (1.0 - k)
			angle = lerp_angle(from_a, top_a, k)
			hand = from_hand.lerp(top, k)
			if k >= 1.0:
				# Held at the top: it shakes a little with the weight.
				hand += Vector2(roundf(sin(te * 60.0)), 0.0)
		elif te < sweep_end:
			var k := (te - sweep_start) / maxf(sweep_end - sweep_start, 0.001)
			angle = lerp_angle(top_a, aim, k)
			hand = top.lerp(down, k)
			sweeping = true
		else:
			hand = down
	elif _is_thrust(info["curve"]):
		# A jab with the spike (version 101): drawn back along the aim, then pushed straight out.
		var back := HAMMER_CHEST - anim_dir * 5.0
		var out := HAMMER_CHEST + anim_dir * 11.0
		if te < sweep_start:
			var k := clampf(te / maxf(sweep_start * 0.6, 0.001), 0.0, 1.0)
			k = 1.0 - (1.0 - k) * (1.0 - k)
			angle = lerp_angle(from_a, aim, k)
			hand = from_hand.lerp(back, k)
		elif te < sweep_end:
			var k := (te - sweep_start) / maxf(sweep_end - sweep_start, 0.001)
			hand = back.lerp(out, k)
			sweeping = true
		else:
			hand = out
	elif str(info.get("shape", "")) == "circle":
		# A spinning sweep (version 101): hauled back like a swing, then once all the way round and on past the aim.
		var side := swing_side
		var start_a := aim - HAMMER_BACK * side
		var end_a := aim + HAMMER_THROUGH * side + TAU * side
		if te < sweep_start:
			var k := clampf(te / maxf(sweep_start * 0.6, 0.001), 0.0, 1.0)
			k = 1.0 - (1.0 - k) * (1.0 - k)
			angle = from_a + wrapf(start_a - from_a, -PI, PI) * k
			hand = from_hand.lerp(HAMMER_CHEST - anim_dir * 4.0, k)
		elif te < sweep_end:
			var k := (te - sweep_start) / maxf(sweep_end - sweep_start, 0.001)
			angle = lerpf(start_a, end_a, k)
			hand = HAMMER_CHEST + Vector2.RIGHT.rotated(angle) * 6.0
			sweeping = true
		else:
			angle = end_a
			hand = HAMMER_CHEST + anim_dir * 6.0
	else:
		# A side swing: hauled right back, then all the way through.
		var side := swing_side
		var start_a := aim - HAMMER_BACK * side
		var end_a := aim + HAMMER_THROUGH * side
		var back := HAMMER_CHEST - anim_dir * 4.0
		var out := HAMMER_CHEST + anim_dir * 6.0
		if te < sweep_start:
			var k := clampf(te / maxf(sweep_start * 0.6, 0.001), 0.0, 1.0)
			k = 1.0 - (1.0 - k) * (1.0 - k)
			# (The long way round, away from the aim: never through the enemy.)
			angle = from_a + wrapf(start_a - from_a, -PI, PI) * k
			hand = from_hand.lerp(back, k)
			if k >= 1.0:
				angle -= 0.12 * side * clampf((te - sweep_start * 0.6) / maxf(sweep_start * 0.4, 0.001), 0.0, 1.0)
		elif te < sweep_end:
			var k := (te - sweep_start) / maxf(sweep_end - sweep_start, 0.001)
			angle = lerpf(start_a, end_a, k)
			hand = back.lerp(out, k)
			sweeping = true
		else:
			angle = end_a
			hand = out
	# Lifted back to rest once the blow is over and no next one is coming.
	if settle > 0.0:
		var r := _rest_pose()
		var e := settle * settle * (3.0 - 2.0 * settle)
		angle = lerp_angle(angle, r[0], e)
		hand = hand.lerp((r[1] as Vector2) + Vector2.RIGHT.rotated(float(r[0])) * mid, e)
	return [angle, hand - Vector2.RIGHT.rotated(angle) * mid, sweeping]


## Ready stance: the sword held up just in front of him, always in his right hand
## (the body sprite's hand anchor), by facing (not the mouse). Angle: -PI/2 = up.
## Facing down his right hand is on screen-left; facing up it is on screen-right;
## facing left it is on his far side, so the sword is drawn behind him.
const READY_ANGLE := {"right": -0.85, "left": -(PI - 0.85), "down": -1.85, "up": -1.3,
	"down_right": -1.5, "down_left": -(PI - 1.5), "up_right": -1.1, "up_left": -(PI - 1.1)}

func _rest_pose() -> Array:
	if _new_body():
		return _new_rest()
	var held := _hold_entry(_weapon_kind())
	if not held.is_empty():
		# The Art builder's rest pose (version 82): the weapon's pivot (the bow's grip) from the hand point.
		return [_hold_angle(float(held["angle"])), _hand_point() + _hold_pt(held["grip"] if _is_bow() else held["weapon_hand"])]
	if _is_bow():
		var a: float = BOW_READY.get(facing8, BOW_READY.get(facing, 0.2))
		return [a, _hand_point() + Vector2(BOW_OUT * signf(cos(a)), 0.0)]
	if _is_staff():
		return [STAFF_READY.get(facing8, STAFF_READY.get(facing, -1.5)), _hand_point()]
	if _is_hammer():
		return _hammer_rest()
	return [READY_ANGLE.get(facing8, READY_ANGLE.get(facing, -1.85)), _hand_point()]


## The new look's bodies at rest (version 115). Darren, 4 December: "the weapons are not being held correctly", then
## on the card "In the body's own hand tonight". The PixelLab bodies stand with their hands on their hips, so until
## holding poses are drawn the weapon is in the hand where the picture draws it (each frame's own hand point, found in
## the picture by tools/new_art/cut_cast.py): a sword, a hammer or a staff stands upright in it, its tip or head up
## and leaning a little out from the body (Darren, 4 December 23:07: "the weapons are upside down", of them hanging
## tip down). No fist is drawn at rest for them (the body's own hand holds it). Claude's: the angles. The hand is the
## near one side on (version 116, the books' "hand" points read off the frames: tools/new_art/cut_cast.py NEAR).
## The bow (version 116, Darren 4 December 23:03 and 23:13, through the sprite thread: "when walking the bow is
## horizontal and when shooting its vertical infront", "yep sorted"): flat in the near hand, its limbs fore and aft,
## the string on top and drawn behind the body (so it runs behind the arm), a fist round the grip, rocking a little
## with the arm (NEW_BOW_ROCK a pixel the hand is off the strip's middle). Facing down or up its limbs point toward or
## away from you, so it is drawn short and narrow and turned out a little (NEW_BOW_TOWARD, NEW_BOW_EDGE, NEW_BOW_SPLAY:
## Claude's). Shooting it is upright
## in front at arm's length at shoulder height (NEW_BOW_SHOULDER, NEW_BOW_REACH), a fist round the grip and a hand
## on the string (no arms drawn yet: a stand-in until PixelLab's attack poses).
const NEW_UP_LEAN := 0.35     # a sword or hammer upright: how far out from straight up
const NEW_STAFF_LEAN := 0.45
const NEW_HAFT_HOLD := 0.7
const NEW_BOW_ROCK := 0.014       # radians a picture pixel (0.8 degrees: the sprite thread's)
const NEW_BOW_LIFT := 3.0         # the fist holds the grip this far toward the back limb (bow pixels)
const NEW_BOW_TOWARD := 0.85      # a limb pointing toward or away from you looks this long
const NEW_BOW_EDGE := 1.0         # and the bow this wide (its curve kept, so it reads as a bow)
const NEW_BOW_SPLAY := 0.8        # facing down or up, turned this far out to the hand's side (radians)
const NEW_BOW_SHOULDER := 37.0    # shooting: the grip this high over the feet (picture pixels)
const NEW_BOW_REACH := 15.0       # and this far out along the aim
## Which way the hand is from the body for the strip shown (+1 screen-right), from the middle of its hand points.
func _hand_side() -> float:
	var strip := _body_strip()
	var hands: Array = (_body_data().get("strips", {}) as Dictionary).get(strip[0], {}).get("hand", [])
	var sx := 0.0
	for h in hands:
		sx += float(h[0])
	if hands.is_empty() or absf(sx / hands.size() - _body_origin().x) < 0.5:
		return -1.0 if facing8.ends_with("left") or facing8 == "down" else 1.0
	return signf(sx / hands.size() - _body_origin().x) * (-1.0 if strip[3] else 1.0)


## The bow's rock with the arm swing: the hand this frame against the strip's middle, the front limb up as the hand
## comes forward (the same rule both ways round).
func _bow_rock() -> float:
	var strip := _body_strip()
	var hands: Array = (_body_data().get("strips", {}) as Dictionary).get(strip[0], {}).get("hand", [])
	if hands.size() < 2:
		return 0.0
	var mid := 0.0
	for h in hands:
		mid += float(h[0])
	mid /= hands.size()
	var dx := float(hands[posmod(int(strip[2]), hands.size())][0]) - mid
	if strip[3]:
		dx = -dx
	return -NEW_BOW_ROCK * dx


## The way the body shown faces, on the screen (0 right, PI/2 down): from its strip, so walking a diagonal (drawn
## side on or face on) the bow lies the way the body is drawn.
func _drawn_facing() -> float:
	var strip := _body_strip()
	var name_ := str(strip[0])
	var a := 0.0
	if name_.ends_with("down_right"):
		a = PI * 0.25
	elif name_.ends_with("up_right"):
		a = -PI * 0.25
	elif name_.ends_with("down"):
		a = PI * 0.5
	elif name_.ends_with("up"):
		a = -PI * 0.5
	elif name_.ends_with("left"):
		a = PI
	return PI - a if strip[3] else a


## At rest, a new body's bow lies flat in its hand (version 116).
func _bow_flat() -> bool:
	return _new_body() and _hold_kind() == "bow" and _held_still() and return_t <= 0.0 and weapon.has("blade")


## The flat bow's transform in the player's space (before `off`): bow space's +x (the arrow's way, the bow's back)
## points down, +y (the lower limb) back along the way the body faces; limbs pointing toward or away from you short,
## and the bow then narrow and tipped out to the hand's side so it does not shut to a line.
func _flat_bow_xform() -> Transform2D:
	var bp := BowArt.hand_px(str(weapon.get("blade", "")), SIZE)
	var f := _drawn_facing()
	var toward := absf(sin(f))
	# Facing down or up it is also turned on the ground so its limb nearer you points out to the hand's side
	# (NEW_BOW_SPLAY), so it shows beside the body.
	var ground := Vector2(cos(f), sin(f)).rotated(-_hand_side() * NEW_BOW_SPLAY * toward)
	var fwd := Vector2(ground.x, ground.y * NEW_BOW_TOWARD)
	var back := Vector2(_hand_side() * 0.5 * toward, 1.0).normalized() * lerpf(1.0, NEW_BOW_EDGE, toward)
	var rock := _bow_rock()
	var x := back.rotated(rock) * bp
	var y := -fwd.rotated(rock) * bp
	var o := _on_pixels_new(pose_hand) - y * NEW_BOW_LIFT
	return Transform2D(x, y, o)


## A place put on the new body's own pixels (version 116).
func _on_pixels_new(p: Vector2) -> Vector2:
	var u := _body_px()
	return FEET + ((p - FEET) / u).round() * u


## Where the bow is held shooting, aiming `dir`, from the player's centre: the crew in front of the chest; a new
## body at arm's length at shoulder height (version 116).
func _bow_aim_hand(dir: Vector2) -> Vector2:
	if _new_body():
		return FEET + (Vector2(0.0, -NEW_BOW_SHOULDER) + dir * NEW_BOW_REACH) * _body_px()
	return BOW_CHEST + dir * BOW_HOLD


func _new_rest() -> Array:
	var hand := _hand_point()
	var out := _hand_side()
	if _is_bow():
		# (Version 116: flat in the near hand, string on top; drawn by _flat_bow_xform. This angle is what the rest of
		# the code reads: the way an arrow on it would point, down, rocked a little with the arm.)
		return [PI * 0.5 + _bow_rock(), hand]
	if _is_staff():
		return [-PI * 0.5 + NEW_STAFF_LEAN * out, hand]
	var a := -PI * 0.5 + NEW_UP_LEAN * out
	if _is_hammer() and weapon.has("blade"):
		# A hammer's pivot is just under its head: the hand holds the haft lower down, NEW_HAFT_HOLD of the way to its end.
		var b := str(weapon["blade"])
		var g := str(weapon.get("grip", ""))
		var hs := str(_head_look()[0])
		var below := SwordArt.grip_size(g, hs).y - (SwordArt.pivot(b, g, hs).y - SwordArt.grip_origin(b, hs).y)
		hand += Vector2.RIGHT.rotated(a) * maxf(below, 0.0) * NEW_HAFT_HOLD * SwordArt.hand_px(SIZE)
	return [a, hand]


## A staff at rest stands upright in the hand, leaning a little the way you face.
const STAFF_READY := {"right": -1.4, "left": -(PI - 1.4), "down": -1.66, "up": -1.48,
	"down_right": -1.5, "down_left": -(PI - 1.5), "up_right": -1.4, "up_left": -(PI - 1.4)}


## The bow at rest: held upright at the side in the same hand as the sword, its
## back turned outwards and its string to the body, tipped a little forward. The
## angle is the way an arrow on it would point (0 = right). Facing down that hand
## is on screen-left and facing up on screen-right, as for the sword.
const BOW_READY := {"right": 0.2, "down_right": 0.25, "up_right": 0.15, "up": 0.2,
	"left": PI - 0.2, "down_left": PI - 0.25, "up_left": PI - 0.15, "down": PI - 0.2}
const BOW_OUT := 4.0        # at rest it is held this far out from the hand's place
const BOW_CHEST := Vector2(0, -10)
const BOW_HOLD := 15.0      # shooting, the bow is held this far in front of the chest
const BOW_RAISE := 0.05     # bringing it up from the side to the aim
const BOW_SNAP := 0.03      # the string going back after the arrow leaves
var bow_draw := 0.0         # how far the string is drawn, 0..1 (what is on screen)
var bow_nocked := false     # an arrow is on the string
var bow_from: Array = [0.0, Vector2.ZERO]   # the pose the shot began from
var bow_loosed := -9.0      # game_time the last arrow left


## The bow's pose. Shooting, it comes up to the aim and follows it; the string is
## drawn through the wind-up, snaps back as the arrow leaves, and the next arrow
## goes on just before the next shot of a chain.
func _update_bow_pose(delta: float) -> void:
	if _drawing_rune():
		# Drawing a Snipe: the bow is up at the aim and the string comes all the way back.
		var drawn := snipe_t if snipe_button >= 0 else float(rune_shot["t"])
		var k := clampf(drawn / BOW_RAISE, 0.0, 1.0)
		pose_angle = lerp_angle(float(bow_from[0]), aim_dir.angle(), k)
		pose_hand = (bow_from[1] as Vector2).lerp(_bow_aim_hand(aim_dir), k)
		var d := clampf(drawn / (SwingBuild.SNIPE_CHARGE if snipe_button >= 0 else maxf(RUNE_DRAW, 0.001)), 0.0, 1.0)
		bow_draw = 1.0 - (1.0 - d) * (1.0 - d)
		bow_nocked = true
		squash = squash.lerp(Vector2(1.04, 0.96), 1.0 - exp(-30.0 * delta))
	elif current_step >= 0:
		var wind := float(_move_info()["windup"]) / _speed()
		var k := clampf(step_elapsed / BOW_RAISE, 0.0, 1.0)
		pose_angle = lerp_angle(float(bow_from[0]), anim_dir.angle(), k)
		pose_hand = (bow_from[1] as Vector2).lerp(_bow_aim_hand(anim_dir), k)
		if hit_time >= 0.0:
			var d := clampf(step_elapsed / maxf(wind * 0.8, 0.001), 0.0, 1.0)
			bow_draw = 1.0 - (1.0 - d) * (1.0 - d)
			bow_nocked = true
			squash = squash.lerp(Vector2(1.03, 0.97) if _move_info().get("big", false) else Vector2.ONE, 1.0 - exp(-30.0 * delta))
		else:
			bow_draw = maxf(bow_draw - delta / BOW_SNAP, 0.0)
			var chaining := queued or (input.attack_held and not need_release)
			bow_nocked = chaining and step_elapsed > step_duration - 0.06
	else:
		var r := _rest_pose()
		pose_angle = r[0]
		pose_hand = r[1]
		if return_t > 0.0:
			return_t = maxf(return_t - delta, 0.0)
			var k := return_t / RETURN_TIME
			k = k * k
			pose_angle = lerp_angle(r[0], float(return_from[0]), k)
			pose_hand = (r[1] as Vector2).lerp(return_from[1], k)
		bow_draw = maxf(bow_draw - delta / BOW_SNAP, 0.0)
		bow_nocked = false
	lean = lerpf(lean, 0.0, 1.0 - exp(-12.0 * delta))
	squash = squash.lerp(Vector2.ONE, 1.0 - exp(-12.0 * delta))


func _update_pose(delta: float) -> void:
	if _is_bow():
		_update_bow_pose(delta)
		return
	if hold_button >= 0:
		# Spinning: the sword is held straight out and goes round with the body.
		var a := _hold_angle_now()
		pose_angle = a
		pose_hand = _hand_point() + Vector2.RIGHT.rotated(a) * 4.0
		lean = lerpf(lean, 0.0, 1.0 - exp(-12.0 * delta))
	elif current_step >= 0:
		# Settle only when nothing is queued and the button is up.
		var chaining := queued or (input.attack_held and not need_release)
		var heavy := _is_hammer()   # its head stays down for a moment, and is lifted slowly
		if step_elapsed > float(_swing_times()[1]) + (HAMMER_LINGER if heavy else 0.065) and not chaining and hit_pause <= 0.0:
			settle = minf(settle + delta / (0.2 if heavy else 0.13), 1.0)
		elif chaining:
			settle = maxf(settle - delta / 0.05, 0.0)
		var p := _attack_pose()
		pose_angle = p[0]
		pose_hand = p[1]
		if heavy:
			# The body goes with it: back into the wind-up, then over the blow.
			var fwd := signf(anim_dir.x) if absf(anim_dir.x) > 0.3 else 0.0
			var want := 0.0
			if step_elapsed < float(_swing_times()[0]) or _held_now():
				want = -0.13 * fwd
			elif step_elapsed < float(_swing_times()[1]) + HAMMER_LINGER:
				want = 0.16 * fwd
			lean = lerpf(lean, want, 1.0 - exp(-18.0 * delta))
		if p[2] or (smear_t0 < 0.0 and step_elapsed >= float(_swing_times()[1]) and not stepped):
			if smear_t0 < 0.0 or not stepped:
				_start_smear()
			if not stepped:
				# No step forward: swinging never moves you (it pushed you into enemies).
				stepped = true
				squash = Vector2(0.9, 1.1) if _move_info().get("big", false) else Vector2(0.95, 1.06)
		elif step_elapsed < float(_move_info()["windup"]) / _speed():
			# Wind up: crouch into it.
			squash = squash.lerp(Vector2(1.1, 0.9) if _move_info().get("big", false) else Vector2(1.04, 0.96), 1.0 - exp(-30.0 * delta))
	else:
		# At rest the sword snaps to its place (no spinning round when you turn).
		# Straight after a swing it eases there from where the swing ended.
		var r := _rest_pose()
		pose_angle = r[0]
		pose_hand = r[1]
		if return_t > 0.0:
			return_t = maxf(return_t - delta, 0.0)
			var k := return_t / RETURN_TIME
			k = k * k
			pose_angle = lerp_angle(r[0], float(return_from[0]), k)
			pose_hand = (r[1] as Vector2).lerp(return_from[1], k)
		lean = lerpf(lean, 0.0, 1.0 - exp(-12.0 * delta))
	squash = squash.lerp(Vector2.ONE, 1.0 - exp(-12.0 * delta))



## The swing's smear: one solid crescent over the whole arc, brightest at the
## leading edge, fading out over ~100 ms.
var smear_t0 := -1.0
var smear_a0 := 0.0
var smear_a1 := 0.0
var smear_center := Vector2.ZERO
var smear_dir := 0.0          # the swing's direction, as an angle
var smear_side := 1.0         # -1: the back-hand slash, mirrored
var smear_move := "slash"
const SMEAR_LIFE := 0.1

func _start_smear() -> void:
	var curve: Array = _move_info()["curve"]
	var side := swing_side
	smear_t0 = game_time
	smear_a0 = anim_dir.angle() + float(curve[0]) * side
	smear_a1 = anim_dir.angle() + float(curve[1]) * side
	smear_center = HAMMER_CHEST if _is_hammer() else _hand_point()
	smear_dir = anim_dir.angle()
	smear_side = side
	smear_move = anim_move


func _draw_trail() -> void:
	_draw_snipe_ring()
	# (The new look's held frames have the slash drawn in: version 117.)
	if smear_t0 < 0.0 or not weapon.has("blade") or _is_bow() or not _held().is_empty():
		return
	_draw_smear(trail_layer, {"t0": smear_t0, "a0": smear_a0, "a1": smear_a1, "center": smear_center,
		"dir": smear_dir, "side": smear_side, "move": smear_move})


## Ghostwield's copies of your swings: the same smears from the other hand, in
## the ghost's colour (the layer's material recolours them).
func _draw_ghost_trail() -> void:
	if not weapon.has("blade") or _is_bow() or not ghost_frames.is_empty():
		return                    # (the new look's ghost brings its own slash: version 137)
	for sm in ghost_smears:
		_draw_smear(ghost_trail, sm)


## The picture of a move's swing: the one drawn for it, or (until it is drawn)
## the sword's that is nearest. "" for a move with no swing in it (a staff's cast).
func _smear_piece(info: Dictionary) -> String:
	var piece := str(info.get("smear", "slash_smear"))
	if piece != "" and Art.piece_texture(piece) == null and info.has("smear_else"):
		return str(info["smear_else"])
	return piece


## One swing's smear on `layer`: {t0, a0, a1, center, dir, side, move}.
func _draw_smear(layer: Node2D, sm: Dictionary) -> void:
	var sa0: float = sm["a0"]
	var sa1: float = sm["a1"]
	var scenter: Vector2 = sm["center"]
	var sdir: float = sm["dir"]
	var sside: float = sm["side"]
	var smove: String = sm["move"]
	var age := (game_time - float(sm["t0"])) / SMEAR_LIFE
	if age >= 1.0:
		return
	var info: Dictionary = MOVES.get(smove, MOVES["slash"])
	var length_px := _reach_px() * float(info.get("reach", 1.0))
	var r_in := 3.0 + length_px * 0.45
	var r_out := 3.0 + length_px
	var thrust := absf(sa1 - sa0) < 0.05
	var piece := _smear_piece(info)
	if piece == "":
		return   # a cast: nothing is swung
	if Art.piece_texture(piece) != null:
		# The art reaches 40 px from the hand: scale it to this blade. A swing the
		# other way is the same picture mirrored across the aim (flipped left to
		# right, then turned half round). A thrust is a straight streak, never mirrored.
		var n := int(Art.piece(piece).get("frames", 4))
		var frame := mini(int(age * n), n - 1)
		if thrust:
			# A streak from the hand to where the thrust lands: stretched along its
			# length to the blade's reach, but kept thin, so a rapier's is a long
			# needle and not a fat bar.
			var tex := Art.piece_texture(piece)
			var o: Array = Art.piece(piece).get("origin", [48, 48])
			var fw := float(tex.get_width()) / n
			var along := (r_out + REACH_MARGIN) / 40.0
			var across := clampf(along, 1.6, 2.0) * (1.3 if info.get("big", false) else 1.0)
			layer.draw_set_transform(scenter, sdir, Vector2(along, across))
			layer.draw_texture_rect_region(tex, Rect2(-float(o[0]), -float(o[1]), fw, tex.get_height()), Rect2(frame * fw, 0, fw, tex.get_height()))
			layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		var back := sside < 0.0
		# (A spinning sweep, version 101: the swing's picture "whirl" times round, evenly apart.)
		var turns := maxi(int(info.get("whirl", 1)), 1)
		for k in turns:
			Art.draw_piece(layer, piece, frame, scenter,
				sdir + (PI if back else 0.0) + TAU * float(k) / float(turns), back, Color.WHITE, Art.PIXEL * r_out / 80.0)
		return
	var col: Color = weapon.get("hit_color", Color.WHITE).lerp(Color(0.8, 0.9, 1.0), 0.5)
	var fade := 1.0 - age
	if thrust:
		# A thrust: a straight streak along the blade instead of an arc.
		var d := Vector2.RIGHT.rotated(sa0)
		var n := d.orthogonal() * 4.0
		var c := scenter
		draw_colored_polygon_on(layer, PackedVector2Array([c + d * r_in - n, c + d * (r_out + 10.0) - n, c + d * (r_out + 10.0) + n, c + d * r_in + n]), Color(col.r, col.g, col.b, 0.8 * fade))
		return
	var steps := 16
	for i in steps:
		var s0 := float(i) / steps
		var s1 := float(i + 1) / steps
		var a0 := lerpf(sa0, sa1, s0)
		var a1 := lerpf(sa0, sa1, s1)
		var d0 := Vector2.RIGHT.rotated(a0)
		var d1 := Vector2.RIGHT.rotated(a1)
		# Thin at the trailing end, full width and opaque at the leading edge.
		var w0 := lerpf(r_out - 4.0, r_in, s0)
		var w1 := lerpf(r_out - 4.0, r_in, s1)
		var alpha := (0.15 + 0.85 * s1 * s1) * fade
		var c := scenter
		draw_colored_polygon_on(layer, PackedVector2Array([c + d0 * w0, c + d0 * r_out, c + d1 * r_out, c + d1 * w1]), Color(col.r, col.g, col.b, alpha))


func draw_colored_polygon_on(ci: CanvasItem, pts: PackedVector2Array, c: Color) -> void:
	# Long sweeps can make the quad cross itself; split it into two triangles.
	ci.draw_colored_polygon(PackedVector2Array([pts[0], pts[1], pts[2]]), c)
	ci.draw_colored_polygon(PackedVector2Array([pts[0], pts[2], pts[3]]), c)


func _draw_weapon() -> void:
	if tool_dir != Vector2.ZERO and tool_draw.is_valid():
		tool_draw.call(weapon_layer)      # a tool is swinging: for that moment it is in the hand, not the weapon
		return
	_draw_weapon_on(weapon_layer, Vector2.ZERO, _slot_glow())


## The weapon in your hand, drawn on `layer` and moved by `off` (a Spectre's is
## yours again, beside you). glow: how lit each slot is.
func _draw_weapon_on(layer: Node2D, off: Vector2, glow: Dictionary) -> void:
	if not _held().is_empty():
		return      # (the new look's held frames have the weapon in the hands: version 117)
	if not weapon.has("blade") or stowed:
		# Empty-handed (or the weapon is on the bar and a tool is picked, not swinging): just the fist at the side.
		var bare := _fist_tex()
		if bare != null:
			layer.draw_set_transform(off + _hand_point(), 0.0, Vector2(_fist_px(), _fist_px()))
			layer.draw_texture(bare, -(bare.get_size() * 0.5).floor())
			layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if _is_bow():
		_draw_bow_on(layer, off, glow)
		return
	var pose := _sword_pose()
	var angle: float = pose[0]
	var hand: Vector2 = off + (pose[1] as Vector2)
	# Mid-sweep the sword is hidden: the smear shows the swing (reads as a fast blur).
	var hidden := false
	if current_step >= 0:
		var times := _swing_times()
		hidden = step_elapsed >= float(times[0]) and step_elapsed < float(times[1]) and _smear_piece(_move_info()) != ""
		# (Held at the top of a held blow, the sledge waits in the hands: the sweep has not begun.)
		if _held_now():
			hidden = false
	if not hidden:
		# Art space: x right, y down, tip at the top. Rotate so "up" points along d.
		layer.draw_set_transform(hand, angle + PI * 0.5, Vector2(SwordArt.hand_px(SIZE), SwordArt.hand_px(SIZE)))
		var blade: String = weapon["blade"]
		var grip: String = weapon["grip"]
		# (No runes or threads on it: the spirit holds those. An empty line draws none.)
		var look := _head_look()
		var hs: String = look[0]
		SwordArt.draw(layer, blade, grip, [], hs, glow, -SwordArt.pivot(blade, grip, hs), _spirit_tint(layer),
			str(weapon.get("pommel", "plain_pommel")), bool(look[1]) if hs != "hand" else (SwordArt.one_edged(blade) and _edge_flipped(angle)),
			str(weapon.get("arrows", "")) if _is_staff() else "")
	# The fist sits on the grip but is drawn upright, never spun with the sword. (Both hands on a hammer or a staff:
	# the fists go with the forearms, on the hold's layers.)
	var fist := _fist_tex()
	if fist != null and not hold_now.get("own_fists", false):
		layer.draw_set_transform(hand, 0.0, Vector2(_fist_px(), _fist_px()))
		layer.draw_texture(fist, -(fist.get_size() * 0.5).floor())
		if _is_hammer():
			# A hammer is held in both hands: the other fist, further up the haft.
			layer.draw_set_transform(hand + Vector2.RIGHT.rotated(angle) * HAMMER_HANDS * Art.PIXEL, 0.0, Vector2(_fist_px(), _fist_px()))
			layer.draw_texture(fist, -(fist.get_size() * 0.5).floor())
	layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The fist closed over a weapon's grip, and world units to its pixel (before SIZE): the new look's small one for a
## new body (version 115), else the crew's.
func _fist_tex() -> Texture2D:
	return dressed("body/new_fist.png") if _new_body() else Art.texture("body/hand.png")


func _fist_px() -> float:
	return Art.NEW_PX / maxf(SIZE, 0.05) if _new_body() else Art.PIXEL


## The hand that holds the weapon, from the player's centre: where the forge
## spirit sends a rune's sign.
func weapon_hand() -> Vector2:
	return pose_hand if weapon.has("blade") and not stowed else _hand_point()


## Where that hand rests for the way the body faces (the spirit keeps to the other side).
func rest_hand() -> Vector2:
	return _hand_point()


## Where the middle of a hammer's or a staff's head is when it rests in both hands for the way you face, from the
## player's centre (Vector2.INF with any other weapon). The forge spirit keeps off it (version 84: the Overseer's note
## on 83, the spirit sat on the head facing down right, right and down left). From the rest pose, not the pose of the
## moment, so the spirit stays put through a chain of blows.
func resting_head() -> Vector2:
	if not (_is_hammer() or _is_staff()) or not weapon.has("blade") or _hold_entry(_weapon_kind()).is_empty():
		return Vector2.INF
	var blade: String = weapon["blade"]
	var grip: String = weapon["grip"]
	var r := _rest_pose()
	var head := Vector2(SwordArt.frame_w("hand") * 0.5, SwordArt.blade_size(blade, "hand").y * 0.5) - SwordArt.pivot(blade, grip, "hand")
	return (r[1] as Vector2) + (head * SwordArt.hand_px(SIZE)).rotated(float(r[0]) + PI * 0.5)


## The weapon lit by the spirit: ember when a sign has just landed in it, fading
## back to its own colours. Only your own weapon, not a ghost's or a Spectre's.
func _spirit_tint(layer: Node2D) -> Color:
	var since := game_time - spirit_lit
	if layer != weapon_layer or since < 0.0 or since >= ForgeSpirit.TINT_TIME:
		return Color.WHITE
	return ForgeSpirit.EMBER.lerp(Color.WHITE, since / ForgeSpirit.TINT_TIME)


## Aiming to the left the bow's picture is turned over, so the grip's slots stay
## towards the ground instead of ending up on top.
func _bow_flipped() -> bool:
	return cos(pose_angle) < 0.0


## A place on the bow (BowArt's bow space, art pixels) as an offset from the
## player's centre.
func _bow_point(local: Vector2) -> Vector2:
	if _bow_flipped():
		local.y = -local.y
	return pose_hand + (local * BowArt.hand_px(str(weapon.get("blade", "")), SIZE)).rotated(pose_angle)


## The bow in the hand: stave, string and arrow turned to the aim, then the fist
## on the grip, upright as always. (A second fist on the string hid the face
## whenever you aimed down, so the string is drawn back without one.)
func _draw_bow_on(layer: Node2D, off: Vector2, glow: Dictionary) -> void:
	var limbs: String = weapon["blade"]
	var bp := BowArt.hand_px(limbs, SIZE)
	var flat := hold_now.has("string")
	if flat:
		# (Version 116: lying flat in the near hand; its string is on the layer behind the body.)
		var xf := _flat_bow_xform()
		xf.origin += off
		layer.draw_set_transform_matrix(xf)
	else:
		layer.draw_set_transform(off + pose_hand, pose_angle, Vector2(bp, -bp if _bow_flipped() else bp))
	BowArt.draw_hand(layer, limbs, str(weapon["grip"]), str(weapon.get("pommel", "plain_string")), str(weapon.get("arrows", "")),
		[], glow, bow_draw, bow_nocked, _spirit_tint(layer), not flat)
	if _new_body() and not hold_now.get("own_fists", false):
		# Shooting with a new body (version 116): a fist round the upright grip, its thumb on the arrow's side, and a
		# hand hooked on the string at the nock while it is drawn (no arms yet: a stand-in).
		var u := Art.NEW_PX / maxf(SIZE, 0.05)
		var side := -1.0 if cos(pose_angle) < 0.0 else 1.0
		var grip := dressed("body/new_fist_grip.png")
		if grip != null:
			layer.draw_set_transform(off + _on_pixels_new(pose_hand), 0.0, Vector2(u * side, u))
			layer.draw_texture(grip, -Vector2(2, 3))
		var hook := dressed("body/new_fist_draw.png")
		if hook != null and (bow_nocked or bow_draw > 0.02):
			layer.draw_set_transform(off + _on_pixels_new(_bow_point(BowArt.nock(limbs, bow_draw))), 0.0, Vector2(u, u))
			layer.draw_texture(hook, -Vector2(1, 1))
	else:
		var fist := _fist_tex()
		if fist != null and not hold_now.get("own_fists", false):
			layer.draw_set_transform(off + pose_hand, 0.0, Vector2(_fist_px(), _fist_px()))
			layer.draw_texture(fist, -(fist.get_size() * 0.5).floor())
	layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- Holding the hammer, the staff and the bow (version 82) -------------------------------------------------------
# The Art builder's rest poses (art/body/holds.json, from holds2.py; Darren, 28 November 23:06Z: "Finally"). A hammer
# rests on the shoulder and a staff across the body, both fists on it, with forearms from the elbows to the fists (the
# body strips *_two have both lower arms off). The bow hangs in the hand at the side, its back out and its string to
# the body; side on it is held a little in front on a short forearm (*_bow: the near lower arm off). Everything is in
# screen px from the body's hand point; the left facings mirror the right ones (x -> -x, angle -> PI - angle).
# Claude's: in a blow, a shot or while it eases back to rest the fists stay where they sit on the weapon and the
# forearms reach from the same elbows to wherever they are (as the Art builder asked); a blow moves the hands (the
# old blow places are now where the two fists' middle is); the weapon is then behind the body facing away or when a
# hammer or staff is raised, with both arms (so it never hides the face or the chest), in front otherwise (the rest
# poses' layers are for standing still); facing away the forearms show only in a blow, from holds2.py's elbows.

const HOLDS := "body/holds.json"
const ARM_LINE := Color8(25, 20, 42)        # the forearm's outline (holds.json "forearm")
## Facing away no forearm is drawn at rest (the hands are in front of him, out of sight). A blow brings the weapon
## out to where they show: the elbows then, from holds2.py's ARMS (screen px from the hand point).
const AWAY_ELBOWS := {"up": [Vector2(-20, -4), Vector2(2, -4)], "up_right": [Vector2(-20, -4), Vector2(0, -4)]}
const RAISED := -0.5        # in a blow a hammer or staff with its head up this far (the sine of its angle) is behind you
## The face, from the player's centre (screen px): its skin, 16 wide from the brow to the chin, its middle by facing
## (the left ones mirrored). In a blow a hammer or staff that would lie over it is drawn behind you.
const FACE_MIDDLE := {"down": 0.0, "down_right": 2.0, "right": 5.0}
const FACE_TOP := -30.0
const FACE_BOTTOM := -20.0
## How the weapon is held this frame (worked out by _update_hold): {behind, own_fists, arms: [{from, to, on}],
## fists: [{at, on}]}, with "on" the layer ("back", "mid", "front"). Empty: no hold (a sword, empty hands, a tool).
var hold_now := {}
static var _arm_cache := {}


## The kind of weapon in the hand that has a hold: "hammer", "staff", "bow", or "".
## What a hit of this weapon counts for against a brute's shield (`scrap_brute.gd` `shield_hits`): 0 a rune's arrow or
## bolt (the brute counts those once a use), 2 a hammer's finisher, else 1.
func _blow_weight(shot) -> int:
	if shot != null and str(shot.rune) != "":
		return 0
	if shot == null and finishing and _is_hammer():
		return 2
	return 1


func _weapon_kind() -> String:
	if not weapon.has("blade") or stowed:
		return ""
	if _is_hammer():
		return "hammer"
	if _is_staff():
		return "staff"
	if _is_bow():
		return "bow"
	return ""


## The same while it is in the hands now: not while a tool swings or you are down.
func _hold_kind() -> String:
	if tool_dir != Vector2.ZERO or is_down or rise_timer > 0.0:
		return ""
	return _weapon_kind()


## holds.json's pose of `kind` for the way the body faces (a left facing: the right one, mirrored by _hold_pt and
## _hold_angle).
func _hold_entry(kind: String) -> Dictionary:
	if kind == "":
		return {}
	var poses: Dictionary = Art.json(HOLDS).get("poses", {})
	return poses.get(kind, {}).get(facing8.replace("left", "right"), {})


func _hold_pt(a) -> Vector2:
	var v := Vector2(float(a[0]), float(a[1]))
	return Vector2(-v.x, v.y) if facing8.ends_with("left") else v


func _hold_angle(a: float) -> float:
	return PI - a if facing8.ends_with("left") else a


## Both hands on a hammer or a staff: how far along it from its pivot toward its head (screen px) the middle of the
## two fists is, for the way you face (0: no hold). A blow moves the hands, and the weapon is put so they hold it.
func _grip_mid() -> float:
	var e := _hold_entry(_weapon_kind())
	if e.is_empty() or (e.get("fists", []) as Array).size() != 2:
		return 0.0
	var d := Vector2.RIGHT.rotated(_hold_angle(float(e["angle"])))
	var at := _hold_pt(e["weapon_hand"])
	return ((_hold_pt(e["fists"][0]) - at).dot(d) + (_hold_pt(e["fists"][1]) - at).dot(d)) * 0.5


## Which side of a hammer's or a staff's head is seen (version 83; Darren, 29 November: "Can we have the hammer change
## rotation when the player turns, it stays facing flat what every way player turns which wouldn't happen"). At rest it
## goes by the way you face: its side facing right or left, three quarters on the diagonals, end-on at a striking face
## facing down and from behind facing up. A slam (or a staff's cast) is swung along the aim, so it goes by the aim the
## same way; a side swing goes round flat, seen from above, so it shows the side. Returns [scale, mirrored]: the scale
## SwordArt draws the head with (the side, "hand", when the head has no picture for that view) and whether the
## picture is flipped (a three-quarter view is drawn turning right). The side view keeps the one-edged rule.
const HEAD_VIEW := {"right": "", "down_right": "q", "down": "end", "up_right": "q", "up": "back"}
const HEAD_SIDE_COS := 0.8      # an aim this close to level shows the side...
const HEAD_END_COS := 0.35      # ...and this close to straight down or up, the end

func _head_look() -> Array:
	if not weapon.has("blade") or not (_is_hammer() or _is_staff()):
		return ["hand", false]
	var want := _head_view()
	var hs := SwordArt.head_scale(str(weapon["blade"]), want[0])
	return [hs, bool(want[1]) if hs == "hand_q" else false]


## The view wanted, whatever pictures the head has: [view ("", "q", "end" or "back"), seen from the left].
func _head_view() -> Array:
	if current_step < 0 or settle > 0.5:
		return [HEAD_VIEW.get(facing8.replace("left", "right"), ""), facing8.ends_with("left")]
	if _is_hammer() and str(_move_info().get("shape", "")) != "impact":
		return ["", false]   # a side swing
	var aim := anim_dir.angle()
	var c := absf(cos(aim))
	return ["" if c > HEAD_SIDE_COS else ("q" if c > HEAD_END_COS else ("end" if sin(aim) > 0.0 else "back")), cos(aim) < 0.0]


## Would the hammer or staff in the hand, as it is posed now, lie over the face? (From its butt to its head along
## the pivot's line, a pixel either side.)
func _hides_face() -> bool:
	var base := facing8.replace("left", "right")
	if not FACE_MIDDLE.has(base) or not weapon.has("blade"):
		return false
	var mx: float = FACE_MIDDLE[base] * (-1.0 if facing8.ends_with("left") else 1.0)
	var face := Rect2(mx - 8.0, FACE_TOP, 16.0, FACE_BOTTOM - FACE_TOP).grow(1.0)
	var blade: String = weapon["blade"]
	var grip: String = weapon["grip"]
	var hs: String = _head_look()[0]
	var piv := SwordArt.pivot(blade, grip, hs)
	var size := SwordArt.frame_size(blade, grip, hs)
	var d := Vector2.RIGHT.rotated(pose_angle) * SwordArt.hand_px(SIZE)
	var head := pose_hand + d * piv.y
	var butt := pose_hand - d * (size.y - piv.y)
	for k in 17:
		if face.has_point(butt.lerp(head, float(k) / 16.0)):
			return true
	return false


## Standing with it at rest: not in a blow, a shot, a spin or easing back after one.
func _held_still() -> bool:
	return current_step < 0 and hold_button < 0 and not _drawing_rune() and return_t <= 0.0


## A place put on the body's own pixels (whole art pixels from the feet).
static func _on_pixels(p: Vector2) -> Vector2:
	return FEET + ((p - FEET) / Art.PIXEL).round() * Art.PIXEL


## An elbow, going with the body when it leans or squashes in a blow.
func _elbow(p: Vector2) -> Vector2:
	return _on_pixels(FEET + ((p - FEET) * squash).rotated(lean))


func _update_hold() -> void:
	hold_now = {}
	var kind := _hold_kind()
	var e := _hold_entry(kind)
	if _new_body() and _held_still():
		e = {}      # (at rest the new look's body holds the weapon in its own hand: version 115)
	if _bow_flat() and weapon_group.visible and not stowed:
		# The flat bow (version 116): in front of the body but facing away, the string behind the body, the fist over it.
		var xf := _flat_bow_xform()
		var t := BowArt.tips(str(weapon["blade"]), 0.0)
		hold_now = {"behind": facing8 in ["up", "up_left", "up_right"], "own_fists": true, "arms": [],
			"fists": [{"at": _on_pixels_new(pose_hand), "on": "front", "pic": "flat"}],
			"string": [xf * ((t[0] as Vector2) + Vector2(0.5, 0.5)), xf * ((t[1] as Vector2) + Vector2(0.5, 0.5))]}
		weapon_group.show_behind_parent = hold_now["behind"]
	elif not e.is_empty() and weapon_group.visible:
		hold_now = _work_out_hold(kind, e)
		weapon_group.show_behind_parent = hold_now["behind"]
	for n in [arms_back, arms_mid, arms_front]:
		n.visible = not hold_now.is_empty()
		n.self_modulate = self_modulate     # the land's light on the body is on its forearms too
		if n.visible:
			n.queue_redraw()


func _work_out_hold(kind: String, e: Dictionary) -> Dictionary:
	var still := _held_still()
	var layer := str(e.get("layer", "front"))
	var away := facing8 in ["up", "up_left", "up_right"]
	# In a blow a hammer or staff raised (its head up the screen: over the head, hauled back over the shoulder) is
	# behind you with both arms, so it never hides the face or the chest.
	var raised := not still and kind != "bow" and (away or sin(pose_angle) < RAISED)
	var behind := (layer != "front") if still else (away or raised or (kind != "bow" and _hides_face()))
	var out := {"behind": behind, "own_fists": false, "arms": [], "fists": []}
	var hand := _hand_point()
	if kind == "bow":
		var grip := _on_pixels(pose_hand)
		if _strip_suffix() == "_bow":
			# Side on: a forearm from the near elbow to the grip, under the bow and its fist.
			for fa in e.get("forearms", []):
				out["arms"].append({"from": _elbow(hand + _hold_pt(fa["from_elbow"])), "to": grip, "on": "mid"})
		if still and layer == "behind":
			# At the side the bow is under the body and the fist over it, at the grip.
			out["own_fists"] = true
			out["fists"].append({"at": grip, "on": "front"})
		return out
	# A hammer or a staff: the fists where they sit on it at rest, turned with it.
	out["own_fists"] = true
	var rest_a := _hold_angle(float(e["angle"]))
	var rest_at := _hold_pt(e["weapon_hand"])
	var fists: Array = []
	for f in e.get("fists", []):
		fists.append(_on_pixels(pose_hand + (_hold_pt(f) - rest_at).rotated(pose_angle - rest_a)))
	var arms: Array = e.get("forearms", [])
	if not arms.is_empty():
		for fa in arms:
			var i := int(fa["to_fist"])
			var on := "back" if fa.get("behind_body", false) or raised else "front"
			out["arms"].append({"from": _elbow(hand + _hold_pt(fa["from_elbow"])), "to": fists[i], "on": on})
			out["fists"].append({"at": fists[i], "on": on})
	elif not still and fists.size() == 2:
		# Facing away, in a blow: under the body, each elbow to the fist nearer it at rest.
		var els: Array = AWAY_ELBOWS.get(facing8.replace("left", "right"), [])
		if els.size() == 2:
			var ea := hand + _hold_pt(els[0])
			var eb := hand + _hold_pt(els[1])
			var f0 := hand + _hold_pt(e["fists"][0])
			var f1 := hand + _hold_pt(e["fists"][1])
			var straight := ea.distance_to(f0) + eb.distance_to(f1) <= ea.distance_to(f1) + eb.distance_to(f0)
			for pair in [[ea, 0 if straight else 1], [eb, 1 if straight else 0]]:
				out["arms"].append({"from": _elbow(pair[0]), "to": fists[pair[1]], "on": "back"})
				out["fists"].append({"at": fists[pair[1]], "on": "back"})
	return out


func _arms_layer(name_: String, on: String) -> Node2D:
	var n := Node2D.new()
	n.name = name_
	n.visible = false
	add_child(n)
	n.draw.connect(func(): _draw_arms_on(n, Vector2.ZERO, on, _flash_tint()))
	return n


## The forearms and fists of the hold that are on layer `on`, moved by `off` (a Spectre's are yours again).
func _draw_arms_on(layer: CanvasItem, off: Vector2, on: String, tint: Color) -> void:
	if hold_now.is_empty() or not _held().is_empty():
		return
	if _new_body():
		# The new look's body has its arms drawn already (version 115): only a fist, at the new size, closed over the
		# weapon where the hold puts one (a stand-in until the new body's holds are drawn). The flat bow's string is
		# drawn behind the body (version 116), so it runs behind the arm.
		var s := Art.NEW_PX / maxf(SIZE, 0.05)
		if on == "back" and hold_now.has("string"):
			var cord := BowArt.string_color(str(weapon.get("pommel", "plain_string")))
			var ends: Array = hold_now["string"]
			var w := (ends[1] as Vector2) - (ends[0] as Vector2)
			# Stepped pixel by pixel along it, one picture pixel square each, so it stays a crisp one-pixel line.
			var n := int(ceilf(w.length() / s))
			for k in n + 1:
				var q := _on_pixels_new((ends[0] as Vector2) + w * (float(k) / maxf(float(n), 1.0)))
				layer.draw_rect(Rect2(off + q - Vector2(s, s) * 0.5, Vector2(s, s)), Color(cord.r * tint.r, cord.g * tint.g, cord.b * tint.b, cord.a * tint.a))
		for f in hold_now["fists"]:
			if f["on"] != on:
				continue
			var nf := dressed("body/new_fist_%s.png" % f["pic"]) if f.has("pic") else dressed("body/new_fist.png")
			if nf != null:
				layer.draw_set_transform(off + (f["at"] as Vector2), 0.0, Vector2(s, s))
				layer.draw_texture(nf, -(nf.get_size() * 0.5).floor(), tint)
		layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	for a in hold_now["arms"]:
		if a["on"] != on:
			continue
		var e := Vector2i((((a["from"] as Vector2) - FEET) / Art.PIXEL).round())
		var f := Vector2i((((a["to"] as Vector2) - FEET) / Art.PIXEL).round())
		var made := forearm_picture(character, e, f)
		layer.draw_set_transform(off + FEET + Vector2(made[1]) * Art.PIXEL, 0.0, Vector2(Art.PIXEL, Art.PIXEL))
		layer.draw_texture(made[0], Vector2.ZERO, tint)
	var fist := Art.texture("body/hand.png")
	if fist != null:
		for f in hold_now["fists"]:
			if f["on"] != on:
				continue
			layer.draw_set_transform(off + (f["at"] as Vector2), 0.0, Vector2(Art.PIXEL, Art.PIXEL))
			layer.draw_texture(fist, -(fist.get_size() * 0.5).floor(), tint)
	layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A forearm as the Art builder draws it (holds2.py `forearm`): a line 2 art px thick from the elbow to the fist, in
## the shirt colour, the pixels on its lower and right edges in the shade, a 1 px outline round it. In art pixels from
## the feet; the cells: 0 the shirt colour, 1 the shade, 2 the outline. (Rounded half to even, as Python rounds, so
## it lands on the same pixels as the agreed pictures.)
static func forearm_cells(e: Vector2i, f: Vector2i) -> Dictionary:
	var fill := {}
	var n := maxi(absi(f.x - e.x), absi(f.y - e.y)) * 2 + 1
	for k in n + 1:
		var t := float(k) / float(maxi(n, 1))
		var x := _round_even(float(e.x) + float(f.x - e.x) * t)
		var y := _round_even(float(e.y) + float(f.y - e.y) * t)
		for dx in 2:
			for dy in 2:
				fill[Vector2i(x + dx, y + dy)] = true
	var out := {}
	for c in fill:
		out[c] = 1 if not fill.has(c + Vector2i(0, 1)) or not fill.has(c + Vector2i(1, 0)) else 0
	for c in fill:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not fill.has(c + d):
				out[c + d] = 2
	return out


static func _round_even(v: float) -> int:
	if v - floorf(v) == 0.5:
		return int(2.0 * roundf(v * 0.5))
	return int(roundf(v))


## The forearm's picture and its top left (art pixels from the feet), made once for each shape. (The rounding
## depends on whether the elbow is on an odd or even pixel, so that is part of the shape.)
static func forearm_picture(who: String, e: Vector2i, f: Vector2i) -> Array:
	var par := Vector2i(posmod(e.x, 2), posmod(e.y, 2))
	var key := "%s %d %d %d %d" % [who, f.x - e.x, f.y - e.y, par.x, par.y]
	if not _arm_cache.has(key):
		var cols: Dictionary = Art.json(HOLDS).get("colours", {}).get(who, {})
		var shirt := _rgb(cols.get("W", []), Color8(170, 144, 112))
		var shade := _rgb(cols.get("w", []), Color8(122, 96, 80))
		var cells := forearm_cells(par, par + f - e)
		var lo := Vector2i(1 << 20, 1 << 20)
		var hi := -lo
		for c in cells:
			lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
			hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
		var img := Image.create(hi.x - lo.x + 1, hi.y - lo.y + 1, false, Image.FORMAT_RGBA8)
		for c in cells:
			img.set_pixelv(c - lo, [shirt, shade, ARM_LINE][int(cells[c])])
		_arm_cache[key] = [ImageTexture.create_from_image(img), lo - par]
	var made: Array = _arm_cache[key]
	return [made[0], e + (made[1] as Vector2i)]


static func _rgb(a, fallback: Color) -> Color:
	return Color8(int(a[0]), int(a[1]), int(a[2])) if a is Array and a.size() >= 3 else fallback


## Where the other hand is: the sword hand's place mirrored across the body. Side
## on, both hands are at the same place on screen, so the far one sits a little
## back and up, and the near one a little forward and down.
func _off_hand_point() -> Vector2:
	var h := _hand_point()
	match facing8:
		"right":
			return h + Vector2(-5, -5)
		"left":
			return h + Vector2(-7, 4)
	return Vector2(-h.x, h.y)


## The ghost sword at rest: the real sword's stance mirrored, so the two fan out.
const GHOST_READY := {"down": -1.29, "down_right": -1.1, "right": -1.35, "up_right": -2.04,
	"up": -1.84, "up_left": -1.1, "left": -2.75, "down_left": -2.04}

func _ghost_rest_angle() -> float:
	return GHOST_READY.get(facing8, -1.3)


## The ghost sword's pose: [angle, hand, hidden]. It rests in the other hand,
## winds up when a copy of your swing is on its way, is hidden for the copy's
## smear, holds where the cut ended and eases back.
const GHOST_HOLD := 0.1

func _ghost_pose() -> Array:
	var angle := _ghost_rest_angle()
	var hand := _off_hand_point()
	var hidden := false
	var reach := 0.0
	if not ghost_show.is_empty():
		var since := game_time - float(ghost_show["t0"])
		var curve: Array = MOVES.get(str(ghost_show["move"]), MOVES["slash"])["curve"]
		var end_a: float = (ghost_show["dir"] as Vector2).angle() + float(curve[1]) * float(ghost_show["side"])
		if since < SWEEP_TIME:
			hidden = true
		elif since < GHOST_HOLD:
			angle = end_a
			reach = 3.0
		elif since < GHOST_HOLD + RETURN_TIME:
			var k := 1.0 - (since - GHOST_HOLD) / RETURN_TIME
			angle = lerp_angle(angle, end_a, k * k)
			reach = 3.0 * k
	if not ghost_swings.is_empty():
		# A copy is on its way: swing back to where it starts from.
		var g: Dictionary = ghost_swings[0]
		var curve: Array = MOVES.get(str(g["move"]), MOVES["slash"])["curve"]
		var start_a: float = (g["dir"] as Vector2).angle() + float(curve[0]) * float(g["side"])
		var lead := clampf(1.0 - (float(g["at"]) - game_time) / GHOST_DELAY, 0.0, 1.0)
		angle = lerp_angle(angle, start_a, clampf(lead / 0.5, 0.0, 1.0))
		reach = maxf(reach, 3.0 * lead)
	return [angle, hand + Vector2.RIGHT.rotated(angle) * reach, hidden]


## The ghost sword: your own sword, drawn in the other hand. (Its CanvasGroup's
## material turns the whole picture see-through and ghost-coloured.)
func _draw_ghost() -> void:
	if not weapon.has("blade") or _is_bow():
		return
	if _ghost_replay():
		return
	var pose := _ghost_pose()
	if pose[2]:
		return
	var angle: float = pose[0]
	var blade: String = weapon["blade"]
	var grip: String = weapon["grip"]
	ghost_layer.draw_set_transform(pose[1], angle + PI * 0.5, Vector2(SwordArt.hand_px(SIZE), SwordArt.hand_px(SIZE)))
	SwordArt.draw(ghost_layer, blade, grip, [], "hand", {}, -SwordArt.pivot(blade, grip, "hand"), Color.WHITE,
		str(weapon.get("pommel", "plain_pommel")), SwordArt.one_edged(blade) and cos(angle) <= 0.0)
	ghost_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## GHOSTWIELD IN THE NEW LOOK (version 137, Darren: "the ghos wield animation is weird"): the old ghost was the old
## look's sword picture at the old crew's other hand, with the old drawn smear, beside a body drawn from the approved
## frames. Now, while the body holds its forged weapon (HandArt), the ghost is that weapon itself as the approved frames
## hold and swing it, GHOST_DELAY later (when its copy of the swing lands), from the other side: mirrored about the feet
## facing us or away, and a step behind the body seen side on (the far hand). The slash comes with it; no old smear.
const GHOST_KEEP := 0.4         # seconds of the weapon's frames kept for the replay
const GHOST_SIDE := Vector2(-5.0, -3.0)   # seen side on: how far back (against the facing) and up the far hand's ghost is

var ghost_frames: Array = []    # [[game_time, {layers, origin, at, angle, scale}]], oldest first


## Each frame while a ghost is out: what the weapon is drawn as now (its parts and its slash, not the body).
func _keep_ghost_frame() -> void:
	if not _ghost_shown() or not _holding_art():
		ghost_frames.clear()
		return
	var b := _body_now()
	var h := _held()
	if not b.has("layers") or h.is_empty() or (h["hand"] as Dictionary).is_empty():
		ghost_frames.clear()
		return
	var l: Dictionary = h["hand"]
	var own := {}
	for part in l.get("parts", []):
		own[part["tex"]] = true
	if l.get("fx") != null:
		own[l["fx"]] = true
	var keep: Array = []
	for layer in b["layers"]:
		if own.has(layer[0]):
			keep.append(layer)
	ghost_frames.append([game_time, {"layers": keep, "origin": b["origin"], "at": b["at"], "angle": b["angle"], "scale": b["scale"]}])
	while ghost_frames.size() > 2 and float(ghost_frames[1][0]) <= game_time - GHOST_KEEP:
		ghost_frames.pop_front()


## Draws the replay: false when there is nothing to replay (the old look's ghost is drawn then).
func _ghost_replay() -> bool:
	if ghost_frames.is_empty():
		return false
	var want := game_time - GHOST_DELAY
	var g: Dictionary = ghost_frames[0][1]
	for f in ghost_frames:
		if float(f[0]) > want:
			break
		g = f[1]
	var scale: Vector2 = g["scale"]
	var at: Vector2 = g["at"]
	if facing8 == "left" or facing8 == "right":
		var back := -1.0 if facing8 == "right" else 1.0
		at += Vector2(GHOST_SIDE.x * back, GHOST_SIDE.y) * _body_px()
	else:
		scale.x = -scale.x
	ghost_layer.draw_set_transform(at * SIZE, g["angle"], scale * SIZE)
	_draw_body_on(ghost_layer, g, Color.WHITE)
	ghost_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## A one-edged blade (sabre, falchion) is drawn with its edge on the left of the
## picture, which is the anticlockwise side of the sword in the hand. Mid-swing
## the edge leads the cut; at rest it faces away from the body.
func _edge_flipped(angle: float) -> bool:
	if current_step >= 0 and not _is_thrust(_move_info()["curve"]):
		return swing_side > 0.0   # a clockwise cut: the edge goes on the other side
	return cos(angle) > 0.0


## How lit each slot is: a rune firing (and its bands), or the swing passing up the sword.
func _slot_glow() -> Dictionary:
	var lit := {}
	for s in slot_flash:
		var since := game_time - float(slot_flash[s])
		if since >= 0.0 and since < 0.45:
			lit[s] = 1.0 - since / 0.45
	for s in sweep_flash:
		var since := game_time - float(sweep_flash[s])
		if since >= 0.0 and since < 0.1:
			lit[s] = maxf(float(lit.get(s, 0.0)), 1.0)
	return lit


## A slot's position in the world, following the sword in hand.
func _slot_world(i: int) -> Vector2:
	if _is_bow():
		return global_position + _bow_point(BowArt.slot_at(str(weapon["blade"]), str(weapon["grip"]), i) + Vector2(0.5, 0.5))
	var pose := _sword_pose()
	var angle: float = pose[0]
	var hand: Vector2 = pose[1]
	var blade: String = weapon["blade"]
	var grip: String = weapon["grip"]
	var hs: String = _head_look()[0]
	var local := (SwordArt.slot_center(blade, grip, hs, i) - SwordArt.pivot(blade, grip, hs)) * SwordArt.hand_px(SIZE)
	return global_position + hand + local.rotated(angle + PI * 0.5)


## The sword's tip in the world.
func _tip_world() -> Vector2:
	if _is_bow():
		return global_position + _bow_point(BowArt.tips(str(weapon["blade"]), bow_draw)[0])
	var pose := _sword_pose()
	var d := Vector2.RIGHT.rotated(float(pose[0]))
	var blade: String = weapon.get("blade", "iron_broadsword")
	var grip: String = weapon.get("grip", "wooden_grip")
	var length_px := SwordArt.pivot(blade, grip, _head_look()[0]).y * SwordArt.hand_px(SIZE)
	return global_position + pose[1] + d * length_px
