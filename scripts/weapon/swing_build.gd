extends RefCounted
## The swing path (3 November design). A sword is a blade plus a grip. A bow
## (14 November) is put together the same way: see "Bows" below.
## - The blade's shape sets the three-hit chain you always swing, and how it
##   feels: speed, reach, arc and one lean (11 November, the six blade shapes).
##   Its metal sets the damage.
## - Grip and blade both have slots. Slots hold runes (effects) or bands (modifiers).
## - Read the sword as one line from the bottom of the grip to the tip of the blade.
##   A band boosts the next rune above it. Bands in a row stack onto that rune.
##   A band with no rune above it does nothing.

signal changed

## The six blade shapes (Game Bible, "Blade shapes", decided 11 November). Every
## sword blade in the game is one of these. The numbers are multiples of the
## broadsword of the same metal, and damage x speed stays within a tenth of the
## broadsword's for every shape: a shape is a way of playing, not more power.
##   chain       the three moves (tuned in MOVES in player.gd)
##   swing_move  walking speed while swinging (most blades: 0.9)
##   crit        extra crit chance
##   mods        what the shape itself adds or takes: "knock" is how hard it shoves
## THE TYPES FAR APART (22 December 2026, Darren: "i want them feeling different for all types"): the gaps between the
## types of all four weapons are about twice as wide as they were (the dagger now strikes five times while a greatsword
## strikes once), each still doing about the same a second. The numbers are Claude's; the README has old beside new.
static var SHAPES := {
	"dagger": {"name": "Dagger", "chain": ["dagger_stab", "dagger_slash", "dagger_finish"],
		"damage": 0.45, "speed": 2.2, "reach": 0.55, "swing_move": 1.0, "mods": {"knock": -0.7},
		"desc": "Stab, slash, stab: a blur of light cuts. Very short reach, and you keep your full speed while attacking."},
	"sabre": {"name": "Sabre", "chain": ["sabre_slash", "sabre_back", "sabre_sweep"],
		"damage": 0.7, "speed": 1.45, "reach": 0.9, "crit": 0.15, "swing_move": 0.9, "mods": {"knock": -0.4},
		"desc": "Slash, backslash, wide sweep: quick, light, wide cuts with 15% more crit chance, on quick feet."},
	"broadsword": {"name": "Broadsword", "chain": ["slash", "slash", "overhead"],
		"damage": 1.0, "speed": 1.0, "reach": 1.0,
		"desc": "Slash, slash, overhead: the balanced blade."},
	"rapier": {"name": "Rapier", "chain": ["thrust", "thrust", "long_thrust"],
		"damage": 0.8, "speed": 1.25, "reach": 1.4, "swing_move": 0.85, "mods": {"knock": -0.3},
		"desc": "Thrust, thrust, lunge: long, straight reach, and each thrust goes through to a second enemy."},
	"falchion": {"name": "Falchion", "chain": ["chop", "chop", "cleave"],
		"damage": 1.55, "speed": 0.65, "reach": 0.85, "swing_move": 0.7, "mods": {"knock": 0.3},
		"desc": "Chop, chop, cleave: slow, heavy hits that throw enemies back, and the cleave staggers them."},
	"greatsword": {"name": "Greatsword", "chain": ["great_sweep", "great_back", "slam"],
		"damage": 2.25, "speed": 0.45, "reach": 1.5, "swing_move": 0.5, "mods": {"knock": 0.6},
		"desc": "Sweep, backswing, slam: huge, crushing swings with a huge reach, but very slow, and you walk at half speed while swinging."},
}
const SHAPE_ORDER := ["dagger", "sabre", "broadsword", "rapier", "falchion", "greatsword"]
static var SWING_MOVE := 0.8        # walking speed while swinging, unless the shape says otherwise (Darren's lab, version 57; was 0.9)

## What a move is called on screen.
const MOVE_NAMES := {"slash": "slash", "overhead": "overhead",
	"dagger_stab": "stab", "dagger_slash": "slash", "dagger_finish": "stab",
	"sabre_slash": "slash", "sabre_back": "backslash", "sabre_sweep": "sweep",
	"thrust": "thrust", "long_thrust": "lunge",
	"chop": "chop", "cleave": "cleave",
	"great_sweep": "sweep", "great_back": "backswing", "slam": "slam",
	"quick_shot": "quick shot", "heavy_shot": "heavy shot", "long_shot": "long shot", "charged_shot": "charged shot",
	"double_shot": "double shot", "held_shot": "drawn shot",
	"maul_swing": "swing", "maul_slam": "slam", "crush": "crushing blow",
	"spike_jab": "jab", "spike_swing": "swing", "spin_sweep": "spinning sweep", "sledge_slam": "drawn slam",
	"bolt": "bolt", "burst": "burst", "spray": "spray", "orb": "orb"}

## A broadsword's damage in each metal. Wood, tin and iron are Darren's lab, 24 Nov (version 57; were 5, 8 and 11).
## Copper and bronze are Claude's: a fifth and nearly a half over tin (version 158; a tenth and a quarter from version
## 103, 5.5 and 6.25), because Darren wants a boss very hard in tin, hard in copper and tricky in bronze, through what
## you wear and wield. Iron is Hollowoak Forest's: 23% over bronze (31 December 2026; the Parts tab's "20 to 25% a
## metal"; the test arena's 7 until then), and steel, of the same land, 22% over iron.
static var METALS := {"wood": 3.0, "tin": 5.0, "copper": 6.0, "bronze": 7.25, "iron": 8.9, "steel": 10.9}

## In the prototype every iron shape has two slots: slots come from a blade's
## tier, never from its shape.
static var BLADES := {
	# The tutorial cave's blades. Wooden is the training sword from the ship crate
	# (no slots: its one slot is on the grip). Tin is the first real metal.
	"wooden_blade": {"name": "Wooden Blade", "shape": "broadsword", "metal": "wood", "slots": 0, "element": "",
		"desc": "Slash, slash, overhead: a training sword."},
	"tin_blade": {"name": "Tin Broadsword", "shape": "broadsword", "metal": "tin", "slots": 1, "element": "",
		"desc": "Slash, slash, overhead: soft, but real metal."},
	# The test arena's iron blades, every shape (the found shapes too, so each can be tried).
	"iron_dagger": {"name": "Iron Dagger", "shape": "dagger", "metal": "iron", "slots": 2, "element": ""},
	"iron_sabre": {"name": "Iron Sabre", "shape": "sabre", "metal": "iron", "slots": 2, "element": ""},
	"iron_broadsword": {"name": "Iron Broadsword", "shape": "broadsword", "metal": "iron", "slots": 2, "element": ""},
	"iron_rapier": {"name": "Iron Rapier", "shape": "rapier", "metal": "iron", "slots": 2, "element": ""},
	"iron_falchion": {"name": "Iron Falchion", "shape": "falchion", "metal": "iron", "slots": 2, "element": ""},
	"iron_greatsword": {"name": "Iron Greatsword", "shape": "greatsword", "metal": "iron", "slots": 2, "element": ""},
	# Made at the anvil (the 9 December plan, version 121): the three middle shapes in each of the Highlands' metals,
	# one seat each. The tin broadsword is the tin blade above. The dagger, the rapier and the greatsword are found only
	# (BASES below).
	"tin_sabre": {"name": "Tin Sabre", "shape": "sabre", "metal": "tin", "slots": 1, "element": ""},
	"tin_falchion": {"name": "Tin Falchion", "shape": "falchion", "metal": "tin", "slots": 1, "element": ""},
	"copper_sabre": {"name": "Copper Sabre", "shape": "sabre", "metal": "copper", "slots": 1, "element": ""},
	"copper_broadsword": {"name": "Copper Broadsword", "shape": "broadsword", "metal": "copper", "slots": 1, "element": ""},
	"copper_falchion": {"name": "Copper Falchion", "shape": "falchion", "metal": "copper", "slots": 1, "element": ""},
	"bronze_sabre": {"name": "Bronze Sabre", "shape": "sabre", "metal": "bronze", "slots": 1, "element": ""},
	"bronze_broadsword": {"name": "Bronze Broadsword", "shape": "broadsword", "metal": "bronze", "slots": 1, "element": ""},
	"bronze_falchion": {"name": "Bronze Falchion", "shape": "falchion", "metal": "bronze", "slots": 1, "element": ""},
	# (Iron as the anvil makes it, one seat: `made_head`. The arena's iron_* above have two, and old characters may hold one.)
	"wrought_sabre": {"name": "Iron Sabre", "shape": "sabre", "metal": "iron", "slots": 1, "element": "", "art": "iron_sabre"},
	"wrought_broadsword": {"name": "Iron Broadsword", "shape": "broadsword", "metal": "iron", "slots": 1, "element": "", "art": "iron_broadsword"},
	"wrought_falchion": {"name": "Iron Falchion", "shape": "falchion", "metal": "iron", "slots": 1, "element": "", "art": "iron_falchion"},
	"steel_sabre": {"name": "Steel Sabre", "shape": "sabre", "metal": "steel", "slots": 1, "element": ""},
	"steel_broadsword": {"name": "Steel Broadsword", "shape": "broadsword", "metal": "steel", "slots": 1, "element": ""},
	"steel_falchion": {"name": "Steel Falchion", "shape": "falchion", "metal": "steel", "slots": 1, "element": ""},
	# A Highlands unique (legendary; the art thread's of 11 December). What the four do: weapon/unique_fx.gd.
	"faultline_blade": {"name": "Faultline Blade", "shape": "falchion", "metal": "bronze", "slots": 2, "element": "",
		"found": "legendary", "art": "faultline_blade@legendary",
		"desc": "Every swing brings a shower of burning rocks, small and big, down from the sky where you aim. Two seats.",
		"brief": "Every swing brings a shower of burning rocks down where you aim."},
}
## Elemental blades are parked for now (Darren, 3 November), so only iron blades.
const BLADE_ORDER := ["iron_dagger", "iron_sabre", "iron_broadsword", "iron_rapier", "iron_falchion", "iron_greatsword"]


## Everything about a blade in one place: its own entry, its shape's chain and
## lean, and its numbers worked out from shape and metal.
static func blade_info(id: String) -> Dictionary:
	_k(id)
	var b: Dictionary = BLADES[id]
	var s := _shape_for(id, SHAPES[b["shape"]])
	return {
		"name": b["name"], "shape": b["shape"], "shape_name": s["name"], "metal": b["metal"],
		"slots": int(b["slots"]), "element": b["element"],
		"chain": s["chain"],
		"damage": float(METALS[b["metal"]]) * float(s["damage"]),
		"speed": float(s["speed"]),
		"reach": float(s["reach"]),
		"crit": float(s.get("crit", 0.0)),
		"swing_move": float(s.get("swing_move", SWING_MOVE)),
		"desc": str(b.get("desc", s["desc"])),
		"mods": s.get("mods", {}),
		"heft": heft("sword", str(b["shape"])),
	}


## THE TYPES FAR APART (22 December 2026): how weighty a type is against the middle one of its kind, by the square root
## of what one hit is worth (1.0 the middle type, about 0.67 for the quickest, 1.5 for the heaviest). How it sounds,
## shakes and stops what it hits (player.gd `_heft`), and what an active rune does: see "rune_damage" in `compute`.
const MIDDLE_SHAPE := {"sword": "broadsword", "bow": "shortbow", "hammer": "maul", "staff": "apprentice"}

static func heft(kind: String, shape: String) -> float:
	var table := shapes_of(kind)
	var mid := float(table[MIDDLE_SHAPE[kind]]["damage"])
	return clampf(sqrt(maxf(float((table.get(shape, {}) as Dictionary).get("damage", mid)), 0.01) / maxf(mid, 0.01)), 0.4, 2.5)


# --- Bows -----------------------------------------------------------------------
# Game Bible, the weapons table; built 14 November. A bow is four parts:
#   limbs   the chain you always shoot and how it feels (draw speed, range), and
#           slots by tier, like a blade
#   grip    slots
#   string  numbers only, like a sword's pommel
#   arrows  the damage (their metal). Once owned you never run out.
# The line reads the way a sword's does: grip slots first (they sit under the
# hand), then the limb's (above it, on the upper limb).
# In this file the limbs live where a sword's blade does (`blade`) and the string
# where its pommel does (`pommel`), so whatever reads a sword can read a bow.

## Limb shapes. The numbers are multiples of the shortbow with the same arrows,
## and damage x speed stays within a tenth of it, as for blade shapes.
##   range   how far an arrow flies, as a multiple of BOW_RANGE
##   quiver  arrows before a reload, as a multiple of the player's QUIVER: by its speed, so every bow spends the same
##           share of a fight reloading
static var BOW_SHAPES := {
	# Every bow shoots three plain shots (Darren, 21 November; the 9 December plan dropped the double shot and the
	# hold-to-charge shot, which overlapped Volley and Snipe). The numbers of the new ones are Claude's (version 121):
	# each does what a shortbow does a second, within a tenth (tests/bow.gd works it out).
	"shortbow": {"name": "Shortbow", "chain": ["quick_shot", "quick_shot", "quick_shot"],
		"damage": 1.0, "speed": 1.0, "range": 1.0,
		"desc": "Three quick shots: the balanced bow."},
	"flatbow": {"name": "Flatbow", "chain": ["quick_shot", "quick_shot", "quick_shot"],
		"damage": 0.7, "speed": 1.45, "range": 0.8, "quiver": 1.45, "swing_move": 0.9, "mods": {"knock": -0.4},
		"desc": "Three light shots, drawn quickly and on quick feet. They don't fly as far as a shortbow's."},
	"warbow": {"name": "Warbow", "chain": ["quick_shot", "quick_shot", "quick_shot"],
		"damage": 1.55, "speed": 0.65, "range": 1.0, "quiver": 0.65, "swing_move": 0.65, "mods": {"knock": 1.0},
		"desc": "Three slow, heavy shots that throw enemies back."},
	# Found only. Like the rapier: the longest range and fast arrows, slow to draw.
	"longbow": {"name": "Longbow", "chain": ["quick_shot", "quick_shot", "quick_shot"],
		"damage": 1.8, "speed": 0.55, "range": 1.5, "flight": 1.7, "quiver": 0.55, "swing_move": 0.7,
		"desc": "Three slow, strong shots that fly half as far again, and very fast."},
	# Like the dagger.
	"recurve": {"name": "Recurve", "chain": ["quick_shot", "quick_shot", "quick_shot"],
		"damage": 0.45, "speed": 2.2, "range": 0.55, "quiver": 2.2, "swing_move": 1.0, "mods": {"knock": -0.6},
		"desc": "A stream of light, very quick shots that don't fly far, and you keep your full speed while shooting."},
	# Like the greatsword. (The plan's "bigger hit area" for its arrows is not built.)
	"greatbow": {"name": "Greatbow", "chain": ["quick_shot", "quick_shot", "quick_shot"],
		"damage": 2.5, "speed": 0.4, "range": 1.15, "quiver": 0.4, "swing_move": 0.45, "mods": {"knock": 1.4},
		"desc": "Three huge shots, very slow to draw, that hurl enemies back. You walk at half speed while drawing."},
}
## A drawn shot or a drawn slam (version 101) can be held this long past its wind-up, at most; then it goes by itself.
static var HOLD_TIME := 0.8
const DOUBLE_SPREAD := 0.12   # radians between the double shot's two arrows
## An arrow is worth this much of a broadsword's hit in the same metal. Shooting
## from range is safer than standing in reach, and Darren doesn't want everyone
## fighting from range (10 November, about Shockwave), so the bow does less a
## second than the sword, to one enemy at a time.
## Seven tenths (it was four fifths until Darren played the bow, 21 November:
## "too much damage also as its ranged so too easy to stay safe"): a wooden arrow
## is 3.5, so a crawler takes four (2.1 and seven since Darren's lab metals, version 57). It hits one enemy, a little harder than a
## staff's bolt (STAFF_DAMAGE), which hurts a very small area.
## Version 130 (the test bot's boss simulator, Darren: "Go"): 0.95, from 0.7; bows took about twice the hammer's time
## on Rattlecrown.
## Version 168: 0.9 (Claude's choice, on Darren's question of 26 December about the bows and staffs; an AI player's fights
## with an epic Longbow and an epic Sledge come out level so).
static var BOW_DAMAGE := 0.9
static var BOW_RANGE := 520.0       # how far a shortbow's arrow flies (a sword reaches 91)
## (1300 until 21 November: "the arrows fly too fast, its too easy to land shots".)
static var BOW_FLIGHT := 800.0      # how fast an arrow flies, a second
static var BOW_MOVE := 0.8          # walking speed while shooting ("slightly slowed")

static var LIMBS := {
	"wooden_shortbow": {"name": "Wooden Shortbow", "metal": "wood", "shape": "shortbow", "slots": 0,
		"desc": "Three quick shots: a training bow."},
	"tin_shortbow": {"name": "Tin Shortbow", "metal": "tin", "shape": "shortbow", "slots": 1,
		"desc": "Three quick shots: wood, shod with tin."},
	"iron_shortbow": {"name": "Iron Shortbow", "metal": "iron", "shape": "shortbow", "slots": 2},
	"iron_longbow": {"name": "Iron Longbow", "metal": "iron", "shape": "longbow", "slots": 2},
	"iron_recurve": {"name": "Iron Recurve", "metal": "iron", "shape": "recurve", "slots": 2},
	# Made at the anvil (the 9 December plan, version 121): the three middle limbs in each metal, one seat each. A limb's
	# metal is half the bow's damage, its arrows' the other half (version 105).
	"tin_flatbow": {"name": "Tin Flatbow", "shape": "flatbow", "metal": "tin", "slots": 1},
	"tin_warbow": {"name": "Tin Warbow", "shape": "warbow", "metal": "tin", "slots": 1},
	"copper_flatbow": {"name": "Copper Flatbow", "shape": "flatbow", "metal": "copper", "slots": 1},
	"copper_warbow": {"name": "Copper Warbow", "shape": "warbow", "metal": "copper", "slots": 1},
	"bronze_flatbow": {"name": "Bronze Flatbow", "shape": "flatbow", "metal": "bronze", "slots": 1},
	"bronze_warbow": {"name": "Bronze Warbow", "shape": "warbow", "metal": "bronze", "slots": 1},
	"copper_shortbow": {"name": "Copper Shortbow", "shape": "shortbow", "metal": "copper", "slots": 1},
	"bronze_shortbow": {"name": "Bronze Shortbow", "shape": "shortbow", "metal": "bronze", "slots": 1},
	"wrought_shortbow": {"name": "Iron Shortbow", "shape": "shortbow", "metal": "iron", "slots": 1, "art": "iron_shortbow"},
	"wrought_flatbow": {"name": "Iron Flatbow", "shape": "flatbow", "metal": "iron", "slots": 1, "art": "iron_flatbow"},
	"wrought_warbow": {"name": "Iron Warbow", "shape": "warbow", "metal": "iron", "slots": 1, "art": "iron_warbow"},
	"steel_shortbow": {"name": "Steel Shortbow", "shape": "shortbow", "metal": "steel", "slots": 1},
	"steel_flatbow": {"name": "Steel Flatbow", "shape": "flatbow", "metal": "steel", "slots": 1},
	"steel_warbow": {"name": "Steel Warbow", "shape": "warbow", "metal": "steel", "slots": 1},
	# A Highlands unique (legendary).
	"cliffstone_limbs": {"name": "Cliffstone Limbs", "metal": "bronze", "shape": "recurve", "slots": 2, "found": "legendary",
		"art": "cliffstone_limbs@legendary",
		"desc": "Stone plates bound in sinew: Volley fires boulders. They fly less far, burst wide and shove hard. Two seats.",
		"brief": "Volley fires boulders: less far, a wide burst, a hard shove."},
}
const LIMB_ORDER := ["iron_shortbow", "iron_longbow", "iron_recurve"]

static var BOW_GRIPS := {
	"wooden_bow_grip": {"name": "Wooden Bow Grip", "slots": 1, "desc": "Gives your spirit one seat."},
	"wrapped_bow_grip": {"name": "Wrapped Bow Grip", "slots": 2, "desc": "Gives your spirit two seats."},
	"horn_bow_grip": {"name": "Horn Bow Grip", "slots": 3, "desc": "Gives your spirit three seats."},
	# Made at the anvil: the bow's one crafted grip, in each metal (a better metal a little quicker: FIT_SPEED).
	"tin_bow_grip": {"name": "Tin Wrapped Grip", "slots": 1, "metal": "tin", "made": "grip"},
	"copper_bow_grip": {"name": "Copper Wrapped Grip", "slots": 1, "metal": "copper", "made": "grip"},
	"bronze_bow_grip": {"name": "Bronze Wrapped Grip", "slots": 1, "metal": "bronze", "made": "grip"},
	"iron_bow_grip": {"name": "Iron Wrapped Grip", "slots": 1, "metal": "iron", "made": "grip"},
	"steel_bow_grip": {"name": "Steel Wrapped Grip", "slots": 1, "metal": "steel", "made": "grip"},
}
const BOW_GRIP_ORDER := ["wooden_bow_grip", "wrapped_bow_grip", "horn_bow_grip"]

## Strings: no slots, numbers only. The same four fixed test rolls as the pommels.
static var STRINGS := {
	"plain_string": {"name": "Plain String", "desc": "No bonus.", "color": Color("#dcd6b0")},
	"keen_string": {"name": "Keen String", "crit": 0.08, "damage": -0.02, "desc": "+8% crit chance, 2% less damage.", "color": Color("#78c0cc")},
	"heavy_string": {"name": "Heavy String", "crit_damage": 0.4, "speed": -0.02, "desc": "+40% crit damage, 2% slower draw.", "color": Color("#cf8a48")},
	"light_string": {"name": "Light String", "speed": 0.1, "damage": -0.05, "desc": "+10% draw speed, 5% less damage.", "color": Color("#f6faf0")},
	# The bow's one crafted string (made at the workbench from gut since version 86; plain since version 121, when it
	# became every new bow's string).
	"gut_string": {"name": "Gut String", "desc": "No bonus.", "color": Color("#cc8a62")},
}
const STRING_ORDER := ["plain_string", "keen_string", "heavy_string", "light_string"]

## Arrows: the bow's damage. Their metal sets how hard they hit, their head the trade-off (version 101; fix list
## item 16): the first kinds are plain heads in the three metals.
static var ARROWS := {
	"wooden_arrows": {"name": "Wooden Arrows", "metal": "wood", "type": "plain", "desc": "Sharpened wood: the lightest hit. Arrows never run out."},
	"tin_arrows": {"name": "Tin Arrows", "metal": "tin", "type": "plain", "desc": "Tin heads: a harder hit. Arrows never run out."},
	"iron_arrows": {"name": "Iron Arrows", "metal": "iron", "type": "plain", "desc": "Arrows never run out."},
	# The test arena's arrowheads (version 101). The 9 December plan keeps arrows plain, so the Highlands make only
	# plain ones.
	"iron_broadhead": {"name": "Iron Broadhead Arrows", "metal": "iron", "type": "broadhead"},
	"iron_bodkin": {"name": "Iron Bodkin Arrows", "metal": "iron", "type": "bodkin"},
	"iron_fletched": {"name": "Iron Fletched Arrows", "metal": "iron", "type": "fletched"},
	"iron_barbed": {"name": "Iron Barbed Arrows", "metal": "iron", "type": "barbed"},
	"copper_arrows": {"name": "Copper Arrows", "metal": "copper", "type": "plain"},
	"bronze_arrows": {"name": "Bronze Arrows", "metal": "bronze", "type": "plain"},
	"steel_arrows": {"name": "Steel Arrows", "metal": "steel", "type": "plain"},
}
## (What the arena offers: since version 101 the iron ones, plain and the four heads. The forge lists every kind as ALL_ARROWS.)
const ARROW_ORDER := ["iron_arrows", "iron_broadhead", "iron_bodkin", "iron_fletched", "iron_barbed"]
## The arrowheads (version 101; Claude's names and numbers). Each is a multiple of plain arrows of the same metal, and
## damage x speed stays within a tenth of them: what a head gives is paid for.
##   damage, range, flight   multiples          pierce  enemies it goes on through after the first
##   slow, slow_time          what a hit does to how fast the enemy walks, and for how long
static var ARROW_TYPES := {
	"plain": {"name": "Plain", "desc": "Arrows never run out."},
	"broadhead": {"name": "Broadhead", "damage": 1.1, "range": 0.7,
		"desc": "A wide head: 10% more damage, but they fly 30% shorter. Arrows never run out."},
	"bodkin": {"name": "Bodkin", "damage": 0.9, "pierce": 1,
		"desc": "A narrow head that goes through one enemy to the next, 10% less damage. Arrows never run out."},
	"fletched": {"name": "Fletched", "damage": 0.9, "range": 1.3, "flight": 1.25,
		"desc": "Long feathers: they fly 30% further and faster, 10% less damage. Arrows never run out."},
	"barbed": {"name": "Barbed", "damage": 0.9, "slow": 0.35, "slow_time": 1.2,
		"desc": "Hooked: a hit slows the enemy for a moment, 10% less damage. Arrows never run out."},
}

# --- Hammers ---------------------------------------------------------------------
# Game Bible, the weapons table; built 15 November. "The close-range heavy hitter:
# big damage in a small area, so you must get in close." A hammer is put together
# exactly like a sword, and lives in the same three places:
#   head           (`blade`)   its weight sets the chain, the swing speed and the
#                              impact size; its metal is the damage; slots by tier
#   haft           (`grip`)    slots
#   counterweight  (`pommel`)  numbers only

