extends RefCounted
## The four role trees and their perks, as Darren settled them one by one on 23 and 24 December (the spec, kept
## current: https://claude.ai/artifact/EJD5noVFGQpbFF7c6TiSpV). They replace the trees of 12 November (version 45).
##
## HIS RULE FOR ALL OF THEM: perks give little bonuses. Your gear and parts make the build, and the perks only help it
## along. A whole tree is worth about a tenth more in an ordinary fight. So:
##   - What perks add to your damage ADDS TOGETHER and never passes a fifth (levels.gd's more()); Execution is apart.
##   - Damage a perk does by itself never crits, and a perk never makes a rune hit harder.
##   - Nothing a perk gives outlasts it: forget the perk and what it gave is gone.
##
## The shape:
##   - Eight perks a tree, one point each. One point for every level of the squad.
##   - One signature perk, three rows of two, one capstone. A row opens once you own one perk from the row above. The
##     capstone needs 6 points in its tree first.
##   - Signatures from only two trees, and one capstone, for each character. So nobody can own more than 15 perks, and
##     15 is the last level (levels.gd's LEVEL_CAP).
##   - The level belongs to the world, the tree choices to the character.
##
## Claude's choice, until Darren says otherwise: a character who walks into a world whose forge is at a lower level
## than the perks they have learnt keeps them all, but only the first so many are AWAKE there, in the order they
## were learnt (Darren, 21 November, of threads and parts: "the world's forge decides what is awake").

const TREES := ["warden", "striker", "mender", "delver"]
const TREE_NAMES := {"warden": "Warden", "striker": "Striker", "mender": "Mender", "delver": "Delver"}
const TREE_DOES := {"warden": "protect", "striker": "damage", "mender": "support", "delver": "mining, forge, finds"}

## Which row each of a tree's eight places is in: the signature, three rows of two, the capstone.
const ROWS := [0, 1, 1, 2, 2, 3, 3, 4]
const ROW_NAMES := ["Signature", "Row 2", "Row 3", "Row 4", "Capstone"]
const CAPSTONE := 4
const CAPSTONE_NEEDS := 6
const SIGNATURES := 2              # how many trees one character can be in

const TREE := {
	"warden": ["challenge", "unmoved", "bodyguard", "payback", "tempered", "shoulder_charge", "rally", "unbroken"],
	"striker": ["punish", "close_call", "flank", "keep_the_chain", "hot_streak", "third_wind", "achilles_heel", "execution"],
	"mender": ["kindle", "helping_hand", "banked_warmth", "hearth", "drift", "bolster", "flare", "mending_runes"],
	"delver": ["ore_sense", "vein_breaker", "recall", "field_anvil", "laden", "second_look", "deep_pockets", "ore_knowledge"],
}

## The perks that do something in this version of the game, a tree a line. Nobody can spend a point on any other.
const BUILT := [
	"challenge", "unmoved", "bodyguard", "payback", "tempered", "shoulder_charge", "rally", "unbroken",
	"punish", "close_call", "flank", "keep_the_chain", "hot_streak", "third_wind", "achilles_heel", "execution",
	"kindle", "helping_hand", "banked_warmth", "hearth", "drift", "bolster", "flare", "mending_runes",
	"ore_sense", "vein_breaker", "recall", "field_anvil", "laden", "second_look", "deep_pockets", "ore_knowledge",
]

