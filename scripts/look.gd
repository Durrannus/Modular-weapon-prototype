extends RefCounted
## HOW A CHARACTER LOOKS (Darren, 23 December 2026: "Sort online coop and the character customisation for different hair
## and clothing colour etc and the ability to name a character").
##
## A LOOK is a small dictionary of plain words that a character's save keeps under "look", beside its "name":
##   {"body": "woman", "cut": "own", "hair": "black", "skin": "tan", "scarf": "moss", "shirt": ..., ...}
## Anything it does not say is as the art was approved, so a look with nothing in it, or none at all (every character
## from before this), is drawn from the approved pictures themselves.
##
## THE APPROVED FRAMES ARE NEVER CHANGED. The art thread says, for every sheet a body is drawn in, which pixels are hair,
## skin and each piece of clothing, and gives the colours and the haircuts; tools/new_art/make_looks.py packs that into
##   art/body/look/looks.json        the pieces, their colours, the haircuts
##   art/body/look/<body>.json/.bin  for each sheet: where those pixels are, and which of the sheet's colours each has
##   art/body/look/<body>_<cut>...   the same for a haircut: only the pixels that differ from today's hair
## `texture` colours a sheet ONCE, the first time a character with that look needs it, and keeps it: after that it is a
## picture like any other, and a frame of a fight costs what it always did.
##
## Whatever draws a body asks `Look.texture(rel, look)` in place of `Art.texture(rel)` (a player: `p.dressed(rel)`).

const Art := preload("res://scripts/art.gd")

const DIR := "body/look/"
const BOOK := DIR + "looks.json"
const BODIES := ["man", "woman"]
const OWN := "own"                   # the haircut and the colours as the art was approved
const NAME_MOST := 12                # letters in a character's name

static var _made := {}               # "<sheet>|<key>" -> its coloured picture
static var _lists := {}              # "<body>" or "<body>_<cut>" -> its list's index
static var baked := 0                # how many sheets have been coloured (the checks ask)


static func book() -> Dictionary:
	return Art.json(BOOK)


## The pieces of a body that can be coloured, in the screen's order: [{id, name, n (its number in the lists), of (which list of colours), lo, hi}, ...].
static func pieces(body: String) -> Array:
	return book().get("bodies", {}).get(body, {}).get("pieces", [])


## The colours a piece can have: [{id, name, ramp}, ...]; the first is "own", as the art was approved.
static func colours(body: String, piece: String) -> Array:
	for p in pieces(body):
		if str(p["id"]) == piece:
			return [{"id": OWN, "name": str(p.get("own", "As drawn")), "ramp": p.get("drawn", [])}] + (book().get("colours", {}).get(str(p["of"]), []) as Array).filter(
				func(c): return not str(c["id"]) in (p.get("not", []) as Array))
	return []


## A body's haircuts: [{id, name}, ...]; the first is "own".
static func cuts(body: String) -> Array:
	var b: Dictionary = book().get("bodies", {}).get(body, {})
	return [{"id": OWN, "name": str(b.get("own_cut", "As drawn"))}] + (b.get("cuts", []) as Array)


## A look with only what this game knows in it (a save from another version, or another computer's words, may say
## anything): {} for none. `body` is the body to take when it names none.
static func clean(look, body := "") -> Dictionary:
	if not look is Dictionary:
		return {"body": body} if body in BODIES else {}
	var d: Dictionary = look
	var who := str(d.get("body", body))
	if not who in BODIES:
		who = body if body in BODIES else BODIES[0]
	var out := {"body": who}
	if _has(cuts(who), str(d.get("cut", OWN))) and str(d.get("cut", OWN)) != OWN:
		out["cut"] = str(d["cut"])
	for p in pieces(who):
		var c := str(d.get(p["id"], OWN))
		if c != OWN and _has(colours(who, str(p["id"])), c):
			out[str(p["id"])] = c
	return out


static func _has(list: Array, id: String) -> bool:
	return list.any(func(x): return str(x["id"]) == id)


## What a look changes, in one word ("" for nothing): two looks with the same word are drawn from the same pictures.
static func key(look: Dictionary) -> String:
	var words: Array = []
	for id in look:
		if id != "body" and str(look[id]) != OWN:
			words.append("%s=%s" % [id, look[id]])
	words.sort()
	return ",".join(words)


## Another look by chance, for the same body. (The screen's own dice: nothing in a game hangs on it.)
static func by_chance(body: String, dice: RandomNumberGenerator) -> Dictionary:
	var out := {"body": body}
	var cut: Array = cuts(body)
	out["cut"] = str(cut[dice.randi() % cut.size()]["id"])
	for p in pieces(body):
		var list := colours(body, str(p["id"]))
		out[str(p["id"])] = str(list[dice.randi() % list.size()]["id"])
	return clean(out, body)


## A name as it is kept: no more than NAME_MOST letters, no spaces at its ends, nothing that is not a letter on the
## screen. "" for an empty one.
static func clean_name(words: String) -> String:
	var out := ""
	for ch in words.strip_edges():
		if ch.unicode_at(0) >= 32 and ch.unicode_at(0) != 127:
			out += ch
	return out.left(NAME_MOST).strip_edges()


# --- The pictures -----------------------------------------------------------------------------

## The sheet `rel` ("body/man_walk_down.png") as this look has it. The approved picture itself when the look changes
## nothing in it, or when the sheet has no list.
static func texture(rel: String, look: Dictionary) -> Texture2D:
	if key(look) == "":
		return Art.texture(rel)
	var name := _name(rel, look)
	if _made.has(name):
		return _made[name]
	var how := plan(rel, look)
	var img: Image = painted(how) if not (how["layers"] as Array).is_empty() else null
	if img != null:
		baked += 1
	_made[name] = ImageTexture.create_from_image(img) if img != null else Art.texture(rel)
	return _made[name]