## Head shapes. The numbers are multiples of the broadsword of the same metal.
## A hammer does about a quarter more a second than a sword to what it can reach (a tenth since version 130's HAMMER_DAMAGE)
## (it reaches three quarters as far, swings very slowly and slows your feet), and
## it pins what it hits where a sword shoves it away.
## (Darren, 21 November: "the hammer needs alot slower attack speed ... slow but
## good damage". It was 1.7 hits at 0.7 of the sword's speed.)
##   impact  how big the patch of floor is that a slam hits (1.0 = HAMMER_IMPACT)
static var HAMMER_SHAPES := {
	"maul": {"name": "Maul", "chain": ["maul_swing", "maul_swing", "maul_slam"],
		"damage": 2.8, "speed": 0.45, "reach": 0.75, "impact": 1.0, "swing_move": 0.75,
		"desc": "Swing, swing, slam: short, very slow and very heavy, swung in both hands. The slam hits everything on a patch of floor."},
	# Three slams take longer than a maul's swing, swing, slam. Until 22 December 2026 each was lighter than a maul's
	# blow; now each is a good deal heavier and slower, and the two heads do within a tenth the same a second. Every blow lands on a patch of floor and
	# stuns for longer; you walk slower still.
	"warhammer": {"name": "Warhammer", "chain": ["crush", "crush", "crush"],
		"damage": 3.6, "speed": 0.35, "reach": 0.75, "impact": 1.15, "swing_move": 0.6, "mods": {"knock": 0.4},
		"desc": "Three crushing blows, slower and heavier than a maul's. Each one lands on a patch of floor and leaves enemies reeling."},
	# Jab with the spike (it reaches a quarter further, into one enemy), swing, then a sweep all the way round you.
	"spiked": {"name": "Spiked", "chain": ["spike_jab", "spike_swing", "spin_sweep"],
		"damage": 1.85, "speed": 0.65, "reach": 0.8, "impact": 1.0, "swing_move": 0.85, "mods": {"knock": -0.2},
		"desc": "Jab, swing, then a spinning sweep that hits everything around you. Half as quick again as a maul, and lighter."},
	# Found only (the 9 December plan, version 121; Claude's numbers: each does what a maul does a second, within a
	# tenth). Like the greatsword: the old hold-to-charge slam is gone.
	"sledge": {"name": "Sledge", "chain": ["maul_swing", "maul_swing", "maul_slam"],
		"damage": 4.2, "speed": 0.3, "reach": 1.0, "impact": 1.7, "swing_move": 0.45, "mods": {"knock": 0.8},
		"desc": "Swing, swing, slam: the slowest and hardest blows there are, with the biggest slam. You walk at half speed while swinging."},
	# Like the dagger.
	"mallet": {"name": "Mallet", "chain": ["maul_swing", "maul_swing", "maul_slam"],
		"damage": 1.2, "speed": 1.0, "reach": 0.65, "impact": 0.7, "swing_move": 1.0, "mods": {"knock": -0.5},
		"desc": "Swing, swing, slam: twice as fast as a maul, with a short reach and light blows, and you keep your full speed."},
	# Like the rapier: jabs straight ahead, a long way.
	"greathaft": {"name": "Greathaft", "chain": ["spike_jab", "spike_jab", "maul_slam"],
		"damage": 2.5, "speed": 0.5, "reach": 1.2, "impact": 0.85, "swing_move": 0.7,
		"desc": "Jab, jab, slam: a head on a long haft that reaches a long way straight ahead."},
}
static var HAMMER_IMPACT := 38.0    # the radius of a maul's slam on the floor
## Every hammer head's damage is this much of what its shape says (version 130, Darren 18 December: "Cut hammer 15%"
## after the test bot's boss simulator had the middle hammer beating Rattlecrown in 81 s against 113 to 129 for the
## other weapons). Like BOW_DAMAGE and STAFF_DAMAGE, one number for every hammer, made, found or unique.
static var HAMMER_DAMAGE := 0.85
static var HAMMER_MOVE := 0.8       # walking speed while swinging one

static var HEADS := {
	"wooden_maul": {"name": "Wooden Maul", "shape": "maul", "metal": "wood", "slots": 0,
		"desc": "Swing, swing, slam: a training hammer."},
	"tin_maul": {"name": "Tin Maul", "shape": "maul", "metal": "tin", "slots": 1,
		"desc": "Swing, swing, slam: wood, capped with tin."},
	"iron_maul": {"name": "Iron Maul", "shape": "maul", "metal": "iron", "slots": 2},
	"iron_warhammer": {"name": "Iron Warhammer", "shape": "warhammer", "metal": "iron", "slots": 2},
	"iron_spiked": {"name": "Iron Spiked Hammer", "shape": "spiked", "metal": "iron", "slots": 2},
	"iron_sledge": {"name": "Iron Sledge", "shape": "sledge", "metal": "iron", "slots": 2},
	# Made at the anvil (the 9 December plan, version 121): the three middle heads in each metal, one seat each.
	"tin_warhammer": {"name": "Tin Warhammer", "shape": "warhammer", "metal": "tin", "slots": 1},
	"tin_spiked": {"name": "Tin Spiked Hammer", "shape": "spiked", "metal": "tin", "slots": 1},
	"copper_maul": {"name": "Copper Maul", "shape": "maul", "metal": "copper", "slots": 1},
	"copper_warhammer": {"name": "Copper Warhammer", "shape": "warhammer", "metal": "copper", "slots": 1},
	"copper_spiked": {"name": "Copper Spiked Hammer", "shape": "spiked", "metal": "copper", "slots": 1},
	"bronze_maul": {"name": "Bronze Maul", "shape": "maul", "metal": "bronze", "slots": 1},
	"bronze_warhammer": {"name": "Bronze Warhammer", "shape": "warhammer", "metal": "bronze", "slots": 1},
	"bronze_spiked": {"name": "Bronze Spiked Hammer", "shape": "spiked", "metal": "bronze", "slots": 1},
	"wrought_maul": {"name": "Iron Maul", "shape": "maul", "metal": "iron", "slots": 1, "art": "iron_maul"},
	"wrought_warhammer": {"name": "Iron Warhammer", "shape": "warhammer", "metal": "iron", "slots": 1, "art": "iron_warhammer"},
	"wrought_spiked": {"name": "Iron Spiked Hammer", "shape": "spiked", "metal": "iron", "slots": 1, "art": "iron_spiked"},
	"steel_maul": {"name": "Steel Maul", "shape": "maul", "metal": "steel", "slots": 1},
	"steel_warhammer": {"name": "Steel Warhammer", "shape": "warhammer", "metal": "steel", "slots": 1},
	"steel_spiked": {"name": "Steel Spiked Hammer", "shape": "spiked", "metal": "steel", "slots": 1},
	# A Highlands unique (legendary).
	"cairn_head": {"name": "Cairn Head", "shape": "maul", "metal": "bronze", "slots": 2, "found": "legendary", "art": "cairn_head@legendary",
		"desc": "Swing, swing, slam: what Bulwark blocks goes back at whoever dealt it. Two seats.",
		"brief": "What Bulwark blocks goes back at whoever dealt it."},
}
const HEAD_ORDER := ["iron_maul", "iron_warhammer", "iron_spiked", "iron_sledge"]

static var HAFTS := {
	"wooden_haft": {"name": "Wooden Haft", "slots": 1, "desc": "Gives your spirit one seat."},
	"bound_haft": {"name": "Bound Haft", "slots": 2, "desc": "Gives your spirit two seats."},
	"studded_haft": {"name": "Studded Haft", "slots": 3, "desc": "Gives your spirit three seats."},
	# Made at the anvil: the hammer's one crafted haft, in each metal.
	"tin_haft": {"name": "Tin Plain Haft", "slots": 1, "metal": "tin", "made": "grip"},
	"copper_haft": {"name": "Copper Plain Haft", "slots": 1, "metal": "copper", "made": "grip"},
	"bronze_haft": {"name": "Bronze Plain Haft", "slots": 1, "metal": "bronze", "made": "grip"},
	"iron_haft": {"name": "Iron Plain Haft", "slots": 1, "metal": "iron", "made": "grip"},
	"steel_haft": {"name": "Steel Plain Haft", "slots": 1, "metal": "steel", "made": "grip"},
}
const HAFT_ORDER := ["wooden_haft", "bound_haft", "studded_haft"]

## Counterweights: no slots, numbers only. The same four fixed test rolls as the pommels.
static var WEIGHTS := {
	"plain_weight": {"name": "Plain Counterweight", "desc": "No bonus.", "color": Color("#94a8b8")},
	"keen_weight": {"name": "Keen Counterweight", "crit": 0.08, "damage": -0.02, "desc": "+8% crit chance, 2% less damage.", "color": Color("#78c0cc")},
	"heavy_weight": {"name": "Heavy Counterweight", "crit_damage": 0.4, "speed": -0.02, "desc": "+40% crit damage, 2% slower swings.", "color": Color("#cf8a48")},
	"light_weight": {"name": "Light Counterweight", "speed": 0.1, "damage": -0.05, "desc": "+10% swing speed, 5% less damage.", "color": Color("#e8e4bc")},
	# Made at the anvil: the hammer's one crafted counterweight, in each metal (a better metal a little more crit: FIT_CRIT).
	"tin_weight": {"name": "Tin Plain Weight", "metal": "tin", "made": "butt", "color": Color("#c4ccc8")},
	"copper_weight": {"name": "Copper Plain Weight", "metal": "copper", "made": "butt", "color": Color("#c88a5a")},
	"bronze_weight": {"name": "Bronze Plain Weight", "metal": "bronze", "made": "butt", "color": Color("#b08a4a")},
	"iron_weight": {"name": "Iron Plain Weight", "metal": "iron", "made": "butt", "color": Color("#87837a")},
	"steel_weight": {"name": "Steel Plain Weight", "metal": "steel", "made": "butt", "color": Color("#93a7b9")},
}
const WEIGHT_ORDER := ["plain_weight", "keen_weight", "heavy_weight", "light_weight"]


## Everything about a hammer's head in one place, like blade_info.
static func hammer_info(id: String) -> Dictionary:
	_k(id)
	var h: Dictionary = HEADS[id]
	var s: Dictionary = HAMMER_SHAPES[h["shape"]]
	return {
		"name": h["name"], "shape": h["shape"], "shape_name": s["name"], "metal": h["metal"],
		"slots": int(h["slots"]), "element": "",
		"chain": s["chain"],
		"damage": float(METALS[h["metal"]]) * float(s["damage"]) * HAMMER_DAMAGE,
		"speed": float(s["speed"]),
		"reach": float(s["reach"]),
		"impact": HAMMER_IMPACT * float(s["impact"]),
		"crit": float(s.get("crit", 0.0)),
		"swing_move": float(s.get("swing_move", HAMMER_MOVE)),
		"desc": str(h.get("desc", s["desc"])),
		"mods": s.get("mods", {}),
		"heft": heft("hammer", str(h["shape"])),
	}


# --- Staffs ----------------------------------------------------------------------
# Game Bible, the weapons table and "Staff."; built 15 November. A staff is four
# parts, like a bow, and lives in the same places:
#   head     (`blade`)   the chain you always cast, the cast speed and the spell
#                        size; slots by tier
#   shaft    (`grip`)    slots
#   cap      (`pommel`)  numbers only
#   crystal  (`arrows`)  the damage (its tier)
# Mana is its resource (Darren, 21 November): the basic attack costs none, the
# runes do (an active rune a lot, a passive one a little each time it goes off),
# and it comes back slowly.

## Head shapes. Multiples of the apprentice head with the same crystal.
##   range  how far a bolt flies, as a multiple of STAFF_RANGE
##   size   spell size: how wide a bolt is and how far a burst reaches
static var STAFF_SHAPES := {
	# Every staff head casts three bolts (Darren, 21 and 24 November): its type changes their speed, range and size.
	# Since the 9 December plan (version 121) the balanced head is the Crook (its shape keeps the id "apprentice"), the
	# dagger-like one the Shard ("wand") and the rapier-like one the Spire ("rod").
	"apprentice": {"name": "Crook", "chain": ["bolt", "bolt", "bolt"],
		"damage": 1.0, "speed": 1.0, "range": 1.0, "size": 1.0,
		"desc": "Three bolts: the balanced staff. A bolt also hurts whatever is right beside the enemy it hits."},
	# A spray is three sparks: all three only hit from close by. The orb is slow
	# and bursts wide. (In the lab only since version 101: not in the forge.)
	"storm": {"name": "Storm", "chain": ["spray", "spray", "orb"],
		"damage": 0.9, "speed": 1.0, "range": 0.7, "size": 1.25,
		"desc": "Spray, spray, orb: three sparks at a time for close work, then a big slow orb that bursts wide."},
	# Crafted (version 121; Claude's numbers: each does what a crook does a second, within a tenth).
	"fork": {"name": "Fork", "chain": ["bolt", "bolt", "bolt"],
		"damage": 0.7, "speed": 1.45, "range": 0.85, "size": 1.3, "swing_move": 0.9, "mods": {"knock": -0.4},
		"desc": "Three quick, light bolts with a wider splash, cast on quick feet. Like a sabre."},
	"knot": {"name": "Knot", "chain": ["bolt", "bolt", "bolt"],
		"damage": 1.55, "speed": 0.65, "range": 0.95, "size": 1.1, "flight": 0.85, "swing_move": 0.65, "mods": {"knock": 1.0},
		"desc": "Three slow, heavy bolts that throw enemies back. Like a falchion."},
	# Found only.
	#   flight  how fast its bolts fly, as a multiple of STAFF_FLIGHT
	"wand": {"name": "Shard", "chain": ["bolt", "bolt", "bolt"],
		"damage": 0.45, "speed": 2.2, "range": 0.55, "size": 0.7, "flight": 1.4, "swing_move": 1.0, "mods": {"knock": -0.6},
		"desc": "A stream of small, quick bolts that fly fast but not far, and you keep your full speed. Like a dagger."},
	"rod": {"name": "Spire", "chain": ["bolt", "bolt", "bolt"],
		"damage": 1.65, "speed": 0.6, "range": 1.7, "size": 0.75, "flight": 1.8, "swing_move": 0.7,
		"desc": "Three slow, strong, narrow bolts that fly very fast and far. Like a rapier."},
	"orb": {"name": "Orb", "chain": ["bolt", "bolt", "bolt"],
		"damage": 2.5, "speed": 0.4, "range": 0.8, "size": 1.8, "flight": 0.55, "swing_move": 0.5, "mods": {"knock": 0.8},
		"desc": "Three huge, drifting bolts with an enormous splash, very slow to cast. You walk at half speed while casting. Like a greatsword."},
}
## A bolt is worth this much of a broadsword's hit in the same tier: a little
## less than an arrow (BOW_DAMAGE), because it hurts a very small area where it
## lands and an arrow hits one enemy (Darren, 21 November). A wooden bolt is 3,
## so a crawler takes five.
## Version 130 (the boss simulator, as BOW_DAMAGE): 0.8, from 0.6. Version 168: 0.75, with the bow's.
static var STAFF_DAMAGE := 0.75
static var STAFF_RANGE := 400.0     # how far an apprentice's bolt flies (an arrow: 520)
## (760 until 21 November: "the staff progectiles are also too fast".)
static var STAFF_FLIGHT := 520.0    # how fast, a second (an arrow: 800)
## A bolt hurts every enemy whose edge is this near where it lands: only what
## stands right against the one it hit ("a small aoe ... but very small").
static var BOLT_SPLASH := 18.0
static var STAFF_MOVE := 0.8        # walking speed while casting
const BOLT_WIDTH := 7.0        # how close a bolt's line must pass to an enemy's edge (an arrow: 4)
static var BURST_RADIUS := 56.0     # how far from where it lands a burst hurts
const SPRAY_SPREAD := 0.17     # radians between one spark of a spray and the next
static var SPRAY_DAMAGE := 0.4      # each spark, in bolts
const ORB_FLIGHT := 0.4        # the orb's speed, as a share of a bolt's
static var ORB_RADIUS := 70.0        # how far from where it stops an orb hurts (a storm head's is a quarter wider)
## Mana. It comes back slowly (20 seconds from empty; it was 10 a second, and 45
## more after a moment's rest): accessories are to give recharge later, and the
## basic attack no longer costs any (Darren, 21 November).
static var MANA := 100.0
static var MANA_REGEN := 5.0        # a second, always (not while a Lance is held)
static var MANA_REST := 0.7         # this long without spending any...
static var MANA_REST_REGEN := 0.0   # ...and this much more comes back a second (nothing now)
## What each basic cast costs: nothing (the moves are in player.gd).
static var CAST_MANA := {"bolt": 0.0, "burst": 0.0, "spray": 0.0, "orb": 0.0}
## What the staff's runes cost. An active rune: each press (Lance: each pulse of
## the beam, four a second, so a full bar is about three seconds of it). A
## passive rune: each time it goes off, and without the mana it doesn't.
static var RUNE_MANA := {"nova": 25.0, "spectre": 40.0, "lance": 8.0}
static var PASSIVE_MANA := 5.0
static var MANA_WEAK := 0.5         # a cast with too little mana: its damage...
static var MANA_SLOW := 0.75        # ...and how fast you cast it

static var STAFF_HEADS := {
	"wooden_apprentice": {"name": "Wooden Crook", "metal": "wood", "shape": "apprentice", "slots": 0,
		"desc": "Three bolts: a training staff."},
	"tin_apprentice": {"name": "Tin Crook", "metal": "tin", "shape": "apprentice", "slots": 1,
		"desc": "Three bolts: wood, shod with tin."},
	"iron_apprentice": {"name": "Iron Crook", "metal": "iron", "shape": "apprentice", "slots": 2},
	"iron_storm": {"name": "Iron Storm Head", "metal": "iron", "shape": "storm", "slots": 2},
	"iron_wand": {"name": "Iron Shard", "metal": "iron", "shape": "wand", "slots": 2},
	"iron_rod": {"name": "Iron Spire", "metal": "iron", "shape": "rod", "slots": 2},
	"iron_orb": {"name": "Iron Orb", "metal": "iron", "shape": "orb", "slots": 2},
	# Made at the anvil (the 9 December plan, version 121): the three middle heads in each metal, one seat each. A staff
	# head's metal is half the staff's damage, its crystal's the other half (version 105).
	"copper_apprentice": {"name": "Copper Crook", "shape": "apprentice", "metal": "copper", "slots": 1},
	"bronze_apprentice": {"name": "Bronze Crook", "shape": "apprentice", "metal": "bronze", "slots": 1},
	"tin_fork": {"name": "Tin Fork", "shape": "fork", "metal": "tin", "slots": 1},
	"tin_knot": {"name": "Tin Knot", "shape": "knot", "metal": "tin", "slots": 1},
	"copper_fork": {"name": "Copper Fork", "shape": "fork", "metal": "copper", "slots": 1},
	"copper_knot": {"name": "Copper Knot", "shape": "knot", "metal": "copper", "slots": 1},
	"bronze_fork": {"name": "Bronze Fork", "shape": "fork", "metal": "bronze", "slots": 1},
	"bronze_knot": {"name": "Bronze Knot", "shape": "knot", "metal": "bronze", "slots": 1},
	"wrought_apprentice": {"name": "Iron Crook", "shape": "apprentice", "metal": "iron", "slots": 1, "art": "iron_apprentice"},
	"wrought_fork": {"name": "Iron Fork", "shape": "fork", "metal": "iron", "slots": 1, "art": "iron_fork"},
	"wrought_knot": {"name": "Iron Knot", "shape": "knot", "metal": "iron", "slots": 1, "art": "iron_knot"},
	"steel_apprentice": {"name": "Steel Crook", "shape": "apprentice", "metal": "steel", "slots": 1},
	"steel_fork": {"name": "Steel Fork", "shape": "fork", "metal": "steel", "slots": 1},
	"steel_knot": {"name": "Steel Knot", "shape": "knot", "metal": "steel", "slots": 1},
}
## (The storm head is not in it: it is in the lab only, version 101.)
const STAFF_HEAD_ORDER := ["iron_apprentice", "iron_wand", "iron_rod", "iron_orb"]

static var SHAFTS := {
	"wooden_shaft": {"name": "Wooden Shaft", "slots": 1, "desc": "Gives your spirit one seat."},
	"carved_shaft": {"name": "Carved Shaft", "slots": 2, "desc": "Gives your spirit two seats."},
	"twisted_shaft": {"name": "Twisted Shaft", "slots": 3, "desc": "Gives your spirit three seats."},
	# Made at the anvil: the staff's one crafted shaft, in each metal.
	"tin_shaft": {"name": "Tin Plain Shaft", "slots": 1, "metal": "tin", "made": "grip"},
	"copper_shaft": {"name": "Copper Plain Shaft", "slots": 1, "metal": "copper", "made": "grip"},
	"bronze_shaft": {"name": "Bronze Plain Shaft", "slots": 1, "metal": "bronze", "made": "grip"},
	"iron_shaft": {"name": "Iron Plain Shaft", "slots": 1, "metal": "iron", "made": "grip"},
	"steel_shaft": {"name": "Steel Plain Shaft", "slots": 1, "metal": "steel", "made": "grip"},
}
const SHAFT_ORDER := ["wooden_shaft", "carved_shaft", "twisted_shaft"]

## Caps: no slots, numbers only. The same four fixed test rolls as the pommels.
static var CAPS := {
	"plain_cap": {"name": "Plain Cap", "desc": "No bonus.", "color": Color("#94a8b8")},
	"keen_cap": {"name": "Keen Cap", "crit": 0.08, "damage": -0.02, "desc": "+8% crit chance, 2% less damage.", "color": Color("#78c0cc")},
	"heavy_cap": {"name": "Heavy Cap", "crit_damage": 0.4, "speed": -0.02, "desc": "+40% crit damage, 2% slower casts.", "color": Color("#cf8a48")},
	"light_cap": {"name": "Light Cap", "speed": 0.1, "damage": -0.05, "desc": "+10% cast speed, 5% less damage.", "color": Color("#e8e4bc")},
	# Made at the anvil: the staff's one crafted cap, in each metal.
	"tin_cap": {"name": "Tin End Cap", "metal": "tin", "made": "butt", "color": Color("#c4ccc8")},
	"copper_cap": {"name": "Copper End Cap", "metal": "copper", "made": "butt", "color": Color("#c88a5a")},
	"bronze_cap": {"name": "Bronze End Cap", "metal": "bronze", "made": "butt", "color": Color("#b08a4a")},
	"iron_cap": {"name": "Iron End Cap", "metal": "iron", "made": "butt", "color": Color("#87837a")},
	"steel_cap": {"name": "Steel End Cap", "metal": "steel", "made": "butt", "color": Color("#93a7b9")},
}
const CAP_ORDER := ["plain_cap", "keen_cap", "heavy_cap", "light_cap"]

## Crystals: the staff's damage. Three tiers that match wood, tin and iron, and
## each tints the staff's bolts: verdigris, pale sea light and forge light, out
## of the game's own palette (they were mint, electric blue and purple until
## Darren found the effects neon, 21 November).
## Since version 101 (fix list item 16) the setting's metal sets how hard it hits and its cut the trade-off: the
## first three are Point crystals.
static var CRYSTALS := {
	"sea_glass": {"name": "Sea Glass", "metal": "wood", "type": "point", "color": Color("#86d4a4"),
		"desc": "A shard off the beach: the lightest hit."},
	"tin_crystal": {"name": "Tin-bound Crystal", "metal": "tin", "type": "point", "color": Color("#d0dcd8"),
		"desc": "A crystal in a tin setting: a harder hit."},
	"iron_crystal": {"name": "Iron-bound Crystal", "metal": "iron", "type": "point", "color": Color("#ffec98"),
		"desc": "A crystal in an iron setting: harder than bronze."},
	# The test arena's cuts (version 101). The 9 December plan keeps crystals plain, so the Highlands make only Point
	# crystals.
	"iron_cluster": {"name": "Iron Cluster Crystal", "metal": "iron", "type": "cluster", "color": Color("#ffec98")},
	"iron_shard": {"name": "Iron Shard Crystal", "metal": "iron", "type": "shard", "color": Color("#ffec98")},
	"iron_spike": {"name": "Iron Spike Crystal", "metal": "iron", "type": "spike", "color": Color("#ffec98")},
	"iron_ring": {"name": "Iron Ring Crystal", "metal": "iron", "type": "ring", "color": Color("#ffec98")},
	"copper_crystal": {"name": "Copper-bound Crystal", "metal": "copper", "type": "point", "color": Color("#ffec98")},
	"bronze_crystal": {"name": "Bronze-bound Crystal", "metal": "bronze", "type": "point", "color": Color("#ffec98")},
	"steel_crystal": {"name": "Steel-bound Crystal", "metal": "steel", "type": "point", "color": Color("#d0dcd8")},
	# A Highlands unique (legendary). Its two seats are the staff's head's: with it a head gives at least two.
	"geode_crystal": {"name": "Geode Crystal", "metal": "bronze", "type": "point", "color": Color("#c8a0e8"), "found": "legendary",
		"head_seats": 2,
		"art": "geode_crystal@legendary", "desc": "Low on mana, a stone golem rises and fights beside you. The staff's head has at least two seats.",
		"brief": "Low on mana, a stone golem fights for you. Two seats at least."},
}
## (What the arena offers: since version 101 the iron ones, the point and the four cuts. The forge lists every kind as ALL_CRYSTALS.)
const CRYSTAL_ORDER := ["iron_crystal", "iron_cluster", "iron_shard", "iron_spike", "iron_ring"]
## The crystals' cuts (version 101; Claude's names and numbers): multiples of a Point crystal of the same metal, damage
## x speed within a tenth of it, as for the arrowheads.
##   speed      how fast you cast       flight  how fast its bolts fly
##   pierce     enemies a bolt goes on through after the first
##   rune_mana  what the staff's runes cost, as a share
static var CRYSTAL_TYPES := {
	"point": {"name": "Point", "desc": "Balanced."},
	"cluster": {"name": "Cluster", "damage": 1.35, "speed": 0.75, "flight": 0.8,
		"desc": "About a third more damage, but slower casts and slower bolts."},
	"shard": {"name": "Shard", "damage": 0.75, "speed": 1.35,
		"desc": "A quarter less damage, but casts about a third quicker."},
	"spike": {"name": "Spike", "damage": 0.9, "pierce": 1,
		"desc": "Bolts go through one enemy to the next, 10% less damage."},
	"ring": {"name": "Ring", "damage": 0.9, "rune_mana": 0.65,
		"desc": "Runes cost about a third less mana, 10% less damage."},
}


