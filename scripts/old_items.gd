extends RefCounted
## THINGS THAT LEFT THE GAME, and what each has become. A save that still holds one, worn, in a bag, in a chest or on the
## ground, is brought up to date as it is read (save.gd), so nobody loses a piece and no other code needs to know.
##
## The Bronze scale coat and the Bronze-studded leggings (made at the anvil in versions 151 to 158). Darren, 24 December
## 2026: "Just remove it for now and have one set of bronze legs and chest, let the helmets do the change". Their pictures
## stay in art/items/bronze_small ("for now").

const NOW := {"bronze_scale_coat": "bronze_cuirass", "bronze_leggings": "bronze_legplates"}


## Does this save's text name any of them? (Nearly none does, and a world's save is long.)
static func in_text(text: String) -> bool:
	return NOW.keys().any(func(id): return text.contains("\"%s\"" % id))


## The same data with every one of them as what it is now. Where a list counts things by name, the counts are added up.
static func brought_up(data):
	if data is String:
		return NOW.get(data, data)
	if data is Array:
		return (data as Array).map(func(v): return brought_up(v))
	if data is Dictionary:
		var out := {}
		for k in data:
			var to = NOW.get(k, k)
			var v = brought_up(data[k])
			out[to] = out[to] + v if out.has(to) and out[to] is float and v is float else v
		return out
	return data