const PERKS := {
	"challenge": {"name": "Challenge", "text": "Your finisher taunts every enemy it hits: they turn on you for 5 s, and their hits on you do a quarter less. Bosses turn for 3 s. Then you can't taunt again for 20 s."},
	"unmoved": {"name": "Unmoved", "text": "While you are swinging or using a rune, hits can't knock you back. They still hurt."},
	"bodyguard": {"name": "Bodyguard", "text": "Co-op only. While a friend close to you is below 20% health, you take a quarter of the damage meant for them."},
	"payback": {"name": "Payback", "text": "Every third time the same enemy hits you up close, it takes half your defence back as damage."},
	"tempered": {"name": "Tempered", "text": "When you taunt, your dodge comes straight back."},
	"shoulder_charge": {"name": "Shoulder Charge", "text": "Dodging into enemies shoves them back and taunts them, if your taunt is ready. Small ones are knocked flat for a moment, which stuns them."},
	"rally": {"name": "Rally", "text": "When your taunt ends, you and any friends close to you take 10% less damage for 5 s."},
	"unbroken": {"name": "Unbroken", "text": "A blow that would knock out you, or a friend close to you, leaves them on 1 health and untouchable for 2 s instead. Once every 2 minutes."},

	"punish": {"name": "Punish", "text": "Up to 10% more crit chance: on stunned enemies with any weapon, with a sword while you're Focused, with a bow or staff the fuller your quiver or mana, and with a hammer on a boss the fuller your Force."},
	"close_call": {"name": "Close Call", "text": "Dodge an attack at the last moment and your weapon's meter tops up: some Focus or Force, an arrow, or some mana."},
	"flank": {"name": "Flank", "text": "Your hits from behind do 5% more damage."},
	"keep_the_chain": {"name": "Keep the Chain", "text": "Dodging no longer resets your combo. Your next swing carries on where you left off."},
	"hot_streak": {"name": "Hot Streak", "text": "Each crit makes you do 2% more damage, up to 10%. It fades after 5 s without a crit."},
	"third_wind": {"name": "Third Wind", "text": "Every third finisher that hits an enemy brings your dodge straight back."},
	"achilles_heel": {"name": "Achilles Heel", "text": "Your crits slow the enemy's walking by 15% for 3 s, bosses too. Its attacks are as quick as ever."},
	"execution": {"name": "Execution", "text": "A normal enemy your finisher leaves below a quarter of its health dies. On an elite or a boss that low, your finisher does a quarter more damage."},

	"kindle": {"name": "Kindle", "text": "Your finisher knocks a Spark out of an enemy, one every 12 s at most. Whoever walks over it heals 3% of their health. It lies there for 5 s."},
	"helping_hand": {"name": "Helping Hand", "text": "Co-op only. You get knocked-out friends back up in half the time."},
	"banked_warmth": {"name": "Banked Warmth", "text": "One of your Sparks taken at full health becomes a small shield instead: 3% of their health each, up to 9%."},
	"hearth": {"name": "Hearth", "text": "Out of combat for 8 s, stand still for 2 s and a warm circle lights round you. Everyone in it heals 1% a second, and goes on healing a little for a minute after, even in a fight."},
	"drift": {"name": "Drift", "text": "Your Sparks float to whoever nearby is most hurt, and last twice as long."},
	"bolster": {"name": "Bolster", "text": "Whoever takes one of your Sparks also does 5% more damage for 6 s."},
	"flare": {"name": "Flare", "text": "Your Sparks burst when they're taken, hurting enemies close by and shoving them back."},
	"mending_runes": {"name": "Mending Runes", "text": "A friend caught in your rune heals 4%, once every 10 s each. A rune that covers no ground heals friends close to you. Alone, you heal 2% when your rune hits an enemy."},

	"ore_sense": {"name": "Ore Sense", "text": "Ore and chests near you shimmer through the rock. The whole squad sees it."},
	"vein_breaker": {"name": "Vein Breaker", "text": "Breaking a piece of ore cracks the pieces touching it, so they take half the blows."},
	"recall": {"name": "Recall", "text": "When nothing is fighting you, hold Use for 3 s to send the Memory you're carrying to the forge. A fifth of it is lost on the way."},
	"field_anvil": {"name": "Field Anvil", "text": "Set up one small anvil anywhere with the Builder's Tool. Anyone in the squad can change parts and runes at it, and you can change your Ore Knowledge there."},
	"laden": {"name": "Laden", "text": "The more Memory you carry, the harder you hit, up to 10% more. Falling still leaves half of it behind."},
	"second_look": {"name": "Second Look", "text": "When an elite or boss you have hurt drops a part, it's rolled twice and the better one drops."},
	"deep_pockets": {"name": "Deep Pockets", "text": "Your Accessory Satchel has one extra row, so three more accessories work at once."},
	"ore_knowledge": {"name": "Ore Knowledge", "text": "The first time you mine an ore, you learn what it can do for good. Pick one at the forge or a Field Anvil and it's always on. Tin: your attacks are 5% quicker. Copper: 5% more crit chance."},
}