## What a shot's type does (an arrowhead or a crystal's cut): {} for none. Every key is there.
static func shot_type(kind: String, id: String) -> Dictionary:
	var types: Dictionary = ARROW_TYPES if kind == "bow" else CRYSTAL_TYPES
	var shots: Dictionary = shots_of(kind)
	var t: Dictionary = types.get(str(shots.get(id, {}).get("type", "")), {})
	return {"name": str(t.get("name", "")), "damage": float(t.get("damage", 1.0)), "speed": float(t.get("speed", 1.0)),
		"range": float(t.get("range", 1.0)), "flight": float(t.get("flight", 1.0)), "pierce": int(t.get("pierce", 0)),
		"slow": float(t.get("slow", 0.0)), "slow_time": float(t.get("slow_time", 0.0)),
		"rune_mana": float(t.get("rune_mana", 1.0)), "desc": str(t.get("desc", ""))}


## A shot's words: its own, else its metal's and its type's.
static func shot_desc(kind: String, id: String) -> String:
	var e: Dictionary = shots_of(kind).get(id, {})
	if e.has("desc"):
		return str(e["desc"])
	return shot_type(kind, id)["desc"]


## Everything about a staff's head in one place, like limb_info. `crystal` gives
## the damage.
static func staff_info(id: String, crystal: String) -> Dictionary:
	_k(id)
	var h: Dictionary = STAFF_HEADS[id]
	var s: Dictionary = STAFF_SHAPES[h["shape"]]
	var metal: String = CRYSTALS[crystal]["metal"] if CRYSTALS.has(crystal) else "wood"
	return {
		"name": h["name"], "shape": h["shape"], "shape_name": s["name"], "metal": metal,
		"slots": int(h["slots"]), "element": "",
		"chain": s["chain"],
		"damage": both_metals(str(h.get("metal", metal)), metal) * STAFF_DAMAGE * float(s["damage"]),
		"mods": s.get("mods", {}),
		"heft": heft("staff", str(h["shape"])),
		"speed": float(s["speed"]),
		"reach": 1.0,
		"range": STAFF_RANGE * float(s["range"]),
		"flight": STAFF_FLIGHT * float(s.get("flight", 1.0)),
		"size": float(s["size"]),
		"crit": float(s.get("crit", 0.0)),
		"swing_move": float(s.get("swing_move", STAFF_MOVE)),
		"desc": str(h.get("desc", s["desc"])),
	}


# --- The four weapons --------------------------------------------------------------

const WEAPON_ORDER := ["sword", "bow", "hammer", "staff"]
const WEAPON_NAMES := {"sword": "Sword", "bow": "Bow", "hammer": "Hammer", "staff": "Staff"}

## What everyone starts with, and the arena's test weapons (the iron sword's match).
const STARTERS := {
	"sword": ["wooden_blade", "wooden_grip", "plain_pommel", [""]],
	"bow": ["wooden_shortbow", "wooden_bow_grip", "plain_string", [""], "wooden_arrows"],
	"hammer": ["wooden_maul", "wooden_haft", "plain_weight", [""]],
	"staff": ["wooden_apprentice", "wooden_shaft", "plain_cap", [""], "sea_glass"],
}
const TEST_BOW := ["iron_shortbow", "wrapped_bow_grip", "plain_string", ["volley", "snipe", "arrow_rain", "ricochet"], "iron_arrows"]
## (The hammer's three active runes, one on each button, and Darren's own passive.)
const TEST_HAMMER := ["iron_maul", "bound_haft", "plain_weight", ["quake", "bulwark", "hook", "aftershock"]]
const TEST_STAFF := ["iron_apprentice", "carved_shaft", "plain_cap", ["nova", "lance", "spectre", "chain"], "iron_crystal"]

## What a new Highlands character starts with (version 103; fix list group 6, Claude's choice): the tin weapons the
## tutorial cave hands out, all four, each with its first rune, and only their parts (`kit_owned`). The iron test
## weapons stay in the test arena and the lab.
const TIN_KIT := {
	"sword": ["tin_blade", "tin_grip", "tin_knob", ["whirlwind", ""]],
	"bow": ["tin_shortbow", "tin_bow_grip", "gut_string", ["volley", ""], "tin_arrows"],
	"hammer": ["tin_maul", "tin_haft", "tin_weight", ["quake", ""]],
	"staff": ["tin_apprentice", "tin_shaft", "tin_cap", ["lance", ""], "tin_crystal"],
}


## Every part and rune in a kit of weapons ({kind: data}), each once: what a character with it owns.
static func kit_owned(kit: Dictionary) -> Array:
	var out: Array = []
	for kind in kit:
		var data: Array = kit[kind]
		for id in [data[0], data[1], data[2]] + (data[3] as Array) + data.slice(4):
			if str(id) != "" and not (id in out):
				out.append(str(id))
	return out


## What the anvil makes (the 9 December plan, version 121; it was every type in every metal since version 103): each
## weapon's three middle head types, its one grip-type part and its one pommel-type part in each of the Highlands'
## metals, in iron and in steel, and a bow's plain arrows and a staff's plain crystal. Bronze waits for Pip's blueprint (stations.gd). The
## other three head types of each weapon, and every other grip and pommel-type part, are found (BASES).
const CRAFT_METALS := ["tin", "copper", "bronze", "iron", "steel"]
const CRAFT_HEADS := {"sword": ["sabre", "broadsword", "falchion"], "bow": ["shortbow", "flatbow", "warbow"],
	"hammer": ["maul", "warhammer", "spiked"], "staff": ["apprentice", "fork", "knot"]}
## (The ids' endings: tin_grip, copper_knob, bronze_bow_grip. A bow's string is the workbench's gut string.)
const CRAFT_FITS := {"sword": ["grip", "knob"], "bow": ["bow_grip"], "hammer": ["haft", "weight"], "staff": ["shaft", "cap"]}
const CRAFT_SHOTS := {"bow": ["plain"], "staff": ["point"]}


## The id of a weapon's head of that shape in that metal (the tin broadsword is the cave's tin blade; an
## iron one's own word is "wrought", because the test arena's two-seat iron ones had the plain ids first).
static func made_head(kind: String, metal: String, shape: String) -> String:
	if kind == "sword" and metal == "tin" and shape == "broadsword":
		return "tin_blade"
	if metal == "iron":
		return "wrought_" + shape
	return "%s_%s" % [metal, shape]


## The id of a bow's arrows or a staff's crystal of that type in that metal (plain arrows and point crystals are the
## metal's own: tin_arrows, copper_crystal).
static func made_shot(kind: String, metal: String, type: String) -> String:
	if type == "plain":
		return metal + "_arrows"
	if type == "point":
		return metal + "_crystal"
	return "%s_%s" % [metal, type]


## Every part one weapon's anvil page makes in one metal: its heads, its grip and pommel-type part, then its shots.
static func made_parts(kind: String, metal: String) -> Array:
	var out: Array = []
	for shape in CRAFT_HEADS.get(kind, []):
		out.append(made_head(kind, metal, shape))
	for fit in CRAFT_FITS.get(kind, []):
		out.append("%s_%s" % [metal, fit])
	for type in CRAFT_SHOTS.get(kind, []):
		out.append(made_shot(kind, metal, type))
	return out


## What a part is made of: its metal ("" for one that has none, a grip or a pommel).
static func metal_of(id: String) -> String:
	_k(id)
	for table in [BLADES, LIMBS, HEADS, STAFF_HEADS, ARROWS, CRYSTALS]:
		if (table as Dictionary).has(id):
			return str((table as Dictionary)[id].get("metal", ""))
	return ""


# --- Found parts (version 121; the 9 December parts plan) ---------------------------------------------------------
# A found part is rolled when it drops (loot.gd): a BASE (for each weapon three main parts, three grips and three
# pommel-type parts), a rarity, a hidden metal that sets how strong it is, a roll of up to a tenth either way and, for
# an epic one, an effect. What was rolled IS the part's id:
#     "<base>~<rarity>~<metal>~<roll, in hundredths>[~<effect>]"     "rapier~rare~bronze~4", "ochre_grip~epic~bronze~-2~grit"
# so two finds of one base are two parts. `know` puts such an id's entry in its table the first time it is met, and
# everything that reads a part by its id (part_entry, head_part, grip_part, butt_part, weapon_of, valid_data) asks it
# first. The entry has "found" (its rarity), "base", "metal", "roll", "effect" and "art" (which approved picture:
# "<base>@<look>").
# A found main part has its shape. A found grip has a lean (LEANS) and a found pommel-type part one small stat (STAT):
# what they give grows with the hidden metal (FOUND_SHARE: bronze gives the whole number) and the roll; a lean's cost
# does not.
# Every number here is Claude's unless the plan gave it (the elements' quarter, the tenths, the seats).

## kind: its weapon. part: "head", "grip" or "butt". A head has its shape, a grip its lean ("heavy" is the plan's
## two-seat base), a butt its stat and its colour where the old pictures draw one (a bow's string). A head's "says" is
## its type in one short line: a found head has its seats, its Power and its effect to say as well, and the forge's
## plate holds five lines (the type's own longer sentence would run off it).
const BASES := {
	"dagger": {"kind": "sword", "part": "head", "name": "Dagger", "shape": "dagger", "says": "Very fast stabs with a short reach, at your full walking speed."},
	"rapier": {"kind": "sword", "part": "head", "name": "Rapier", "shape": "rapier", "says": "Long straight thrusts that go through to a second enemy."},
	"greatsword": {"kind": "sword", "part": "head", "name": "Greatsword", "shape": "greatsword", "says": "Huge reach and damage, very slow, and you walk slower."},
	"cliffbone_grip": {"kind": "sword", "part": "grip", "name": "Cliffbone Grip", "lean": "fast"},
	"ochre_grip": {"kind": "sword", "part": "grip", "name": "Ochre Grip", "lean": "move"},
	"quarrymans_grip": {"kind": "sword", "part": "grip", "name": "Quarryman's Grip", "lean": "heavy"},
	"slingstone_pommel": {"kind": "sword", "part": "butt", "name": "Slingstone Pommel", "stat": "crit", "color": Color("#a89c88")},
	"houndtooth_pommel": {"kind": "sword", "part": "butt", "name": "Houndtooth Pommel", "stat": "speed", "color": Color("#e8e0c8")},
	"scrapweight_pommel": {"kind": "sword", "part": "butt", "name": "Scrapweight Pommel", "stat": "reach", "color": Color("#8c7c62")},
	"longbow": {"kind": "bow", "part": "head", "name": "Longbow", "shape": "longbow", "says": "Slow, strong shots that fly far and fast."},
	"recurve": {"kind": "bow", "part": "head", "name": "Recurve", "shape": "recurve", "says": "Light, very quick shots, not far, at your full walking speed."},
	"greatbow": {"kind": "bow", "part": "head", "name": "Greatbow", "shape": "greatbow", "says": "Huge, slow shots, and you walk slower while drawing."},
	"ptarmigan_grip": {"kind": "bow", "part": "grip", "name": "Ptarmigan Grip", "lean": "fast"},
	"harehide_grip": {"kind": "bow", "part": "grip", "name": "Hare-Hide Grip", "lean": "move"},
	"cliffhorn_grip": {"kind": "bow", "part": "grip", "name": "Cliffhorn Grip", "lean": "heavy"},
	"twisted_sinew": {"kind": "bow", "part": "butt", "name": "Twisted Sinew", "stat": "crit", "color": Color("#e8d8a8")},
	"goathair_string": {"kind": "bow", "part": "butt", "name": "Goathair String", "stat": "speed", "color": Color("#d8dad6")},
	"ochre_cord": {"kind": "bow", "part": "butt", "name": "Ochre Cord", "stat": "range", "color": Color("#e0a050")},
	"sledge": {"kind": "hammer", "part": "head", "name": "Sledge", "shape": "sledge", "says": "Huge, very slow blows with the widest sweep, and you walk slower."},
	"mallet": {"kind": "hammer", "part": "head", "name": "Mallet", "shape": "mallet", "says": "Very fast for a hammer: a short reach and lighter blows."},
	"greathaft": {"kind": "hammer", "part": "head", "name": "Greathaft", "shape": "greathaft", "says": "A head on a long haft that reaches far straight ahead."},
	"goathorn_haft": {"kind": "hammer", "part": "grip", "name": "Goathorn Haft", "lean": "fast"},
	"houndleather_haft": {"kind": "hammer", "part": "grip", "name": "Hound-Leather Haft", "lean": "move"},
	"moor_oak_haft": {"kind": "hammer", "part": "grip", "name": "Moor-Oak Haft", "lean": "heavy"},
	"boulder_weight": {"kind": "hammer", "part": "butt", "name": "Boulder Weight", "stat": "crit", "color": Color("#8c8478")},
	"ochre_weight": {"kind": "hammer", "part": "butt", "name": "Ochre Weight", "stat": "speed", "color": Color("#c8813a")},
	"slag_weight": {"kind": "hammer", "part": "butt", "name": "Slag Weight", "stat": "reach", "color": Color("#5c5a60")},
	"shard": {"kind": "staff", "part": "head", "name": "Shard", "shape": "wand", "says": "Small, quick bolts that fly fast but not far."},
	"spire": {"kind": "staff", "part": "head", "name": "Spire", "shape": "rod", "says": "Slower, narrow bolts that fly fast and far."},
	"orb": {"kind": "staff", "part": "head", "name": "Orb", "shape": "orb", "says": "Slow, heavy bolts with a big splash."},
	"goathorn_shaft": {"kind": "staff", "part": "grip", "name": "Goathorn Shaft", "lean": "fast"},
	"heather_shaft": {"kind": "staff", "part": "grip", "name": "Heather-Wrapped Shaft", "lean": "move"},
	"shalebone_shaft": {"kind": "staff", "part": "grip", "name": "Shalebone Shaft", "lean": "heavy"},
	"ptarmigan_cap": {"kind": "staff", "part": "butt", "name": "Ptarmigan Plume Cap", "stat": "crit", "color": Color("#ece6da")},
	"old_keepers_cap": {"kind": "staff", "part": "butt", "name": "Old Keeper's Cap", "stat": "mana_regen", "color": Color("#9aa8a0")},
	"cairnstone_cap": {"kind": "staff", "part": "butt", "name": "Cairnstone Cap", "stat": "range", "color": Color("#7c8a88")},
}
## Every base, weapon by weapon (heads, grips, butts): the loot's dice and the lab's part drop read it.
const BASE_ORDER := ["dagger", "rapier", "greatsword", "cliffbone_grip", "ochre_grip", "quarrymans_grip",
	"slingstone_pommel", "houndtooth_pommel", "scrapweight_pommel",
	"longbow", "recurve", "greatbow", "ptarmigan_grip", "harehide_grip", "cliffhorn_grip",
	"twisted_sinew", "goathair_string", "ochre_cord",
	"sledge", "mallet", "greathaft", "goathorn_haft", "houndleather_haft", "moor_oak_haft",
	"boulder_weight", "ochre_weight", "slag_weight",
	"shard", "spire", "orb", "goathorn_shaft", "heather_shaft", "shalebone_shaft",
	"ptarmigan_cap", "old_keepers_cap", "cairnstone_cap"]
const RARITIES := ["common", "rare", "epic"]
## The hidden metal a rarity rolls (the plan: a common part tin or copper, a rare or an epic one the zone's best).
const FOUND_METALS := {"common": ["tin", "copper"], "rare": ["bronze"], "epic": ["bronze"]}
## Seats a found part gives, head and grip (point 12, Darren 29 December 2026: "seats are added more into the lategame
## and not really early as there isnt much u can pout in there till later anyway"; the numbers are Claude's, read by
## the Overseer). The first biomes' metals (EARLY_METALS: tin, copper, bronze) give HEAD_SEATS and GRIP_SEATS; iron
## and later the *_LATE ones, where a "heavy" grip and an epic grip "of Plenty" also add one. (Until version 172:
## common 1 + 1, rare 2 + 1, epic 2 + 2, heavy +1, Plenty +1, in every metal. An "of Plenty" grip found before then
## keeps its seat: new early ones no longer roll it, `effect_rolled`.)
static var HEAD_SEATS := {"common": 1, "rare": 1, "epic": 2}
static var GRIP_SEATS := {"common": 1, "rare": 1, "epic": 1}
static var HEAD_SEATS_LATE := {"common": 1, "rare": 2, "epic": 2}
static var GRIP_SEATS_LATE := {"common": 1, "rare": 1, "epic": 2}
const EARLY_METALS := ["tin", "copper", "bronze"]
const SEAT_CAP := 8
## How far a found part rolls either way (the plan: "±10%").
static var ROLL := 0.1
## An epic main part's effects (the plan): earth hits shielded enemies harder, wind flying ones, might everything.
const HEAD_EFFECTS := ["earth", "wind", "damage"]
static var ELEMENT_BONUS := 0.25
static var MIGHT := 0.1
## An epic grip's: a quirk on the first rune in its seats, or one seat more.
const GRIP_EFFECTS := ["quickened", "anchor", "restless", "grit", "seat"]
const SEAT_QUIRKS := ["quickened", "anchor", "restless", "grit"]
static var QUIRK := 0.1
## An epic pommel-type part's: one more stat out of its weapon's pool.
const POOLS := {"sword": ["crit", "crit_damage", "speed", "reach", "arc"],
	"bow": ["crit", "crit_damage", "speed", "range", "flight", "reload"],
	"hammer": ["crit", "crit_damage", "speed", "reach", "impact", "knock"],
	"staff": ["crit", "crit_damage", "speed", "mana_regen", "range", "flight", "max_mana", "size"]}
## What a found grip's lean gives and costs, as shares: quicker and a little lighter; quicker feet while attacking; a
## seat more and harder hits, but slower.
static var LEANS := {
	"fast": {"speed": 0.08, "damage": -0.03},
	"move": {"swing_move": 0.12},
	"heavy": {"damage": 0.06, "speed": -0.06},
}
## What one stat on a found pommel-type part gives, as a share (crit: chance).
static var STAT := {"crit": 0.05, "crit_damage": 0.15, "speed": 0.05, "reach": 0.08, "arc": 0.1, "range": 0.08,
	"flight": 0.1, "reload": 0.15, "mana_regen": 0.15, "max_mana": 0.1, "size": 0.1, "impact": 0.1, "knock": 0.15}
## What a crafted grip-type part gives in each metal (attack speed) and a crafted pommel-type part (crit chance): the
## Bible's "a fixed bonus that grows with the metal".
static var FIT_SPEED := {"tin": 0.0, "copper": 0.02, "bronze": 0.04, "iron": 0.06, "steel": 0.08}
static var FIT_CRIT := {"tin": 0.0, "copper": 0.01, "bronze": 0.02, "iron": 0.03, "steel": 0.04}
## How much of a lean or a stat a found part of each hidden metal gives. (The metals' damage against bronze's until
## version 158; kept as it was then, so harder-hitting bronze did not make tin and copper finds give less. Iron and
## steel are one step more each; only the smith makes a find of it so far: reforge.gd.)
const FOUND_SHARE := {"tin": 0.8, "copper": 0.88, "bronze": 1.0, "iron": 1.12, "steel": 1.24}
## An epic's suffix (Darren's: Stone, Wind, Might, Haste, the Anchor, Restlessness, Grit, Plenty, Precision, Fury,
## Swiftness; the rest Claude's).
const EFFECT_NAMES := {"earth": "of Stone", "wind": "of Wind", "damage": "of Might",
	"quickened": "of Haste", "anchor": "of the Anchor", "restless": "of Restlessness", "grit": "of Grit", "seat": "of Plenty",
	"crit": "of Precision", "crit_damage": "of Fury", "speed": "of Swiftness", "reach": "of Reach", "arc": "of Sweeping",
	"range": "of Range", "flight": "of Flight", "reload": "of the Quiver", "mana_regen": "of Renewal", "max_mana": "of Depth",
	"size": "of Bursting", "impact": "of Impact", "knock": "of Force"}
const STAT_WORDS := {"damage": "damage", "speed": "attack speed", "crit": "crit chance", "crit_damage": "crit damage",
	"reach": "reach", "arc": "swing size", "swing_move": "walking speed while attacking", "move_speed": "walking speed",
	"range": "range", "flight": "shot speed", "reload": "reload speed", "mana_regen": "mana regen", "max_mana": "mana",
	"size": "splash size", "impact": "impact size", "knock": "knockback", "finisher_knock": "finisher knockback",
	"finisher_speed": "finisher speed", "finisher_stun": "finisher stun", "dodge_after": "dodge recovery after an attack"}
## The Highlands' unique parts (legendary; the art thread's four of 11 December). Each is in one place in the world,
## never rolled. What each does: weapon/unique_fx.gd; where they lie: highlands/uniques.gd.
const UNIQUE_PARTS := ["faultline_blade", "cairn_head", "cliffstone_limbs", "geode_crystal"]
## A unique hits this much harder than the bronze part of its shape (version 130: the boss simulator found the
## Cliffstone Limbs and the Geode Crystal no better than made bronze). Asked by compute().
static var UNIQUE_POWER := 1.15
static var CAIRN_SOFT := 1.0       # the Cairn Head's hits, against a unique's (0.9 before version 172)
## A unique's own numbers where its type's would hold it back (Darren, 29 December, of the Faultline Blade: "its stats are
## terrible compared to even a tin broadsword": the falchion's slow swing and short reach): against the middle type of its
## kind. The rest (how it swings, how heavy it feels) stays its type's.
static var UNIQUE_OWN := {
	"faultline_blade": {"damage": 1.1, "speed": 1.0, "reach": 1.05, "swing_move": 0.85},
	"cliffstone_limbs": {"damage": 0.65, "speed": 1.8, "range": 0.8, "quiver": 1.8},
}


static func _shape_for(id: String, shape: Dictionary) -> Dictionary:
	return shape.merged(UNIQUE_OWN[id], true) if UNIQUE_OWN.has(id) else shape


## A found part's id from what was rolled (`roll` in hundredths, -10 to 10).
static func found_id(base: String, rarity_: String, metal: String, roll := 0, effect := "") -> String:
	var id := "%s~%s~%s~%d" % [base, rarity_, metal, roll]
	return id if effect == "" else id + "~" + effect


## What a found part's id says: {base, rarity, metal, roll (a share), effect}; {} if it is not one.
static func found_bits(id: String) -> Dictionary:
	var p := id.split("~")
	if p.size() < 4 or p.size() > 5 or not BASES.has(p[0]) or not (p[1] in RARITIES) or not (p[2] in CRAFT_METALS):
		return {}
	if not p[3].is_valid_int():
		return {}
	var effect := p[4] if p.size() == 5 else ""
	if effect != "" and (p[1] != "epic" or not (effect in effects_for(p[0]))):
		return {}
	return {"base": p[0], "rarity": p[1], "metal": p[2], "roll": clampf(float(int(p[3])) / 100.0, -ROLL, ROLL), "effect": effect}


## The effects an epic of this base can roll.
static func effects_for(base: String) -> Array:
	var b: Dictionary = BASES.get(base, {})
	match str(b.get("part", "")):
		"head":
			return HEAD_EFFECTS
		"grip":
			return GRIP_EFFECTS
		"butt":
			var out: Array = []
			for s in POOLS.get(str(b["kind"]), []):
				if s != str(b.get("stat", "")):
					out.append(s)
			return out
	return []


## The effect an epic of this base and metal rolls from `x` (0 to 1): one of effects_for(base), except that a grip of
## the first biomes' metals rolls no "seat" (point 12): what would have been one is read again from the others.
static func effect_rolled(base: String, metal: String, x: float) -> String:
	var all := effects_for(base)
	if all.is_empty():
		return ""
	var got := str(all[clampi(floori(x * float(all.size())), 0, all.size() - 1)])
	if got == "seat" and metal in EARLY_METALS:
		var rest := all.filter(func(f): return f != "seat")
		got = str(rest[clampi(floori(x * float(rest.size())), 0, rest.size() - 1)])
	return got


static func _base_table(base: String) -> Dictionary:
	var b: Dictionary = BASES[base]
	match str(b["part"]):
		"grip":
			return grips_of(str(b["kind"]))
		"butt":
			return butts_of(str(b["kind"]))
	return heads_of(str(b["kind"]))


## The shapes of one weapon's heads.
static func shapes_of(kind: String) -> Dictionary:
	match kind:
		"bow": return BOW_SHAPES
		"hammer": return HAMMER_SHAPES
		"staff": return STAFF_SHAPES
	return SHAPES


## Makes sure a part's id can be read: a found part's entry is made the first time its id is met. False for an id
## that is no part.
static func know(id: String) -> bool:
	if not id.contains("~"):
		return not part_entry(id).is_empty()
	var bits := found_bits(id)
	if bits.is_empty():
		return false
	var table := _base_table(str(bits["base"]))
	if not table.has(id):
		table[id] = _found_entry(bits)
	return true


## Which approved picture a found part wears: its rarity's, and an epic main part its effect's.
static func found_look(part: String, rarity_: String, effect: String) -> String:
	if part == "head" and rarity_ == "epic" and effect in HEAD_EFFECTS:
		return "epic_" + effect
	return rarity_


