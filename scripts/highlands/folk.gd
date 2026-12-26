extends Node
## Pip, his cage, the quests and the keepers' waystone (version 46). Where they stand is folk_plan.gd's.
##
## The rules, from the Game Bible:
##   - The Slinger Roost: "Pip is locked in a hanging scrap cage in the middle; clear the camp and break the cage".
##   - Pip: "Freed, he moves to the base". His shop "sells tin and copper bars and one rotating tier 1 accessory"
##     (the accessory since version 47; buying parts waits for the anvil). He "gives the odd hint about places".
##   - The quests: "Smoke over the Canyon: find the stone-throwers' roost and free Pip... Opens his shop." Then "The
##     Scrap Crown (Pip): take the three horn pieces from the three elites." And, never required, "Light the Watch
##     (repair the Watchpost waystone with copper)".
##   - Waystones: "old keeper stones, found broken and repaired with the biome's bars (copper in the Greystone
##     Highlands). Every repaired stone links to all the others and to the forge."
##
## Claude's choices, until Darren says otherwise:
##   - The cage breaks after CAGE_BLOWS blows, by the use button or by any tool, and only once everyone who guards
##     the Roost is down.
##   - Pip waits where he dropped until nobody is near, and is then at the base, beside the cave mouth (rooms cannot
##     be built yet). The first time you speak to him there he tells you of the horn; after that he is a shop.
##   - A bar costs TIN_PRICE or COPPER_PRICE coins, a healing potion POTION_PRICE (version 70). He buys nothing yet. His one accessory (ware()) costs
##     ACCESSORY_PRICE and changes each time the forge's level rises; he will not sell you one you already have.
##   - Scrap armour (version 71): he sells the first piece you have not got (helm, then jerkin, then leg guards: armour_for()),
##     at its price in armour.gd (Armour.PRICE). Claude's choice: one piece at a time, so his rows stay few.
##   - The waystone takes what waystone_plan.gd says (5 copper bars until getting around), from the whole squad's bags (whoever uses it first). A mended
##     stone takes the whole squad to the forge, and the forge's screen takes them back. Nobody travels while an
##     enemy is after them. (Until the Watchpost had its caravan, nothing came back to live there once its stone was lit;
##     now who is there, and when, is watchpost.gd's.)
##   - The quests are the world's: they are saved with it. "Smoke over the Canyon" is there from the first moment
##     (the two quests before it, the smith's, need building). "Light the Watch" shows once the stone has been seen.
##   - Pip's words are stand-ins. The story is Darren's to write.
##   - Since version 48 the horn's quests ("The Scrap Crown", "Make the Horn", "Blow the Horn") are crown.gd's, and
##     what he says of it follows how things stand with Rattlecrown. Pip mended the horn in his shop until version 97;
##     it is made at the forge now (fix list item 11), and he says so.
##   - BRONZE (version 137, Darren's test of version 134: "i was able to buy bronze blueprint from pip without giving
##     him the rug"; the Bible: "Pip teaches bronze; it is not sold as a blueprint. Bring him a goat-hide rug"). It
##     stays in his stock as "blueprint_bronze", locked. Picked without a rug he says the Bible's line, spoken
##     (RUG_LINE), and from then on the workbench shows the rug (found "rug_asked"; stations.gd). Picked while the
##     player carries a goat-hide rug, the rug goes on his floor (found "rug", saved with the world) and he teaches
##     bronze for nothing: everybody playing learns it then, and anybody who picks it after (Claude's: the rug is the
##     world's). Learned, the character knows bronze for good (loot.gd `learn`). From version 97 to 136 he sold it
##     for BLUEPRINT_PRICE coins (the lab still lists that number; nothing reads it now).
##   - HIS ROOM (the version after base building; the Bible: "His shop stays shut until the room is done", and Darren,
##     22 December 2026: "Ok why are we building pips room? The player does that", "Yes and make it need a table and
##     chair"). The players build it from base building's pieces; helpers.gd says whether a room is his and what it
##     lacks. Met at the cave mouth he asks for it (his approved line, spoken) and camps there with his shop shut; the
##     goal on the screen is the Bible's "The little one you freed needs a place to stay". The moment a room is
##     finished he fades from the cave mouth and is in it (Claude's: nobody has to go and fetch him), stands by the
##     table, his bedroll is nobody else's, and his shop is open. Claude's rules for after: take a part of the room
##     away and the shop is shut until it is back; take his bedroll and he goes back to the cave mouth. In a world
##     where his shop was open before there were rooms it stays open (`kept_open`), and so it does when a land laid
##     out again no longer has his room; he asks all the same. The list of the room's parts is on the screen, under the
##     goal, while somebody has a piece or the Builder's Tool in hand or stands in a room with one of his things.
##   - The goat-hide rug may be laid in his room like any piece (that teaches bronze), or be given to him in his shop as
##     before: then he lays it himself.
##   - Smoke (version 47, asked for in the review of version 46: the first quest had nothing to find it by in a
##     land 350 tiles out). While Pip is caged the camp's smoke stands over the Roost, half a screen tall, and
##     while the Roost is off the screen a small far-off plume stood at the screen's edge on the Roost's side,
##     over the quest's own mark (SMOKE_SIGN, in the lab). Since version 69 that plume is off unless the lab puts it
##     back (Darren, 28 November: "only have it on the map"); the smoke is on both maps (version 59). Both go once the
##     cage is broken. The puffs are the Art builder's (art/smoke): the
##     game's greys, a pixel at a time. Looks only: nothing in the rules reads them.
##
## The rules run on the game's tick (tick()); nothing here asks any dice.