static func known(id) -> bool:
	return id is String and PERKS.has(id)


static func built(id: String) -> bool:
	return id in BUILT


static func name_of(id: String) -> String:
	return str(PERKS.get(id, {}).get("name", id))


static func text_of(id: String) -> String:
	return str(PERKS.get(id, {}).get("text", ""))


## Which tree a perk is in ("" if there is no such perk).
static func tree_of(id: String) -> String:
	for tree in TREES:
		if id in TREE[tree]:
			return tree
	return ""


## Its row: 0 the signature, 1 to 3 the rows of two, 4 the capstone (-1 if there is no such perk).
static func row_of(id: String) -> int:
	var tree := tree_of(id)
	return int(ROWS[(TREE[tree] as Array).find(id)]) if tree != "" else -1


## How many of these perks are in a tree.
static func in_tree(perks: Array, tree: String) -> int:
	var n := 0
	for id in perks:
		if id in TREE.get(tree, []):
			n += 1
	return n


## The trees these perks' signatures are in, in the order they were learnt.
static func signatures_in(perks: Array) -> Array:
	return perks.filter(func(id): return row_of(str(id)) == 0).map(func(id): return tree_of(str(id)))


## The capstone among these perks ("" if there is none).
static func capstone_in(perks: Array) -> String:
	for id in perks:
		if row_of(str(id)) == CAPSTONE:
			return str(id)
	return ""


## Why this perk cannot be learnt by somebody who has `perks` and `points` to spend, in words; "" if it can.
## `as_if_built` leaves out the rule that a perk has to be built (the checks try the trees' shape with it).
static func why_not(id: String, perks: Array, points: int, as_if_built := false) -> String:
	if not known(id):
		return "There is no such perk."
	if id in perks:
		return "You have learnt this."
	if not built(id) and not as_if_built:
		return "Not built yet: it comes in a later version of the game."
	var tree := tree_of(id)
	var row := row_of(id)
	if row == CAPSTONE:
		var have := in_tree(perks, tree)
		if have < CAPSTONE_NEEDS:
			return "Needs %d points in this tree first (you have %d)." % [CAPSTONE_NEEDS, have]
		var other := capstone_in(perks)
		if other != "":
			return "Only one capstone is yours, and you have %s." % name_of(other)
	elif row == 0:
		var others := signatures_in(perks)
		if others.size() >= SIGNATURES:
			return "You can only follow two trees, and yours are %s and %s." % [TREE_NAMES[others[0]], TREE_NAMES[others[1]]]
	else:
		var above := false
		for other in perks:
			if tree_of(str(other)) == tree and row_of(str(other)) == row - 1:
				above = true
		if not above:
			return "Needs %s first." % name_of(str(TREE[tree][0])) if row == 1 else "Needs one perk from the row above first."
	if points <= 0:
		return "No point to spend: the squad gains one with every level."
	return ""


## A list of perks as it may be kept: only perks there are, each once, in the order they were learnt.
static func clean(list) -> Array:
	var out: Array = []
	if list is Array:
		for id in list:
			if known(id) and not (id in out):
				out.append(id)
	return out


## The trees as they are now. A character saved before them (version 160 and older) has perks of the old trees, some of
## which are gone and all of which do something else: they get every point back, once, free (Claude's choice).
const TREES_NOW := 2


## The perks a saved character still has.
static func kept(d: Dictionary) -> Array:
	return clean(d.get("perks")) if _now(d) else []


## Does this saved character have points coming back?
static func given_back(d: Dictionary) -> bool:
	return not _now(d) and d.get("perks") is Array and not (d["perks"] as Array).is_empty()


static func _now(d: Dictionary) -> bool:
	return (d.get("trees") is int or d.get("trees") is float) and int(d["trees"]) >= TREES_NOW


## The perks that are awake in a world whose forge is at `level`: the first so many, in the order they were learnt.
static func awake(perks: Array, level: int) -> Array:
	return perks.slice(0, maxi(level, 0))