static func _found_entry(bits: Dictionary) -> Dictionary:
	var base := str(bits["base"])
	var b: Dictionary = BASES[base]
	var r := str(bits["rarity"])
	var effect := str(bits["effect"])
	var e := {"name": str(b["name"]) + ("" if effect == "" else " " + str(EFFECT_NAMES[effect])), "found": r, "base": base,
		"metal": str(bits["metal"]), "roll": float(bits["roll"]), "effect": effect,
		"art": base + "@" + found_look(str(b["part"]), r, effect)}
	var early := str(bits["metal"]) in EARLY_METALS
	match str(b["part"]):
		"head":
			e["shape"] = b["shape"]
			e["slots"] = int((HEAD_SEATS if early else HEAD_SEATS_LATE)[r])
			e["element"] = ""
		"grip":
			var heavy := not early and str(b["lean"]) == "heavy"
			e["slots"] = int((GRIP_SEATS if early else GRIP_SEATS_LATE)[r]) + (1 if heavy else 0) + (1 if effect == "seat" else 0)
		"butt":
			e["color"] = b["color"]
	e["desc"] = found_desc(e)
	return e


## What a found grip or pommel-type part adds to the weapon, by MOD_KEYS: its lean or its stat (and an epic
## pommel-type part's second stat), grown by its hidden metal and its roll. A cost stays as it is.
static func found_mods(e: Dictionary) -> Dictionary:
	var out := {}
	var b: Dictionary = BASES.get(str(e.get("base", "")), {})
	if b.is_empty() or str(b["part"]) == "head":
		return out
	var k := float(FOUND_SHARE.get(str(e.get("metal", "bronze")), 1.0)) * (1.0 + float(e.get("roll", 0.0)))
	for key in (LEANS.get(str(b.get("lean", "")), {}) as Dictionary):
		var v := float(LEANS[b["lean"]][key])
		out[key] = v * k if v > 0.0 else v
	if b.has("stat"):
		out[b["stat"]] = float(STAT.get(str(b["stat"]), 0.0)) * k
		var more := str(e.get("effect", ""))
		if STAT.has(more):
			out[more] = float(out.get(more, 0.0)) + float(STAT[more]) * k
	return out


## What a crafted grip-type or pommel-type part adds: nothing in tin, a little in copper, a little more in bronze, and again in iron.
static func made_mods(e: Dictionary) -> Dictionary:
	var m := str(e.get("metal", ""))
	match str(e.get("made", "")):
		"grip":
			return {"speed": float(FIT_SPEED.get(m, 0.0))}
		"butt":
			return {"crit": float(FIT_CRIT.get(m, 0.0))}
	return {}


## A found main part's strength as one number to compare by: its hidden metal's, its roll and Might counted in. (A
## crafted tin part is 5, a bronze one 7.25.)
static func power_of(e: Dictionary) -> float:
	var k := float(METALS.get(str(e.get("metal", "")), 0.0)) * (1.0 + float(e.get("roll", 0.0)))
	return k * (1.0 + MIGHT) if str(e.get("effect", "")) == "damage" else k


static func _signed(v: float) -> String:
	var t := roundf(v * 10.0) / 10.0
	return "%+d" % int(t) if is_equal_approx(t, roundf(t)) else "%+.1f" % t


## "+8% attack speed, -3% damage" ("" for nothing).
static func mod_words(mods: Dictionary) -> String:
	var out: Array = []
	for gain in [true, false]:      # what it gives first, then what it costs
		for key in MOD_KEYS:
			if mods.has(key) and absf(float(mods[key])) > 0.0005 and (float(mods[key]) > 0.0) == gain:
				out.append("%s%% %s" % [_signed(float(mods[key]) * 100.0), STAT_WORDS.get(key, key)])
	return ", ".join(PackedStringArray(out))


static func seat_words(n: int) -> String:
	return ["No seats", "One seat", "Two seats", "Three seats", "Four seats", "Five seats"][clampi(n, 0, 5)]


## What an epic's effect does, in words. (Short: its name is in the part's name just above wherever this is read,
## and the forge's plate has five lines. `terse` is shorter still, for the two lines of the inventory's foot.)
static func effect_words(effect: String, terse := false) -> String:
	var q := roundi(QUIRK * 100.0)
	match effect:
		"earth": return "+%d%% damage to enemies with shields." % roundi(ELEMENT_BONUS * 100.0)
		"wind": return "+%d%% damage to flying enemies." % roundi(ELEMENT_BONUS * 100.0)
		"damage": return "+%d%% damage, counted in its Power." % roundi(MIGHT * 100.0)
		"quickened": return ("First rune recharges %d%% faster." if terse else "Its first rune recharges %d%% faster.") % q
		"anchor": return ("First rune +%d%% while you stand still." if terse else "Its first rune is %d%% stronger while you stand still.") % q
		"restless": return ("First rune +%d%% while you move." if terse else "Its first rune is %d%% stronger while you move.") % q
		"grit": return ("First rune +%d%% below half health." if terse else "Its first rune is %d%% stronger below half health.") % q
		"seat": return "One seat more than its kind."
	return ""


## A found part's words, worked out from the numbers as they are now.
static func found_desc(e: Dictionary) -> String:
	var b: Dictionary = BASES.get(str(e.get("base", "")), {})
	if b.is_empty():
		return str(e.get("desc", ""))
	var out: Array = []
	match str(b["part"]):
		"head":
			out.append(str(b.get("says", shapes_of(str(b["kind"]))[b["shape"]]["desc"])))
			out.append("%s. Power %.1f." % [seat_words(int(e.get("slots", 1))), power_of(e)])
		"grip":
			out.append("%s. %s." % [seat_words(int(e.get("slots", 1))), mod_words(found_mods(e))])
		"butt":
			out.append(mod_words(found_mods(e)) + ".")
	var fx := effect_words(str(e.get("effect", "")))
	if fx != "":
		out.append(fx)
	return " ".join(PackedStringArray(out))


## (The crafted grip-type and pommel-type parts' words are worked out once, so whatever reads a part's "desc" finds one.)
static func _static_init() -> void:
	for table in [GRIPS, BOW_GRIPS, HAFTS, SHAFTS, POMMELS, WEIGHTS, CAPS]:
		for id in table:
			if (table[id] as Dictionary).has("made"):
				table[id]["desc"] = made_desc(table[id])


## A crafted grip-type or pommel-type part's words.
static func made_desc(e: Dictionary) -> String:
	var w := mod_words(made_mods(e))
	if str(e.get("made", "")) == "grip":
		return seat_words(int(e.get("slots", 1))) + "." + ("" if w == "" else " " + w + ".")
	return "No bonus." if w == "" else w + "."


## A part's own entry, whatever table it is in ({} if it is none).
static func part_entry(id: String) -> Dictionary:
	if id.contains("~") and not know(id):
		return {}
	for table in [BLADES, LIMBS, HEADS, STAFF_HEADS, GRIPS, BOW_GRIPS, HAFTS, SHAFTS, POMMELS, STRINGS, WEIGHTS, CAPS, ARROWS, CRYSTALS]:
		if (table as Dictionary).has(id):
			return (table as Dictionary)[id]
	return {}


## How rare a found part is: "common", "rare", "epic" or "legendary" (a unique); "" for a part that is not found.
static func rarity(id: String) -> String:
	return str(part_entry(id).get("found", ""))


## A rarity as a word: "Common", "Rare", "Epic", "Legendary".
static func rarity_words(r: String) -> String:
	return {"common": "Common", "rare": "Rare", "epic": "Epic", "legendary": "Legendary"}.get(r, "")


## Which picture a part wears: its own id, or a found part's "<base>@<look>".
static func art_of(id: String) -> String:
	return str(part_entry(id).get("art", id))


## A part's line of words, as the forge says it (a head with its usual partner: tin arrows, a tin crystal).
static func part_desc(id: String) -> String:
	var e := part_entry(id)
	if e.has("base"):
		return found_desc(e)
	if e.has("made"):
		return made_desc(e)
	if BLADES.has(id):
		return str(blade_info(id)["desc"])
	if LIMBS.has(id):
		return str(limb_info(id, "tin_arrows")["desc"])
	if HEADS.has(id):
		return str(hammer_info(id)["desc"])
	if STAFF_HEADS.has(id):
		return str(staff_info(id, "tin_crystal")["desc"])
	if ARROWS.has(id):
		return shot_desc("bow", id)
	if CRYSTALS.has(id):
		return shot_desc("staff", id)
	return str(e.get("desc", ""))


## What a part is, in a word or two: "Hammer head", "Bowstring" ("" if it is no part).
static func kind_words(id: String) -> String:
	if id.contains("~") and not know(id):
		return ""
	for pair in [[BLADES, "Sword blade"], [LIMBS, "Bow limbs"], [HEADS, "Hammer head"], [STAFF_HEADS, "Staff head"],
			[GRIPS, "Sword grip"], [BOW_GRIPS, "Bow grip"], [HAFTS, "Hammer haft"], [SHAFTS, "Staff shaft"],
			[POMMELS, "Sword pommel"], [STRINGS, "Bowstring"], [WEIGHTS, "Hammer weight"], [CAPS, "Staff cap"],
			[ARROWS, "Arrows"], [CRYSTALS, "Staff crystal"]]:
		if (pair[0] as Dictionary).has(id):
			return str(pair[1])
	return ""


## A part in the fewest words, for where there are two lines to say it in (the inventory's foot, a chest's window):
## what it is, its seats, its Power or what it adds, and an epic's effect. How its type fights is the forge's to say.
static func brief(id: String) -> String:
	var e := part_entry(id)
	var what := kind_words(id)
	if e.is_empty() or what == "":
		return ""
	var out: Array = [what + "."]
	var head := BLADES.has(id) or LIMBS.has(id) or HEADS.has(id) or STAFF_HEADS.has(id)
	if head:
		out.append("%s. Power %.1f." % [seat_words(int(e.get("slots", 1))), power_of(e)])
		if e.has("brief"):
			out.append(str(e["brief"]))
	elif e.has("base"):
		var words := mod_words(found_mods(e))
		if str(BASES[str(e["base"])]["part"]) == "grip":
			out.append(seat_words(int(e.get("slots", 1))) + "." + ("" if words == "" else " " + words + "."))
		elif words != "":
			out.append(words + ".")
	else:
		out.append(str(e["brief"]) if e.has("brief") else part_desc(id))
	var fx := effect_words(str(e.get("effect", "")), true)
	if fx != "":
		out.append(fx)
	return " ".join(PackedStringArray(out))


# --- Parts from before the 9 December plan --------------------------------------------------------------------------
# A saved character may hold parts that are gone: the anvil's daggers, rapiers, greatswords, longbows, recurves,
# hunter's bows, wands, rods, orbs and sledges (found only now), the arrowheads and crystal cuts (plain now), and
# versions 105 to 110's found parts. `renew` gives what each becomes (Claude's): an anvil-made one the same base as a
# found part of its metal (bronze: rare), an old found part the nearest new one.

static var _renew := {}

static func _renew_map() -> Dictionary:
	if not _renew.is_empty():
		return _renew
	var m := {}
	var shapes := {"dagger": "dagger", "rapier": "rapier", "greatsword": "greatsword", "longbow": "longbow",
		"recurve": "recurve", "hunters": "greatbow", "wand": "shard", "rod": "spire", "orb": "orb", "sledge": "sledge"}
	for metal in CRAFT_METALS:
		var r := "common" if metal in ["tin", "copper"] else "rare"
		for s in shapes:
			m["%s_%s" % [metal, s]] = found_id(str(shapes[s]), r, metal)
		for t in ["broadhead", "bodkin", "fletched", "barbed"]:
			m["%s_%s" % [metal, t]] = metal + "_arrows"
		for t in ["cluster", "shard", "spike", "ring"]:
			m["%s_%s" % [metal, t]] = metal + "_crystal"
	m["iron_hunters"] = "iron_longbow"
	for id in ["ochre_grip", "quarrymans_grip", "cliffbone_grip", "slingstone_pommel", "houndtooth_pommel",
			"harehide_grip", "ptarmigan_grip", "twisted_sinew", "goathair_string", "goathorn_haft", "houndleather_haft",
			"boulder_weight", "goathorn_shaft", "ptarmigan_cap"]:
		m[id] = found_id(id, "rare", "bronze")
	m.merge({"copper_dirk": found_id("dagger", "common", "tin"), "goblin_chopper": "tin_falchion", "ochre_sabre": "copper_sabre",
		"slingers_needle": found_id("rapier", "rare", "bronze"), "brutes_slab": found_id("greatsword", "rare", "bronze"),
		"rope_grip": "tin_grip", "houndhide_grip": found_id("cliffbone_grip", "common", "tin"),
		"scrapweight_pommel": found_id("scrapweight_pommel", "common", "tin"),
		"cairnstone_pommel": found_id("slingstone_pommel", "rare", "bronze"),
		"goatsinew_limbs": found_id("longbow", "rare", "bronze"), "shale_limbs": "cliffstone_limbs",
		"quarry_sledge": found_id("sledge", "rare", "bronze"), "scrap_spiked": "tin_spiked",
		"geode_head": "copper_apprentice", "old_keepers_shaft": found_id("shalebone_shaft", "rare", "bronze"),
		"heather_shaft": found_id("heather_shaft", "common", "tin")})
	_renew = m
	return m


## The Highlands' plain butts became the anvil's tin ones (version 121); the cave and the arena keep the plain ones.
## And version 86's workbench grips, with two and three seats, became each weapon's one crafted grip (the plan: a
## crafted grip has one seat).
const RENEW_PLAIN := {"plain_pommel": "tin_knob", "plain_string": "gut_string", "plain_weight": "tin_weight", "plain_cap": "tin_cap",
	"wrapped_grip": "tin_grip", "wrapped_bow_grip": "tin_bow_grip", "horn_bow_grip": "tin_bow_grip", "bound_haft": "tin_haft"}
## The seats the parts that are gone had, where it was not one.
const OLD_SEATS := {"brutes_slab": 2, "quarrymans_grip": 2, "cliffbone_grip": 2, "heather_shaft": 2}


## What a part id from an older save is now (itself, if it is still a part). `highlands`: a Highlands character's.
static func renew(id: String, highlands := false) -> String:
	if highlands and RENEW_PLAIN.has(id):
		return str(RENEW_PLAIN[id])
	if id.contains("~") or not part_entry(id).is_empty():
		return id
	return str(_renew_map().get(id, id))


static func _seats_then(id: String) -> int:
	var e := part_entry(id)
	return int(e.get("slots", 0)) if not e.is_empty() else int(OLD_SEATS.get(id, 1))


## A whole to_save() value with every weapon in it renewed (the one in the hand, the ones put away, every preset).
static func renew_save(d: Dictionary, highlands := false) -> Dictionary:
	var out: Dictionary = d.duplicate(true)
	var t := int(d["trophy"]) if (d.get("trophy") is int or d.get("trophy") is float) else 0
	if out.has("hand"):
		out["hand"] = renew_data(out["hand"], highlands, t)
	if out.get("stowed") is Dictionary:
		for kind in out["stowed"]:
			out["stowed"][kind] = renew_data(out["stowed"][kind], highlands, t)
	if out.get("preset_data") is Array:
		for i in (out["preset_data"] as Array).size():
			out["preset_data"][i] = renew_data(out["preset_data"][i], highlands, t)
	if out.get("presets_away") is Dictionary:
		for kind in out["presets_away"]:
			var p = out["presets_away"][kind]
			if p is Array and p.size() == 3 and p[1] is Array:
				for i in (p[1] as Array).size():
					p[1][i] = renew_data(p[1][i], highlands, t)
	return out


## A character's parts with the ones that are gone renewed, each once.
static func renew_owned(owned: Array, highlands := false) -> Array:
	var out: Array = []
	for id in owned:
		if id is String:
			var now := renew(id, highlands)
			if not (now in out):
				out.append(now)
	return out


## A saved weapon (a get_data() value) with its parts renewed and its line fitted to the seats they give now: the
## grip's seats keep what was in them, then the head's, then the trophy's.
## `trophy`: the spirit's trophy seats on top of the line (the save's "trophy"). Since version 172 (point 12) parts may
## give fewer seats than they did: whatever no longer has a seat is taken out by `_unseat` and noted in `gone`.
static func renew_data(data, highlands := false, trophy := 0):
	if not (data is Array) or data.size() < 4 or not (data[3] is Array):
		return data
	for i in [0, 1, 2]:
		if not (data[i] is String):
			return data
	var out: Array = (data as Array).duplicate(true)
	out[0] = renew(str(data[0]), highlands)
	out[1] = renew(str(data[1]), highlands)
	out[2] = renew(str(data[2]), highlands)
	if data.size() > 4 and data[4] is String:
		out[4] = renew(str(data[4]), highlands)
	var same: bool = out[0] == data[0] and out[1] == data[1]
	if part_entry(str(out[0])).is_empty() or part_entry(str(out[1])).is_empty():
		return out
	var was: Array = data[3]
	var ng := int(grip_part(str(out[1]))["slots"])
	var nh := head_seats(str(out[0]), str(out[4]) if out.size() > 4 and out[4] is String else "")
	var og := _seats_then(str(data[1]))
	var oh := _seats_then(str(data[0]))
	if same:      # (the same parts: what is under the trophy seats was theirs)
		var body := maxi(was.size() - clampi(trophy, 0, TROPHY_MOST), 0)
		og = mini(ng, body)
		oh = body - og
	var g: Array = was.slice(0, og)
	var b: Array = was.slice(og, og + oh)
	var e: Array = was.slice(og + oh)
	var lost := false
	for x in g.slice(ng) + b.slice(nh):
		lost = lost or (x is String and x != "")
	if same and not lost:
		return out
	var body: Array
	if lost:
		body = _unseat(g + b, ng + nh, gone)
	else:
		g.resize(ng)
		b.resize(nh)
		body = g + b
	var line: Array = []
	for x in body + e:
		line.append("" if x == null else x)
	out[3] = line
	return out


## What `renew_data` took out of seats that are no longer there (point 12), oldest call first; whoever renews a save
## reads and clears it (`from_save` keeps them in `unseated` for the forge to tell).
static var gone: Array = []


## A line cut down to `seats` (point 12; the Overseer's rule, 29 December 2026): empty seats go first, the top ones;
## then the last rune in, a passive before an active, with the threads under it; never the first rune of the line,
## the one the weapon started with. What comes out is added to `out`: it stays the character's, to fit again.
static func _unseat(line_in: Array, seats: int, out: Array) -> Array:
	var line: Array = []
	for x in line_in:
		line.append(x if x is String else "")
	while line.size() > seats:
		var at := line.rfind("")
		if at >= 0:
			line.remove_at(at)
			continue
		at = _to_unseat(line)
		var from := at
		while str(FITTINGS.get(line[at], {}).get("kind", "")) == "rune" and from > 0 and str(FITTINGS.get(line[from - 1], {}).get("kind", "")) != "rune":
			from -= 1
		for k in range(at, from - 1, -1):
			out.append(line[k])
			line.remove_at(k)
	while line.size() < seats:
		line.append("")
	return line


## Which seat of a full line gives up its fitting first (`_unseat`): a thread with no rune above it, then the
## topmost passive rune, then the topmost active one, never the first rune.
static func _to_unseat(line: Array) -> int:
	var kind := func(id): return str(FITTINGS.get(id, {}).get("kind", ""))
	if kind.call(line[line.size() - 1]) != "rune":
		return line.size() - 1
	var first := -1
	for k in line.size():
		if first < 0 and kind.call(line[k]) == "rune":
			first = k
	for want_active in [false, true]:
		for k in range(line.size() - 1, -1, -1):
			if k != first and kind.call(line[k]) == "rune" and (str(FITTINGS[line[k]].get("trigger", "")) == "active") == want_active:
				return k
	return line.size() - 1 if line.size() - 1 != first else 0


## The parts of one weapon, by the place they take: its heads (a sword's blades, a
## bow's limbs), its grips, its butts (pommels, strings, counterweights, caps) and,
## for a bow or a staff, what it shoots (arrows, crystals).
static func heads_of(kind: String) -> Dictionary:
	match kind:
		"bow": return LIMBS
		"hammer": return HEADS
		"staff": return STAFF_HEADS
	return BLADES


static func grips_of(kind: String) -> Dictionary:
	match kind:
		"bow": return BOW_GRIPS
		"hammer": return HAFTS
		"staff": return SHAFTS
	return GRIPS


static func butts_of(kind: String) -> Dictionary:
	match kind:
		"bow": return STRINGS
		"hammer": return WEIGHTS
		"staff": return CAPS
	return POMMELS


static func shots_of(kind: String) -> Dictionary:
	match kind:
		"bow": return ARROWS
		"staff": return CRYSTALS
	return {}


## A bow and a staff fight from range and have a fourth part (arrows, a crystal).
static func ranged(kind: String) -> bool:
	return kind == "bow" or kind == "staff"


## Which weapon a head makes: "sword", "bow", "hammer" or "staff".
static func weapon_of(head: String) -> String:
	_k(head)
	for kind in WEAPON_ORDER:
		if heads_of(kind).has(head):
			return kind
	return "sword"


## A sword's blade, a bow's limbs, a hammer's or a staff's head: the part that
## sets the chain.
static func head_part(id: String) -> Dictionary:
	return heads_of(weapon_of(id))[id]


## (A found part's entry is made the first time its id is met: see `know`.)
static func _k(id: String) -> void:
	if id.contains("~"):
		know(id)


## A grip of any weapon.
static func grip_part(id: String) -> Dictionary:
	_k(id)
	for kind in WEAPON_ORDER:
		if grips_of(kind).has(id):
			return grips_of(kind)[id]
	return GRIPS[id]


## A pommel, a string, a counterweight or a cap: the part that is numbers only.
static func butt_part(id: String) -> Dictionary:
	_k(id)
	for kind in WEAPON_ORDER:
		if butts_of(kind).has(id):
			return butts_of(kind)[id]
	return POMMELS[id]


## A bow's or a staff's metal: the average of its limbs' (or head's) and its arrows' (or crystal's) metal (version
## 105, the Overseer's call of 2 December: a copper limb that costs bars should hit harder, so a whole copper bow is
## a tenth over tin like a copper sword, and tin limbs with copper arrows half that).
static func both_metals(part_metal: String, shot_metal: String) -> float:
	return (float(METALS.get(part_metal, METALS[shot_metal])) + float(METALS[shot_metal])) * 0.5


## Everything about a bow's limbs in one place, like blade_info. `arrows` gives
## half the damage's metal, the limbs the other half (version 105).
static func limb_info(id: String, arrows: String) -> Dictionary:
	_k(id)
	var l: Dictionary = LIMBS[id]
	var s := _shape_for(id, BOW_SHAPES[l["shape"]])
	var metal: String = ARROWS[arrows]["metal"] if ARROWS.has(arrows) else "wood"
	return {
		"name": l["name"], "shape": l["shape"], "shape_name": s["name"], "metal": metal,
		"slots": int(l["slots"]), "element": "",
		"chain": s["chain"],
		"damage": both_metals(str(l.get("metal", metal)), metal) * BOW_DAMAGE * float(s["damage"]),
		"mods": s.get("mods", {}),
		"heft": heft("bow", str(l["shape"])),
		"quiver": float(s.get("quiver", 1.0)),
		"speed": float(s["speed"]),
		"reach": 1.0,
		"range": BOW_RANGE * float(s["range"]),
		"flight": BOW_FLIGHT * float(s.get("flight", 1.0)),
		"crit": float(s.get("crit", 0.0)),
		"swing_move": float(s.get("swing_move", BOW_MOVE)),
		"desc": str(l.get("desc", s["desc"])),
	}


## Slots never make a part weaker (Game Bible): a grip with more of them swings
## just as fast.
static var GRIPS := {
	"wooden_grip": {"name": "Wooden Grip", "slots": 1, "desc": "Gives your spirit one seat."},
	"wrapped_grip": {"name": "Wrapped Grip", "slots": 2, "desc": "Gives your spirit two seats."},
	"long_grip": {"name": "Long Grip", "slots": 3, "desc": "Gives your spirit three seats."},
	"ringed_grip": {"name": "Ringed Grip", "slots": 2, "built_in": "wider",
		"desc": "Two seats, and the thread wound into it makes every rune a bit bigger."},
	"gilded_grip": {"name": "Gilded Grip", "slots": 2, "ruby_slot": 1,
		"desc": "Two seats. Its ruby seat doubles what is in it: a rune fires twice, a thread counts as two."},
	# Made at the anvil (the 9 December plan, version 121): the sword's one crafted grip, in each metal (a better metal a
	# little quicker: FIT_SPEED).
	"tin_grip": {"name": "Tin Rope-Wrapped Grip", "slots": 1, "metal": "tin", "made": "grip"},
	"copper_grip": {"name": "Copper Rope-Wrapped Grip", "slots": 1, "metal": "copper", "made": "grip"},
	"bronze_grip": {"name": "Bronze Rope-Wrapped Grip", "slots": 1, "metal": "bronze", "made": "grip"},
	"iron_grip": {"name": "Iron Rope-Wrapped Grip", "slots": 1, "metal": "iron", "made": "grip"},
	"steel_grip": {"name": "Steel Rope-Wrapped Grip", "slots": 1, "metal": "steel", "made": "grip"},
}
const GRIP_ORDER := ["wooden_grip", "wrapped_grip", "long_grip", "ringed_grip", "gilded_grip"]