const Net := preload("res://scripts/net/net.gd")
const Art := preload("res://scripts/art.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Trade := preload("res://scripts/highlands/pips_trade.gd")
const LandMap := preload("res://scripts/highlands/land_map.gd")
const Snow := preload("res://scripts/highlands/snow.gd")
const PaintedLand := preload("res://scripts/highlands/painted_land.gd")
const ItemArt := preload("res://scripts/highlands/item_art.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Plain := preload("res://scripts/ui/plain.gd")
const Shop := preload("res://scripts/ui/shop.gd")
const Accessories := preload("res://scripts/highlands/accessories.gd")
const Armour := preload("res://scripts/highlands/armour.gd")
const Bag := preload("res://scripts/highlands/bag.gd")
const Voice := preload("res://scripts/voice.gd")
const Music := preload("res://scripts/music.gd")
const LandLight := preload("res://scripts/highlands/land_light.gd")
const Helpers := preload("res://scripts/highlands/helpers.gd")
const Wares := preload("res://scripts/highlands/pips_wares.gd")
const StonePlan := preload("res://scripts/highlands/waystone_plan.gd")
const Landing := preload("res://scripts/highlands/landing.gd")

const UNIT := Art.PIXEL
const TILE := 16.0 * UNIT
const SORT_BIAS := 14.0            # as the land's things: players sort by their middle, things by their feet
const REACH := 60.0                # how near you stand to use any of them (world units)
const SEEN := 14.0 * TILE          # a place has been found once somebody has come this near
const PIP_GOES := 760.0            # Pip leaves the Roost once nobody is this near him (farther than a corner of the screen is from its middle)
const CHEER := 1.3                 # seconds he cheers before he speaks
const OUT_PAUSE := 0.6             # the new look: seconds he stands out of the cage before he speaks
const BASE_CHEER := 1.0            # the new look: seconds he cheers at the cave mouth when the first quest is done (the strip is 0.8)
const FADE_OUT := 0.35             # a waystone's journey: the screen goes dark ...
const FADE_IN := 0.5               # ... and comes back somewhere else
const CAGE_AT := Vector2(20, -27)  # the cage's middle from the foot of its post, in art pixels (the art's README)
const DROP_AT := Vector2(20, 0)    # where Pip lands
const SMOKE_AT := Vector2(-15, -2) # where the camp's smoke rises from, from the foot of the cage's post (art pixels), if the art has no fire for it
const FIRE_AT := Vector2(-15, 6)   # where the camp's fire stands, from the foot of the cage's post (art pixels): beside it, away from the cage
## The Roost's own smoke (version 59; Darren, 25 November: "actually have big smoke coming from the camp fire when u get
## to the location"): a thick column, not the one thread it was. Five strands of the art's puffs side by side, a puff
## in each every COLUMN_EVERY seconds, that move apart as they rise: about two puffs wide at the fire, four or five
## where it breaks up, and it climbs past the top of the screen. Embers rise from the fire into it. (column())
const SMOKE_LIFE := 36.0           # seconds a puff of it lasts (the art's own plume: 13)
const COLUMN_EVERY := 0.5          # a new puff in each strand this often
const COLUMN_RISE := 7.0           # art pixels a second, so it stands about 250 art pixels tall (the art's own rises 6)
const COLUMN_SPREAD := Vector3(4.0, 1.4, 22.0)   # the side strands start this far out (art pixels), move out this much a second, up to this
const STRANDS := [[-2, 0.0], [0, 0.3], [2, 0.45], [-1, 0.6], [1, 0.8]]   # its five strands, middle 0: which, and how far into a beat it makes its puff
const COLUMN_AGES := [0.0, 1.0, 4.0]   # a puff is the art's fresh one, then opened, then wide from these ages; it breaks up for the last fifth of its life
const SMOKE_THIN := 0.4            # how much of the column shows while somebody stands in it (it is drawn over them)
## THE NEW LOOK'S SMOKE (version 134, Darren 18 December: "The smoke needs updated at pips cage area", then "Yep" to the
## art thread's light grey): its approved puffs (art/smoke/new/, tools/new_art/cut_smoke.py from
## /mnt/project-files/art/highlands-smoke-pl-v1/approved/), one picture pixel to one window pixel, 3 shapes by 7 ages of
## a puff. The column is the same (every COLUMN_ number holds, in the old art's pixels), but column() gives each puff's
## place in the new pictures' pixels (2.5 to an old one: smoke_px), so it rises and drifts a new pixel at a time; a
## puff's age picks its picture by the book's "ages_at_s" (the last ages fade out by themselves, nothing breaks up) and
## its number its shape (mod 3). With NEW_FOLK off the old puffs are drawn as before.
const NEW_SMOKE := "smoke/new/smoke.png"
const NEW_SMOKE_BOOK := "smoke/new/smoke.json"
const EMBERS := 9                  # sparks rising off the fire at a time
## The camp fire is bigger too: the Art builder's fire three times over, its stone rings run together into one hearth,
## two of them a little behind and to the sides of the first, each a beat apart (art pixels from the fire's foot).
## (A stand-in until the Art builder draws a big camp fire.)
const FIRE_MORE := [Vector2(-8, -3), Vector2(8, -2)]
const EMBER_COLS := [Color8(255, 236, 152), Color8(255, 200, 80), Color8(255, 156, 50), Color8(240, 106, 42)]   # the fire's own colours
const FACE := "folk/new/pip_portrait.png"     # (version 132; the old look's was folk/pip_portrait.png, OLD_FACE)
const OLD_FACE := "folk/pip_portrait.png"
## THE NEW LOOK'S FOLK (version 132, Darren 17 December: "We need new art for pip and the smith, alongside pips cage and
## that part of the game"; 18 December of the art thread's page: "Smith portrait has to be 3 as the beards the same",
## "The rest fine"). Pip, the smith, Pip's cage and the Roost's camp are the art thread's approved strips
## (art/folk/new/, tools/new_art/cut_folk.py from /mnt/project-files/art/highlands-folk-pl-v1/moves-v1/), one picture
## pixel to one window pixel like the players. Claude's choices: Pip and the smith face you (their front views, never
## mirrored; the side and back views wait for them to walk); out of the cage Pip stands without his pack (the break
## ends with him out, so no cheer there) and cheers once, pack on, when you first meet him at the cave mouth; the camp
## is one fire, the cooking pot, the barrel and the banner round the cage (CAMP), and its fire and pot burn on after
## Pip is free (only the tall smoke stops); the cage post, fire, pot, barrel and banner have the moor's grass over their
## feet and a shadow, as the land's things (painted_land.gd `feet_for`), and the barrel stops you. Off (NEW_FOLK false),
## the old pictures as before.
static var NEW_FOLK := true
const NEW_BOOK := "folk/new/folk.json"
const NEW_SHEET := "folk/new/folk.png"
const SMITH_FACE := "folk/new/smith_portrait.png"
## The camp round the cage: where each piece's feet may stand from the foot of the cage's post, in the new pictures'
## pixels, the first spot that fits taken (the cage hangs right of the post and Pip lands right of it: pip_cage
## "pip_lands"). The fire stands where the old one did, a little farther out for its ring of stones; the banner left of
## it, clear of its smoke. A spot fits on open, dry ground with nothing growing or standing near it, no chest and no
## other piece (`_camp_fits`); a piece with no spot that fits is left out; the fire never is (its smoke is the quest's sign).
const CAMP := [["camp_fire", [Vector2(-62, 34)]],
	["banner", [Vector2(-118, -10), Vector2(-150, 30), Vector2(-124, 72), Vector2(150, 64), Vector2(-24, 76)]],
	["barrel", [Vector2(120, -28), Vector2(150, 12), Vector2(104, 74), Vector2(-136, 40), Vector2(-112, -34)]],
	["cook_pot", [Vector2(112, 40), Vector2(70, 66), Vector2(-20, 72), Vector2(154, 52), Vector2(-132, 64)]]]
const CAMP_APART := 34.0               # how far apart two camp pieces' feet stay (new pictures' pixels)
const BARREL_SOLID := Vector2(26, 8)   # world units: what of the barrel stops you
const CAGE_SHADOW := 1.9               # the hanging cage's shadow this much darker than a still's, so it reads on grass

static var CAGE_BLOWS := 3
## Pip's prices since version 93 (they were 6, 10, 40 and 15; Darren, 1 December 2026: "things only cost like 10 in the
## shop"). Claude's numbers: with a plain chest now holding 8 to 16 coins, a bar is about a chest's worth, a potion two,
## and his accessory about five.
static var TIN_PRICE := 12
static var COPPER_PRICE := 18
static var ACCESSORY_PRICE := 60
static var POTION_PRICE := 25
static var SHOVEL_PRICE := 8      # Claude's: the shovel he sells once Nib has been won (nib.gd)
static var BLUEPRINT_PRICE := 60   # the bronze blueprint (version 97; Claude's)
static var SMOKE_SIGN := 0         # the far-off plume at the screen's edge that shows the way to the Roost: how many puffs tall (0: none;
                                   # Darren, 28 November: "take the smoke signal indicator off the game and only have it on the map")

static var ROOM_FREE := 0          # his shop stays shut until his room is finished (the lab: 1 opens it at once)
const NAME := "Pip"
## THE SMITH (version 93). Darren, 1 December 2026, after playing version 92: "cant see the smith at the forge". He was
## not in the Highlands at all: only the tutorial cave had him. The Game Bible (30 November): "he has no room and lives
## at the forge. Once freed he wanders the base area up top, so he is always easy to find." So he stands beside the cave
## mouth, the forge's door, on every land. Claude's choices: the cave's own pictures of him (art/cave/smith_idle.png,
## drawn like the players and as big as they are in the Highlands); the side of the door Pip does not camp on, two
## tiles from it; and for now he only stands there to be seen: he says nothing and cannot be used, because the six
## lines Darren approved for him belong to steps of the story that are not built.
const SMITH_ART := "cave/smith_idle.png"
const SMITH_SIZE := 0.75           # the players' size in the Highlands (highlands.gd PLAYER_SIZE), if the game does not say
const SMITH_SPOTS := [Vector2i(-2, 2), Vector2i(2, 2), Vector2i(-2, 3), Vector2i(2, 3), Vector2i(-1, 3), Vector2i(1, 3)]   # tiles from the cave mouth's, tried in turn
## Stand-ins, all of them: the story is Darren's to write.
const FREED_LINES := [
	"Out! At last. You have no idea how long I have hung in that cage.",
	"I'm Pip. I mend things. Rattlecrown's lot only break them, so I ran, and the slingers hung me up here for it.",
	"You came out of the old forge, didn't you? I know the way. Go on: I'll see you at your cave.",
]
const WAIT_LINE := "Go on, don't wait for me. I'll see you at your cave."
## (Version 136: his second line is the Bible's angry Rattlecrown goal, spoken, over two of the box's lines:
## MET_VOICES. It was "Now listen. Rattlecrown, the Scrap King, sits behind his wall and comes out for one thing only:
## his war horn.")
const MET_LINES := [
	"Made it. I'll camp here by your door for now.",
	"Argh! Rattlecrown had me strung up like a ham! Thinks he's untouchable with that shiny crown of his. Something not right about it.",
	"Get his horn off his brutes, blow it in his ugly face... and tell him Pip says hello. Oh, and I'll take my cut of the spoils.",
	"The horn is in three pieces, and three elites carry them. The big brute in the old quarry. The scrap caravan at the old Watchpost, by day. And the white hound.",
	"Bring all three to your forge and it will join them.",
	ROOM_LINE,
	ROOM_PARTS,
]
const MET_VOICES := ["", "pip_rattlecrown_goal", "pip_rattlecrown_goal", "", "", "pip_room", ""]
## His room: the approved line (voice.gd's words, spoken), and stand-ins round it.
const ROOM_LINE := "I'm not sleeping on stairs. Dig me a room, get a bed in it, and I'll open shop."
const ROOM_PARTS := "Six steps by six, shut in all round. A wooden door, a tin lantern, a hare-hide bedroll, a table and a chair."
const ROOM_NONE := "No room, no shop. That's how it goes."
const ROOM_LACKS := "You've started, I can see that. It still needs %s."
const ROOM_BROKEN := "Shop's shut. My room needs %s."
const ROOM_THANKS := "Four walls and a door that shuts! And a bed that doesn't swing. Right then: shop's open."
const RUG_THANKS := "A goat-hide rug! You're my favourite customer. Bronze is copper and tin in one fire. Watch, I'll show you."
const ROOM_AIM := "The little one you freed needs a place to stay."
const MOVE_TIME := 1.2             # seconds he takes to fade from one place and stand in the other
const SHOP_LINE := "Tin and copper bars, a red draught for your cuts, goblin scrap to wear, and how to make bronze. What do you need?"
## His blueprints, by their ids in his stock: what each teaches (loot.gd `learn`), its name and what it does.
const BLUEPRINTS := {"blueprint_bronze": {"learn": "bronze", "name": "Bronze",
	"text": "He teaches you to mix bronze bars at the smelter, from copper and tin ore. He wants a goat-hide rug for his floor."}}
const RUG := "goat_rug"            # what he wants for bronze (made at the workbench: stations.gd)
const RUG_LINE := "Hands off, that one's for my favourite customers. And you're not one... yet. A nice goat-hide rug for my floor might change my mind."

const INK := Color("#e8e4bc")
const DIM := Color("#8ba688")
const AMBER := Color("#ffc850")
const SHADE := Color(0.098, 0.078, 0.165, 0.5)
const DARK := Color("#19142a")
const SIZE := Vector2(640, 360)
const MARGIN := 10.0
const TRACK_W := 172.0             # how wide the quests' corner is


## Somebody or something that stands on the land and is drawn from a sheet of strips, its feet at its place.
class Actor extends Node2D:
	const PX := 2.0
	const LIFT := 14.0

	var sheet: Texture2D
	var strips := {}               # name -> {box: [x, y, w, h], frames, fps}
	var origin := Vector2.ZERO     # the feet, in art pixels from a frame's top left corner
	var anim := ""
	var at := 0.0                  # seconds into the strip
	var loop := true
	var flip := false
	var size := 1.0                # drawn this much of its pictures' size, about its feet (the smith: the players' size)
	var shadow := Vector2.ZERO     # half the size of a shadow under its feet, in its pictures' pixels (the painted waystone)
	var shadow_at := Vector2(3, 1) # that shadow's middle from the feet, in its pictures' pixels
	var shadow_k := 1.0            # how dark that shadow is (the hanging cage's darker: CAGE_SHADOW)
	var under := ""                # a shadow piece under the feet, as a player's (Art's "shadow_m"; version 132)
	var feet_tex: Texture2D        # the moor's grass over its foot (painted_land.gd feet_for), drawn over the picture
	var feet_at := Vector2.ZERO    # where that overlay's foot is in it
	var _shown := -1

	func play(name: String, loop_ := true, again := false) -> void:
		if name == anim and not again:
			return
		anim = name
		at = 0.0
		loop = loop_
		_shown = -1
		queue_redraw()

	func frames() -> int:
		return maxi(int(strips.get(anim, {}).get("frames", 1)), 1)

	func fps() -> float:
		return maxf(float(strips.get(anim, {}).get("fps", 1.0)), 0.01)

	func frame() -> int:
		var n := frames()
		var k := int(at * fps())
		return k % n if loop else mini(k, n - 1)

	## A strip played once has run out.
	func done() -> bool:
		return not loop and at * fps() >= float(frames())

	func step(delta: float) -> void:
		at += delta
		if frame() != _shown:
			queue_redraw()

	func face(left: bool) -> void:
		if flip != left:
			flip = left
			queue_redraw()

	func _draw() -> void:
		var s: Dictionary = strips.get(anim, {})
		if sheet == null or not s.has("box"):
			return
		var box: Array = s["box"]
		var fw := float(box[2]) / float(frames())
		_shown = frame()
		if under != "":
			Art.draw_piece(self, under, 0, Vector2(0, LIFT))
		if shadow != Vector2.ZERO:
			# the ground darkened under it, as the painted land's objects (painted_land.gd _oval): two flat tones
			draw_set_transform(Vector2(shadow_at.x * PX * size, LIFT + shadow_at.y * PX * size), 0.0, Vector2(PX, PX) * size)
			_ellipse(shadow, Color(0, 0, 0, 0.2 * shadow_k))
			_ellipse(shadow * 0.6, Color(0, 0, 0, 0.13 * shadow_k))
		draw_set_transform(Vector2(0, LIFT), 0.0, Vector2(-PX if flip else PX, PX) * size)
		draw_texture_rect_region(sheet, Rect2(-origin, Vector2(fw, float(box[3]))), Rect2(float(box[0]) + fw * float(_shown), float(box[1]), fw, float(box[3])))
		if feet_tex != null:
			draw_texture(feet_tex, -feet_at)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _ellipse(r: Vector2, c: Color) -> void:
		var pts := PackedVector2Array()
		for k in 20:
			pts.append(Vector2(cos(TAU * k / 20.0) * r.x, sin(TAU * k / 20.0) * r.y))
		draw_colored_polygon(pts, c)


## The camp's smoke: drawn over everything on the land, by the clock (folk.draw_plume).
class Plume extends Node2D:
	var folk

	func _draw() -> void:
		if folk != null:
			folk.draw_plume(self)


var game                           # the Highlands scene
var map: LandMap
var world: Node2D                  # the y-sorted layer everything stands in
var players: Array = []
var tools                          # tools.gd: the bags, and what a tool may strike
var loot                           # loot.gd: the purses, and a line for everyone
var foes                           # foes.gd: who guards the Roost (may be null)
var plan := {}                     # folk_plan.gd's

var pip := 0                       # 0 caged, 1 freed and still at the Roost, 2 at the base, 3 met there (his shop is open)
var cage_hits := 0.0             # (a tool's slow swing counts for more than one since version 141)
var stones := {}                   # waystone id -> true: mended and lit
var found := {}                    # "roost", "watch" -> true: somebody has been there
var chart = null                   # the small map in the corner (charts.gd), which the quests go under
var travel := {}                   # a journey by waystone: {to, t, moved}
var journeys := {}                 # online each player goes by themselves: player -> {to, t, moved} (version 154, Claude's choice)
var clock := 0.0
var cheer_left := 0.0
var freed_said := true
var speaking := false              # Pip's words are up
var mending := false               # the waystone's copper is going in
var told_at := -9.0
var smoke_until := INF             # no new puff over the Roost after this moment of the clock (the cage is broken)

var cage: Actor
var pip_actor: Actor
var smith: Actor                   # the forge's keeper, beside the cave mouth (version 93)
var smith_at := Vector2.INF        # his feet (world units), once found
var stone: Actor
var smoke: Plume
var fire: Actor                    # the camp fire at the smoke's foot
var fires: Array = []              # and the two behind it (FIRE_MORE; not in the new look)
var camp: Array = []               # the new look's other pieces of the Roost's camp (CAMP)
var cheer_base := 0.0              # Pip cheering at the cave mouth, the quest done (the new look)
var _new := {}                     # the new look's book (art/folk/new/folk.json "actors"), {} while it is off
var body: StaticBody2D
var pip_shape: CollisionShape2D
var _pip_tile := Vector2i(-1, -1)     # the tile shut to whoever finds a way by the tiles, because he stands there
var pip_entry := {}                # his entry in the game's interactables, once he is at the base
## His room (helpers.gd).
var room_bed := -1                 # the tile number of the bedroll he sleeps on (-1: he camps at the cave mouth)
var room_tile := Vector2i(-1, -1)  # the tile he stands on in his room
var room_ok := false               # his room is finished, as it is now
var kept_open := false             # his shop was open before there were rooms, or his room went with a land laid out again
var room_lacks: Array = []         # the list on the screen: [[words, is it done?]], [] while it is not shown
var _room_seen := -1               # build.gd's `touched` when the rooms were last looked at
var _rooms: Array = []             # and what was seen then
var _moving := 0.0                 # seconds of his fading over still to go ...
var _move_to := Vector2i(-1, -1)   # ... to this tile ((-1, -1): the cave mouth)
var _list_due := 0.0
var layer: CanvasLayer
var panel: Control
var shop


func _ready() -> void:
	body = StaticBody2D.new()
	body.collision_layer = 4       # as the land's rock (land_view.gd)
	body.collision_mask = 0
	add_child(body)
	layer = CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	panel = Control.new()
	panel.size = SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	panel.draw.connect(_draw_hud)
	shop = Shop.new()
	shop.folk = self
	add_child(shop)
	shop.closed.connect(_shop_closed)
	# The quests' corner is drawn again every frame, and put away while a screen has the game standing still (the
	# forge's, the shop, the pause menu): this node does not run then, but the tree still says when a frame is due.
	get_tree().process_frame.connect(_redraw)


# --- Where everything is (world units) ------------------------------------------------------

func has_roost() -> bool:
	return not (plan.get("roost", {}) as Dictionary).is_empty()


func has_stone() -> bool:
	return not (plan.get("stone", {}) as Dictionary).is_empty()


func cage_feet() -> Vector2:
	return (plan["roost"]["foot"] as Vector2) * UNIT


func cage_middle() -> Vector2:
	if new_look():
		return cage_feet() + _vec(_new["pip_cage"]["cage_mid"]) * Art.NEW_PX
	return cage_feet() + CAGE_AT * UNIT


## The new look's folk are in (NEW_FOLK and its pictures are there).
func new_look() -> bool:
	if NEW_FOLK and _new.is_empty() and Art.texture(NEW_SHEET) != null:
		_new = Art.json(NEW_BOOK).get("actors", {})
	return NEW_FOLK and not _new.is_empty()


static func _vec(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


## How far right of the cage's post its middle hangs (world units): where it is struck and Pip is spoken to.
func _cage_x() -> float:
	return (cage_middle() - cage_feet()).x if new_look() else DROP_AT.x * UNIT


## Where the camp's fire stands (its foot), and where its smoke rises from: the fire's own picture says how far
## above its foot (`smoke_from`, in art/smoke).
func fire_feet() -> Vector2:
	if new_look():
		return cage_feet() + (CAMP[0][1][0] as Vector2) * Art.NEW_PX
	return cage_feet() + FIRE_AT * UNIT


func smoke_feet() -> Vector2:
	if new_look():
		return fire_feet() + _vec(_new["camp_fire"].get("smoke_from", [0, -40])) * Art.NEW_PX
	var its: Dictionary = Art.json("smoke/smoke.json").get("sprites", {}).get("roost_fire", {})
	if not its.has("box"):
		return cage_feet() + SMOKE_AT * UNIT
	var o: Array = its.get("origin", [10, 17])
	var from: Array = its.get("smoke_from", [10, 7])
	return fire_feet() + Vector2(float(from[0]) - float(o[0]), float(from[1]) - float(o[1])) * UNIT


func pip_landing() -> Vector2:
	if new_look():
		return cage_feet() + _vec(_new["pip_cage"]["pip_lands"]) * Art.NEW_PX
	return cage_feet() + DROP_AT * UNIT


## Where he lives: in his room, or beside the cave mouth until he has one.
func pip_home() -> Vector2:
	return pip_camp() if room_tile.x < 0 else (Vector2(room_tile) + Vector2(0.5, 0.75)) * TILE


func pip_camp() -> Vector2:
	return (plan["pip"]["foot"] as Vector2) * UNIT


func stone_feet() -> Vector2:
	return (plan["stone"]["foot"] as Vector2) * UNIT


## Where the smith stands: beside the cave mouth, clear of the way in, of Pip's camp and of anything that grows or
## stands there. (Within two tiles of the door to each side nothing else is ever put: stations.gd keeps it clear.)
func smith_home() -> Vector2:
	if smith_at != Vector2.INF:
		return smith_at
	var pip_tile := Vector2(-99, -99)
	if plan.get("pip", {}).has("tile"):
		pip_tile = Vector2(plan["pip"]["tile"] as Vector2i)
	var pick := Vector2i(map.mouth.x - 2, map.mouth.y + 2)
	for off in SMITH_SPOTS:
		var t: Vector2i = map.mouth + (off as Vector2i)
		if _smith_fits(t, pip_tile):
			pick = t
			break
	smith_at = Vector2(pick.x * 16 + 8, pick.y * 16 + 12) * UNIT
	return smith_at


func _smith_fits(t: Vector2i, pip_tile: Vector2) -> bool:
	for y in [t.y, t.y + 1]:
		for x in [t.x - 1, t.x, t.x + 1]:
			if not map.walkable(x, y) or map.kind(x, y) == LandMap.WATER:
				return false
	if Vector2(t).distance_to(pip_tile) < 2.5 or (Vector2(t) + Vector2(0.5, 0.5)).distance_to(map.spawn) < 1.5:
		return false
	var foot := Vector2(t.x * 16 + 8, t.y * 16 + 12)
	var span := LandMap.CHUNK * LandMap.TILE_PX
	for cy in range(floori((foot.y - 24.0) / span), floori((foot.y + 24.0) / span) + 1):
		for cx in range(floori((foot.x - 24.0) / span), floori((foot.x + 24.0) / span) + 1):
			for o in map.things_in(cx, cy) + map.plants_in(cx, cy):
				if foot.distance_to(Vector2(float(o["x"]), float(o["y"]))) < 16.0:
					return false
	return true


## Where a journey to the forge ends: in front of the cave mouth, where everyone first stood.
func forge_spot() -> Vector2:
	return map.spawn * TILE


## And where a journey to the waystone ends: in front of it, or as near there as is clear (landing.gd).
func stone_spot() -> Vector2:
	return stone_feet() + Vector2(0, 30)


## Where Pip is right now (INF while he is in the cage).
func pip_at() -> Vector2:
	if pip == 1 and has_roost():
		return pip_landing()
	if pip >= 2:
		return pip_home()
	return Vector2.INF


# --- Setting up -----------------------------------------------------------------------------

## Stands the plan's things on the land. (The plan is made by the game, from the land as it was first made.)
func setup(plan_: Dictionary) -> void:
	plan = plan_
	if not has_roost():
		pip = 2                    # a land with nowhere to hang the cage (none is known): Pip is at the base from the start
	var book: Dictionary = Art.json("folk/folk.json").get("actors", {})
	var sheet := Art.texture("folk/folk.png")
	var its: Array = game.interactables if game != null and "interactables" in game else []
	var fresh := new_look()
	var nsheet := Art.texture(NEW_SHEET) if fresh else null
	if has_roost() and fresh:
		_new_roost(nsheet)
	elif has_roost():
		cage = _actor(sheet, book.get("pip_cage", {}), cage_feet())
		cage.play("idle")
		# The camp fire the smoke rises from (the Art builder's, version 48): it stands on the ground among the
		# land's things, burns while Pip is caged, and is nothing anybody bumps into.
		var its_fire: Dictionary = Art.json("smoke/smoke.json").get("sprites", {}).get("roost_fire", {})
		if its_fire.has("box"):
			for n in FIRE_MORE.size():
				var more := _actor(Art.texture("smoke/smoke.png"), {"strips": {"burn": its_fire}, "origin_feet": its_fire.get("origin", [10, 17])}, fire_feet() + (FIRE_MORE[n] as Vector2) * UNIT)
				more.play("burn")
				more.at = 0.2 * float(n + 1)
				more.flip = n == 0
				more.add_to_group("unlit")    # the fire is a light itself (version 68)
				fires.append(more)
			fire = _actor(Art.texture("smoke/smoke.png"), {"strips": {"burn": its_fire}, "origin_feet": its_fire.get("origin", [10, 17])}, fire_feet())
			fire.play("burn")
			fire.add_to_group("unlit")
	if has_roost():
		smoke = Plume.new()
		smoke.folk = self
		smoke.z_index = 41             # over everything that stands on the land, and over the rock tops
		smoke.position = smoke_feet()
		add_child(smoke)
		_solid(cage_feet(), Vector2(6, 4) * UNIT)
		_block(plan["roost"]["tile"])
		its.append({"at": cage_feet() + Vector2(_cage_x(), -6.0), "radius": REACH + 12.0, "lift": 122.0, "text": "Break the cage",
			"words": func(_i): return cage_words(), "can": func(_i): return pip == 0 and cage != null and cage.anim != "break", "use": func(i): strike_cage(i)})
		its.append({"at": pip_landing(), "radius": REACH, "lift": 72.0, "text": "Talk to Pip",
			"can": func(_i): return pip == 1 and cheer_left <= 0.0 and freed_said and pip_actor.visible, "use": func(i): talk(i)})
		if tools != null:
			# (The box reaches from the cage down to the ground under it: you strike it standing under it or beside it.)
			tools.extras.append({"box": Rect2(cage_feet() + Vector2(_cage_x() - 22.0, -84.0), Vector2(44, 84)),
				"can": func(): return pip == 0 and cage.anim != "break", "blows": func(): return int(CAGE_BLOWS),
				"strike": func(i, _at, worth := 1.0): strike_cage(i, worth)})
	if fresh:
		pip_actor = _new_actor(nsheet, "pip", pip_home())
		pip_actor.under = "shadow_s"
	else:
		pip_actor = _actor(sheet, book.get("pip", {}), pip_home())
	pip_actor.visible = false
	# The smith, beside the forge's door (version 93).
	var his := Art.texture(SMITH_ART)
	if fresh and map != null:
		smith = _new_actor(nsheet, "smith", smith_home())
		smith.under = "shadow_m"
		smith.play("idle")
		_solid(smith_home(), Vector2(12, 6))
		_block(_stands_on(smith_home()))
	elif his != null and map != null:
		var cave: Dictionary = Art.json("cave/cave.json").get("props", {}).get("smith", {})
		var idle: Dictionary = cave.get("strips", {}).get("idle", {})
		smith = _actor(his, {"strips": {"idle": {"box": [0, 0, his.get_width(), his.get_height()], "frames": int(idle.get("frames", 4)), "fps": float(idle.get("fps", 6))}},
			"origin_feet": cave.get("origin_feet", [28, 52])}, smith_home())
		smith.size = float(game.get("PLAYER_SIZE")) if game != null and game.get("PLAYER_SIZE") != null else SMITH_SIZE
		smith.play("idle")
		_solid(smith_home(), Vector2(8, 4) * UNIT * smith.size)
		_block(_stands_on(smith_home()))
	pip_entry = {"at": pip_home(), "radius": REACH, "lift": 72.0, "text": "Talk to Pip",
		"can": func(_i): return pip >= 2 and _moving <= 0.0, "use": func(i): talk(i)}
	its.append(pip_entry)
	if has_stone():
		var stood := stand_stone(stone_feet(), plan["stone"]["tile"])
		stone = stood[0]
		stone_glows = stood[1]
		its.append({"at": stone_feet() - Vector2(0, 6), "radius": REACH + 6.0, "lift": 100.0, "text": "The waystone",
			"words": func(i): return stone_words(i), "can": func(i): return not mending and not travelling(i), "use": func(i): use_stone(i)})
	_show()


## THE PAINTED WAYSTONE (version 129, the art thread's batch 2): one standing stone, so the broken, mending and mended
## states show the same picture: Claude's choice. Batch 3 (Darren: "Do all but animals", "Yes"): the lit stone has its
## own picture (the carved spiral glowing amber), never dimmed by the dark (`_glow_stone`), and in the snow both are
## the snowy pictures. Its pieces' sheet is the painted land's (art/highlands/painted/objects.png). {} when that piece
## is missing or the painted look is off.
static var PAINTED_STONE := true
var stone_glows := false          # (the painted stone has a lit picture of its own)


## Stands a waystone on the land, broken: [its Actor, has it a lit picture of its own?]. (Every stone's: waystones.gd.)
func stand_stone(feet: Vector2, tile: Vector2i) -> Array:
	var sbook: Dictionary = Art.json("waystone/waystone.json")
	var strips: Dictionary = sbook.get("sprites", {})
	var foot: Array = sbook.get("foot", [13, 46])
	var sheet := Art.texture("waystone/waystone.png")
	var painted := _painted_stone(feet)
	if not painted.is_empty():
		sheet = painted["sheet"]
		strips = painted["strips"]
		foot = painted["foot"]
	var a := _actor(sheet, {"strips": strips, "origin_feet": foot}, feet)
	if not painted.is_empty():
		a.size = Art.NEW_PX / Actor.PX
		a.shadow = painted["shadow"]
	a.play("waystone_broken")
	var solid: Array = sbook.get("solid", [18, 5])
	_solid(feet, Vector2(float(solid[0]), float(solid[1])) * UNIT)
	_block(tile)
	return [a, bool(painted.get("glows", false))]


func _painted_stone(feet: Vector2) -> Dictionary:
	if not PAINTED_STONE:
		return {}
	var objects: Dictionary = Art.json("highlands/painted/painted.json").get("objects", {})
	var e: Dictionary = objects.get("waystone", {})
	var sheet := Art.texture("highlands/painted/objects.png")
	if e.is_empty() or sheet == null:
		return {}
	var snowy := map != null and Snow.snowy_px(map, feet / UNIT)
	var plain: Dictionary = objects.get("waystone_snow", e) if snowy else e
	var lit_e: Dictionary = objects.get("waystone_lit_snow" if snowy else "waystone_lit", {})
	var glows := not lit_e.is_empty()
	var r: Array = plain["rect"]
	var strips := {}
	for name in ["waystone_broken", "waystone_repair", "waystone_repaired", "waystone_lit"]:
		strips[name] = {"box": lit_e["rect"] if name == "waystone_lit" and glows else r, "frames": 1, "fps": 1.0}
	var low: Array = e.get("low", [0, int(r[2]) - 1])
	return {"sheet": sheet, "glows": glows, "strips": strips, "foot": [int(e["stands_x"]), int(e["foot"][1])],
		"shadow": Vector2(float(int(low[1]) - int(low[0])) * 0.5 + 4.0, 5.0)}


func _actor(sheet: Texture2D, info: Dictionary, feet: Vector2) -> Actor:
	var a := Actor.new()
	a.sheet = sheet
	a.strips = info.get("strips", {})
	var o: Array = info.get("origin_feet", [0, 0])
	a.origin = Vector2(float(o[0]), float(o[1]))
	a.position = feet - Vector2(0, SORT_BIAS)
	if world != null:
		world.add_child(a)
	else:
		add_child(a)
	return a


## One of the new look's folk (art/folk/new/folk.json), drawn one picture pixel to one window pixel.
func _new_actor(sheet: Texture2D, who: String, feet: Vector2) -> Actor:
	var info: Dictionary = _new.get(who, {})
	var a := _actor(sheet, {"strips": info.get("strips", {}), "origin_feet": info.get("origin_feet", [0, 0])}, feet)
	a.size = Art.NEW_PX / Actor.PX
	return a


## The new look's Roost (version 132): the cage on its post, Pip in it, and round it the camp (CAMP), each grown into
## the ground.
func _new_roost(nsheet: Texture2D) -> void:
	cage = _new_actor(nsheet, "pip_cage", cage_feet())
	cage.play("idle")
	var mid := _vec(_new["pip_cage"]["cage_mid"])
	var wide := _vec(_new["pip_cage"].get("cage_size", [54, 90]))
	cage.shadow = Vector2(wide.x * 0.42, 5.0)        # the hanging cage's shadow on the ground under it
	cage.shadow_at = Vector2(mid.x, 2.0)
	cage.shadow_k = CAGE_SHADOW
	_grow_in(cage, "pip_cage", "idle")
	var placed: Array = []
	for piece in CAMP:
		var who := str(piece[0])
		var feet := Vector2.INF
		for spot in piece[1]:
			var at := cage_feet() + (spot as Vector2) * Art.NEW_PX
			if who == "camp_fire" or _camp_fits(at, placed):
				feet = at
				break
		if feet == Vector2.INF:
			continue
		placed.append(feet)
		var a := _new_actor(nsheet, who, feet)
		var strip := "burn" if who in ["camp_fire", "cook_pot"] else "still"
		a.play(strip)
		_grow_in(a, who, strip)
		if strip == "burn":
			a.add_to_group("unlit")      # the fire is a light itself (version 68), and so is the pot's
			a.at = 0.37 * float(camp.size())
		else:
			var cell := _vec(_new[who]["cell"])
			a.shadow = Vector2(cell.x * 0.4, 4.0)
			a.shadow_at = Vector2(1.0, 0.0)
		if who == "camp_fire":
			fire = a
		else:
			camp.append(a)
		if who == "barrel":
			_solid(feet, BARREL_SOLID)
			_block(Vector2i(floori(feet.x / TILE), floori(feet.y / TILE)))


## A camp piece may stand here (world units): open, dry ground with nothing growing or standing near it, clear of the
## cage, of where Pip lands, of the chests and of the pieces already placed.
func _camp_fits(feet: Vector2, placed: Array = []) -> bool:
	var m := feet / UNIT                               # map pixels
	var t := Vector2i(floori(m.x / 16.0), floori(m.y / 16.0))
	for y in [t.y - 1, t.y]:
		for x in [t.x - 1, t.x, t.x + 1]:
			if not map.walkable(x, y) or map.kind(x, y) == LandMap.WATER:
				return false
	if feet.distance_to(pip_landing()) < 40.0 or feet.distance_to(cage_feet()) < 30.0 or (m / 16.0).distance_to(Vector2(map.mouth)) < 4.0:
		return false
	for o in placed:
		if feet.distance_to(o) < CAMP_APART * Art.NEW_PX:
			return false
	if game != null and "chest_plan" in game:
		for c in game.chest_plan:
			if c.has("foot") and m.distance_to(c["foot"]) < 30.0:
				return false
	var span := LandMap.CHUNK * LandMap.TILE_PX
	for cy in range(floori((m.y - 24.0) / span), floori((m.y + 24.0) / span) + 1):
		for cx in range(floori((m.x - 24.0) / span), floori((m.x + 24.0) / span) + 1):
			for o in map.things_in(cx, cy):
				if m.distance_to(Vector2(float(o["x"]), float(o["y"]))) < 18.0:
					return false
			for o in map.plants_in(cx, cy):
				if m.distance_to(Vector2(float(o["x"]), float(o["y"]))) < 14.0:
					return false
	return true


## The moor's grass over a piece's foot (or a bank of snow in the snow), as the land's trees and boulders have
## (painted_land.gd `feet_for`); worked out from the first picture of the strip it stands in.
func _grow_in(a: Actor, who: String, strip: String) -> void:
	if not PaintedLand.ON or a.sheet == null:
		return
	var info: Dictionary = _new.get(who, {})
	var box: Array = info["strips"][strip]["box"]
	var cell := _vec(info["cell"])
	var img := a.sheet.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	img = img.get_region(Rect2i(int(box[0]), int(box[1]), int(cell.x), int(cell.y)))
	img.convert(Image.FORMAT_RGBA8)
	var feet := a.position + Vector2(0, SORT_BIAS)
	var snowy := map != null and Snow.snowy_px(map, feet / UNIT)
	var o := _vec(info["origin_feet"])
	var f := PaintedLand.feet_for(img, Vector2i(o), (int(feet.x) * 7 + int(feet.y) * 13) & 0xffff, snowy)
	if f.is_empty():
		return
	a.feet_tex = ImageTexture.create_from_image(f["img"])
	a.feet_at = Vector2(float(f["fx"]), float(f["fy"]))


func _solid(feet: Vector2, size: Vector2) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	shape.position = feet - Vector2(0, size.y * 0.5)
	body.add_child(shape)
	return shape


func _block(tile: Vector2i) -> void:
	if foes != null and foes.nav != null:
		foes.nav.block(tile)


## The tile Pip or the smith stands on. Their feet are narrow, but they stand in its middle, where whoever finds a way by
## the tiles walks: the test bot pushed at the smith for ever (23 December).
func _stands_on(feet: Vector2) -> Vector2i:
	return Vector2i(floori(feet.x / TILE), floori((feet.y - 1.0) / TILE))


## Pip stands there now, and no longer where he stood (a tile shut for something else as well is left to it).
func _pip_stands(feet: Vector2) -> void:
	var t := _stands_on(feet)
	if t == _pip_tile or foes == null or foes.nav == null:
		return
	if _pip_tile.x >= 0:
		foes.nav.unblock(_pip_tile)
	_pip_tile = Vector2i(-1, -1)
	if foes.nav.is_free(t):
		_pip_tile = t
		_block(t)


## Everything as the state says it is (after setting up, and after a save is read).
func _show() -> void:
	if cage != null:
		cage.play("empty" if pip >= 1 else "idle")
	if pip >= 1 and smoke_until == INF:
		smoke_until = -INF             # freed before this game was opened: the fire is long out
	if pip_actor != null:
		pip_actor.visible = pip >= 1
		if pip == 1 and has_roost():
			pip_actor.position = pip_landing() - Vector2(0, SORT_BIAS)
			pip_actor.play("bare_idle")
		elif pip >= 2:
			pip_actor.position = pip_home() - Vector2(0, SORT_BIAS)
			pip_actor.play("idle")
		if pip >= 2 and pip_shape == null:
			pip_shape = _solid(pip_home(), Vector2(10, 4) * UNIT)
		_place_pip()
	if stone != null and not mending:
		stone.play("waystone_lit" if lit("watchpost") else "waystone_broken")
		_glow_stone()
	_quiet()


## A lit waystone keeps its place: whoever lived there does not come back.
func _quiet() -> void:
	if foes == null or not has_stone() or not lit(str(plan["stone"]["id"])):
		return
	if game != null and "watchpost" in game and game.watchpost != null and game.watchpost.ok():
		return                     # (the goblin caravan comes and goes as watchpost.gd says)
	var g := int(plan["stone"].get("group", -1))
	if g >= 0:
		foes.quiet[g] = true


# --- The cage ---------------------------------------------------------------------------------

## Is everyone who guards the Roost down?
func roost_clear() -> bool:
	if not has_roost() or foes == null or not foes.on:
		return true
	var g := int(plan["roost"].get("group", -1))
	if g < 0 or g >= foes.plan.size():
		return true
	return (foes.fallen.get(g, {}) as Dictionary).size() >= (foes.plan[g]["members"] as Array).size()


func cage_words() -> String:
	return "Break the cage" if roost_clear() else "Pip's cage: clear the roost first"


## Somebody strikes the cage (the use button, or any tool). True if the blow counted. `worth`: how many of
## CAGE_BLOWS it counts for (the use button one; a tool's slow swing what tools.gd `worth` says, version 141).
func strike_cage(i: int, worth := 1.0) -> bool:
	if pip != 0 or cage == null or cage.anim == "break":
		return false
	if not roost_clear():
		_tell(i, "Clear the roost first")
		Sfx.play(game, "click", -8.0, 0.6)
		return false
	cage_hits = minf(cage_hits + worth, float(int(CAGE_BLOWS)))      # (never more than it takes: a slow swing may count past it)
	Sfx.play(game, "anvil", -12.0, 1.7)
	Sfx.play(game, "click", -6.0, 0.8)
	if cage_hits < float(int(CAGE_BLOWS)) - 0.001:
		cage.play("hit", false, true)
		return true
	# It gives way: the floor swings down and Pip drops out.
	cage.play("break", false, true)
	pip = 1
	smoke_until = clock            # the camp's fire is left to die: no new smoke
	freed_said = false
	cheer_left = -1.0              # set once the cage's own strip has shown him drop
	Sfx.play(game, "slam", -9.0, 1.4)
	Sfx.play(game, "thud", -10.0, 1.1)
	if i >= 0 and i < players.size() and is_instance_valid(players[i]):
		players[i].shake = maxf(players[i].shake, 2.0)
	return true


# --- Spoken lines (version 136, Darren: "put what we have in for now") ------------------------------

const SMITH_NAME := "Old smith"     # (the tutorial cave's name for him)
const SMITH_BY := 400.0              # online: he waits with the rest until somebody free to listen is this near
const SMITH_HEARS := 110.0          # world units: somebody this near him in the dark hears his Watchpost hint
const BOX_CHARS := 130              # a spoken line longer than this is shown over more of the speech box's lines

var smith_queue: Array = []         # the smith's lines still to say, as soon as the forge's screen is shut


## Pip, still in his cage, calls out the first time somebody finds the roost: on the line at the top of the screen,
## not in the speech box, which would stop a fight with the slingers (Claude's choice).
func _caged_call() -> void:
	if game == null:
		return
	Voice.say(game, "pip_caged")
	if loot != null:
		loot.say("Pip: \"%s\"" % Voice.text("pip_caged"), maxf(Voice.length("pip_caged") + 1.0, 4.0))


## The smith will say this line (scripts/voice.gd), once a world, as soon as nothing else is being said and the
## forge's screen is shut: the first Memory given to the forge ("smith_memory", forge_hall.gd), the Twice thread
## handed in ("smith_crown_thread"), his Watchpost hint (below). Kept in `found` as "said_<id>".
func smith_will_say(id: String) -> void:
	if found.has("said_" + id) or smith_queue.has(id) or Voice.text(id) == "":
		return
	smith_queue.append(id)


## Is there still something at the Watchpost that only shows itself at night: the cellar's door, which nobody has been
## shown yet (watchpost.gd)? On a land without it, has nobody mended the waystone there?
func _night_secret() -> bool:
	var post = game.watchpost if game != null and "watchpost" in game else null
	return not post.door_found if post != null and post.ok() and post.has_cellar() else not lit("watchpost")


func _tick_smith() -> void:
	# The first night somebody comes home to him before the Watchpost's waystone is lit, he hints at it.
	if smith != null and smith_at != Vector2.INF and LandLight.dark() and _night_secret() and _near(smith_at, SMITH_HEARS):
		smith_will_say("smith_watchpost")
	if smith_queue.is_empty() or game == null or game.ui == null or game.ui.busy() or (not Net.online() and Net.screen_up(game.get_tree())):
		return
	var to := _nearest_i(smith_at)
	if Net.online():
		# (He speaks to whoever is by him, once they are up again and have no screen open.)
		var by := range(players.size()).filter(func(i): return not players[i].input.menu and not players[i].is_down and not game.room.holds(i) and not game.is_forging(i))
		if by.is_empty():
			return
		by.sort_custom(func(a, b): return players[a].global_position.distance_to(smith_at) < players[b].global_position.distance_to(smith_at))
		to = by[0]
		if players[to].global_position.distance_to(smith_at) > SMITH_BY:
			return
	elif "hall" in game and game.hall != null and game.hall.is_open:
		return
	elif "room" in game and game.room != null and game.room.anybody():
		return                       # (he speaks once they are up again)
	var id := str(smith_queue.pop_front())
	found["said_" + id] = true
	var parts := box_lines(Voice.text(id))
	var spoken: Array = []
	for _k in parts:
		spoken.append(id)
	game.ui.say(SMITH_NAME, SMITH_FACE if new_look() else "cave/smith_portrait.png", parts, func():
		game._swallow_presses()
		game.save_now(), spoken, to)


## A long line cut for the speech box: whole sentences together, each piece at most BOX_CHARS where it can be.
static func box_lines(text: String) -> Array:
	var out: Array = []
	var now := ""
	for word in text.split(" ", false):
		var more := word if now == "" else now + " " + word
		if now != "" and more.length() > BOX_CHARS:
			out.append(now)
			now = word
			continue
		now = more
		var ends := word.ends_with(".") or word.ends_with("!") or word.ends_with("?")
		if ends and now.length() >= BOX_CHARS * 0.55:
			out.append(now)
			now = ""
	if now != "":
		out.append(now)
	return out


# --- Pip --------------------------------------------------------------------------------------

## Somebody speaks to Pip.
func talk(i: int) -> void:
	if game == null or game.ui == null:
		return
	if game.ui.busy():
		if Net.online() and i == Net.me() and not game.ui.busy_for(i):
			loot.say("Your friend is talking. Wait a moment", 2.0)
		return
	if pip == 1:
		_say([WAIT_LINE], [], Callable(), i)
	elif pip == 2:
		_say(MET_LINES, MET_VOICES, func():
			pip = 3
			if new_look():
				cheer_base = BASE_CHEER
			found["room_asked"] = true
			loot.say("Quest done: Smoke over the Canyon")
			Sfx.play(game, "pickup", -8.0, 1.0)
			game.save_now(), i)
	elif pip >= 3 and (Net.online() or not shop.is_open):
		if _shaft_seen():
			found["shaft_warned"] = true
			_say(SHAFT_LINES, [], func(): game.save_now(), i)
		elif not shop_open():
			_say(room_words(), [], Callable(), i)
		elif room_bed >= 0 and not found.has("room_thanks"):
			found["room_thanks"] = true
			_say([ROOM_THANKS], [], func(): shop.open(i), i)
		elif room_bed < 0 and not found.has("room_asked"):
			found["room_asked"] = true
			_say([ROOM_LINE, ROOM_PARTS], ["pip_room", ""], func(): shop.open(i), i)
		else:
			shop.open(i)


## The Old Quarry's boarded shaft (deep_quarry.gd). The Bible: "Pip warns about it": once, the first time he is spoken to
## after somebody has seen it, while what lives down there is still there. (Claude's words, not voiced.)
const SHAFT_LINES := ["You saw the boarded shaft at the old quarry? Leave it boarded. Something long lives under there, and it goes through stone like I go through soup.",
	"If you must go down, go with bronze in your hands. Nothing less breaks that rock. Nothing less hurts what's behind it."]


func _shaft_seen() -> bool:
	return "deep" in game and game.deep != null and game.deep.warns() and not found.has("shaft_warned")


# --- His room (helpers.gd) --------------------------------------------------------------------

## The players' building (build.gd), or null.
func _homes():
	return game.homes if game != null and "homes" in game else null


## Is his shop open? Not until he has a room, and not while a part of it is missing.
func shop_open() -> bool:
	return pip >= 3 and (ROOM_FREE >= 1 or kept_open or room_bed >= 0 and room_ok)


## What he says while his shop is shut: what the room still needs.
func room_words() -> Array:
	var homes = _homes()
	if homes != null and room_bed >= 0:
		return [ROOM_BROKEN % Helpers.missing_words("pip", Helpers.look(homes, "pip", homes.tile_at(room_bed)))]
	var best := Helpers.started(_rooms)
	if best.is_empty():
		return [ROOM_NONE, ROOM_PARTS]
	return [ROOM_LACKS % Helpers.missing_words("pip", best)]


func _tick_room(delta: float) -> void:
	var homes = _homes()
	if homes == null or pip < 3:
		room_lacks = []
		return
	if _moving > 0.0:
		var was := _moving
		_moving = maxf(_moving - delta, 0.0)
		if was > MOVE_TIME * 0.5 and _moving <= MOVE_TIME * 0.5:
			room_tile = _move_to
			_place_pip()
			if room_tile.x >= 0:
				cheer_base = BASE_CHEER
				Sfx.play(game, "pickup", -8.0, 1.0)
		if pip_actor != null:
			pip_actor.modulate.a = absf(_moving / (MOVE_TIME * 0.5) - 1.0)
	elif int(homes.touched) != _room_seen:
		_look_at_rooms(homes)
	_list_due -= delta
	if _list_due <= 0.0:
		_list_due = 0.25
		room_lacks = _list(homes)


## Something was built, taken down or dug: is there a room for him, and is his own still whole?
func _look_at_rooms(homes) -> void:
	var opening := _room_seen < 0 and room_bed >= 0        # (the world was just opened, with him in his room)
	_room_seen = int(homes.touched)
	_rooms = Helpers.rooms(homes, "pip")
	var home := Helpers.home(_rooms, room_bed)
	room_ok = not home.is_empty()
	if room_ok:
		var new_room := room_bed < 0
		room_bed = int(home["bed"])
		homes.lived_in = {room_bed: NAME}
		if room_tile.x < 0 or not (home["tiles"] as Dictionary).has(homes.key(room_tile)) or homes.stands(room_tile):
			var to := Helpers.stand(homes, home)
			_go_to(homes, to if to.x >= 0 else homes.tile_at(room_bed), opening)
		if new_room:
			loot.say("Pip's room is done. He is moving in, and his shop is open.")
			game.save_now()
		if int(home["special"]) >= 0 and not found.has("rug"):
			_take_rug()
			cheer_base = BASE_CHEER
			loot.say("Pip teaches you bronze: the smelter mixes bronze bars now.")
			if game.ui != null and not game.ui.busy():
				_say([RUG_THANKS], [], Callable(), _nearest_i(pip_at()))
			game.save_now()
		return
	# (A land laid out again spoiled his room, not the players: he goes on selling.)
	if opening and "relaid" in game and bool(game.relaid):
		kept_open = true
	if room_bed >= 0 and str((homes.things.get(room_bed, {}) as Dictionary).get("id", "")) != "bedroll":
		# His bed is gone: back to the cave mouth.
		room_bed = -1
		homes.lived_in = {}
		_go_to(homes, Vector2i(-1, -1), opening)


func _go_to(homes, tile: Vector2i, now: bool) -> void:
	homes.standers = {homes.key(tile): true} if tile.x >= 0 else {}
	if now:
		room_tile = tile
		_place_pip()
		return
	_move_to = tile
	_moving = MOVE_TIME


## He, what stops you at his feet, and where he is spoken to, all where he lives.
func _place_pip() -> void:
	if pip < 2:
		return
	if pip_actor != null:
		pip_actor.position = pip_home() - Vector2(0, SORT_BIAS)
	if pip_shape != null:
		pip_shape.position = pip_home() - Vector2(0, 2.0 * UNIT)
		_pip_stands(pip_home())
	if not pip_entry.is_empty():
		pip_entry["at"] = pip_home()


## The goat-hide rug is on his floor: everybody playing knows bronze.
func _take_rug() -> void:
	found["rug"] = true
	for k in loot.purses.size():
		for id in BLUEPRINTS:
			loot.learn(k, str(BLUEPRINTS[id]["learn"]))


## He lays the rug he was given in his room, on the free floor nearest to where he stands. (Nothing if there is none.)
func _lay_rug() -> void:
	var homes = _homes()
	if homes == null or not room_ok or room_bed < 0:
		return
	var tiles: Array = (Helpers.look(homes, "pip", homes.tile_at(room_bed))["tiles"] as Dictionary).keys()
	var from := Vector2(room_tile)
	tiles.sort_custom(func(a, b):
		var da := Vector2(homes.tile_at(int(a))).distance_to(from)
		var db := Vector2(homes.tile_at(int(b))).distance_to(from)
		return da < db or da == db and int(a) < int(b))
	for k in tiles:
		if tiles.has(int(k) + 1) and homes.put(RUG, homes.tile_at(int(k))) == "":
			return


## The list of his room's parts for the screen: [] unless somebody is at it. While his shop waits for the room: with a
## piece or the Builder's Tool in hand, or in a closed room with one of his things. Where it is open without a room:
## only in a closed room with a bedroll in it.
func _list(homes) -> Array:
	if shop_open() and not (kept_open and room_bed < 0):
		return []
	var show := false
	var room := {}
	for i in players.size():
		if not is_instance_valid(players[i]):
			continue
		var tile: Vector2i = homes.tile_of(players[i].global_position)
		for r in _rooms:
			if (r["tiles"] as Dictionary).has(homes.key(tile)) and (not kept_open or (r["done"] as Dictionary).has("bedroll")):
				show = true
				room = r
		if not kept_open and str(homes._held(i)) != "":
			show = true
	if not show:
		return []
	if room.is_empty():
		room = Helpers.started(_rooms)
	return Helpers.parts("pip").map(func(p): return [str(Helpers.WORDS[p][0]), (room.get("done", {}) as Dictionary).has(p)])


## `to` (online): the one player it is said to (cave_ui.gd `whose`), -1 both.
func _say(lines: Array, spoken: Array, done := Callable(), to := -1) -> void:
	speaking = true
	game.ui.say(NAME, FACE if new_look() else OLD_FACE, lines, func():
		speaking = false
		game._swallow_presses()
		if done.is_valid():
			done.call(), spoken, to)


func _shop_closed(_i: int) -> void:
	if game != null:
		game._swallow_presses()
		game.save_after_screen()


## The one accessory Pip has for sale ("" in a game with no Accessory Satchel). Which one comes from the world's
## number and the forge's level, so it changes each time the squad levels up and is the same for everyone.
func ware() -> String:
	if game == null or not ("gear" in game) or game.gear == null or map == null:
		return ""
	var level := int(game.levels.level) if "levels" in game and game.levels != null else 0
	return str(Accessories.POOL[posmod(int(map.seed_value) + level, Accessories.POOL.size())])


## The second accessory, once Rattlecrown has been beaten ("after the boss: two accessories"): half the list on from the
## first, so it is never the same one. "" before.
func second_ware() -> String:
	var first := ware()
	if first == "" or not Wares.after_boss(self):
		return ""
	var n: int = Accessories.POOL.size()
	return str(Accessories.POOL[(Accessories.POOL.find(first) + n / 2) % n])


## The piece of scrap armour player i is offered: the first of Armour.ORDER they have not got ("" if they have all).
func armour_for(i: int) -> String:
	if game == null or not ("gear" in game) or game.gear == null:
		return ""
	for id in Armour.ORDER:
		if not game.gear.owns_piece(i, str(id)):
			return str(id)
	return ""


## What he says as his shop opens. The second time it does, once in a world, he tells of the stone by the Quarry (the
## Bible's approved line, spoken), unless it is mended by then.
const STONE_TIP := "There's an old stone out by the quarry. Fix it and you won't wear your boots out."

func greeting(i: int) -> String:
	if not found.has("shop_seen"):
		found["shop_seen"] = true
		return SHOP_LINE
	if not found.has("stone_tip") and _ways() != null and _ways().by_id("quarry") != null and not lit("quarry"):
		found["stone_tip"] = true
		if not Net.away(i):
			Voice.say(game, "pip_waystone")
		return STONE_TIP
	var want: String = game.errands.greeting(i) if game != null and "errands" in game and game.errands != null else ""
	if want != "":
		return want
	return SHOP_LINE


## What a thing costs at Pip's.
func price(item: String) -> int:
	if BLUEPRINTS.has(item):
		return 0                  # (a goat-hide rug, not coins: version 137)
	if Accessories.has(item):
		return int(ACCESSORY_PRICE)
	if Armour.has(item):
		return int(Armour.PRICE.get(item, 0))
	if item == "potion":
		return int(POTION_PRICE)
	if item == "shovel":
		return int(SHOVEL_PRICE)
	if Wares.has(item):
		return Wares.price(item)
	return int(TIN_PRICE) if item == "tin_bar" else int(COPPER_PRICE)


## What his shop's screen may ask of him online (scripts/net/net.gd `act`): on both computers, on the same tick.
const NET_NAME := "folk"
const NET_ACTS := ["buy", "sell_part", "asked"]
var said_next := ""            # what he says to what was just bought, where it is more than his usual line


## Player i sells him a spare part (pips_trade.gd): ["" or why not, what he says to it].
func sell_part(i: int, item: String) -> Array:
	var why := Trade.sell(self, i, item)
	return [why, game.errands.sold_words() if why == "" else ""]


## Player i asks him what to do next: about the Scrap Crown, and asked again what else he would like (errands.gd).
func asked(i: int) -> String:
	var his := crown_words(i)
	var other: String = game.errands.asked(i, his) if game != null and "errands" in game and game.errands != null else ""
	return other if other != "" else his


## Player i buys one. "" if they did; otherwise why not, in words.
func buy(i: int, item: String) -> String:
	said_next = ""
	if loot == null or tools == null or i < 0 or i >= loot.purses.size():
		return "Nobody is there to buy."
	var purse = loot.purses[i]
	var cost := price(item)
	if BLUEPRINTS.has(item):
		var what := str(BLUEPRINTS[item]["learn"])
		if loot.knows(i, what):
			return "You know it already."
		if not found.has("rug"):
			if tools.bag_of(i).count(RUG) < 1:
				found["rug_asked"] = true
				if game != null:
					Voice.say(game, "pip_bronze")
				return RUG_LINE
			tools.bag_of(i).take(RUG, 1)
			_take_rug()
			_lay_rug()
		loot.learn(i, what)
		return ""
	if Accessories.has(item) and loot.owns(i, item):
		return "You have one. A second would do nothing more."
	if Armour.has(item) and game != null and "gear" in game and game.gear != null and game.gear.owns_piece(i, item):
		return "You have one. A second would do nothing more."
	if item == "shovel" and tools.bag_of(i).count(item) > 0:
		return "You have one. A second would do nothing more."
	if Wares.has(item) and Wares.owns(self, i, item):
		return "You have one. A second would do nothing more."
	if Wares.SEWN.has(item):
		var lacks: String = Wares.lacks(tools.bag_of(i), item)
		if lacks != "":
			return "Bring him %s." % lacks
		Wares.sew(self, i, item)
		if "errands" in game and game.errands != null and game.errands.sewed(i):
			said_next = str(game.errands.PIP["hide_done"])
		return ""
	if int(purse.coins) < cost:
		return "That is %d coins. You have %d." % [cost, int(purse.coins)]
	if item == "cache_map":           # (nothing to carry: the cross goes on everybody's map)
		if not Wares.maps(self) or not Wares.mark(self):
			return "He knows of no more."
		purse.coins = int(purse.coins) - cost
		return ""
	if tools.bag_of(i).room(item) < 1:
		return "Your inventory is full."
	purse.coins = int(purse.coins) - cost
	tools.bag_of(i).add(item, 1)
	if Accessories.has(item) and game != null and "gear" in game and game.gear != null:
		game.gear.nudge(i)
	return ""


## Does he offer player i a shovel? Once Nib has been won or a cache found some other way (nib.gd: the Dowsing Rod, his
## own map), to whoever has none.
func shovel_for(i: int) -> bool:
	var den = game.den if game != null and "den" in game else null
	return den != null and den.nib != null and (den.nib.won or den.nib.crosses().size() > 0 or Wares.maps(self)) and tools != null and tools.bag_of(i).count("shovel") < 1


## The blueprints player i is offered: those that teach what they do not know yet.
func blueprints_for(i: int) -> Array:
	var out: Array = []
	if loot == null:
		return out
	for id in BLUEPRINTS:
		if not loot.knows(i, str(BLUEPRINTS[id]["learn"])):
			out.append(str(id))
	return out


## What a thing in his stock is called, and one line about it.
static func ware_name(item: String) -> String:
	if Wares.SEWN.has(item):
		return str(Wares.SEWN[item]["name"])
	return str(BLUEPRINTS[item]["name"]) if BLUEPRINTS.has(item) else Bag.name_of(item)


static func ware_text(item: String) -> String:
	if BLUEPRINTS.has(item):
		return str(BLUEPRINTS[item]["text"])
	if Wares.SEWN.has(item):
		return str(Wares.SEWN[item]["text"])
	if Armour.has(item):
		return "%s Defence %d." % [Armour.text_of(item), Armour.defence_of(item)]
	return Bag.text_of(item)


## How many of the Warhorn's three pieces the squad has (the most any one of them carries in their inventory).
func pieces() -> int:
	var n := 0
	if loot != null:
		for i in loot.purses.size():
			n = maxi(n, loot.pieces_of(i).size())
	return n


## Rattlecrown's side of things (crown.gd), where the game has it.
func crown():
	return game.crown if game != null and "crown" in game and game.crown != null and game.crown.ok() else null


## Pip, asked about the horn by player i: where the pieces they lack are, or what to do with the horn.
func crown_words(i: int) -> String:
	var his = crown()
	if his != null and his.horn:
		if his.gate_open:
			if his.yard != null and his.yard.all_pulled():
				return "His door stands open. Walk in on him. His three best come at you first, and then the king himself."
			return "His gate stands open. Beat each room to open the next. Three of them hide a lever: pull all three and his own door opens."
		return "It is mended, and it is loud. His gate is far to the %s: follow the lanterns up the cut way, and blow it at the gate." % his.side_word()
	var kept := {}
	if loot != null and i >= 0 and i < loot.purses.size():
		for name in loot.pieces_of(i):
			kept[name] = true
	var lacks: Array = []
	if not kept.has("horn_body"):
		lacks.append("The body: the big brute in the old quarry has it.")
	if not kept.has("horn_bell"):
		lacks.append("The bell: the scrap caravan has it. It camps at the old Watchpost by day.")
	if not kept.has("horn_mouthpiece"):
		lacks.append("The mouthpiece: the white hound has it, deep in its den in the snow.")
	if lacks.is_empty():
		if his != null:
			return "That is all three! Take them to your forge with %d tin bars and %d copper bars, and it will join them into the horn." % [int(his.MEND_TIN), int(his.MEND_COPPER)]
		return "That is all three! Your forge could join them, in a land with a Scrap King to call."
	if his != null and int(his.beaten) > 0:
		# (Said shorter: by now you know where they are.)
		var short: Array = []
		for pair in [["horn_body", "the body from the quarry brute"], ["horn_bell", "the bell from the caravan at the Watchpost"], ["horn_mouthpiece", "the mouthpiece from the white hound"]]:
			if not kept.has(pair[0]):
				short.append(pair[1])
		var last := str(short.pop_back())
		return "The horn cracked when he fell. For another go I need %s again." % (last if short.is_empty() else ", ".join(short) + " and " + last)
	return " ".join(lacks)


# --- The waystone ----------------------------------------------------------------------------

func lit(id: String) -> bool:
	return bool(stones.get(id, false))


## The game's other waystones (waystones.gd), or null.
func _ways():
	return game.waystones if game != null and "waystones" in game else null


## What the Watchpost's stone takes to mend (waystone_plan.gd: by how far from the forge it stands).
func stone_needs() -> Dictionary:
	return StonePlan.cost(str(plan["stone"]["id"]), plan["stone"]["tile"])


func stone_words(_i: int) -> String:
	if not has_stone():
		return ""
	if lit(str(plan["stone"]["id"])):
		return _ways().leave_words(str(plan["stone"]["id"])) if _ways() != null else "Travel to the forge"
	return "Mend the waystone: %s" % StonePlan.words(stone_needs(), Bag, ", ")


func use_stone(i: int) -> void:
	if not has_stone() or mending or travelling(i):
		return
	if not lit(str(plan["stone"]["id"])):
		mend(i)
	elif _ways() != null:
		_ways().leave(str(plan["stone"]["id"]), i)
	else:
		go(forge_spot(), i)


## Player i mends the waystone with what the squad carries (their own things first). False if there is not enough.
func mend(i: int) -> bool:
	if not has_stone() or lit(str(plan["stone"]["id"])):
		return false
	var need := stone_needs()
	if not StonePlan.pay(tools, players, i, need):
		loot.say("Not enough yet. %s" % StonePlan.have_words(tools, players, need, Bag))
		Sfx.play(game, "click", -8.0, 0.6)
		return false
	stones[str(plan["stone"]["id"])] = true
	found["watch"] = true
	mending = true
	stone.play("waystone_repair", false, true)
	if _ways() != null:
		_ways().lit_up(stone_feet())      # (its sounds, and the map's fog clearing round it)
	else:
		Sfx.play(game, "anvil", -8.0, 1.2)
		Music.sting(game, "sting_waystone")     # (version 136)
		Sfx.play(game, "pickup", -10.0, 0.8)
	loot.say("Quest done: Light the Watch")
	_quiet()
	if game != null:
		game.save_now()
	return true


## Why nobody can travel right now, in words ("" if they can).
## (Online each player goes by themselves, so it is only what hunts near them that keeps them.)
func cannot_travel(i := 0) -> String:
	if travelling(i):
		return "Already on the way"
	if foes != null:
		for k in foes.packs:
			if foes.packs[k].hunting() and (not Net.online() or _pack_near(foes.packs[k], i)):
				return "Not while enemies are after you"
	return ""


const HUNTED_NEAR := 30.0          # tiles: online, how near one of a hunting pack must be to keep you from travelling


func _pack_near(pack, i: int) -> bool:
	return pack.members.any(func(m): return is_instance_valid(m) and not m.dead and m.global_position.distance_to(players[i].global_position) < HUNTED_NEAR * TILE)


## The whole squad goes to a place by waystone. False (and a word why) if they cannot. (Online: player i alone.)
func go(to: Vector2, i := 0) -> bool:
	var why := cannot_travel(i)
	if why != "":
		_tell(i, why)
		Sfx.play(game, "click", -8.0, 0.6)
		return false
	if Net.online():
		journeys[i] = {"to": to, "t": 0.0, "moved": false}
		if Net.away(i):
			return true
	else:
		travel = {"to": to, "t": 0.0, "moved": false}
	if game != null and game.ui != null:
		game.ui.fade_color = DARK
		game.ui.fade_out(FADE_OUT)
	Sfx.play(game, "pickup", -9.0, 0.6)
	return true


## From the forge's screen: to a waystone (with more than one lit, the player chooses which).
func go_to_stone(i := 0) -> bool:
	if _ways() != null:
		return _ways().leave("forge", i)
	if not has_stone() or not lit(str(plan["stone"]["id"])):
		return false
	return go(stone_spot(), i)


## Is any waystone lit, so that the forge can send the squad to it?
func any_stone_lit() -> bool:
	return _ways().any_lit() if _ways() != null else has_stone() and lit(str(plan["stone"]["id"]))


## Is player i on a journey?
func travelling(i := 0) -> bool:
	return not travel.is_empty() or journeys.has(i)


## Online: player i's own journey, as `travel` is the squad's at home. Everybody has a landing place of their own, so
## two who go to one stone do not end up on top of each other.
func _tick_journeys(delta: float) -> void:
	for i in journeys.keys():
		var j: Dictionary = journeys[i]
		var p = players[i]
		j["t"] = float(j["t"]) + delta
		if not bool(j["moved"]) and float(j["t"]) >= FADE_OUT:
			j["moved"] = true
			if not p.is_down:
				p.global_position = Landing.places(game, j["to"], players.size())[i]
				p.velocity = Vector2.ZERO
				p.reset_physics_interpolation()
			if not Net.away(i):
				game.rig.snap()
				game.land.jumped()
				game.ui.fade_in(FADE_IN)
				Sfx.play(game, "anvil", -14.0, 1.9)
		if float(j["t"]) >= FADE_OUT + FADE_IN:
			journeys.erase(i)


func _arrive() -> void:
	var n := 0
	for p in players:
		if is_instance_valid(p):
			n += 1
	# (Version 146: on open ground beside the stone, not behind whatever happens to stand in front of it: landing.gd.)
	var spots: Array = Landing.places(game, travel["to"], n)
	var k := 0
	for p in players:
		if not is_instance_valid(p):
			continue
		p.global_position = spots[k]
		p.velocity = Vector2.ZERO
		p.reset_physics_interpolation()
		k += 1
	if game != null:
		game.rig.snap()
		game.land.jumped()          # (version 145: covered until it is painted; `prime` stood the game still meanwhile)
		game._swallow_presses()
		if game.ui != null:
			game.ui.fade_in(FADE_IN)
	Sfx.play(game, "anvil", -14.0, 1.9)


# --- Once a tick -----------------------------------------------------------------------------

func tick(delta: float) -> void:
	clock += delta
	_tick_quests(delta)
	_tick_smith()
	_tick_room(delta)
	for a in [cage, pip_actor, stone, fire, smith] + fires + camp:
		if a != null:
			a.step(delta)
	for f in [fire] + fires:
		if f != null:
			f.visible = smoke_until == INF or new_look()   # (once the cage is broken the old fire is left to die; the new camp's burns on)
	if smoke != null:
		smoke.visible = smoking()
		if smoke.visible:
			if smoke_near():
				smoke.queue_redraw()
			# Nobody is lost in it: while somebody stands in the column it thins to see-through (looks only).
			var thin := 1.0 if players.any(func(q): return is_instance_valid(q) and in_smoke(q.global_position)) else 0.0
			smoke.modulate.a = move_toward(smoke.modulate.a, lerpf(1.0, SMOKE_THIN, thin), delta * 3.0)
	# A journey: dark, somewhere else, light.
	_tick_journeys(delta)
	if not travel.is_empty():
		travel["t"] = float(travel["t"]) + delta
		if not bool(travel["moved"]) and float(travel["t"]) >= FADE_OUT:
			travel["moved"] = true
			_arrive()
		if float(travel["t"]) >= FADE_OUT + FADE_IN:
			travel = {}
	# What has been found.
	if has_roost() and not found.has("roost") and _near(cage_feet(), SEEN):
		found["roost"] = true
		if pip == 0:
			_caged_call()
	if has_stone() and not found.has("watch") and _near(stone_feet(), SEEN):
		found["watch"] = true
	# The cage.
	if cage != null:
		if cage.anim == "hit" and cage.done():
			cage.play("idle")
		elif cage.anim == "break" and cage.done():
			cage.play("empty")
			pip_actor.position = pip_landing() - Vector2(0, SORT_BIAS)
			pip_actor.visible = true
			if new_look():
				# (the cage's own strip showed him climb out, without his pack: he stands a moment before he speaks)
				pip_actor.play("bare_idle")
				cheer_left = OUT_PAUSE
			else:
				pip_actor.play("cheer")
				cheer_left = CHEER
	# Pip.
	if pip == 1 and pip_actor != null and pip_actor.visible:
		if cheer_left > 0.0:
			cheer_left -= delta
			if cheer_left <= 0.0:
				cheer_left = 0.0
				pip_actor.play("bare_idle")
		elif not freed_said and game != null and game.ui != null and not game.ui.busy():
			freed_said = true
			_say(FREED_LINES, ["pip_freed", "", ""], func():
				loot.say("Pip is free. Meet him at the cave mouth.")
				game.save_now(), _nearest_i(pip_at()))
		elif freed_said and not speaking and not _near(pip_landing(), PIP_GOES):
			pip = 2
			_show()
	if pip >= 1 and pip_actor != null and pip_actor.visible and cheer_left <= 0.0:
		var at := pip_at()
		var who = _nearest(at)
		if who != null and at.distance_to(who.global_position) < 150.0 and not new_look():
			pip_actor.face(who.global_position.x < at.x)   # (the old pictures face right; the new ones face you)
		var idle := "bare_idle" if pip == 1 else "idle"
		if cheer_base > 0.0:
			cheer_base -= delta
			pip_actor.play("cheer", false)
		elif speaking:
			pip_actor.play("talk" if pip >= 2 else idle)
		elif pip >= 2 and fmod(clock, 11.0) < 2.6 and (who == null or at.distance_to(who.global_position) > 90.0):
			pip_actor.play("work")
		else:
			pip_actor.play(idle)
	# The waystone.
	if stone != null and mending and stone.done():
		mending = false
		stone.play("waystone_lit")
		_glow_stone()


## The painted lit waystone's spiral is a light of its own (batch 3): never dimmed by the dark while it is lit.
func _glow_stone() -> void:
	if stone != null:
		glow(stone, stone_glows)


func glow(a: Actor, glows: bool) -> void:
	if not glows:
		return
	if a.anim == "waystone_lit":
		if not a.is_in_group("unlit"):
			a.add_to_group("unlit")
			a.modulate = Color.WHITE
	elif a.is_in_group("unlit"):
		a.remove_from_group("unlit")


func _near(at: Vector2, far: float) -> bool:
	for p in players:
		if is_instance_valid(p) and p.global_position.distance_to(at) < far:
			return true
	return false


func _nearest(at: Vector2):
	var best = null
	var best_d := INF
	for p in players:
		if is_instance_valid(p) and p.global_position.distance_to(at) < best_d:
			best = p
			best_d = p.global_position.distance_to(at)
	return best


## Which player that is (-1: nobody).
func _nearest_i(at: Vector2) -> int:
	return players.find(_nearest(at))


## A few words over a player's head, not more than once in a while.
func _tell(i: int, words: String) -> void:
	if clock - told_at < 1.2 or i < 0 or i >= players.size() or not is_instance_valid(players[i]):
		return
	told_at = clock
	players[i]._label(words.to_upper(), INK)


# --- Looks only: the smoke over the Roost ------------------------------------------------------

## Is there still smoke over the Roost? (Until the last puff made before the cage broke has gone.)
func smoking() -> bool:
	return has_roost() and clock - smoke_until < SMOKE_LIFE


## The puffs of a plume, oldest first: [[where from its foot (art pixels), which of the art's four ages, mirrored]].
## `life` is how long a puff lasts, `until` the last moment one was made. The art's own rules (smoke.json, "plume"):
## a new puff every second, rising 6 pixels a second, drifting 1.5 with a pixel of sway, always on whole pixels,
## every other one mirrored. A taller plume keeps each age for the same share of a puff's life.
func puffs(now: float, life: float, until := INF) -> Array:
	var rules: Dictionary = Art.json("smoke/smoke.json").get("plume", {})
	var every := maxf(float(rules.get("spawn_every_s", 1.0)), 0.1)
	var rise := float(rules.get("rise_px_per_s", 6.0))
	var drift := float(rules.get("drift_px_per_s", 1.5))
	var sway := float(rules.get("sway_px", 1.0))
	var ages: Array = rules.get("frame_at_s", [0, 3, 7, 11])
	var stretch := life / maxf(float(rules.get("life_s", 13.0)), 0.1)
	var out: Array = []
	var newest := int(floor(minf(now, until) / every))
	var oldest := int(floor((now - life) / every)) + 1
	for k in range(oldest, newest + 1):
		var age := now - float(k) * every
		if age < 0.0 or age >= life:
			continue
		var frame := 0
		for j in ages.size():
			if age >= float(ages[j]) * stretch:
				frame = j
		var at := Vector2(-drift * age + sway * sin(age * 0.6 + float(k) * 2.4), -rise * age).round()
		out.append([at, frame, posmod(k, 2) == 1])
	return out


## Draws them, the newest last. `px` is the size of one art pixel there.
func _draw_puffs(ci: CanvasItem, foot: Vector2, px: float, list: Array) -> void:
	var tex := Art.texture("smoke/smoke.png")
	var info: Dictionary = Art.json("smoke/smoke.json").get("sprites", {}).get("smoke_puff", {})
	if tex == null or not info.has("box"):
		return
	var box: Array = info["box"]
	var one: Array = info.get("frame", [18, 14])
	var mid: Array = info.get("origin", [9, 7])
	var size := Vector2(float(one[0]), float(one[1]))
	for p in list:
		ci.draw_set_transform(foot + (p[0] as Vector2) * px, 0.0, Vector2(-px if bool(p[2]) else px, px))
		ci.draw_texture_rect_region(tex, Rect2(Vector2(-float(mid[0]), -float(mid[1])), size), Rect2(float(box[0]) + size.x * float(int(p[1])), float(box[1]), size.x, size.y))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Can any of the column be on the screen? (About 130 puffs are placed and drawn for it, so only then.)
func smoke_near() -> bool:
	if smoke == null or not smoke.is_inside_tree():
		return false
	var on := smoke.get_global_transform_with_canvas()
	var tall := (COLUMN_RISE * SMOKE_LIFE + 40.0) * UNIT
	var out := (1.5 * SMOKE_LIFE + COLUMN_SPREAD.z + 40.0) * UNIT
	return smoke.get_viewport_rect().grow(32.0).intersects(on * Rect2(-out, -tall, out * 2.0, tall + 40.0 * UNIT))


func draw_plume(ci: CanvasItem) -> void:
	# Embers first, under the smoke: while the fire burns, a few sparks in its own colours go up off it, a pixel each,
	# and die out within about 20 pixels.
	if smoke_until == INF:
		for k in EMBERS:
			var t := fposmod(clock * 0.7 + float(k) / float(EMBERS) + 0.37 * float(k * k % 5), 1.0)
			var up := t * (14.0 + float(k % 3) * 4.0)
			var at := Vector2(roundf(sin(float(k) * 1.7 + clock * 1.3) * (1.5 + t * 3.0)), -roundf(up) + 4.0)
			var col: Color = EMBER_COLS[mini(int(t * 4.0), 3)]
			ci.draw_rect(Rect2(at * UNIT, Vector2(UNIT, UNIT)), Color(col, 1.0 - t * 0.6))
	if smoke_book().is_empty():
		_draw_puffs(ci, Vector2.ZERO, UNIT, column(clock, smoke_until))
	else:
		_draw_new_puffs(ci, column(clock, smoke_until))


## The new look's puffs (version 134): each where column() puts it, in the new pictures' pixels, its age's picture
## from its shape's row, mirrored about its middle every other one, the newest last.
func _draw_new_puffs(ci: CanvasItem, list: Array) -> void:
	var book := smoke_book()
	var tex := Art.texture(NEW_SMOKE)
	var cell := _vec(book.get("cell", [62, 44]))
	var mid := _vec(book.get("origin", [31, 22]))
	var px := Art.NEW_PX
	for p in list:
		ci.draw_set_transform((p[0] as Vector2) * px, 0.0, Vector2(-px if bool(p[2]) else px, px))
		ci.draw_texture_rect_region(tex, Rect2(-mid, cell), Rect2(cell.x * float(int(p[1])), cell.y * float(int(p[3])), cell.x, cell.y))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Is this spot (world units) in the Roost's column, or just round it?
func in_smoke(at: Vector2) -> bool:
	var d := (at - smoke_feet()) / UNIT
	var lean := 1.5 * SMOKE_LIFE * clampf(-d.y / (COLUMN_RISE * SMOKE_LIFE), 0.0, 1.0)
	return d.y < 16.0 and d.y > -COLUMN_RISE * SMOKE_LIFE and d.x > -lean - COLUMN_SPREAD.z - 12.0 and d.x < -lean + COLUMN_SPREAD.z + 12.0


## The new look's smoke book ({} while the old puffs are drawn: NEW_FOLK off, or no new sheet). (version 134)
func smoke_book() -> Dictionary:
	if not new_look():
		return {}
	var b: Dictionary = Art.json(NEW_SMOKE_BOOK)
	return b if b.has("ages_at_s") and Art.texture(NEW_SMOKE) != null else {}


## World units to one of column()'s pixels: a new picture's pixel in the new look, the old art's (UNIT) in the old.
func smoke_px() -> float:
	return UNIT if smoke_book().is_empty() else Art.NEW_PX


## The Roost's column (see SMOKE_LIFE): [[where from its foot (smoke_px pixels), which age's picture, mirrored, which
## shape]], the oldest and highest first. Five strands, each its own puffs a part of a beat apart; now and then a side
## strand leaves out a puff, so the edges are ragged. `until` is the last moment a puff was made (the cage broken). The
## old look's puffs have four ages (COLUMN_AGES, breaking up for the last fifth) and one shape; the new look's
## (version 134) the book's ages and three shapes.
func column(now: float, until := INF) -> Array:
	var rules: Dictionary = Art.json("smoke/smoke.json").get("plume", {})
	var drift := float(rules.get("drift_px_per_s", 1.5))
	var sway := float(rules.get("sway_px", 1.0))
	var ages: Array = smoke_book().get("ages_at_s", [])
	var up := UNIT / smoke_px()       # (1 in the old look, 2.5 in the new)
	var all: Array = []
	var newest := ceili(minf(now, until) / COLUMN_EVERY)
	var oldest := floori((now - SMOKE_LIFE) / COLUMN_EVERY) - 1
	for k in range(oldest, newest + 1):
		for s in STRANDS:              # (in the order their puffs are made, so the list comes out oldest first)
			var j: int = s[0]
			var made := float(k) * COLUMN_EVERY + COLUMN_EVERY * float(s[1])
			var age := now - made
			if age < 0.0 or age >= SMOKE_LIFE or made > until:
				continue
			if j != 0 and posmod(k * 7 + j * 3, 5 if absi(j) == 1 else 3) == 0:
				continue
			var frame := 0
			if not ages.is_empty():
				for n in ages.size():
					if age >= float(ages[n]):
						frame = n
			else:
				frame = 3 if age >= SMOKE_LIFE * 0.8 else 0
				if frame == 0:
					for n in COLUMN_AGES.size():
						if age >= float(COLUMN_AGES[n]):
							frame = n
			var out := float(j) * 0.5 * minf(COLUMN_SPREAD.x + COLUMN_SPREAD.y * age, COLUMN_SPREAD.z)
			var at := (Vector2(out - drift * age + sway * sin(age * 0.6 + float(k) * 2.4 + float(j)), -COLUMN_RISE * age) * up).round()
			all.append([at, frame, posmod(k + j, 2) == 1, posmod(k, 3)])
	return all


## Where the far-off plume stands on the screen (art pixels), or [] when there is none: Pip is out, or the Roost's
## own smoke can be seen. It stands at the edge of the screen on the Roost's side, clear of the bars, the quests
## and the belts.
func smoke_sign() -> Array:
	if int(SMOKE_SIGN) < 1 or pip != 0 or not has_roost():
		return []
	# (Not while its foot, or the top of the plume, is on the screen.)
	return edge_spot(smoke_feet(), sign_height(), Rect2(-40.0, 0.0, SIZE.x + 80.0, SIZE.y + COLUMN_RISE * SMOKE_LIFE - 20.0))


## Where a far-off sign for a place on the land stands on the screen (art pixels), or [] when the place is in `seen`
## (the part of the screen, and round it, where the place itself shows). It stands at the edge of the screen on the
## place's side, `tall` high, clear of the bars, the quests and the belts.
func edge_spot(place: Vector2, tall: float, seen: Rect2) -> Array:
	if game == null or not ("rig" in game) or game.rig == null:
		return []
	var mid: Vector2 = game.rig.camera.get_screen_center_position()
	var to: Vector2 = (place - mid) / Art.VIEW_UNIT + SIZE * 0.5
	if seen.has_point(to):
		return []
	var box := Rect2(18.0, 6.0 + tall, SIZE.x - 36.0, SIZE.y - (6.0 + tall) - 20.0)
	var from := SIZE * 0.5
	var dir := (to - from).normalized()
	var far := INF
	if dir.x > 0.001:
		far = minf(far, (box.end.x - from.x) / dir.x)
	elif dir.x < -0.001:
		far = minf(far, (box.position.x - from.x) / dir.x)
	if dir.y > 0.001:
		far = minf(far, (box.end.y - from.y) / dir.y)
	elif dir.y < -0.001:
		far = minf(far, (box.position.y - from.y) / dir.y)
	if far == INF:
		return []
	var at := (from + dir * far).round()
	# What sits in the corners (the bars, the quests, the belts) keeps its room: by a top corner the plume slides
	# along its edge of the screen, towards the middle, until it is clear of them; by a bottom corner (the belts and
	# the swing path) it rises above them, so it never stands in their band (version 52, after the project's review).
	var on_side := absf(at.x - box.position.x) < 0.5 or absf(at.x - box.end.x) < 0.5
	for again in 2:
		for r: Rect2 in hud_corners():
			var low := r.get_center().y > SIZE.y * 0.5
			if low and at.y + 18.0 >= r.position.y and at.x + 12.0 > r.position.x - 16.0 and at.x - 12.0 < r.end.x + 16.0:
				at.y = r.position.y - 19.0
				continue
			if not Rect2(at.x - 12.0, at.y - tall, 24.0, tall + 18.0).intersects(r):
				continue
			if on_side:
				at.y = r.end.y + tall + 1.0
			else:
				at.x = r.end.x + 13.0 if r.get_center().x < SIZE.x * 0.5 else r.position.x - 13.0
	return [at.round()]


## How far above its foot the far-off plume reaches (art pixels): a puff a second, each a little higher.
func sign_height() -> float:
	var rules: Dictionary = Art.json("smoke/smoke.json").get("plume", {})
	return float(rules.get("rise_px_per_s", 6.0)) * maxf(float(int(SMOKE_SIGN)) - 1.0, 0.0) + 14.0


## Where the quests are listed, as a box (empty when there are none). `names`: the box of their names alone.
func track_rect(names := false) -> Rect2:
	if Hud.fresh(players.size()):
		return aim_rect()
	var pix := Art.font(Art.TEXT)
	var h := 0.0
	for q in quests():
		h += (17.0 if names else 17.0 + 12.0 * float(Shop.lines_of(pix, str(q["text"]), Art.TEXT_SIZE, TRACK_W - 12.0).size()) + 3.0) + 3.0
	return Rect2(track_at(), Vector2(TRACK_W, maxf(h - 3.0, 0.0)))


## A PANEL OF THE HUD NEVER HIDES A FOE IN A FIGHT (version 70, after the project's review of version 69, where the
## quest list covered one of Rattlecrown's elites). During a boss fight the quest list is put away: the fight's own
## line at the top says what to do. Otherwise, while a foe that is fighting stands under it, the list shrinks to its
## quests' names, and if one stands under those too it goes; it comes back a moment (QUESTS_BACK) after the foe has
## moved. "all", "names" or "none".
const QUESTS_BACK := 1.0
var _quests_mode := "all"
var _quests_held := 0.0

func quests_shown() -> String:
	return _quests_mode


func _tick_quests(delta: float) -> void:
	var want := "all"
	var c = crown()
	if c != null and c.fighting():
		want = "none"
	elif Hud.fresh(players.size()):
		# (The new look's one line has no shorter form: it goes while a foe in a fight is under it.)
		if aim() != "" and _covers(aim_rect(), foe_boxes()):
			want = "none"
	elif not quests().is_empty():
		var boxes := foe_boxes()
		if not boxes.is_empty():
			if _covers(track_rect(true), boxes):
				want = "none"
			elif _covers(track_rect(), boxes):
				want = "names"
	var rank := {"all": 0, "names": 1, "none": 2}
	if int(rank[want]) >= int(rank[_quests_mode]):
		_quests_mode = want
		_quests_held = QUESTS_BACK
	else:
		_quests_held -= delta
		if _quests_held <= 0.0:
			_quests_mode = want
			_quests_held = QUESTS_BACK


## Where on the screen every foe that is fighting stands, as boxes round their bodies (screen pixels).
func foe_boxes() -> Array:
	var out: Array = []
	if game == null or not ("rig" in game) or game.rig == null:
		return out
	var mid: Vector2 = game.rig.camera.get_screen_center_position()
	for e in game.get_tree().get_nodes_in_group("highlands_foes"):
		if not is_instance_valid(e) or e.dead or not e.fighting():
			continue
		var at: Vector2 = (e.global_position - mid) / Art.VIEW_UNIT + SIZE * 0.5
		var r: float = float(e.radius) / Art.VIEW_UNIT + 4.0
		out.append(Rect2(at - Vector2(r, r * 2.6), Vector2(r * 2.0, r * 3.6)))
	return out


static func _covers(panel_box: Rect2, boxes: Array) -> bool:
	if panel_box.size.y <= 0.0:
		return false
	for b: Rect2 in boxes:
		if panel_box.intersects(b):
			return true
	return false


## The corners of the screen that are spoken for: each player's bars above and belt below, and the quests.
func hud_corners() -> Array:
	var out: Array = [Rect2(0.0, 0.0, 216.0, 74.0), Rect2(0.0, 262.0, 276.0, 98.0)]
	if Hud.fresh(players.size()):
		# The new look (version 92): the health plate top left, and the two bars at the bottom centre.
		var n: int = Hud.actives(players[mini(Hud.lead(), players.size() - 1)])
		var bars: Rect2 = Hud.equip_plate(n)
		if n > 0:
			bars = bars.merge(Hud.ability_plate(n))
		out = [Rect2(0.0, 0.0, 182.0, 58.0), Rect2(bars.position.x - 8.0, bars.position.y - 30.0, bars.size.x + 16.0, SIZE.y - bars.position.y + 30.0)]
	if players.size() > 1 and not Hud.fresh(players.size()):
		out.append(Rect2(SIZE.x - 216.0, 0.0, 216.0, 74.0))
		out.append(Rect2(SIZE.x - 276.0, 262.0, 276.0, 98.0))
	if chart != null and is_instance_valid(chart):
		out.append((chart.rect() as Rect2).grow(5.0))
		if chart.day_shown():
			out.append((chart.day_rect() as Rect2).grow(3.0))
	var track := track_rect()
	if track.size.y > 0.0:
		out.append(track.grow(4.0))
	if list_rect().size.y > 0.0:
		out.append(list_rect().grow(4.0))
	return out


# --- The quests ------------------------------------------------------------------------------

## What the squad has to do, for the corner of the screen: [{id, name, text}].
func quests() -> Array:
	var out: Array = []
	if pip < 3:
		var text := "Follow the smoke to the stone-throwers' roost and free Pip." if has_roost() else "Find the stone-throwers' roost and free Pip."
		if pip == 0 and found.has("roost") or pip == 1 and not freed_said:
			text = "Clear the roost and break Pip's cage."
		elif pip >= 1:
			text = "Pip is on his way to your cave. Meet him at the cave mouth."
		out.append({"id": "smoke", "name": "Smoke over the Canyon", "text": text})
	elif crown() != null:
		# The Scrap Crown, Mend the Horn, Blow the Horn: crown.gd says which it is.
		var q: Dictionary = crown().quest(pieces())
		if not q.is_empty():
			out.append(q)
	elif pip >= 3:
		var n := pieces()
		var text := "Take the Rusted Warhorn's three pieces from the three elites: %d of 3." % n
		if n >= 3:
			text = "You have all three pieces of the Warhorn. Making it is not built in this land."
		out.append({"id": "crown", "name": "The Scrap Crown", "text": text})
	if pip >= 3 and not shop_open():
		var best := Helpers.started(_rooms)
		out.push_front({"id": "room", "name": "A Place to Stay", "text": "Pip needs a room: %s." % Helpers.missing_words("pip", best)})
	if has_stone() and found.has("watch") and not lit(str(plan["stone"]["id"])):
		out.append({"id": "watch", "name": "Light the Watch", "text": "Mend the waystone at the Keeper's Watchpost: %s." \
			% StonePlan.count_words(tools, players, stone_needs(), Bag)})
	if game != null and "pages" in game and game.pages != null and not game.pages.quest().is_empty():
		out.append(game.pages.quest())
	if game != null and "levels" in game and game.levels != null and not game.levels.trees_wait.quest().is_empty():
		out.append(game.levels.trees_wait.quest())
	return out


# --- What is saved (with the world) ---------------------------------------------------------

func world_data() -> Dictionary:
	var seen: Array = found.keys()
	seen.sort()
	var mended: Array = []
	for id in stones:
		if bool(stones[id]):
			mended.append(str(id))
	mended.sort()
	return {"folk": {"pip": pip, "stones": mended, "found": seen, "room": room_bed, "kept_open": kept_open}}


func set_world_data(d) -> void:
	var f = (d as Dictionary).get("folk") if d is Dictionary else null
	pip = 0
	stones = {}
	found = {}
	cage_hits = 0
	room_bed = -1
	room_tile = Vector2i(-1, -1)
	room_ok = false
	kept_open = false
	_room_seen = -1
	_rooms = []
	_moving = 0.0
	if f is Dictionary:
		if f.get("pip") is int or f.get("pip") is float:
			pip = clampi(int(f["pip"]), 0, 3)
		if pip == 1:
			pip = 2               # he has had time to walk
		if pip >= 3 and not f.has("room"):
			kept_open = true      # (a world from before there were rooms: his shop was open)
		if pip >= 3 and (f.get("room") is int or f.get("room") is float):
			room_bed = int(f["room"])
		if f.get("kept_open") is bool:
			kept_open = f["kept_open"]
		if f.get("stones") is Array:
			for id in f["stones"]:
				if id is String:
					stones[id] = true
		if f.get("found") is Array:
			for name in f["found"]:
				if name is String:
					found[name] = true
	if not has_roost():
		pip = maxi(pip, 2)
	freed_said = true
	cheer_left = 0.0
	mending = false
	_show()


# --- Looks only: the quests, in the corner ---------------------------------------------------

func _redraw() -> void:
	panel.visible = not Net.screen_up(get_tree())
	if panel.visible:
		panel.queue_redraw()


## THE GOAL TRACKER (version 92, the new look: one player). Darren's mock-up shows ONE aim on a solid plate under the
## small map, and his Bible lines of 1 December are the words: "Follow the smoke on the horizon.", "Find a way into
## the Scrapyard.", "Defeat Rattlecrown." (plain wording; the horn's own tasks and Pip's waystone tip are never on the
## tracker). The steps between those that the game has and the Bible's list does not are Claude's words, as short.
## "": nothing to show (Rattlecrown beaten: what the Bible's later lines send you to is not built).
func aim() -> String:
	if pip < 3:
		if pip == 0 and found.has("roost") or pip == 1 and not freed_said:
			return "Clear the roost and break Pip's cage."
		if pip >= 1:
			return "Meet Pip at the cave mouth."
		return "Follow the smoke on the horizon." if has_roost() else "Find the stone-throwers' roost."
	var c = crown()
	var q: Dictionary = c.quest(pieces()) if c != null else {}
	# (His room first; never in the way of a fight with Rattlecrown that is open, or of what he left.)
	if not shop_open() and (c == null or not (c.gate_open or c.fighting() or str(q.get("id", "")) in ["hoard", "twice"])):
		return ROOM_AIM
	if c == null:
		return "Find a way into the Scrapyard."
	if q.is_empty():
		return game.light_on.AIM if game != null and "light_on" in game and game.light_on != null and game.light_on.leads() else ""
	if str(q["id"]) == "hoard":
		return "Open the King's hoard."
	if str(q["id"]) == "twice":      # (version 124: his rings, until they are handed in)
		return "Return to the forge."      # (the Bible's line; not what he wore, so the smith's shock at the thread stays)
	if str(q["id"]) == "horn" and (c.gate_open or c.fighting()):
		return "Defeat Rattlecrown."
	# (Somebody has a point, and the trees are shut until the smith has his journal: trees_wait.gd.)
	var journal: String = game.levels.trees_wait.aim() if game != null and "levels" in game and game.levels != null else ""
	return journal if journal != "" else "Find a way into the Scrapyard."


const AIM_ROOM := 118.0            # how wide the aim's words may run before they go onto a second line

## The aim's words as the plate shows them, a line each.
func aim_lines() -> Array:
	var words := aim()
	return Shop.lines_of(Art.font(Art.TEXT), words, Art.TEXT_SIZE, AIM_ROOM) if words != "" else []


## The aim's plate: under the small map (and its day strip), its right edge on the map's frame. No size: no aim.
func aim_rect() -> Rect2:
	var top := 10.0
	var right := SIZE.x - MARGIN + 3.0
	if chart != null and is_instance_valid(chart):
		var r: Rect2 = chart.rect()
		top = r.end.y + 3.0 + 4.0
		if chart.day_shown():
			top = (chart.day_rect() as Rect2).end.y + 1.0 + 4.0
		right = r.end.x + 3.0
	var lines := aim_lines()
	if lines.is_empty():
		return Rect2(right, top, 0.0, 0.0)
	var pix := Art.font(Art.TEXT)
	var w := 0.0
	for l in lines:
		w = maxf(w, pix.get_string_size(str(l), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE).x)
	w = floorf(w) + 22.0
	return Rect2(right - w, top, w, 8.0 + 12.0 * float(lines.size()))


## Is the forge room (forge_room.gd) where the goal would be on the screen?
func _room_there() -> bool:
	return game != null and "room" in game and game.room != null and game.room.over_map()


func _draw_aim() -> void:
	if _quests_mode == "none":
		return
	var lines := aim_lines()
	if lines.is_empty():
		return
	if Hud.covered or _room_there():      # (version 135: it hides while a menu is open)
		return
	# The no-plates look (version 135): the words on a soft shade, a pale diamond before them.
	var r := aim_rect()
	Plain.shade(panel, r, 90.0 / 255.0)
	Plain.diamond(panel, r.position + Vector2(8, 8), 3.0, Plain.HEAD)
	for n in lines.size():
		Plain.text(panel, r.position + Vector2(15, 2.0 + 12.0 * float(n)), str(lines[n]))
	_draw_list()


## The list of Pip's room's parts, under the goal while somebody is at it (`_list`): no size when it is not shown.
func list_rect() -> Rect2:
	if room_lacks.is_empty() or not Hud.fresh(players.size()):
		return Rect2()
	var w := Plain.width("PIP'S ROOM", "bold")
	for row in room_lacks:
		w = maxf(w, 13.0 + Plain.width(str(row[0])))
	w = ceilf(w) + 14.0
	var over := aim_rect()
	return Rect2(over.end.x - w, over.end.y + 4.0, w, 19.0 + 12.0 * float(room_lacks.size()))


func _draw_list() -> void:
	var r := list_rect()
	if r.size.y <= 0.0:
		return
	Plain.shade(panel, r, 120.0 / 255.0)
	Plain.text(panel, r.position + Vector2(7, 2), "PIP'S ROOM", "bold", Plain.BRONZE_HEAD)
	for n in room_lacks.size():
		var done := bool(room_lacks[n][1])
		var at := r.position + Vector2(7.0, 17.0 + 12.0 * float(n))
		# (A tick when it is there, an empty box while it is not: not told by the colour alone.)
		if done:
			for px in [[0, 4], [1, 5], [2, 6], [3, 5], [4, 4], [5, 3], [6, 2]]:
				panel.draw_rect(Rect2(at + Vector2(float(px[0]), float(px[1])), Vector2(1, 2)), Plain.TEAL_WORD)
		else:
			panel.draw_rect(Rect2(at + Vector2(0.5, 2.5), Vector2(6, 6)), Plain.DIM, false, 1.0)
		Plain.text(panel, at + Vector2(12, 0), str(room_lacks[n][0]), "text", Plain.TEAL_WORD if done else Plain.CREAM)


## Where the quests are listed: the top right corner, or under the second player's bars; under the small map
## when there is one (version 56).
func track_at() -> Vector2:
	if Hud.fresh(players.size()):
		return aim_rect().position
	if chart != null and is_instance_valid(chart):
		var r: Rect2 = chart.rect()
		if chart.day_shown():
			r = r.merge(chart.day_rect())       # (the day strip under it: version 73)
		return Vector2(SIZE.x - MARGIN - TRACK_W, r.end.y + 9.0)
	return Vector2(SIZE.x - MARGIN - TRACK_W, 10.0 if players.size() < 2 else 78.0)


func _draw_hud() -> void:
	if game != null and game.ui != null and (game.ui.busy() or game.ui.fade > 0.5):
		return
	var sign := smoke_sign()
	if not sign.is_empty():
		# The quest's own mark under it says what the smoke is for: it is the way to "Smoke over the Canyon".
		var its := Art.texture("hud/objective_mark.png")
		if its != null:
			panel.draw_texture(its, (sign[0] as Vector2) + Vector2(-floorf(its.get_width() * 0.5), 9.0))
		_draw_puffs(panel, sign[0], 1.0, puffs(clock, float(int(SMOKE_SIGN))))
	# "Blow the Horn": the quest's mark alone stands at the screen's edge on the side of where the horn is wanted
	# next (the way in, then the gate, then the throne), until that place is on the screen.
	var horn_at: Vector2 = crown().sign_target() if crown() != null and pip >= 3 else Vector2.INF
	if horn_at != Vector2.INF:
		var spot := edge_spot(horn_at, 0.0, Rect2(Vector2.ZERO, SIZE))
		var its := Art.texture("hud/objective_mark.png")
		if not spot.is_empty() and its != null:
			panel.draw_texture(its, (spot[0] as Vector2) + Vector2(-floorf(its.get_width() * 0.5), 2.0 + roundf(sin(clock * 3.0))))
	var silk := Art.font("Silkscreen-Regular")
	var pix := Art.font(Art.TEXT)
	if Hud.fresh(players.size()):
		_draw_aim()
		return
	var at := track_at()
	if _quests_mode == "none" or _room_there():
		return
	for q in quests():
		var lines: Array = Shop.lines_of(pix, str(q["text"]), Art.TEXT_SIZE, TRACK_W - 12.0) if _quests_mode == "all" else []
		var h := 17.0 + (12.0 * float(lines.size()) + 3.0 if not lines.is_empty() else 0.0)
		panel.draw_rect(Rect2(at, Vector2(TRACK_W, h)), Art.shade(SHADE))
		var mark := Art.texture("hud/objective_mark.png")
		if mark != null:
			panel.draw_texture(mark, at + Vector2(5, 4))
		else:
			panel.draw_colored_polygon(PackedVector2Array([at + Vector2(6, 8.5), at + Vector2(9, 5.5), at + Vector2(12, 8.5), at + Vector2(9, 11.5)]), AMBER)
		panel.draw_string(silk, at + Vector2(16, 12), str(q["name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, AMBER)
		for n in lines.size():
			panel.draw_string(pix, at + Vector2(6, 25.0 + 12.0 * float(n)), str(lines[n]), HORIZONTAL_ALIGNMENT_LEFT, -1, Art.TEXT_SIZE, INK)
		at.y += h + 3.0