## Forgets every coloured picture but those of these looks (the making screen tries many; a game keeps its players').
static func keep_only(looks: Array) -> void:
	var ends: Array = looks.map(func(l): return "|%s|%s" % [l.get("body", ""), key(l)])
	for name in _made.keys():
		if not ends.any(func(e): return str(name).ends_with(e)):
			_made.erase(name)


static func _index(list: String) -> Dictionary:
	if not _lists.has(list):
		_lists[list] = Art.json(DIR + list + ".json") if FileAccess.file_exists(Art.ART_DIR + DIR + list + ".json") else {}
	return _lists[list]


## What it takes to colour a sheet: {path, layers: [{file, at, bytes, count, ink}, ...]}; no layers when the look changes
## nothing in it. (Worked out on the game's own thread; `painted` may run on another.)
static func plan(rel: String, look: Dictionary) -> Dictionary:
	var out := {"path": Art.ART_DIR + rel, "layers": []}
	if key(look) == "":
		return out
	var body := str(look.get("body", BODIES[0]))
	var lists: Array = [body]
	if str(look.get("cut", OWN)) != OWN:
		lists.append("%s_%s" % [body, look["cut"]])
	for list in lists:
		var e: Dictionary = _index(list).get("sheets", {}).get(rel, {})
		if not e.is_empty():
			out["layers"].append({"file": Art.ART_DIR + DIR + str(list) + ".bin", "at": int(e["at"]), "bytes": int(e["bytes"]), "count": int(e["count"]), "ink": _inks(e["colours"], look, body)})
	return out


## The body's small sheets, everything but the weapons' and the tools': walking, dodging, lying, grabbed, the loose fists.
static func small_sheets(body: String) -> Array:
	return (_index(body).get("sheets", {}) as Dictionary).keys().filter(func(rel): return not str(rel).contains("/hand/") and not str(rel).contains("/tools/"))


## The picture of a plan, or null. Touches nothing but its plan and the files, so any thread may do it.
static func painted(what: Dictionary) -> Image:
	var img := Art.image(what["path"])
	if img == null or (what["layers"] as Array).is_empty():
		return img
	img.convert(Image.FORMAT_RGBA8)
	var px := img.get_data().to_int32_array()
	for l in what["layers"]:
		var ink: PackedInt32Array = l["ink"]
		var p := 0
		for v in _places(l["file"], l["at"], l["bytes"], l["count"]):
			p += v >> 10
			px[p] = ink[v & 1023]
	return Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, px.to_byte_array())


## Is this sheet, for this look, there already?
static func has(rel: String, look: Dictionary) -> bool:
	return Art.has_loaded(rel) if key(look) == "" else _made.has(_name(rel, look))


## Keeps a picture that was made ahead (scripts/look_ahead.gd), unless somebody could not wait for it.
static func keep(rel: String, look: Dictionary, img: Image) -> void:
	if img == null or has(rel, look):
		return
	if key(look) == "":
		Art.keep(rel, ImageTexture.create_from_image(img))
	else:
		baked += 1
		_made[_name(rel, look)] = ImageTexture.create_from_image(img)


static func _name(rel: String, look: Dictionary) -> String:
	return "%s|%s|%s" % [rel, look.get("body", ""), key(look)]


## Where a sheet's pixels are and which of its list's colours each has: one number each, how far on from the last place
## * 1024 + the colour.
static func _places(file: String, at: int, bytes: int, count: int) -> PackedInt32Array:
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null:
		return PackedInt32Array()
	f.seek(at)
	return f.get_buffer(bytes).decompress(count * 4, FileAccess.COMPRESSION_DEFLATE).to_int32_array()


## What each of a list's colours becomes, as the picture's own numbers.
static func _inks(drawn: Array, look: Dictionary, body: String) -> PackedInt32Array:
	var by_number := {}
	for p in pieces(body):
		var c := str(look.get(p["id"], OWN))
		if c == OWN:
			continue
		for k in colours(body, str(p["id"])):
			if str(k["id"]) == c:
				by_number[int(p["n"])] = [float(p["lo"]), float(p["hi"]), (k["ramp"] as Array).map(func(h): return Color(str(h)))]
	var out := PackedInt32Array()
	for d in drawn:
		var now := Color(str(d[0]))
		var to: Array = by_number.get(int(d[1]), [])
		if not to.is_empty():
			now = placed(now, to[0], to[1], to[2])
		out.append(now.to_abgr32())
	return out


## A colour as drawn, on a new ramp (dark to light): by how light it is between the piece's darkest and lightest (`lo`
## and `hi`, 0 to 255), so the painted shading stays. (The art thread's rule: the sheets of the hands and the bows have
## hundreds of shades of their own, so no colour is looked up by its name.)
static func placed(c: Color, lo: float, hi: float, ramp: Array) -> Color:
	var light := 0.299 * c.r8 + 0.587 * c.g8 + 0.114 * c.b8
	var way := clampf((light - lo) / maxf(hi - lo, 1.0), 0.0, 1.0) * float(ramp.size() - 1)
	var k := mini(int(floor(way)), ramp.size() - 1)
	var out: Color = (ramp[k] as Color).lerp(ramp[mini(k + 1, ramp.size() - 1)], way - float(k))
	out.a = c.a
	return out