## Pommels (Game Plan, decided 7 November in the prototype): no slots, stats only.
## These are fixed test rolls; real pommels will roll stats in the rarity tiers.
static var POMMELS := {
	"plain_pommel": {"name": "Plain Pommel", "desc": "No bonus.", "color": Color("#94a8b8")},
	"keen_pommel": {"name": "Keen Pommel", "crit": 0.08, "damage": -0.02, "desc": "+8% crit chance, 2% less damage.", "color": Color("#78c0cc")},
	"heavy_pommel": {"name": "Heavy Pommel", "crit_damage": 0.4, "speed": -0.02, "desc": "+40% crit damage, 2% slower swings.", "color": Color("#cf8a48")},
	"light_pommel": {"name": "Light Pommel", "speed": 0.1, "damage": -0.05, "desc": "+10% swing speed, 5% less damage.", "color": Color("#e8e4bc")},
	# Made at the anvil: the sword's one crafted pommel, in each metal (a better metal a little more crit: FIT_CRIT).
	"tin_knob": {"name": "Tin Knob", "metal": "tin", "made": "butt", "color": Color("#c4ccc8")},
	"copper_knob": {"name": "Copper Knob", "metal": "copper", "made": "butt", "color": Color("#c88a5a")},
	"bronze_knob": {"name": "Bronze Knob", "metal": "bronze", "made": "butt", "color": Color("#b08a4a")},
	"iron_knob": {"name": "Iron Knob", "metal": "iron", "made": "butt", "color": Color("#87837a")},
	"steel_knob": {"name": "Steel Knob", "metal": "steel", "made": "butt", "color": Color("#93a7b9")},
}
const POMMEL_ORDER := ["plain_pommel", "keen_pommel", "heavy_pommel", "light_pommel"]

## Runes do something on their own; bands change the next rune above them.
## (A rune's "color" is what its label and its small flashes are written in. Each
## is out of the game's own ramps (ember, bronze, steel, stone, bone, verdigris):
## no rune has a loud colour of its own since 21 November, when Darren found the
## abilities "all like neon".)
## Rule-benders bend the reading rule itself. Only one per sword.
##
## Runes are passive or active (Darren, 10 November). A passive rune fires by
## itself on a moment of the chain (its "trigger"). An active rune (trigger
## "active") waits for its ability button:
##   use       "press": one press uses it, and it needs its whole recharge again
##             "hold":  it keeps going, turn after turn, while the button is down
##   recharge  seconds from used up to ready
##   turns     hold only: how many turns a full meter holds
##   turn      hold only: how long one turn takes, in seconds
static var FITTINGS := {
	"shockwave": {"kind": "rune", "weapon": "sword", "name": "Shockwave", "trigger": "finisher", "color": Color("#ffc850"),
		"desc": "Your finisher sends a wave forward."},
	# Hook left the sword for the hammer (Darren, 11 November afternoon) as an area
	# pull. Since 19 November it is single target: one chain drags one enemy to
	# you, and a boss is too heavy, so the chain pulls you towards it instead.
	"hook": {"kind": "rune", "weapon": "hammer", "name": "Hook", "trigger": "active", "use": "press", "recharge": 8.0, "color": Color("#ff9c32"),
		"desc": "Press its button: a chain drags the enemy you aim at to you. A boss drags you to it."},
	# Shards replaced Cleave (Darren, 6 November). Since 19 November they burst out
	# of the back of the enemy hit, in a cone, and fly straight.
	"shards": {"kind": "rune", "weapon": "sword", "name": "Shards", "trigger": "hit", "color": Color("#d0dcd8"),
		"desc": "Every hit sends shards out of the enemy's back, into whoever stands behind it."},
	# Weak Point (Darren, 11 November): the sword's single-target passive. The finisher
	# marks the enemy it hit; the next sword hit on the mark is a big crit. Small
	# enemies glow all over. Big ones get a spot on one side that you have to reach.
	"weak_point": {"kind": "rune", "weapon": "sword", "name": "Weak Point", "trigger": "finisher", "color": Color("#ffec98"),
		"desc": "Your finisher marks an enemy, and your next hit on the mark is a big crit."},
	"whirlwind": {"kind": "rune", "weapon": "sword", "name": "Whirlwind", "trigger": "active", "use": "hold", "recharge": 7.0, "turns": 6, "turn": 0.28, "color": Color("#d0dcd8"),
		"desc": "Hold its button to spin and cut everything around you."},
	# Leap is active since 11 November (it was "attack straight after a dodge").
	"leap": {"kind": "rune", "weapon": "sword", "name": "Leap", "trigger": "active", "use": "press", "recharge": 5.0, "color": Color("#f0c070"),
		"desc": "Press its button to leap at the nearest enemy and strike it."},
	# Ghostwield (Darren, 11 November afternoon): the sword's third active rune. A
	# see-through copy of your sword appears in your other hand and copies every
	# swing a moment later from the other side, at a third of its strength, for
	# `time` seconds. Its hits set your passive runes off again as ghosted effects.
	# (15 seconds at half strength until 21 November: "last too long and is quite strong".)
	"ghostwield": {"kind": "rune", "weapon": "sword", "name": "Ghostwield", "trigger": "active", "use": "press", "recharge": 45.0, "time": 8.0, "color": Color("#c8f0c4"),
		"desc": "Press its button: a ghost of your sword copies every swing for a while, at a third of its strength."},
	# The bow's own runes (14 November). Steady Aim, Volley, Snipe and Arrow Rain are
	# Darren's (11 November); Pierce and Ricochet were only names, so what they do
	# is a first design. Pierce and Steady Aim don't "fire": Pierce changes the
	# arrow as it leaves the bow, and Steady Aim (trigger "still") builds while you
	# stand and shoot. See player.gd, "The bow's runes".
	"pierce": {"kind": "rune", "weapon": "bow", "name": "Pierce", "trigger": "finisher", "color": Color("#ffec98"),
		"desc": "Your finisher's arrow goes on through the enemy it hits."},
	"ricochet": {"kind": "rune", "weapon": "bow", "name": "Ricochet", "trigger": "hit", "color": Color("#94a8b8"),
		"desc": "An arrow that hits jumps on to the nearest other enemy, for half its damage."},
	"steady_aim": {"kind": "rune", "weapon": "bow", "name": "Steady Aim", "trigger": "still", "color": Color("#c2c8a0"),
		"desc": "Stand still while you shoot and you shoot faster and faster. Moving resets it."},
	"volley": {"kind": "rune", "weapon": "bow", "name": "Volley", "trigger": "active", "use": "press", "recharge": 4.0, "color": Color("#ff9c32"),
		"desc": "Press its button to loose three arrows in a spread. Up close all three hit."},
	# "charge": hold the button to draw, let go to shoot.
	"snipe": {"kind": "rune", "weapon": "bow", "name": "Snipe", "trigger": "active", "use": "charge", "recharge": 6.0, "color": Color("#d0dcd8"),
		"desc": "Hold its button and let go as the ring closes: a heavy shot that does more the farther it flies."},
	"arrow_rain": {"kind": "rune", "weapon": "bow", "name": "Arrow Rain", "trigger": "active", "use": "press", "recharge": 10.0, "time": 3.0, "color": Color("#dcd6b0"),
		"desc": "Press its button to mark the ground where you aim. Arrows pour down on it."},
	# The hammer's own runes (15 November). The Game Bible names them with a line
	# each, and gives Aftershock its bands' rules (Darren, 11 November afternoon);
	# the numbers and the other bands' rules are a first design. Momentum and
	# Stagger don't "fire": Momentum builds on you and Stagger on the enemy, hit by
	# hit. See player.gd, "The hammer's runes". (Colours: the art thread's.)
	"momentum": {"kind": "rune", "weapon": "hammer", "name": "Momentum", "trigger": "hit", "color": Color("#ffc850"),
		"desc": "Each hit you land makes the next one stronger, in five steps. Stop hitting and it drains away."},
	"stagger": {"kind": "rune", "weapon": "hammer", "name": "Stagger", "trigger": "hit", "color": Color("#e0e2d0"),
		"desc": "Your hits fill a meter on the enemy. When it is full the enemy is stunned."},
	"aftershock": {"kind": "rune", "weapon": "hammer", "name": "Aftershock", "trigger": "finisher", "color": Color("#f06a2a"),
		"desc": "After your finisher the ground rumbles a moment later and hurts whatever is still near."},
	"quake": {"kind": "rune", "weapon": "hammer", "name": "Quake", "trigger": "active", "use": "press", "recharge": 5.0, "color": Color("#cf8a48"),
		"desc": "Press its button: a crack runs along the ground the way you aim and hits every enemy on it."},
	"bulwark": {"kind": "rune", "weapon": "hammer", "name": "Spectral Bulwark", "trigger": "active", "use": "press", "recharge": 10.0, "time": 3.0, "color": Color("#f0c070"),
		"desc": "Press its button: spectral shields block hits. Broken by enemies, they burst and stun them."},
	# The staff's own runes (15 November). Overflow, Nova, Lance and Spectre are
	# Darren's (11 November afternoon), and so are Overflow's and Spectre's bands;
	# Orbit and Chain were only names, so what they do is a first design, and so
	# are all the numbers and the bands of Orbit, Chain, Nova and Lance.
	# Overflow doesn't "fire": it changes the bolts you cast on full mana. See
	# player.gd, "The staff's runes". (Colours and words: the art thread's.)
	"orbit": {"kind": "rune", "weapon": "staff", "name": "Orbit", "trigger": "finisher", "color": Color("#ffc850"),
		"desc": "Your finisher leaves an orb circling you. It strikes the first enemy that comes near."},
	"chain": {"kind": "rune", "weapon": "staff", "name": "Chain", "trigger": "finisher", "color": Color("#f6faf0"),
		"desc": "Your finisher's bolt forks into lightning that jumps from enemy to enemy."},
	"overflow": {"kind": "rune", "weapon": "staff", "name": "Overflow", "trigger": "hit", "color": Color("#ffec98"),
		"desc": "On full mana your next bolt is bigger and hits harder."},
	"nova": {"kind": "rune", "weapon": "staff", "name": "Nova", "trigger": "active", "use": "press", "recharge": 6.0, "color": Color("#ffec98"),
		"desc": "Press its button: a ring bursts out from you and shoves the crowd back."},
	"lance": {"kind": "rune", "weapon": "staff", "name": "Lance", "trigger": "active", "use": "hold", "recharge": 8.0, "turns": 12, "turn": 0.25, "mana": true, "color": Color("#fff0b4"),
		"desc": "Hold its button: a beam into the first enemy on your aim that builds for as long as your mana lasts."},
	"spectre": {"kind": "rune", "weapon": "staff", "name": "Spectre", "trigger": "active", "use": "press", "recharge": 30.0, "time": 6.0, "color": Color("#c8f0c4"),
		"desc": "Press its button: a ghost of you, or of the teammate you aim at, copies basic attacks."},
	"twice": {"kind": "band", "name": "Twice", "color": Color("#86d4a4"),
		"desc": "The next rune happens twice."},
	"wider": {"kind": "band", "name": "Wider", "color": Color("#86d4a4"),
		"desc": "The next rune is bigger."},
	# Split (version 110; the Bible's lines of 19 November, Quake's of 1 December): the rune's effect, never the swing
	# itself, splits into three weaker copies that fan out, each rune its own way (see _thread_text and player.gd).
	"split": {"kind": "band", "name": "Split", "color": Color("#86d4a4"),
		"desc": "The next rune's effect splits into three weaker copies that fan out."},
	# On an active rune it is a different rule (Darren, 11 November afternoon): the
	# rune stays on its button, and every swing you land brings it back sooner.
	"every_hit": {"kind": "band", "name": "Every Hit", "color": Color("#86d4a4"),
		"desc": "A passive rune next fires on every hit, at half strength. An active one recharges as you land hits."},
	"saved_up": {"kind": "band", "name": "Saved Up", "color": Color("#86d4a4"),
		"desc": "The next rune is three times as strong, but comes a third as often."},
	"on_dodge": {"kind": "band", "name": "On Dodge", "color": Color("#86d4a4"),
		"desc": "The next rune also happens when you dodge."},
	# Mirror is parked (Darren, 6 November): it overlapped Twice too much. The rules stay, but it's kept out of the forge.
	"mirror": {"kind": "bender", "name": "Mirror", "color": Color("#a878d0"), "parked": true,
		"desc": "Rare. Copies what is in the seat before it. One rule-bender per weapon."},
	"relay": {"kind": "bender", "name": "Relay", "color": Color("#a878d0"),
		"desc": "Rare. Put it after a rune: that rune's threads change the next rune too."},
}
## Passive runes first, then active ones (the forge tray shows them as two groups).
## Whether this fitting can go on that weapon ("sword", "bow", "hammer", "staff").
## Every weapon has its own runes (Game Bible: three passive and three active
## each); bands and rule-benders fit them all.
static func fits(id: String, kind: String) -> bool:
	if not FITTINGS.has(id):
		return false
	var w: String = FITTINGS[id].get("weapon", "")
	return w == "" or w == kind


const FITTING_ORDER := ["shockwave", "shards", "weak_point", "pierce", "ricochet", "steady_aim", "momentum", "stagger", "aftershock",
	"orbit", "chain", "overflow",
	"whirlwind", "leap", "ghostwield", "volley", "snipe", "arrow_rain", "quake", "bulwark", "hook", "nova", "lance", "spectre",
	"twice", "wider", "split", "every_hit", "saved_up", "on_dodge", "mirror", "relay"]
static var EVERY_HIT_POWER := 0.5
## Every Hit on an active rune: seconds off its recharge for each swing that lands.
static var EVERY_HIT_REFUND := 0.5
const SAVED_UP_EVERY := 3
const SAVED_UP_POWER := 3.0
## Ghostwield: what a ghost swing does, as a share of the swing it copies. Saved Up
## brings it to a full copy (and makes the recharge three times as long).
static var GHOST_POWER := 0.35


## How strong the ghost's copies are for a Ghostwield rune of this power.
static func ghost_power(power: float) -> float:
	return minf(GHOST_POWER * power, 1.0)


## How long the ghost sword stays. Wider is the band for it: one Wider is a third
## longer (about 11 seconds for 8).
static func ghost_time(size: float) -> float:
	return float(FITTINGS["ghostwield"]["time"]) * (1.0 + (size - 1.0) / 1.8)

## The bow's runes, in numbers. Damage is a share of one arrow from the same bow.
static var PIERCE_MAX := 6            # the most enemies one arrow goes on through
const PIERCE_WIDTH := 14.0       # Wider: how much thicker the arrow's path is, at twice the size
static var RICOCHET_DAMAGE := 0.5     # a jump, as a share of the arrow that hit
static var RICOCHET_RANGE := 150.0    # how far away the next enemy can be
static var STEADY_RATE := 0.1         # attack speed gained each second you stand and shoot
static var STEADY_CAP := 0.25          # the most it gives (Wider: 0.8) (point 39, 30 Dec 2026: measured by tools/rune_measure.gd; was 0.5)
static var STEADY_HIT := 0.05         # Every Hit: what each arrow that lands adds
const VOLLEY_SPREAD := 0.2       # radians between one arrow of the fan and the next
static var VOLLEY_DAMAGE := 0.6       # each arrow (point 39, 30 Dec 2026: measured by tools/rune_measure.gd; was 1.0)
static var SNIPE_CHARGE := 0.7        # seconds of holding until the ring closes
const SNIPE_SWEET := 0.25        # how long after that the shot is a perfect one
const SNIPE_HOLD := 2.5          # held this long, it goes by itself
static var SNIPE_NEAR := 1.5          # its damage at no distance, in arrows... (point 39, 30 Dec 2026: measured by tools/rune_measure.gd; was 2.0)
static var SNIPE_FAR := 3.5           # ...and after SNIPE_DISTANCE or more (point 39, 30 Dec 2026: measured by tools/rune_measure.gd; was 6.0)
static var SNIPE_DISTANCE := 480.0
const SNIPE_RANGE := 1.5         # how much further than an arrow it flies
static var SNIPE_PERFECT := 1.5       # let go in the sweet spot
static var SNIPE_EARLY := 0.5         # let go before the ring closed
static var SNIPE_SHIELD := 0.5        # a Snipe goes through a Scrap Brute's shield and does this share (Darren, 28 November:
                                      # "hit through the brutes shield for half damage"); a plain arrow is still blocked
const SNIPE_MOVE := 0.5          # walking speed while drawing it
static var RAIN_DAMAGE := 0.2        # each time the rain hits an enemy standing in it (point 39, 30 Dec 2026: measured by tools/rune_measure.gd; was 0.35)
static var RAIN_TICK := 0.3           # how often that is
const RAIN_RADIUS := Vector2(112, 80)   # the marked ground (an oval: the floor is seen from above)
static var RAIN_REACH := 420.0        # how far away you can mark
const RAIN_PIN := 0.4            # Saved Up: each hit holds an enemy this long
static var DODGE_SHARE := 0.5         # On Dodge on Volley and Snipe: the dodge's shot, as a share of the button's
const RAIN_DODGE_TIME := 1.0     # On Dodge on Arrow Rain: the small shower's length...
const RAIN_DODGE_SIZE := 0.6     # ...and size


## How many enemies a Pierce rune's arrow goes on through. Saved Up is three
## times as many (its strength is the number).
static func pierce_count(e: Dictionary) -> int:
	return mini(int(e["count"]) * (3 if float(e.get("power", 1.0)) >= 3.0 else 1), PIERCE_MAX)


## How fast Steady Aim builds, as attack speed a second. Twice doubles it; Saved
## Up builds a third as fast (and then every third arrow hits three times as hard).
static func steady_rate(e: Dictionary) -> float:
	return STEADY_RATE * float(e["count"]) / float(maxi(int(e.get("every", 1)), 1))


## The most Steady Aim gives. Wider raises it (one Wider: +80%).
static func steady_cap(e: Dictionary) -> float:
	return STEADY_CAP * float(e["size"])


## How many arrows a Volley looses: three, and two more for each step of Wider.
static func volley_arrows(size: float) -> int:
	return 7 if size >= 1.8 else (5 if size >= 1.25 else 3)


## How much bigger Arrow Rain's ground is across for this size (Wider).
static func rain_scale(size: float) -> float:
	return 1.0 + (size - 1.0) * 0.6


## The hammer's runes, in numbers. Damage is a share of one swing of the same hammer.
static var MOMENTUM_STEPS := 5        # the ring's steps
static var MOMENTUM_STEP := 0.08      # what each step adds to your swings
static var MOMENTUM_STEP_MAX := 0.2   # the most one step can be worth, whatever the bands: Momentum at its most doubles a swing
static var MOMENTUM_HOLD := 2.0       # seconds without landing a hit before it starts to drain...
static var MOMENTUM_DRAIN := 0.5      # ...and then a step goes this often
static var STAGGER_STUN := 1.5        # how long a full meter stuns
static var STAGGER_DAMAGE := 1.0      # the blow as it breaks, in swings
const STAGGER_REACH := 50.0      # Wider: the break also stuns enemies this near, times the size
static var AFTERSHOCK_DELAY := 0.6    # the ground trembles this long, then rumbles
static var AFTERSHOCK_DAMAGE := 0.7
static var AFTERSHOCK_RADIUS := 60.0  # (the rumble's ring is drawn about this big)
static var AFTERSHOCK_STUN := 0.25
const AFTERSHOCK_SMALL := 0.7    # Every Hit: the small rumble's size
const AFTERSHOCK_HUGE := 1.5     # Saved Up: the huge one's
const AFTERSHOCK_GAP := 0.35     # Twice: the second rumble comes this long after the first
# Quake is a crack along your aim since 21 November (Darren's pick: it was an
# eruption under one enemy, "too similar to aftershock").
static var QUAKE_RANGE := 240.0       # how long the crack is, from you (Wider: longer)
static var QUAKE_DAMAGE := 1.5
static var QUAKE_WIDTH := 16.0        # an enemy whose edge is this near the crack's line is caught (Wider: wider)
static var QUAKE_STUN := 0.6
static var QUAKE_GAP := 0.5       # Twice: the echo comes this long after, from where the first crack began (0.3 until version 107)
static var QUAKE_HUGE := 1.5      # Saved Up: the huge crack, against the usual (longer and wider; version 107)
static var QUAKE_HUGE_STUN := 2.0 # Saved Up: and it stuns this many times as long
static var QUAKE_DODGE_SIZE := 0.6  # On Dodge: the small crack from where the dodge began, against the usual
static var QUAKE_SPEED := 300.0       # how fast the crack runs out from you along the ground (Darren, 28 November: "less
                                      # instant ... travel out from the character"), so a plain one takes 0.8 s. It was
                                      # 600 until version 93 (Darren, 1 December: "quake has to travel slower")
static var BULWARK_STUN := 1.5        # when enemies break the shield, its burst stuns for this long (Twice: twice as long)
static var BULWARK_HITS := 3          # hits a shield of the usual length takes: the last one breaks it
static var BULWARK_BURST := 90.0      # the burst reaches enemies whose edge is this near you
static var BULWARK_LOOK := 1.0        # how strong its spectral shields look (their see-through times this; version 77)
static var HOOK_SAVED_STUN := 2.0     # Saved Up on Hook: the enemy it drags in arrives stunned, for this much longer
## Split (version 110). The Bible says how each rune splits (three of everything) and, for Quake, "about 60%" a fork;
## the other numbers are Claude's, Quake's 60% for every copy.
const SPLIT_WAYS := 3
static var SPLIT_POWER := 0.6         # each of the three copies, against the whole effect
static var SPLIT_SIZE := 0.7          # a smaller copy (a wave, a shower, a burst, a rumble, a beam's width), against the whole
static var SPLIT_SPREAD := 25.0       # degrees between two copies that fan out (a Leap's landing goes three ways round, Shards' 60 apart)
static var SPLIT_SPOT := 0.7          # copies set round a spot sit this share of the whole effect's reach from it
static var SPLIT_MOMENTUM := 0.33     # Momentum at its most: the two nearby enemies take this share of the swing (the Bible: a third)
static var SPLIT_NEARBY := 120.0      # ... "nearby": within this of the enemy the swing hit
static var SPLIT_STUN := 0.5          # Stagger: the three nearest share the stun at this much of it ("each shorter")
static var SPLIT_STAGGER_REACH := 160.0  # ... and are within this of the enemy that broke
static var SPLIT_GAP := 0.12          # Snipe: its three shots come this far apart
static var SPLIT_SPEED := 1.3         # ... and fly this much faster
static var SPLIT_SHIELD_ARC := 80.0   # Bulwark: each of the three small shields blocks hits from this wide a side, in degrees
static var SPLIT_SHIELD_TURN := 2.0   # ... and they go round you once in this many seconds
static var SPECTRE_SPLIT := 0.67      # Spectre: each of the three ghosts copies at this much of a usual ghost (a third of the attack)
static var SPLIT_DRIFT := 160.0       # Whirlwind: the three small whirlwinds drift out this fast (px a second) ...
static var SPLIT_DRIFT_TIME := 0.7    # ... for this long
static var SPLIT_REACH := 170.0       # Volley and Orbit: how far a split piece flies on from what it hit (px)
const BULWARK_DODGE := 1.0       # On Dodge: how long a dodge puts it up for


## What each of Momentum's five steps adds to a swing. Wider makes the steps
## bigger; Saved Up makes them much bigger (and a step comes a third as often).
## A step is never worth more than +20%, so Momentum at its most doubles a swing.
static func momentum_step(e: Dictionary) -> float:
	return minf(MOMENTUM_STEP * float(e["size"]) * maxf(float(e.get("power", 1.0)), 1.0), MOMENTUM_STEP_MAX)


## How long a Bulwark lasts. Wider is the band for it, as for the ghost sword (one
## Wider is a third longer: 4 seconds for 3). Saved Up: three times as long.
static func bulwark_time(size: float, power: float, seconds := -1.0) -> float:
	var base := float(FITTINGS["bulwark"]["time"]) if seconds < 0.0 else seconds
	return base * (1.0 + (size - 1.0) / 1.8) * (SAVED_UP_POWER if power >= SAVED_UP_POWER else 1.0)


## How many hits a Bulwark put up for `seconds` takes before it breaks: as many
## as the usual one for as long as the usual one, so a longer shield (Wider,
## Saved Up) takes more and a dodge's short one takes one.
static func bulwark_hits(seconds: float) -> int:
	return maxi(roundi(float(BULWARK_HITS) * seconds / maxf(float(FITTINGS["bulwark"]["time"]), 0.1)), 1)


## The staff's runes, in numbers. Damage is a share of one bolt from the same staff.
const ORBIT_RADIUS := 36.0       # how far from you an orb circles
const ORBIT_FLAT := 0.6          # the circle is an oval on the floor
const ORBIT_PERIOD := 1.2        # seconds for one turn
static var ORBIT_REACH := 62.0        # an enemy whose edge comes this near you is struck (Wider: further)
static var ORBIT_TIME := 8.0          # how long an orb waits for someone
static var ORBIT_MAX := 3             # orbs at once: a new one takes the oldest one's place
static var ORBIT_DAMAGE := 0.5        # its strike (point 39, 30 Dec 2026: measured by tools/rune_measure.gd; was 1.0)
const ORBIT_GAP := 0.25          # two orbs don't strike closer together than this
const ORBIT_KNOCK := 240.0
const ORBIT_STUN := 0.25
static var CHAIN_JUMPS := 3           # how many enemies the lightning goes on to (Twice: six)
static var CHAIN_RANGE := 150.0       # how far one jump reaches (Wider: further)
static var CHAIN_DAMAGE := 0.5        # each jump
static var OVERFLOW_DAMAGE := 0.4     # how much harder a bolt cast on full mana hits (point 39, 30 Dec 2026: measured by tools/rune_measure.gd; was 0.3)
static var OVERFLOW_SIZE := 0.25      # and how much bigger it is
# Its bands are Darren's (11 November, "Overflow bands" in the Game Bible); the numbers are a first pass.
const OVERFLOW_ECHO := 0.12      # Twice: every other Overflow bolt is cast again this long after
const OVERFLOW_SPLASH := 36.0    # Wider: an Overflow bolt bursts this wide where it lands, so it hits more enemies
static var OVERFLOW_REFUND := 3.0     # Every Hit: mana back for each bolt that lands (so the bar is full again, and the next Overflow bolt ready, sooner)
static var OVERFLOW_CHARGE := 3.0     # Saved Up: seconds your mana must stay full...
static var OVERFLOW_BLAST := 3.0      # ...for the next bolt to be a blast this many times as strong...
const OVERFLOW_BLAST_SIZE := 0.9 # ...and this much bigger, bursting OVERFLOW_BLAST_SPLASH wide
const OVERFLOW_BLAST_SPLASH := 64.0
static var OVERFLOW_DODGE_MANA := 10.0   # On Dodge: mana back for each dodge
static var NOVA_RADIUS := 110.0       # how far the ring reaches to the sides...
const NOVA_FLAT := 0.62          # ...and up and down, as a share (it is an oval on the floor)
static var NOVA_DAMAGE := 1.2
static var NOVA_KNOCK := 430.0
static var NOVA_STUN := 0.3
const NOVA_GAP := 0.3            # Twice: the second ring comes this long after
static var LANCE_DAMAGE := 0.95       # one pulse of the beam at its first strength (point 39, 30 Dec 2026: measured by tools/rune_measure.gd; was 0.75)
const LANCE_STAGES := 3          # strengths: one, two and three times LANCE_DAMAGE a pulse; a third of a full hold at each
const LANCE_WIDTH := 10.0        # how close the beam's line must pass to an enemy's edge (Wider: a thicker beam)
static var LANCE_MOVE := 0.5          # walking speed while the beam is held
const LANCE_DODGE := 0.5         # On Dodge: one pulse at full strength, at this share
static var SPECTRE_POWER := 0.7       # what the ghost's copy does, as a share of the attack it copies (point 39, 30 Dec 2026: measured by tools/rune_measure.gd; was 0.5)
const SPECTRE_DELAY := 0.15      # a copy comes this long after the attack
const SPECTRE_GAP := 0.1         # Twice: the second copy comes this long after the first
const SPECTRE_AIM := 320.0       # how far away a teammate can be to be given the ghost...
const SPECTRE_CONE := 0.35       # ...and how far off your aim, in radians
# Its bands are Darren's too ("Spectre bands" in the Game Bible).
const SPECTRE_BURST := 1.0       # On Dodge: the ghost dodges with its player and bursts where it stood, for this many bolts of the caster's staff...
const SPECTRE_BURST_RADIUS := 56.0   # ...to everything this near


## How strong a Spectre's copies are. Saved Up brings them to full copies (and
## makes the recharge three times as long), as for the ghost sword.
static func spectre_power(power: float) -> float:
	return minf(SPECTRE_POWER * power, 1.0)


## How long a Spectre stays. Wider is the band for it (one Wider: about 9 seconds
## for 6, Darren's number).
static func spectre_time(size: float) -> float:
	return float(FITTINGS["spectre"]["time"]) * (1.0 + (size - 1.0) / 1.2)


## The beam's strength (1 to LANCE_STAGES) on its nth pulse of one hold. `turns`
## is how many pulses a full bar of mana pays for (twelve; Twice: twenty-five):
## it grows a step for each third of that, so it builds until the mana is gone.
static func lance_stage(pulse: int, turns: int) -> int:
	@warning_ignore("integer_division")
	return clampi(1 + (maxi(pulse, 1) - 1) * LANCE_STAGES / maxi(turns, 1), 1, LANCE_STAGES)


## How long a Lance can be held on a full bar of mana, in seconds (Twice: each
## pulse costs half as much, so twice as long).
static func lance_time(count: int) -> float:
	var pulse := float(RUNE_MANA.get("lance", 0.0)) / float(maxi(count, 1))
	return floorf(MANA / maxf(pulse, 0.01)) * float(FITTINGS["lance"]["turn"])


## Active runes take the ability buttons in the order they sit on the sword, grip
## to tip. Two of the same rune share a button. Up to three active runes work on
## one sword (Darren, 11 November; it was two). What the buttons are called and
## which prompt pictures show them (art/cave/ui/prompt_<name>.png). The third
## button's keys (R, B) are a first guess, to settle in testing.
const ACTIVE_BUTTONS := 3
const ABILITY_KEYS := {"kbm": ["right mouse", "Q", "R"], "pad": ["RB", "LB", "B"]}
const ABILITY_PROMPTS := {"kbm": ["mouse_right", "q", "r"], "pad": ["pad_rb", "pad_lb", "pad_b"]}


## The colours of a rune's name and of a thread's word wherever a weapon's fittings are written out (version 92:
## the forge's summary and the inventory's Character page). Darren, 1 December 2026: "colour the text "whirlwind"
## etc in the same colour as the runes same with twice etc". The rune icons' own face colours (active purple, passive
## teal) and the thread rings' mid bronze.
const RUNE_INK := {"active": Color("#a886c8"), "passive": Color("#6ab0a4")}
const THREAD_INK := Color("#cf8a48")
## What each thread is called after a rune's name ("Whirlwind twice"). (The Gilded Grip's ruby seat said "once more"
## there until version 96; it has a line of its own now: ruby_words.)
const SUMMARY_WORDS := {"twice": "twice", "wider": "wider", "split": "split", "every_hit": "every hit", "saved_up": "saved up", "on_dodge": "on dodge"}
## THE RUBY SEAT (version 96). Darren, 1 December 2026, after playing version 92: "when a slot in a weapon has a
## specail slot like ruby, make it glow and clear which slot does that". The forge draws the seat with the grip's own
## ruby on it and a soft glow round it, and wherever a weapon's fittings are written out (the forge's summary, the
## inventory's Character page) the seat has a line of its own after the runes, with the ruby in front of it: what is
## in the seat and what the ruby does to it. Claude's: the words, and their colour (a light tint of the ruby's red, so
## that they read on the dark plates and are not the red X's red).
const RUBY_INK := Color("#db7f7a")
const RUBY_REST := Color("#e8e4bc")     # the rest of its line: the plates' own ink
const RUBY_NAME := "Ruby:"


## The colour of a fitted line's name (a rune's, or the ruby seat's) and of the words after it.
static func name_ink(kind: String) -> Color:
	return RUNE_INK.get(kind, RUBY_INK)


static func rest_ink(kind: String) -> Color:
	return RUBY_REST if kind == "ruby" else THREAD_INK


## What the weapon does, a piece for every working rune in ring order:
## [{mark ("active" or "passive"), words ([its name, then a word for each thread on it])}].
## Two of a thread are said once ("twice x2"), as in "what it does".
static func summary(stats: Dictionary, with_threads := true) -> Array:
	var out: Array = []
	for e in stats.get("effects", []):
		var words: Array = [str(FITTINGS[e["id"]]["name"])]
		if with_threads:
			for th in thread_lines(e):
				if str(th["band"]) == "ruby":
					continue      # (the ruby seat's own line says it)
				var word := str(SUMMARY_WORDS.get(str(th["band"]), str(th["name"]).to_lower()))
				if str(th["name"]).contains(" x"):
					word += " x" + str(th["name"]).get_slice(" x", 1)
				words.append(word)
		out.append({"mark": "active" if e["trigger"] == "active" else "passive", "words": words})
	var ruby := ruby_words(stats)
	if not ruby.is_empty():
		out.append({"mark": "ruby", "words": ruby})
	return out


## The ruby seat's line (version 96): [RUBY_NAME, what is in it and what the ruby does to it], or [] for a weapon
## without one. Short, so that it fits a row of the forge's plate (it may break over two rows, as a rune's line may, but
## the sword's longest, Weak Point, fits too). Claude's words.
static func ruby_words(stats: Dictionary) -> Array:
	var seat := int(stats.get("ruby_slot", -1))
	var line: Array = stats.get("line", [])
	if seat < 0 or seat >= line.size():
		return []
	var id := str(line[seat])
	if id == "" or not FITTINGS.has(id):
		return [RUBY_NAME, "doubles what is set in it"]
	var info: Dictionary = (stats.get("slot_info", {}) as Dictionary).get(seat, {})
	var effects: Array = stats.get("effects", [])
	var name := str(FITTINGS[id]["name"])
	if str(FITTINGS[id]["kind"]) == "bender" and id != "mirror":
		return [RUBY_NAME, "%s is not doubled" % name]
	if info.has("rune") and int(info["rune"]) < effects.size():
		return [RUBY_NAME, "%s once more" % str(FITTINGS[str(effects[int(info["rune"])]["id"])]["name"])]
	if info.has("band"):
		return [RUBY_NAME, "%s counts as two" % name]
	return [RUBY_NAME, "%s does nothing yet" % name]


## The words of a line of the summary as they are written out, each a piece the line may break after: a rune's name
## and its threads' words with a comma after each thread but the last ("Whirlwind twice, wider"), or the ruby seat's
## name and then its words one by one.
static func said_words(entry: Dictionary) -> Array:
	var words: Array = entry["words"]
	var said: Array = []
	if str(entry["mark"]) == "ruby":
		said.append(str(words[0]))
		for w in str(" ".join(words.slice(1))).split(" ", false):
			said.append(w)
		return said
	for k in words.size():
		said.append(str(words[k]) + ("," if k > 0 and k < words.size() - 1 else ""))
	return said


## The test swords from the 3 November notes, bottom to top. (Leap stands where
## Hook did until 11 November, when Hook left the sword for the hammer.)
const TEST_SWORDS := {
	"A": {"blade": "iron_broadsword", "grip": "wrapped_grip", "line": ["twice", "shockwave", "wider", "leap"]},
	"B": {"blade": "iron_broadsword", "grip": "wrapped_grip", "line": ["shockwave", "twice", "wider", "leap"]},
	# 10 November: two active runes and a passive one. Whirlwind sits lowest, so it
	# gets the first ability button (right mouse or RB), which is the easy one to hold.
	"C": {"blade": "iron_broadsword", "grip": "wrapped_grip", "line": ["whirlwind", "leap", "twice", "shockwave"]},
	# 11 November: the sword's three active runes, one on each button, and a passive.
	"D": {"blade": "iron_broadsword", "grip": "wrapped_grip", "line": ["whirlwind", "leap", "ghostwield", "weak_point"]},
}

var blade := "wooden_blade"   # the sword everyone starts with: no slots on the blade, one on the grip
var grip := "wooden_grip"
var pommel := "plain_pommel"
## Slot contents bottom to top: grip slots first, then blade slots, then the spirit's trophy seats. "" is empty.
var line: Array = [""]
## Seats the spirit has that no part gives, on every weapon (version 55: the Bible's "a seat for everyone who took
## part" in Rattlecrown's first kill; Claude's: once a character, so at most TROPHY_MOST). They sit at the top of the
## line, after the head's seats, and a change of parts leaves what is in them alone.
const TROPHY_MOST := 1
var trophy := 0
## Runes and threads a loaded save had in seats its parts no longer give (point 12, version 172: `_unseat`). They are
## still the character's to fit; the forge says once which came out (forge_hall.gd `_tell_unseated`), then empties it.
var unseated: Array = []
## A bow keeps its limbs in `blade` and its string in `pommel` (see "Bows"), and
## has one part more: its arrows ("" on a sword).
var arrows := ""
## The weapons that aren't in the hand, as get_data() values: {"sword": ..} or
## {"bow": ..}. A player has one of each and swaps between them (weapon_of).
var stowed := {}


## "sword" or "bow": the weapon in the hand.
func weapon() -> String:
	return weapon_of(blade)


## Puts the other weapon in the hand; the one that was there waits in `stowed`.
## A weapon that was never held starts as the plain wooden one.
func take(kind: String) -> void:
	if kind == weapon() or not STARTERS.has(kind):
		return
	var next: Array = stowed.get(kind, STARTERS[kind])
	set_data(next)
	changed.emit()


func slot_count() -> int:
	return grip_slots() + head_slots() + trophy


func grip_slots() -> int:
	return int(grip_part(grip)["slots"])


func head_slots() -> int:
	return head_seats(blade, arrows)


## The seats a main part gives with this shot on it (the Geode Crystal: at least two).
static func head_seats(head: String, shot: String) -> int:
	return maxi(int(head_part(head)["slots"]), int(CRYSTALS.get(shot, {}).get("head_seats", 0)) if weapon_of(head) == "staff" else 0)


## Keeps the line the right length after a grip or blade change (`old_head_slots`: what the head gave before; the
## head in place if left out). Grip slots keep their fittings, blade slots keep theirs, the trophy seats keep theirs,
## extras drop off the top of each.
func _refit(old_grip_slots: int, old_head_slots := -1) -> void:
	var oh := old_head_slots if old_head_slots >= 0 else head_slots()
	var g: Array = line.slice(0, old_grip_slots)
	var b: Array = line.slice(old_grip_slots, old_grip_slots + oh)
	var e: Array = line.slice(old_grip_slots + oh)
	g.resize(grip_slots())
	b.resize(head_slots())
	e.resize(trophy)
	line = []
	for x in g + b + e:
		line.append("" if x == null else x)


## The spirit gains a trophy seat (Rattlecrown's first kill). False if it has all it can have.
func add_trophy() -> bool:
	if trophy >= TROPHY_MOST:
		return false
	trophy += 1
	_refit(grip_slots())
	changed.emit()
	return true


## The four setters take a part of the weapon in the hand; a part of another
## weapon is ignored (a blade doesn't go on a bow).
func set_blade(id: String) -> void:
	_k(id)
	if not heads_of(weapon()).has(id):
		return
	var old := grip_slots()
	var old_head := head_slots()
	blade = id
	_refit(old, old_head)
	changed.emit()


func set_grip(id: String) -> void:
	_k(id)
	if not grips_of(weapon()).has(id):
		return
	var old := grip_slots()
	grip = id
	_refit(old)
	changed.emit()


func set_slot(i: int, fitting: String) -> void:
	if i < 0 or i >= line.size():
		return
	line[i] = fitting
	changed.emit()


func set_pommel(id: String) -> void:
	_k(id)
	if not butts_of(weapon()).has(id):
		return
	pommel = id
	changed.emit()


## A bow's arrows or a staff's crystal.
func set_arrows(id: String) -> void:
	if not shots_of(weapon()).has(id):
		return
	var old_head := head_slots()
	arrows = id
	_refit(grip_slots(), old_head)
	changed.emit()


## Takes these runes and threads out of their seats, on the weapon in the hand and on the ones put away (version 126:
## what belongs to another world's forge stays there). Returns the ones that came out, each once. Saved presets are
## seen to when one is switched to (`use_preset` leaves off what is not owned).
func unfit(ids: Array) -> Array:
	var out: Array = []
	var lines: Array = [line]
	for kind in stowed:
		if stowed[kind] is Array and (stowed[kind] as Array).size() > 3 and stowed[kind][3] is Array:
			lines.append(stowed[kind][3])
	for l in lines:
		for k in (l as Array).size():
			if str(l[k]) != "" and l[k] in ids:
				if not (l[k] in out):
					out.append(l[k])
				l[k] = ""
	if not out.is_empty():
		changed.emit()
	return out


## The whole weapon as plain values, to send to the other computer online. A
## sword or a hammer is [head, grip, butt, line]; a bow or a staff has a fifth
## value, its arrows or its crystal.
func get_data() -> Array:
	var out: Array = [blade, grip, pommel, line.duplicate()]
	if ranged(weapon()):
		out.append(arrows)
	return out


## True if `data` is a weapon get_data() could have made (every part exists,
## belongs to the same weapon, and the slots fit), so nothing odd can arrive from
## the other computer.
static func valid_data(data) -> bool:
	if not (data is Array) or data.size() < 4 or not (data[3] is Array):
		return false
	if not (data[0] is String and data[1] is String and data[2] is String):
		return false
	for id in [data[0], data[1], data[2]]:
		_k(id)
	var kind := ""
	for k in WEAPON_ORDER:
		if heads_of(k).has(data[0]):
			kind = k
	if kind == "" or not (grips_of(kind).has(data[1]) and butts_of(kind).has(data[2])):
		return false
	if ranged(kind):
		if data.size() != 5 or not (data[4] is String) or not shots_of(kind).has(data[4]):
			return false
	elif data.size() != 4:
		return false
	var seats := int(grip_part(data[1])["slots"]) + int(head_part(data[0])["slots"])
	var more := head_seats(data[0], data[4] if data.size() > 4 else "") - int(head_part(data[0])["slots"])
	if data[3].size() < seats or data[3].size() > seats + more + TROPHY_MOST:
		return false
	for id in data[3]:
		if not (id is String) or (id != "" and not fits(id, kind)):
			return false
	return true


## Sets the whole weapon at once. Doesn't announce it: emit `changed` yourself.
## If it is the other weapon, the one in the hand is put away first, and its
## loadout presets with it: each weapon has its own three.
func set_data(data: Array) -> void:
	var kind := weapon_of(data[0])
	if kind != weapon():
		stowed[weapon()] = get_data()
		_presets_away[weapon()] = [preset, preset_data, preset_names]
		var mine: Array = _presets_away.get(kind, [0, [null, null, null], ["", "", ""]])
		_presets_away.erase(kind)
		preset = mine[0]
		preset_data = mine[1]
		preset_names = mine[2]
	stowed.erase(kind)
	blade = data[0]
	grip = data[1]
	pommel = data[2]
	line = (data[3] as Array).duplicate()
	arrows = data[4] if data.size() > 4 else ""
	# A weapon put away before the spirit had its trophy seat gets it now; one sent from another computer brings its
	# own (the copy of somebody else's weapon has their seats).
	trophy = clampi(maxi(trophy, line.size() - grip_slots() - head_slots()), 0, TROPHY_MOST)
	_refit(grip_slots())


# --- Loadout presets ----------------------------------------------------------
# Game Bible, 11 November: three saved swords a player (A, B and C), which can be
# given names. The chosen one is always the sword in the hand, so every change to
# the sword is saved to it; the other two wait here as get_data() values. They
# are this player's own notes: nothing about them is sent to the other computer
# online (switching sends the new sword like any other change at the forge).
# A bow has three of its own (14 November): the presets you see are the ones of
# the weapon in your hand, and the other weapon's wait in `_presets_away`.

const PRESET_LETTERS := ["A", "B", "C"]
const PRESET_NAME_MAX := 12

var preset := 0                              # the chosen one
var preset_data: Array = [null, null, null]  # the saved swords (the chosen one's entry isn't used)
var preset_names: Array = ["", "", ""]
var _presets_away := {}                      # weapon -> [preset, preset_data, preset_names] of the one not in the hand


## What preset i holds: a get_data() value, or null if it has never been used.
func preset_sword(i: int):
	return get_data() if i == preset else preset_data[i]


## "Preset B: Bossing", or just "Preset B".
func preset_title(i: int) -> String:
	var n := str(preset_names[i])
	return "Preset %s" % PRESET_LETTERS[i] + ("" if n == "" else ": " + n)


## The parts of a saved sword that aren't in `owned` (null = the player owns everything).
static func parts_missing(data, owned) -> Array:
	var out: Array = []
	if data == null or owned == null:
		return out
	for id in [data[0], data[1], data[2]] + (data[3] as Array) + (data as Array).slice(4):
		if id != "" and not (id in owned) and not (id in out):
			out.append(id)
	return out


## Is this part in any weapon of theirs: the one in the hand, the ones put away, every preset?
func uses(id: String) -> bool:
	return swap_part(id, id)


## One part for another wherever it is (the smith's remaking, reforge.gd). One with a seat more (iron's: GRIP_SEATS_LATE)
## opens it empty, on top of its own; every rune stays in the seat it was in. True if it was anywhere. Doesn't announce it:
## emit `changed` yourself.
func swap_part(from: String, to: String) -> bool:
	var there := [false]
	var put := func(data) -> void:
		if data is Array:
			if from != to and (from == data[0] or from == data[1]):
				data[3] = _reseated(data, to if from == data[0] else str(data[0]), to if from == data[1] else str(data[1]))
			for k in [0, 1, 2, 4]:
				if k < (data as Array).size() and data[k] is String and data[k] == from:
					data[k] = to
					there[0] = true
	for kind in stowed:
		put.call(stowed[kind])
	for data in preset_data:
		put.call(data)
	for kind in _presets_away:
		for data in _presets_away[kind][1]:
			put.call(data)
	if from in [blade, grip, pommel, arrows]:
		there[0] = true
		line = _reseated(get_data(), to if blade == from else blade, to if grip == from else grip) if from != to else line
		blade = to if blade == from else blade
		grip = to if grip == from else grip
		pommel = to if pommel == from else pommel
		arrows = to if arrows == from else arrows
	return there[0]


## A saved weapon's line as it is with this head and this grip instead of its own: what a part gives more is empty, and the
## trophy's seats keep theirs.
static func _reseated(data: Array, head: String, grip_: String) -> Array:
	var shot := str(data[4]) if data.size() > 4 else ""
	var was: Array = data[3]
	var og := int(grip_part(str(data[1]))["slots"])
	var oh := head_seats(str(data[0]), shot)
	var g: Array = was.slice(0, og)
	var b: Array = was.slice(og, og + oh)
	g.resize(int(grip_part(grip_)["slots"]))
	b.resize(head_seats(head, shot))
	return (g + b + was.slice(og + oh)).map(func(x): return "" if x == null else x)


## Switches to preset i: one click at the forge. A preset that has never been used
## starts as a copy of the sword in the hand. Parts of the saved sword the player
## no longer owns are left off (`owned` is the list of part ids, null = everything)
## and returned.
func use_preset(i: int, owned = null) -> Array:
	if i == preset or i < 0 or i >= preset_data.size():
		return []
	preset_data[preset] = get_data()
	var data = preset_data[i]
	preset = i
	if data != null and weapon_of(data[0]) != weapon():
		data = null   # (can't happen: a weapon's presets only ever hold that weapon)
	var missing := parts_missing(data, owned)
	if data != null:
		var saved_grip_slots := int(grip_part(data[1])["slots"])
		if not (data[0] in missing):
			blade = data[0]
		if not (data[1] in missing):
			grip = data[1]
		if not (data[2] in missing):
			pommel = data[2]
		if data.size() > 4 and not (data[4] in missing):
			arrows = data[4]
		line = []
		for id in data[3]:
			line.append("" if id in missing else id)
		_refit(saved_grip_slots, head_seats(data[0], data[4] if data.size() > 4 else ""))
	changed.emit()
	return missing


# --- The character save -----------------------------------------------------------
# A character's save holds every weapon they have: the one in the hand, the ones put away, and each weapon's three
# presets with their names (scripts/save.gd writes it; the Highlands decide when).

## Everything about this player's weapons, as plain values a save file can hold.
func to_save() -> Dictionary:
	var d := {"hand": get_data(), "stowed": stowed.duplicate(true), "preset": preset, "preset_data": preset_data.duplicate(true),
		"preset_names": preset_names.duplicate(), "presets_away": _presets_away.duplicate(true), "trophy": trophy}
	if not unseated.is_empty():
		d["unseated"] = unseated.duplicate()
	return d


## One weapon's presets as a save gives them back: [chosen, [three weapons or null], [three names]]. Whatever in it
## is not a `kind` this game could have made is left empty, and `problems` gets a word about it.
static func _saved_presets(chosen, data, names, kind: String, problems: Array) -> Array:
	var out_data: Array = [null, null, null]
	var out_names: Array = ["", "", ""]
	for i in 3:
		if data is Array and i < data.size() and data[i] != null:
			if valid_data(data[i]) and weapon_of(data[i][0]) == kind:
				out_data[i] = (data[i] as Array).duplicate(true)
			else:
				problems.append("%s preset %s" % [kind, PRESET_LETTERS[i]])
		if names is Array and i < names.size() and names[i] is String:
			out_names[i] = (names[i] as String).left(PRESET_NAME_MAX)
	return [clampi(int(chosen), 0, 2) if (chosen is int or chosen is float) else 0, out_data, out_names]


## Takes back what to_save() gave. Returns what could not be read, in words ([] when all of it could). A weapon
## made of a part this game no longer has is left out, so a save from another version never puts something
## impossible in anybody's hand: if it was the one in the hand, the first weapon that was put away is taken up
## in its place (the plain wooden sword if there is none). Doesn't announce it: emit `changed` yourself.
func from_save(d, highlands := false) -> Array:
	var problems: Array = []
	if not (d is Dictionary):
		d = {}
	gone.clear()
	d = renew_save(d, highlands)      # (parts from before the 9 December plan: version 121; seats gone: version 172)
	unseated = []
	for id in (d.get("unseated", []) as Array if d.get("unseated") is Array else []) + gone:
		if id is String and FITTINGS.has(id) and not (id in unseated):
			unseated.append(id)
	gone.clear()
	# Every weapon the save holds, and each one's presets, by the weapon it is.
	var weapons := {}
	var presets := {}
	var in_hand := ""
	if valid_data(d.get("hand")):
		in_hand = weapon_of(d["hand"][0])
		weapons[in_hand] = (d["hand"] as Array).duplicate(true)
		presets[in_hand] = _saved_presets(d.get("preset"), d.get("preset_data"), d.get("preset_names"), in_hand, problems)
	else:
		problems.append("the weapon in the hand")
	var put_away = d.get("stowed")
	var away = d.get("presets_away")
	for kind in WEAPON_ORDER:
		if kind == in_hand:
			continue
		if put_away is Dictionary and put_away.has(kind):
			if valid_data(put_away[kind]) and weapon_of(put_away[kind][0]) == kind:
				weapons[kind] = (put_away[kind] as Array).duplicate(true)
			else:
				problems.append("the %s" % kind)
		if away is Dictionary and away.get(kind) is Array and (away[kind] as Array).size() == 3:
			presets[kind] = _saved_presets(away[kind][0], away[kind][1], away[kind][2], kind, problems)
	if in_hand == "":
		for kind in WEAPON_ORDER:
			if in_hand == "" and weapons.has(kind):
				in_hand = kind
	if in_hand == "":
		in_hand = "sword"
		weapons["sword"] = (STARTERS["sword"] as Array).duplicate(true)
	var hand: Array = weapons[in_hand]
	blade = hand[0]
	grip = hand[1]
	pommel = hand[2]
	line = (hand[3] as Array).duplicate()
	arrows = hand[4] if hand.size() > 4 else ""
	trophy = clampi(int(d["trophy"]), 0, TROPHY_MOST) if (d.get("trophy") is int or d.get("trophy") is float) else 0
	_refit(grip_slots())
	var mine: Array = presets.get(in_hand, [0, [null, null, null], ["", "", ""]])
	preset = mine[0]
	preset_data = mine[1]
	preset_names = mine[2]
	stowed = {}
	_presets_away = {}
	for kind in weapons:
		if kind != in_hand:
			stowed[kind] = weapons[kind]
	for kind in presets:
		if kind != in_hand:
			_presets_away[kind] = presets[kind]
	return problems


## Loads one of the test swords. With a bow in the hand nothing happens: they are swords.
func load_test(key: String) -> void:
	var t: Dictionary = TEST_SWORDS[key]
	if weapon() != "sword":
		return
	blade = t["blade"]
	grip = t["grip"]
	line = (t["line"] as Array).duplicate()
	_refit(grip_slots())
	changed.emit()


# Stacking limits: each extra band of a kind adds less, up to a cap.
static var MAX_COUNT := 3          # Twice: at most 3 fires
static var MAX_SIZE := 2.0         # Wider: at most 2x size
static var WIDER_STEPS := [1.6, 1.85, 2.0]  # 1, 2, 3+ Wider bands


static func wider_size(n: int) -> float:
	if n <= 0:
		return 1.0
	return minf(WIDER_STEPS[mini(n, WIDER_STEPS.size()) - 1], MAX_SIZE)


## Reads the line bottom to top. Returns:
##   effects: one entry per rune: {id, slot, bands (ids), band_slots, trigger, count, size,
##            power (strength multiplier), every (fires on every Nth trigger), also (extra triggers),
##            mirror (true if it's a Mirror's copy), button (active runes: 0, 1 or 2)}
##   slots:   for each slot index: {"rune": effect index} / {"band": effect index} /
##            {"unused": true, "why": text} / plus "mirror": true or "relay": true on rule-benders,
##            and "dup": true on a second copy of a rune (the forge marks it with a red X)
## ruby: the Gilded grip's ruby slot index (-1 if none). A rune there fires one more
## time, and a band there counts as two bands, both within the caps.
static func resolve(slots: Array, ruby := -1) -> Dictionary:
	var effects: Array = []
	var info := {}
	var line := _apply_mirror(slots, info)
	var pending: Array = []   # band slot indexes waiting for a rune
	var relay_bands: Array = []  # band slots handed on by a Relay
	var relay_slot := -1
	var buttons: Array = []   # the active runes' ids, in button order
	var seen: Array = []      # the runes that are working already
	for i in line.size():
		var id: String = line[i]
		if id == "" or info.get(i, {}).has("unused"):
			continue
		var f: Dictionary = FITTINGS[id]
		if f["kind"] == "bender":  # Relay (Mirror was swapped for its copy above)
			if effects.is_empty() or not pending.is_empty():
				info[i] = {"unused": true, "relay": true, "why": "Needs a rune in the seat before it."}
				continue
			relay_bands = (effects[-1]["band_slots"] as Array).duplicate()
			relay_slot = i
			info[i] = {"relay": true}
			continue
		if f["kind"] == "band":
			pending.append(i)
			continue
		# Only one of each rune works (Darren, 21 November: "if theres two runes of
		# same type being used make a little red X on it to show its not usuable").
		# The first copy works; a later one does nothing, and nor do the threads in
		# front of it. (Until then a second copy counted like a Twice on the first.
		# A Mirror's copy still does: copying is what a Mirror is for.)
		if id in seen and slots[i] != "mirror":
			info[i] = {"unused": true, "dup": true, "why": "A second %s does nothing: only one of each rune works." % f["name"]}
			for s in pending:
				info[s] = {"unused": true, "why": "The rune after it is a second copy, which does nothing."}
			if relay_slot >= 0:
				info[relay_slot] = {"unused": true, "relay": true, "why": "The rune after it is a second copy, which does nothing."}
				relay_slot = -1
				relay_bands = []
			pending = []
			continue
		if f["trigger"] == "active" and not (id in buttons) and buttons.size() >= ACTIVE_BUTTONS:
			# A fourth kind of active rune has no button left.
			info[i] = {"unused": true, "why": "Only three active runes work on one weapon."}
			for s in pending:
				info[s] = {"unused": true, "why": "The rune after it has no button."}
			if relay_slot >= 0:
				info[relay_slot] = {"unused": true, "relay": true, "why": "The rune after it has no button."}
				relay_slot = -1
				relay_bands = []
			pending = []
			continue
		var e := {"id": id, "slot": i, "bands": [], "band_slots": pending.duplicate(), "trigger": f["trigger"],
			"count": 1, "size": 1.0, "power": 1.0, "every": 1, "also": [], "mirror": slots[i] == "mirror"}
		var idx := effects.size()
		for s in relay_bands + pending:
			var why := _apply_band(e, str(line[s]))
			if s == ruby and why == "":
				_apply_band(e, str(line[s]))  # the ruby counts it twice
				e["ruby_band"] = str(line[s])
			if s in pending:
				info[s] = {"band": idx} if why == "" else {"unused": true, "why": why}
		if i == ruby:
			e["count"] = mini(int(e["count"]) + 1, MAX_COUNT)
			e["ruby"] = true
		if e["trigger"] == "active":
			if not (id in buttons):
				buttons.append(id)
			e["button"] = buttons.find(id)
		if relay_slot >= 0:
			e["relayed"] = relay_bands
			info[relay_slot]["band"] = idx
			relay_slot = -1
			relay_bands = []
		info[i] = {"rune": idx}
		effects.append(e)
		seen.append(id)
		pending = []
	for s in pending:
		info[s] = {"unused": true, "why": "No rune after it, so it does nothing."}
	if relay_slot >= 0:
		info[relay_slot] = {"unused": true, "relay": true, "why": "Needs a rune after it."}
	for i in slots.size():
		if slots[i] == "mirror":
			info[i] = info.get(i, {})
			info[i]["mirror"] = true
	return {"effects": effects, "slots": info}


## Mirror becomes a copy of the nearest fitting below it. Only the first
## rule-bender on the sword counts; any others do nothing.
static func _apply_mirror(slots: Array, info: Dictionary) -> Array:
	var line := slots.duplicate()
	var seen := false
	for i in line.size():
		var id: String = line[i]
		if id == "" or FITTINGS[id]["kind"] != "bender":
			continue
		if seen:
			info[i] = {"unused": true, "why": "Only one rule-bender works on a weapon."}
			continue
		seen = true
		if id != "mirror":
			continue
		var below := ""
		for j in range(i - 1, -1, -1):
			if line[j] != "":
				below = line[j]
				break
		if below == "":
			info[i] = {"unused": true, "mirror": true, "why": "Nothing before it to copy."}
		else:
			line[i] = below
			info[i] = {"mirror": true}
	return line


## Applies one band to a rune. Returns "" if it worked, or why it does nothing.
static func _apply_band(e: Dictionary, band: String) -> String:
	e["bands"].append(band)
	match band:
		"twice":
			e["count"] = mini(int(e["count"]) + 1, MAX_COUNT)
		"wider":
			e["wider"] = int(e.get("wider", 0)) + 1
			e["size"] = wider_size(int(e["wider"]))
		"every_hit":
			if e["trigger"] == "active":
				# An active rune fires on its button, not on hits: each swing you land
				# takes a bit off its recharge instead (see abilities()).
				if float(e.get("refund", 0.0)) > 0.0:
					return "Every Hit doesn't stack (max)."
				e["refund"] = EVERY_HIT_REFUND
				return ""
			if e["id"] == "steady_aim":
				# Steady Aim doesn't fire: each arrow that lands adds to what it has built.
				if e.get("per_hit", false):
					return "Every Hit doesn't stack (max)."
				e["per_hit"] = true
				return ""
			if e["id"] == "overflow":
				# Overflow doesn't fire: with this, every bolt that lands gives a little mana back.
				if e.get("per_hit", false):
					return "Every Hit doesn't stack (max)."
				e["per_hit"] = true
				return ""
			if e["id"] == "momentum":
				# Momentum counts swings that land: with this, every enemy a swing catches.
				if e.get("per_hit", false):
					return "Every Hit doesn't stack (max)."
				e["per_hit"] = true
				return ""
			if e["trigger"] == "hit":
				if e["id"] in ["shards", "ricochet"] and not e.get("splinter", false):
					e["splinter"] = true  # each shard (or arrow) splits in two as it jumps, at half strength
					e["power"] = float(e["power"]) * EVERY_HIT_POWER
					return ""
				return "%s already works on every hit." % FITTINGS[e["id"]]["name"]
			e["trigger"] = "hit"  # a finisher rune now fires on every hit
			e["power"] = float(e["power"]) * EVERY_HIT_POWER
		"saved_up":
			if int(e["every"]) > 1:
				return "Saved Up doesn't stack (max)."
			# A passive rune fires on every third trigger. An active rune takes three
			# times as long to recharge instead (see abilities()).
			e["every"] = SAVED_UP_EVERY
			e["power"] = float(e["power"]) * SAVED_UP_POWER
		"on_dodge":
			if "dodge" in e["also"]:
				return "On Dodge doesn't stack (max)."
			e["also"].append("dodge")
		"split":
			if e.get("split", false):
				return "Split doesn't stack (max)."
			if e["id"] == "ghostwield":
				return "Split has no Ghostwield version yet."   # (the Bible gives Ghostwield no Split line)
			e["split"] = true
	return ""


const WHEN := {"finisher": "Your finisher", "hit": "Every hit", "kill": "Every kill"}
const WHEN_NTH := {"finisher": "Every third finisher", "hit": "Every third hit", "kill": "Every third kill"}


## One plain sentence per rune, e.g. "Your finisher sends two shockwaves forward."
## An active rune's sentence does not say which button it is on, nor to press or
## hold it: the forge shows the button itself on the rune's seat (Darren, 1
## December: "It shows the button now so no need to say hold right click etc").
static func sentence(e: Dictionary) -> String:
	var s := _sentence(e)
	if s != "" and e.get("split", false):
		var split := _thread_text(e, "split")
		if split != "":
			s += " Split: %s." % split
	return s


static func _sentence(e: Dictionary) -> String:
	var n: int = e["count"]
	var big: bool = float(e["size"]) > 1.0
	var times := "" if n == 1 else (" twice" if n == 2 else " %d times" % n)
	var trig: String = e["trigger"]
	if trig == "active":
		return _active_sentence(e)
	if str(e["id"]) in ["pierce", "ricochet", "steady_aim"]:
		return _bow_sentence(e)
	if str(e["id"]) in ["momentum", "stagger", "aftershock"]:
		return _hammer_sentence(e)
	if str(e["id"]) in ["orbit", "chain", "overflow"]:
		return _staff_sentence(e)
	var when: String = (WHEN_NTH if int(e.get("every", 1)) > 1 else WHEN).get(trig, "It")
	var what := ""
	match str(e["id"]):
		"shockwave":
			what = "sends %s forward" % (("a big shockwave" if big else "a shockwave") if n == 1 else ("%s %sshockwaves" % [_num(n), "big " if big else ""]))
		"shards":
			what = "sends %s out of the enemy's back, into whoever stands behind it%s" % [
				("twice as many shards" if e.get("splinter", false) else "shards") if n == 1 else "%s bursts of %sshards" % [_num(n), "twice as many " if e.get("splinter", false) else ""],
				", from further away" if big else ""]
		"weak_point":
			# Twice: two marks. Wider: a bigger spot on big enemies.
			what = "marks %s%s, and your next hit on a mark is a %scrit" % ["the enemy it hits" if n == 1 else "up to %s enemies" % _num(n),
				(" with a bigger spot" if n == 1 else " with bigger spots") if big else "", "big " if float(e.get("power", 1.0)) >= 1.0 else ""]
		"whirlwind":
			what = "spins %s, cutting everything around you%s" % ["a full circle" if n == 1 else _num(n) + " times round", ", in a bigger circle" if big else ""]
		"leap":
			what = "leaps you to the nearest enemy%s%s" % ["" if n == 1 else (", then the next one" if n == 2 else ", then %s more" % _num(n - 1)), ", from further away" if big else ""]
		_:
			return ""
	var power := float(e.get("power", 1.0))
	if str(e["id"]) == "weak_point":
		# Its strength is the size of the crit, so say that instead.
		if power < 1.0:
			what = what.replace("a crit", "a smaller crit")
		elif power >= 3.0:
			what = what.replace("a big crit", "a huge crit")
	elif power < 1.0:
		what += ", at half strength"
	elif power >= 3.0:
		what += ", three times as strong"
	elif power > 1.0:
		what += ", %sx as strong" % str(snappedf(power, 0.1))
	var s := "%s %s." % [when, what]
	if "dodge" in e.get("also", []):
		s += " Dodging does it too."
	return s


## The sentence for one of the bow's passive runes. They are about arrows, not
## swings, so they have their own words.
static func _bow_sentence(e: Dictionary) -> String:
	var n: int = e["count"]
	var big: bool = float(e["size"]) > 1.0
	var third := int(e.get("every", 1)) > 1
	var power := float(e.get("power", 1.0))
	var dodge: bool = "dodge" in e.get("also", [])
	match str(e["id"]):
		"pierce":
			# Every Hit: every arrow, and what is behind the first enemy takes half.
			var every_arrow: bool = e["trigger"] == "hit"
			var who := "Every arrow" if every_arrow else ("Every third finisher's arrow" if third else "Your finisher's arrow")
			var through := pierce_count(e)
			var s := "%s goes on through %s" % [who, "the enemy it hits" if through == 1 else "%s enemies" % _num(through)]
			if power < 1.0:
				s += ", hitting those behind at half strength"
			if big:
				s += ", on a wider path"
			s += "."
			if dodge:
				s += " The first arrow after %s does it too." % ("every third dodge" if third else "a dodge")
			return s
		"ricochet":
			var who := "Every third arrow that hits" if third else "An arrow that hits"
			var jumps := "jumps on to the nearest other enemy" if n == 1 else "jumps on %s, from enemy to enemy" % ("twice" if n == 2 else "%s times" % _num(n))
			var share := RICOCHET_DAMAGE * power
			var strength := "half its damage"
			if share < 0.3:
				strength = "a quarter of its damage"
			elif share > 0.75 and share < 1.0:
				strength = "three quarters of its damage"
			elif share >= 1.0:
				strength = "%s times its damage" % str(snappedf(share, 0.25)).trim_suffix(".0")
			var s := "%s %s%s%s, for %s." % [who, jumps, ", splitting in two" if e.get("splinter", false) else "", ", from further away" if big else "", strength]
			if dodge:
				s += " %s sends one from you too." % ("Every third dodge" if third else "A dodge")
			return s
		"steady_aim":
			var quick := "" if n == 1 else (" twice as quickly" if n == 2 else " %s times as quickly" % _num(n))
			if third:
				quick = " slowly" if n == 1 else ""
			var s := "Stand still while you shoot and you shoot faster and faster%s, up to +%d%%." % [quick, roundi(steady_cap(e) * 100.0)]
			if e.get("per_hit", false):
				s += " Each arrow that lands adds to it."
			if third:
				s += " Once it is full, every third arrow hits three times as hard."
			s += " Walking resets it, dodging doesn't." if dodge else " Moving resets it."
			return s
	return ""


## The sentence for one of the hammer's passive runes.
static func _hammer_sentence(e: Dictionary) -> String:
	var n: int = e["count"]
	var big: bool = float(e["size"]) > 1.0
	var third := int(e.get("every", 1)) > 1
	var power := float(e.get("power", 1.0))
	var dodge: bool = "dodge" in e.get("also", [])
	match str(e["id"]):
		"momentum":
			var who := "enemy you hit" if e.get("per_hit", false) else "swing that lands"
			var step := momentum_step(e)
			var s := "%s %s adds %s of +%d%% to your swings, up to +%d%%. Stop hitting and it drains away." % ["Every third" if third else "Each", who,
				"a step" if n == 1 else "%s steps" % _num(n), roundi(step * 100.0), roundi(step * float(MOMENTUM_STEPS) * 100.0)]
			if dodge:
				s += " A dodge counts as a hit."
			return s
		"stagger":
			var fast := "" if n == 1 else (" twice as fast" if n == 2 else " %s times as fast" % _num(n))
			if third:
				fast = " slowly" if n == 1 else ("" if n >= SAVED_UP_EVERY else " rather slowly")
			var s := "Your hits fill a meter on the enemy%s. When it is full the enemy takes a %s blow and is stunned for %s seconds%s." % [fast,
				"huge" if power >= SAVED_UP_POWER else "heavy", str(snappedf(STAGGER_STUN * maxf(power, 1.0), 0.1)).trim_suffix(".0"),
				", and so is everything near it" if big else ""]
			if dodge:
				s += " Dodging past an enemy counts as a hit on it."
			return s
		"aftershock":
			var every_hit: bool = e["trigger"] == "hit"
			var who := ("Every third hit" if third else "Every hit") if every_hit else ("Every third finisher" if third else "Your finisher")
			var kind := "huge " if power >= SAVED_UP_POWER else ("small " if every_hit else ("big " if big else ""))
			var what := ("a %srumble" % kind) if n == 1 else "%s %srumbles" % [_num(n), kind]
			var s := "%s sets off %s in the ground a moment later that hurt%s whatever is still near" % [who, what, "s" if n == 1 else ""]
			if big and kind != "big ":
				s += ", over a bigger patch"
			if power < 1.0:
				s += ", at half strength"
			elif power >= SAVED_UP_POWER:
				s += ", three times as strong"
			elif power > 1.0:
				s += ", %sx as strong" % str(snappedf(power, 0.1))
			s += "."
			if dodge:
				s += " %s leaves one where you were." % ("Every third dodge" if third else "A dodge")
			return s
	return ""


## The sentence for one of the staff's passive runes.
static func _staff_sentence(e: Dictionary) -> String:
	var n: int = e["count"]
	var big: bool = float(e["size"]) > 1.0
	var third := int(e.get("every", 1)) > 1
	var power := float(e.get("power", 1.0))
	var dodge: bool = "dodge" in e.get("also", [])
	var every_hit: bool = e["trigger"] == "hit"
	var strength := ""
	if power < 1.0:
		strength = ", at half strength"
	elif power >= SAVED_UP_POWER:
		strength = ", three times as strong"
	elif power > 1.0:
		strength = ", %sx as strong" % str(snappedf(power, 0.1))
	match str(e["id"]):
		"orbit":
			var who := ("Every third bolt that hits" if third else "Every bolt that hits") if every_hit else ("Every third finisher" if third else "Your finisher")
			var s := "%s leaves %s circling you%s. %s the first enemy that comes near%s." % [who, "an orb" if n == 1 else "%s orbs" % _num(n), strength,
				"It strikes" if n == 1 else "They strike", ", from further off" if big else ""]
			if dodge:
				s += " %s leaves one too." % ("Every third dodge" if third else "A dodge")
			return s + _passive_cost()
		"chain":
			var who := ("Every third bolt that hits" if third else "Every bolt that hits") if every_hit else ("Every third finisher's bolt" if third else "Your finisher's bolt")
			var s := "%s sends lightning jumping to %s more enemies%s%s." % [who, _num(mini(CHAIN_JUMPS * n, 9)), ", from further away" if big else "", strength]
			if dodge:
				s += " %s sends it out from you too." % ("Every third dodge" if third else "A dodge")
			return s + _passive_cost()
		"overflow":
			# (Saved Up: no steady bonus, but a blast after staying full for a while.)
			var s := ""
			if third:
				s = "After %s seconds on full mana, your next bolt is a huge%s blast, three times as strong." % [_num(roundi(OVERFLOW_CHARGE)), ", wider" if big else ""]
			elif big:
				s = "On full mana your next bolt hits %d%% harder and bursts wide where it lands." % roundi(OVERFLOW_DAMAGE * 100.0)
			else:
				s = "On full mana your next bolt is bigger and hits %d%% harder." % roundi(OVERFLOW_DAMAGE * 100.0)
			if n > 1:
				s += " Every other one is cast %s." % ("twice" if n == 2 else "%s times" % _num(n))
			if e.get("per_hit", false):
				s += " Each bolt that lands gives back %d mana." % roundi(OVERFLOW_REFUND)
			if dodge:
				s += " A dodge gives back %d mana." % roundi(OVERFLOW_DODGE_MANA)
			return s + _passive_cost()
	return ""


## What a staff's passive rune costs, as the end of its sentence.
static func _passive_cost() -> String:
	return " Costs %d mana each time." % roundi(PASSIVE_MANA) if PASSIVE_MANA > 0.0 else ""


## The sentence for a rune on an ability button: what it does, and how long it
## takes to come back. (Until version 89 it began "Hold right mouse:".)
static func _active_sentence(e: Dictionary) -> String:
	var f: Dictionary = FITTINGS[e["id"]]
	var n: int = e["count"]
	var big: bool = float(e["size"]) > 1.0
	var what := ""
	match str(e["id"]):
		"hook":
			what = "a chain drags the enemy nearest your aim to you%s%s%s" % [" from further away" if big else "",
				"" if n == 1 else (", then another" if n == 2 else ", then %s more" % _num(n - 1)),
				", stunned for %s seconds" % str(snappedf(HOOK_SAVED_STUN, 0.1)).trim_suffix(".0") if int(e.get("every", 1)) > 1 else ""]
		"whirlwind":
			what = "spins for up to %s turns, cutting everything around you%s" % [_num(spin_turns(str(e["id"]), n)), ", in a bigger circle" if big else ""]
		"leap":
			what = "leaps you to the nearest enemy%s and strikes it from your blade's reach%s" % [" from further away" if big else "",
				"" if n == 1 else (", then the next one" if n == 2 else ", then %s more" % _num(n - 1))]
		"ghostwield":
			# Its strength is how much of your swing the ghost copies, so say that.
			what = "a ghost of your sword copies every swing%s for %d seconds, at %s" % ["" if n == 1 else (" twice" if n == 2 else " %d times" % n),
				roundi(ghost_time(float(e["size"]))), _strength(ghost_power(float(e.get("power", 1.0))))]
		"volley":
			what = "looses %s arrows in a spread%s" % [_num(volley_arrows(float(e["size"]))), "" if n == 1 else (", twice" if n == 2 else ", %s times" % _num(n))]
		"snipe":
			what = "%s that %s more the farther %s%s" % ["one heavy shot" if n == 1 else "%s heavy shots" % _num(n), "does" if n == 1 else "do",
				"it flies" if n == 1 else "they fly", ", with a longer moment for the perfect shot" if big else ""]
		"arrow_rain":
			what = "marks the ground where you aim, and arrows pour down on it for %d seconds%s%s" % [roundi(float(f["time"])),
				" over a bigger area" if big else "", "" if n == 1 else (", then again" if n == 2 else ", then %s more times" % _num(n - 1))]
		"quake":
			# (Version 107, the 1 December lines: Twice's echo runs along the first crack's line, Saved Up's is huge and stuns longer.)
			var huge := float(e.get("power", 1.0)) >= 3.0
			what = "a %scrack runs along the ground the way you aim and hits every enemy on it%s" % [("huge, wider " if big else "huge ") if huge else ("longer, wider " if big else ""),
				"" if n == 1 else (", then a second along the same line" if n == 2 else ", then %s more along the same line" % _num(n - 1))]
		"bulwark":
			# Its strength is how long it lasts and how many hits it takes, so say that.
			var secs := bulwark_time(float(e["size"]), float(e.get("power", 1.0)))
			var hits := bulwark_hits(secs)
			var nth: String = ["last", "last", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth"][hits] if hits <= 9 else "last"
			what = "for %d seconds its shields block %s, stunning enemies near you%s" % [roundi(secs),
				"%s hits; the %s bursts them" % [_num(hits) if hits <= 9 else str(hits), nth] if hits > 1 else "one hit, which bursts them",
				"" if n == 1 else (" for twice as long" if n == 2 else " for %s times as long" % _num(n))]
		"nova":
			what = "%s out from you and shove%s the crowd back" % [("a big ring bursts" if big else "a ring bursts") if n == 1 else "%s %srings burst" % [_num(n), "big " if big else ""], "s" if n == 1 else ""]
		"lance":
			# Twice is twice as long a hold (see abilities()).
			# It runs on mana: say what a full bar pays for.
			what = "a %sbeam into the first enemy on your aim that builds until your mana runs out, about %s seconds on a full bar" % ["thick " if big else "", _num(roundi(lance_time(n)))]
		"spectre":
			# Its strength is how much of an attack the ghost copies, so say that.
			what = "%s of you, or of the teammate you aim at, %s their basic attacks for %d seconds, at %s" % ["a ghost" if n == 1 else "%s ghosts" % _num(n), "copies" if n == 1 else "copy",
				roundi(spectre_time(float(e["size"]))), _strength(spectre_power(float(e.get("power", 1.0))))]
		_:
			return ""
	var slow := int(e.get("every", 1))
	if float(e.get("power", 1.0)) >= 3.0 and not (e["id"] in ["ghostwield", "bulwark", "spectre", "hook"]):
		what += ", three times as strong"
		if e["id"] == "arrow_rain":
			what += " and pinning enemies"
		if e["id"] == "quake":
			what += ", stunning them for %s seconds" % str(snappedf(QUAKE_STUN * QUAKE_HUGE_STUN, 0.1)).trim_suffix(".0")
	# (A staff's runes cost mana: said with the recharge, so that what comes after
	# it, like Every Hit's half a second off, still reads as about the recharge.)
	var back := "Recharges in %d seconds." % roundi(float(f["recharge"]) * slow)
	var mana := float(RUNE_MANA.get(e["id"], 0.0))
	if mana > 0.0:
		back = "Costs %d mana%s and recharges in %d seconds." % [roundi(mana / (float(n) if f.get("mana", false) else 1.0)), " a pulse" if f.get("mana", false) else "",
			roundi(float(f["recharge"]) * slow)]
	var s := "%s%s. %s" % [what.left(1).to_upper(), what.substr(1), back]
	if float(e.get("refund", 0.0)) > 0.0:
		s += " Each hit you land takes half a second off."
	if "dodge" in e.get("also", []):
		var dodging := "Every third dodge" if slow > 1 else "Dodging"
		if e["id"] == "ghostwield":
			s += " The ghost also cuts along %s." % ("every third dodge" if slow > 1 else "every dodge")
		elif e["id"] == "volley":
			s += " %s looses one too, at half strength." % dodging
		elif e["id"] == "snipe":
			s += " %s looses a quick, weak one too." % dodging
		elif e["id"] == "arrow_rain":
			s += " %s drops a small shower where you were." % dodging
		elif e["id"] == "quake":
			s += " %s leaves a small crack where you were, at half strength." % dodging
		elif e["id"] == "nova":
			s += " %s sets one off too, at half strength." % dodging
		elif e["id"] == "lance":
			s += " %s fires one flash of it." % dodging
		elif e["id"] == "spectre":
			s += " When they dodge, %s where it stood." % ("it bursts" if n == 1 else "they burst")
		elif e["id"] == "hook":
			s += " %s throws a quick one at the nearest enemy." % dodging
		elif e["id"] == "bulwark":
			s += " %s puts it up for %s." % [dodging, "a second" if slow <= 1 else "%s seconds" % _num(roundi(bulwark_time(1.0, float(e.get("power", 1.0)), BULWARK_DODGE)))]
		else:
			s += " Every third dodge does it too." if slow > 1 else " Dodging does it too."
	return s


## A rune's sentence with no thread on it: what the bare rune does. The forge
## writes this under the rune's name, and each thread's own line under that.
static func base_sentence(e: Dictionary) -> String:
	var bare := {"id": e["id"], "slot": e.get("slot", 0), "bands": [], "band_slots": [], "trigger": FITTINGS[e["id"]]["trigger"],
		"count": 1, "size": 1.0, "power": 1.0, "every": 1, "also": [], "mirror": false}
	if e.has("button"):
		bare["button"] = e["button"]
	return sentence(bare)


## What each thread on a rune adds, a short line for each kind of thread, in the
## order they sit on the ring: [{band, name, text}]. A line says what the thread
## does and never what it replaces: "up to twelve turns", not "..., not six"
## (Darren, 1 December). (Darren, 21 November: "when u
## hover a rune, any threads affecting it to show then and what they increase.
## rather than just a big decription".) A thread that does nothing to this rune
## has no line: the forge says why under "what it does".
static func thread_lines(e: Dictionary) -> Array:
	var out: Array = []
	var seen: Array = []
	var bands: Array = e.get("bands", [])
	for b in bands:
		if b in seen:
			continue
		seen.append(b)
		var text := _thread_text(e, str(b))
		if text == "":
			continue
		var copies := bands.count(b)
		var name := str(FITTINGS[b]["name"])
		if copies > 1 and str(b) in ["twice", "wider"]:
			name += " x%d" % copies
		out.append({"band": b, "name": name, "text": text})
	if e.get("ruby", false):
		out.append({"band": "ruby", "name": "Ruby seat", "text": "it happens one more time"})
	if e.has("ruby_band") and FITTINGS.has(str(e["ruby_band"])):
		out.append({"band": "ruby", "name": "Ruby seat", "text": "the %s in it counts as two" % str(FITTINGS[str(e["ruby_band"])]["name"])})
	return out


## One thread's line for one rune, from the rune as the ring has made it (so two
## Twice threads read "three waves").
static func _thread_text(e: Dictionary, band: String) -> String:
	var id := str(e["id"])
	var f: Dictionary = FITTINGS[id]
	var n: int = e["count"]
	var size := float(e["size"])
	var power := float(e.get("power", 1.0))
	var third := int(e.get("every", 1)) > 1
	var active: bool = f["trigger"] == "active"
	var times := "twice" if n == 2 else "%s times" % _num(n)
	var more := "a second one" if n == 2 else "%s more" % _num(n - 1)
	match band:
		"twice":
			if n < 2:
				return ""
			match id:
				"shockwave": return "%s waves" % _num(n)
				"shards": return "%s bursts of shards" % _num(n)
				"weak_point": return "marks up to %s enemies" % _num(n)
				"whirlwind": return "up to %s turns" % _num(spin_turns(id, n))
				"leap": return "then leaps to the next enemy" if n == 2 else "then %s more leaps" % _num(n - 1)
				"ghostwield": return "the ghost copies each swing %s" % times
				"hook": return "then a second chain, at another enemy" if n == 2 else "then %s more chains" % _num(n - 1)
				"pierce": return "the arrow goes through %s enemies" % _num(pierce_count(e))
				"ricochet": return "it jumps on %s" % times
				"steady_aim": return "builds %s as quickly" % times
				"volley": return "looses the spread %s" % times
				"snipe": return "%s heavy shots" % _num(n)
				"arrow_rain": return "then a second shower" if n == 2 else "then %s more showers" % _num(n - 1)
				"momentum": return "%s steps for each swing that lands" % _num(n)
				"stagger": return "the meter fills %s as fast" % times
				"aftershock": return "%s rumbles" % _num(n)
				"quake": return "then a second along the same line" if n == 2 else "then %s more along the same line" % _num(n - 1)
				"bulwark": return "its burst stuns for %s as long" % times
				"orbit": return "%s orbs" % _num(n)
				"chain": return "jumps to %s enemies" % _num(mini(CHAIN_JUMPS * n, 9))
				"overflow": return "every other big bolt is cast %s" % times
				"nova": return "%s rings" % _num(n)
				"lance": return "%d mana a pulse, so about %s seconds" % [roundi(float(RUNE_MANA.get("lance", 0.0)) / float(n)), _num(roundi(lance_time(n)))]
				"spectre": return "%s ghosts" % _num(n)
			return "it happens %s" % times
		"wider":
			if size <= 1.0:
				return ""
			match id:
				"shockwave": return "a bigger wave"
				"shards": return "the shards fly further"
				"weak_point": return "a bigger spot to hit"
				"whirlwind": return "a bigger circle"
				"leap": return "leaps from further away"
				"ghostwield": return "the ghost stays %d seconds" % roundi(ghost_time(size))
				"hook": return "the chain reaches further"
				"pierce": return "the arrow cuts a wider path"
				"ricochet": return "it jumps from further away"
				"steady_aim": return "builds up to +%d%%" % roundi(steady_cap(e) * 100.0)
				"volley": return "%s arrows" % _num(volley_arrows(size))
				"snipe": return "a longer moment for the perfect shot"
				"arrow_rain": return "a bigger area"
				"momentum": return "each step adds +%d%%" % roundi(momentum_step(e) * 100.0)
				"stagger": return "the stun catches everything near it too"
				"aftershock": return "a bigger patch of ground"
				"quake": return "a longer, wider crack"
				"bulwark":
					if third:
						return "lasts a third longer"
					var secs := bulwark_time(size, power)
					return "lasts %d seconds and takes %d hits" % [roundi(secs), bulwark_hits(secs)]
				"orbit": return "the orb strikes from further off"
				"chain": return "it jumps from further away"
				"overflow": return "the big bolt bursts wide where it lands"
				"nova": return "a bigger ring"
				"lance": return "a thicker beam"
				"spectre": return "the ghost stays %d seconds" % roundi(spectre_time(size))
			return "it is bigger"
		"split":
			if not e.get("split", false):
				return ""
			var share := _strength(SPLIT_POWER)
			match id:
				"shockwave": return "three smaller waves in a spread, each at %s" % share
				"shards": return "the shards spray three ways, each burst at %s" % share
				"weak_point": return "marks three enemies, each a smaller crit"
				"whirlwind": return "as the spin ends, three small whirlwinds drift out from you"
				"leap": return "the landing bursts out three ways, each at %s" % share
				"hook": return "three chains at three enemies, each at %s" % share
				"pierce": return "the arrow splits in three after the first enemy, each at %s" % share
				"ricochet": return "a bounce splits three ways, at three enemies, each at %s" % share
				"steady_aim": return "once full, each arrow splits in three, each at %s" % share
				"volley": return "each arrow splits in three as it hits, each at %s" % share
				"snipe": return "three faster shots in quick succession, each at %s" % share
				"arrow_rain": return "three smaller showers round the spot, each at %s" % share
				"momentum": return "at its most, a swing that lands also hits two nearby enemies for a third"
				"stagger": return "the stun spreads to the three nearest enemies, shorter"
				"aftershock": return "three smaller rumbles round the hit, each at %s" % share
				"quake": return "the crack forks three ways, each at %s" % share
				"bulwark": return "three small shields go round you, each blocking one side"
				"orbit": return "an orb that strikes splits into three small ones, each at %s" % share
				"chain": return "the lightning forks into three branches, each at %s" % share
				"overflow": return "the big bolt splits into three in a spread, each at %s" % share
				"nova": return "three smaller bursts round you, each at %s" % share
				"lance": return "three thinner beams in a fan, each at %s" % share
				"spectre": return "three ghosts that spread out, each a third of the attack"
			return ""
		"every_hit":
			if active:
				if float(e.get("refund", 0.0)) <= 0.0:
					return ""
				var off := "half a second" if absf(float(e["refund"]) - 0.5) < 0.01 else "%s seconds" % str(snappedf(float(e["refund"]), 0.1)).trim_suffix(".0")
				return "each hit takes %s off" % off
			match id:
				"steady_aim": return "each arrow that lands adds to it" if e.get("per_hit", false) else ""
				"overflow": return "each bolt that lands gives back %d mana" % roundi(OVERFLOW_REFUND) if e.get("per_hit", false) else ""
				"momentum": return "counts every enemy a swing hits" if e.get("per_hit", false) else ""
				"shards": return "twice as many shards, at half strength" if e.get("splinter", false) else ""
				"ricochet": return "it splits in two as it jumps, at half strength" if e.get("splinter", false) else ""
				"pierce": return "every arrow does it; those behind take half" if e["trigger"] == "hit" else ""
			if f["trigger"] == "hit" or e["trigger"] != "hit":
				return ""
			return "on every hit, at half strength"
		"saved_up":
			if not third:
				return ""
			if active:
				var back := "recharges in %d seconds" % roundi(float(f["recharge"]) * float(e["every"]))
				match id:
					"ghostwield": return "copies at %s, but %s" % [_strength(ghost_power(power)), back]
					"spectre": return "copies at %s, but %s" % [_strength(spectre_power(power)), back]
					"bulwark":
						var secs := bulwark_time(size, power)
						return "lasts %d seconds and takes %d hits, but %s" % [roundi(secs), bulwark_hits(secs), back]
					"hook": return "stuns the enemy for %s seconds, but %s" % [str(snappedf(HOOK_SAVED_STUN, 0.1)).trim_suffix(".0"), back]
					"arrow_rain": return "three times as strong and pins enemies, but %s" % back
					"quake": return "a huge crack that stuns for %s seconds, but %s" % [str(snappedf(QUAKE_STUN * QUAKE_HUGE_STUN, 0.1)).trim_suffix(".0"), back]
				return "three times as strong, but %s" % back
			match id:
				"weak_point": return "only every third finisher, but a huge crit"
				"pierce": return "only every third finisher, but through three times as many"
				"steady_aim": return "builds slowly; once full, every third arrow hits three times as hard"
				"momentum": return "a step only every third hit, but each adds +%d%%" % roundi(momentum_step(e) * 100.0)
				"stagger": return "the meter fills slowly, but a huge blow and a %s second stun" % str(snappedf(STAGGER_STUN * maxf(power, 1.0), 0.1)).trim_suffix(".0")
				"overflow": return "after %s seconds on full mana, one huge blast, three times as strong" % _num(roundi(OVERFLOW_CHARGE))
			return "only every third time, but three times as strong"
		"on_dodge":
			if not ("dodge" in e.get("also", [])):
				return ""
			var dodge := "every third dodge" if third else "a dodge"
			match id:
				"ghostwield": return "the ghost also cuts along %s" % ("every third dodge" if third else "every dodge")
				"volley": return "%s looses one too, at half strength" % dodge
				"snipe": return "%s looses a quick, weak one too" % dodge
				"arrow_rain": return "%s leaves a small shower" % dodge
				"quake": return "%s leaves a small crack where you were" % dodge
				"nova": return "%s does it too, at half strength" % dodge
				"lance": return "%s fires one flash of it" % dodge
				"spectre": return "the ghost bursts when its player dodges"
				"hook": return "%s hooks the nearest enemy" % dodge
				"bulwark": return "%s puts it up for %s" % [dodge, "a second" if not third else "%s seconds" % _num(roundi(bulwark_time(1.0, power, BULWARK_DODGE)))]
				"pierce": return "the first arrow after %s does it too" % dodge
				"ricochet": return "%s sends one from you too" % dodge
				"steady_aim": return "dodging no longer resets it"
				"momentum": return "a dodge counts as a hit"
				"stagger": return "dodging past an enemy counts as a hit"
				"aftershock": return "%s leaves one where you were" % dodge
				"orbit": return "%s leaves one too" % dodge
				"chain": return "%s sends it out from you too" % dodge
				"overflow": return "a dodge gives back %d mana" % roundi(OVERFLOW_DODGE_MANA)
			return "%s does it too" % dodge
	return ""


## A share of a hit in words: "full strength", "half strength", "a third of its
## strength", or the number.
static func _strength(share: float) -> String:
	if share >= 0.995:
		return "full strength"
	if absf(share - 0.5) < 0.03:
		return "half strength"
	if absf(share - 1.0 / 3.0) < 0.03:
		return "a third of its strength"
	if absf(share - 0.25) < 0.03:
		return "a quarter of its strength"
	return "%d%% strength" % roundi(share * 100.0)


static func _num(n: int) -> String:
	const WORDS := ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
		"thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"]
	return WORDS[n] if n >= 0 and n < WORDS.size() else str(n)


## The sword's active runes, one entry per ability button, in button order:
##   {id, use, effects (indexes into `effects`), recharge (seconds), turns, turn, slot, refund,
##    mana (what a press, or one pulse of a Lance, costs), drain (Lance: it runs on mana)}
## (Two Ghostwield runes are one ghost: see _summon_ghost in player.gd.)
## Twice gives a hold rune that many times the turns; a press rune fires that
## many times. Saved Up makes the recharge three times as long. Every Hit gives
## a refund: seconds off the recharge for each swing that lands.
## How many turns a hold rune has with `count` (Twice: 2). Each more of a Whirlwind adds WHIRL_TWICE of its turns, not
## all of them: 10 turns with Twice, not 12 (version 172, point 39, Darren: "whirlwind is way too much"; with
## WHIRLWIND_DAMAGE 0.5 and 7 s it is below 170 alone and with Twice, measured in a pack: `tools/rune_measure.gd -- pack`).
## Every other hold rune: all of them.
static var WHIRL_TWICE := 0.65
static func spin_turns(id: String, count: int) -> int:
	var base := int(FITTINGS.get(id, {}).get("turns", 1))
	if id == "whirlwind":
		return int(round(float(base) * (1.0 + float(maxi(count, 1) - 1) * WHIRL_TWICE)))
	return base * count


static func abilities(effects: Array) -> Array:
	var out: Array = []
	for i in effects.size():
		var e: Dictionary = effects[i]
		if e["trigger"] != "active":
			continue
		var f: Dictionary = FITTINGS[e["id"]]
		var b := int(e["button"])
		var recharge := float(f["recharge"]) * float(e.get("every", 1)) * ((1.0 - QUIRK) if str(e.get("quirk", "")) == "quickened" else 1.0)
		var turns := spin_turns(str(e["id"]), int(e["count"]))
		# A staff's active runes cost mana. Lance runs on mana and not on a meter
		# ("drain"): each pulse costs some (Twice: half as much, so it lasts twice
		# as long), and its "turns" are the pulses a full bar pays for.
		var mana := float(RUNE_MANA.get(e["id"], 0.0))
		var drain: bool = f.get("mana", false)
		if drain:
			mana /= float(maxi(int(e["count"]), 1))
			turns = maxi(int(MANA / maxf(mana, 0.01)), 1)
		while out.size() <= b:
			out.append({})
		if out[b].is_empty():
			out[b] = {"id": e["id"], "use": f["use"], "effects": [i], "recharge": recharge,
				"turns": turns, "turn": float(f.get("turn", 0.0)), "slot": int(e["slot"]),
				"refund": float(e.get("refund", 0.0)), "mana": mana, "drain": drain}
		else:
			out[b]["effects"].append(i)
			out[b]["recharge"] = maxf(float(out[b]["recharge"]), recharge)
			out[b]["turns"] = maxi(int(out[b]["turns"]), turns)
			out[b]["refund"] = maxf(float(out[b]["refund"]), float(e.get("refund", 0.0)))
	return out


## Everything the player needs, as one plain dictionary. Every weapon gives the
## same things ("blade" is its head, "pommel" its butt); a bow and a staff also
## give "arrows" (the arrows or the crystal), "range" and "flight", a hammer its
## "impact" and a staff its spell "size".
## Version 56: every weapon's damage, as a share (Darren, 24 November: "damage is also too high across the board").
## The Highlands set it while they are open and put it back after; the cave and the arena keep 1.
static var DAMAGE_SHARE := 1.0

func compute() -> Dictionary:
	var kind := weapon()
	var b: Dictionary
	match kind:
		"bow": b = limb_info(blade, arrows)
		"hammer": b = hammer_info(blade)
		"staff": b = staff_info(blade, arrows)
		_: b = blade_info(blade)
	var head: Dictionary = head_part(blade)
	var g: Dictionary = grip_part(grip)
	var butt: Dictionary = butt_part(pommel)
	var mods := part_mods([b.get("mods", {}), g, butt])
	# A found main part (version 121): its roll and, on an epic one, its effect.
	var effect := str(head.get("effect", ""))
	var found_share := (1.0 + float(head.get("roll", 0.0))) * ((1.0 + MIGHT) if effect == "damage" else 1.0)
	if blade in UNIQUE_PARTS or (kind == "staff" and arrows in UNIQUE_PARTS):
		found_share *= UNIQUE_POWER * (CAIRN_SOFT if blade == "cairn_head" else 1.0)
	var steps: Array = []
	for m in b["chain"]:
		steps.append({"move": m, "name": MOVE_NAMES.get(m, m), "from": b["name"]})
	var r := resolve(line, int(g.get("ruby_slot", -1)))
	if g.get("built_in", "") == "wider":
		for e in r["effects"]:
			e["size"] = minf(float(e["size"]) * 1.3, MAX_SIZE)
	# An epic grip's quirk (version 121) is on the first rune in the grip's own seats: "quickened" brings an active rune
	# back sooner (`abilities`; a passive one, which has no recharge, is that much stronger instead: Claude's); the
	# player's _fire_rune asks the other three (standing still, moving, below half health).
	var quirk := str(g.get("effect", ""))
	if quirk in SEAT_QUIRKS:
		for e in r["effects"]:
			if int(e["slot"]) < int(g["slots"]):
				e["quirk"] = quirk
				if quirk == "quickened" and str(e["trigger"]) != "active":
					e["power"] = float(e["power"]) * (1.0 + QUIRK)
				break
	var element: String = b["element"]
	var hit_color := Color.WHITE
	if element != "":
		hit_color = ELEMENT_COLORS[element]
	var out := {
		"weapon": kind,
		"blade": blade,
		"shape": b["shape"],
		"grip": grip,
		"ruby_slot": int(g.get("ruby_slot", -1)),
		"line": line.duplicate(),
		"grip_slots": grip_slots(),
		"effects": r["effects"],
		"abilities": abilities(r["effects"]),
		"slot_info": r["slots"],
		"unique": blade if blade in UNIQUE_PARTS else (arrows if kind == "staff" and arrows in UNIQUE_PARTS else ""),      # (weapon/unique_fx.gd)
		"steps": steps,
		# (A butt's small cost, version 101: a bonus on one side, a little less damage or speed on the other. Since
		# version 121 a found head's roll and Might are `found_share`; a found grip's or butt's own are in `mods`.)
		"damage": float(b["damage"]) * DAMAGE_SHARE * (1.0 + float(mods.get("damage", 0.0))) * found_share,
		"pommel": pommel,
		"speed": float(b["speed"]) * (1.0 + float(mods.get("speed", 0.0))),
		"reach": float(b["reach"]) * (1.0 + float(mods.get("reach", 0.0))),
		"swing_move": float(b["swing_move"]) * (1.0 + float(mods.get("swing_move", 0.0))),
		"crit": BASE_CRIT + float(b["crit"]) + float(mods.get("crit", 0.0)),
		"crit_damage": BASE_CRIT_DAMAGE + float(mods.get("crit_damage", 0.0)),
		"area": float(mods.get("arc", 0.0)),
		"vs_shield": ELEMENT_BONUS if effect == "earth" else 0.0,
		"vs_flying": ELEMENT_BONUS if effect == "wind" else 0.0,
		"reload": float(mods.get("reload", 0.0)),
		"max_mana": float(mods.get("max_mana", 0.0)),
		"move_speed": float(mods.get("move_speed", 0.0)),
		"knock": 1.0 + float(mods.get("knock", 0.0)),
		"finisher_knock": float(mods.get("finisher_knock", 0.0)),
		"finisher_speed": float(mods.get("finisher_speed", 0.0)),
		"finisher_stun": float(mods.get("finisher_stun", 0.0)),
		"dodge_after": float(mods.get("dodge_after", 0.0)),
		"mana_regen": float(mods.get("mana_regen", 0.0)),
		"elements": [element] if element != "" else [],
		"combos": [],
		"hit_color": hit_color,
	}
	out["heft"] = float(b.get("heft", 1.0))
	if ranged(kind):
		out["arrows"] = arrows
		out["range"] = float(b["range"]) * (1.0 + float(mods.get("range", 0.0)))
		out["flight"] = float(b["flight"]) * (1.0 + float(mods.get("flight", 0.0)))
		# What the arrowhead or the crystal's cut does (version 101).
		var t := shot_type(kind, arrows)
		out["damage"] = float(out["damage"]) * float(t["damage"])
		out["speed"] = float(out["speed"]) * float(t["speed"])
		out["range"] = float(out["range"]) * float(t["range"])
		out["flight"] = float(out["flight"]) * float(t["flight"])
		out["pierce"] = int(t["pierce"])
		out["slow"] = float(t["slow"])
		out["slow_time"] = float(t["slow_time"])
		out["rune_mana"] = float(t["rune_mana"])
		if float(t["rune_mana"]) != 1.0:
			for a in out["abilities"]:
				if a.is_empty():
					continue
				a["mana"] = float(a["mana"]) * float(t["rune_mana"])
				if a["drain"]:
					a["turns"] = maxi(int(MANA / maxf(float(a["mana"]), 0.01)), 1)
	if kind == "hammer":
		out["impact"] = float(b["impact"]) * (1.0 + float(mods.get("impact", 0.0)))
	if kind == "staff":
		out["size"] = float(b["size"]) * (1.0 + float(mods.get("size", 0.0)))
		# What one whole chain costs (the forge shows it).
		var cost := 0.0
		for m in b["chain"]:
			cost += float(CAST_MANA.get(m, 0.0))
		out["mana"] = cost
		out["hit_color"] = CRYSTALS[arrows]["color"] if CRYSTALS.has(arrows) else Color.WHITE
	if kind == "bow":
		out["quiver"] = float(b["quiver"])
	# What a hit is worth to an ACTIVE rune, which comes round by its own clock and not by how fast you swing: half way
	# (by the square root) between this type's hit and its kind's middle one's, which is about what it was before the
	# types were put further apart.
	out["rune_damage"] = float(out["damage"]) / float(out["heft"])
	return out


## What a weapon's parts add up to (version 105): each of these a share, summed over the head's shape's `mods`, the
## grip's and the butt's own keys (a butt's damage, speed, crit and crit damage since version 101), what a found grip or
## butt gives (`found_mods`) and what a crafted one gives in its metal (`made_mods`).
const MOD_KEYS := ["damage", "speed", "crit", "crit_damage", "reach", "arc", "swing_move", "move_speed", "range", "flight", "reload",
	"size", "impact", "knock", "finisher_knock", "finisher_speed", "finisher_stun", "dodge_after", "mana_regen", "max_mana"]


static func part_mods(parts: Array) -> Dictionary:
	var out := {}
	for part in parts:
		var p: Dictionary = part
		var own: Dictionary = found_mods(p) if p.has("base") else (made_mods(p) if p.has("made") else p)
		for key in MOD_KEYS:
			if own.has(key):
				out[key] = float(out.get(key, 0.0)) + float(own[key])
	return out


static var BASE_CRIT := 0.07
static var BASE_CRIT_DAMAGE := 1.4  # Darren's lab, 24 Nov (version 57; was 1.6)

const ELEMENT_COLORS := {
	"fire": Color(1.0, 0.5, 0.2),
	"water": Color(0.35, 0.65, 1.0),
	"lightning": Color(1.0, 0.95, 0.35),
	"steam": Color(0.85, 0.9, 0.95),
	"electrified": Color(0.6, 0.85, 1.0),
}
