extends RefCounted
## THE JOIN CODE: every address a friend could reach this computer at, in one short code to send them.
##
## Until now the host read out one address and had to know which one was right (the internet one, the home network's,
## a VPN's). A code holds all of them, and the joining computer tries each in turn. A friend can also send THEIRS
## back: the host's computer then knocks at the friend's door itself, which is what lets the friend in through a
## router or a Windows Firewall that turns strangers away (session.gd, `let_in`).
##
## No other computer is asked anything for this: the internet address comes from the home's own router, the others
## from this computer.
##
## HOW IT IS WRITTEN: bytes, five bits to a letter (the letters and digits that nobody mistakes for one another), in
## groups of four. First which addresses are there, then each old-style address (four bytes), then one byte to catch a
## slip. The first part ends there and is enough by itself (it is what somebody types on a Steam Deck); after it, if
## this computer has a new-style (IPv6) address, that one follows with a check of its own.

const PortOpener := preload("res://scripts/net/port_opener.gd")

const LETTERS := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
const FORM := 1                    # which way of writing this is (the top three bits)
const INTERNET := 1
const HOME := 2
const VPN := 4
const PORT := 8                    # two bytes of port follow (only when it is not the usual one)


## The code for these addresses. `v`: {"internet": "81.2.69.160" or "", "home": "192.168.1.20" or "", "vpn": "" , "six": "2a00:..." or ""}.
## "" if there is no address at all.
static func make(v: Dictionary, port: int, usual: int) -> String:
	var head := 0
	var body := PackedByteArray()
	for pair in [[INTERNET, "internet"], [HOME, "home"], [VPN, "vpn"]]:
		var four := _four(str(v.get(pair[1], "")))
		if not four.is_empty():
			head |= int(pair[0])
			body.append_array(four)
	if port != usual:
		head |= PORT
		body.append(port >> 8)
		body.append(port & 255)
	var six := _six(str(v.get("six", "")))
	if head & (INTERNET | HOME | VPN) == 0 and six.is_empty():
		return ""
	var first := PackedByteArray([FORM << 5 | head])
	first.append_array(body)
	first.append(_check(first))
	var out := _letters(first)
	if not six.is_empty():
		six.append(_check(six))
		out += _letters(six)
	return _grouped(out)


## What a code (or a plain address) says: {"ok": bool, "why": "", "port": 24565, "internet": "", "home": "", "vpn": "",
## "six": "", "plain": ""}. `plain` is an address somebody typed as it is.
static func read(text: String, usual: int) -> Dictionary:
	var out := {"ok": false, "why": "", "port": usual, "internet": "", "home": "", "vpn": "", "six": "", "plain": ""}
	var t := text.strip_edges()
	if t == "":
		out["why"] = "Type or paste your friend's code first."
		return out
	if "." in t or ":" in t:
		return _plain(t, out)
	var letters := ""
	for c in t.to_upper():
		if c in "- \t\n\r_":
			continue
		c = {"O": "0", "I": "1", "L": "1"}.get(c, c)
		if not c in LETTERS:
			out["why"] = "\"%s\" is never part of a code. Copy the whole code from your friend's screen again." % c
			return out
		letters += c
	if letters.length() < 2:
		out["why"] = "That code is too short. Copy the whole code from your friend's screen."
		return out
	var head := LETTERS.find(letters[0]) << 3 | LETTERS.find(letters[1]) >> 2
	if head >> 5 != FORM:
		out["why"] = "That isn't a code from this version of the game. You both need the same version."
		return out
	var fours := 0
	for bit in [INTERNET, HOME, VPN]:
		if head & bit != 0:
			fours += 1
	var size := 2 + fours * 4 + (2 if head & PORT != 0 else 0)
	var long := _length(size)
	if letters.length() < long:
		out["why"] = "Some of the code is missing: it starts with %d letters, and this has %d." % [long, letters.length()]
		return out
	var first := _bytes(letters.substr(0, long), size)
	if first.is_empty() or _check(first.slice(0, size - 1)) != first[size - 1]:
		out["why"] = "There is a slip in that code. Check it letter by letter, or copy it again."
		return out
	var at := 1
	for pair in [[INTERNET, "internet"], [HOME, "home"], [VPN, "vpn"]]:
		if head & int(pair[0]) != 0:
			out[pair[1]] = "%d.%d.%d.%d" % [first[at], first[at + 1], first[at + 2], first[at + 3]]
			at += 4
	if head & PORT != 0:
		out["port"] = first[at] << 8 | first[at + 1]
	# The second part is a help, not a need: one that is cut off or slipped is only left out.
	var rest := letters.substr(long)
	if rest.length() == _length(17):
		var six := _bytes(rest, 17)
		if not six.is_empty() and _check(six.slice(0, 16)) == six[16]:
			var parts: Array = []
			for k in 8:
				parts.append("%x" % (six[k * 2] << 8 | six[k * 2 + 1]))
			out["six"] = ":".join(parts)
	out["ok"] = out["internet"] != "" or out["home"] != "" or out["vpn"] != "" or out["six"] != ""
	if not out["ok"]:
		out["why"] = "There is no address in that code. Your friend's computer may not be on the internet."
	return out


## An address typed as it is: 81.2.69.160, with ":port" on the end only if the port was changed; or [2001:db8::1]:24565;
## or a name.
static func _plain(t: String, out: Dictionary) -> Dictionary:
	var where := t
	if where.begins_with("[") and "]" in where:
		var rest := where.substr(where.find("]") + 1)
		if rest.begins_with(":") and rest.substr(1).is_valid_int():
			out["port"] = int(rest.substr(1))
		where = where.substr(1, where.find("]") - 1)
	elif where.count(":") == 1:
		var parts := where.split(":")
		where = parts[0]
		if parts[1].is_valid_int():
			out["port"] = int(parts[1])
	if where == "" or " " in where or int(out["port"]) < 1 or int(out["port"]) > 65535:
		out["why"] = "That doesn't look like a code or an address. An address looks like 81.2.69.160"
		return out
	out["plain"] = where
	out["ok"] = true
	return out


## The addresses of this computer that can go into a code, from what it knows itself.
static func mine(locals: Array, internet: String) -> Dictionary:
	var out := {"internet": internet, "home": "", "vpn": "", "six": ""}
	for a in locals:
		var ip := str(a)
		var six := _six(ip)
		if not six.is_empty():
			# (Only an address that the whole internet can reach: 2000 to 3fff.)
			if out["six"] == "" and six[0] >> 5 == 1:
				out["six"] = ip
			continue
		var four := _four(ip)
		if four.is_empty() or four[0] == 127 or (four[0] == 169 and four[1] == 254):
			continue
		if is_vpn(ip):
			if out["vpn"] == "":
				out["vpn"] = ip
		elif PortOpener.is_private(ip):
			# (192.168 and 10 are what home routers hand out; 172.16 to 31 is more often a virtual machine's.)
			if out["home"] == "" or (str(out["home"]).begins_with("172.") and four[0] != 172):
				out["home"] = ip
		elif out["internet"] == "":
			out["internet"] = ip       # (this computer is on the internet itself)
	return out


## The networks a VPN app gives out: Tailscale, Radmin VPN, Hamachi.
static func is_vpn(ip: String) -> bool:
	var four := _four(ip)
	return not four.is_empty() and ((four[0] == 100 and four[1] >= 64 and four[1] <= 127) or four[0] == 26 or four[0] == 25)


## Is this address in the same house as this computer (the first three numbers the same as one of its own)?
static func same_house(ip: String, locals: Array) -> bool:
	var four := _four(ip)
	if four.is_empty():
		return false
	for a in locals:
		var own := _four(str(a))
		if not own.is_empty() and own.slice(0, 3) == four.slice(0, 3):
			return true
	return false


static func _four(ip: String) -> PackedByteArray:
	var p := ip.split(".")
	if p.size() != 4:
		return PackedByteArray()
	var out := PackedByteArray()
	for part in p:
		if not part.is_valid_int() or int(part) < 0 or int(part) > 255:
			return PackedByteArray()
		out.append(int(part))
	return out


## The sixteen bytes of a new-style address, or nothing. ("fe80::1%eth0", an address of the house alone, is not one.)
static func _six(ip: String) -> PackedByteArray:
	if not ":" in ip or "%" in ip or "." in ip:
		return PackedByteArray()
	var halves := ip.split("::")
	if halves.size() > 2:
		return PackedByteArray()
	var left: Array = Array(halves[0].split(":", false))
	var right: Array = Array(halves[1].split(":", false)) if halves.size() == 2 else []
	if halves.size() == 1 and left.size() != 8 or left.size() + right.size() > 8:
		return PackedByteArray()
	while left.size() + right.size() < 8:
		left.append("0")
	var out := PackedByteArray()
	for word in left + right:
		if not str(word).is_valid_hex_number() or str(word).length() > 4:
			return PackedByteArray()
		var v := str(word).hex_to_int()
		out.append(v >> 8)
		out.append(v & 255)
	return out


static func _check(of: PackedByteArray) -> int:
	var c := 0x5a
	for b in of:
		c = (c * 31 + b + 7) & 0xffff
	return (c ^ c >> 8) & 255


## How many letters this many bytes take.
static func _length(bytes: int) -> int:
	return ceili(float(bytes) * 8.0 / 5.0)


static func _letters(of: PackedByteArray) -> String:
	var out := ""
	var held := 0
	var bits := 0
	for b in of:
		held = held << 8 | b
		bits += 8
		while bits >= 5:
			bits -= 5
			out += LETTERS[held >> bits & 31]
		held &= (1 << bits) - 1
	if bits > 0:
		out += LETTERS[held << (5 - bits) & 31]
	return out


static func _bytes(letters: String, size: int) -> PackedByteArray:
	var out := PackedByteArray()
	var held := 0
	var bits := 0
	for c in letters:
		var v := LETTERS.find(c)
		if v < 0:
			return PackedByteArray()
		held = held << 5 | v
		bits += 5
		if bits >= 8:
			bits -= 8
			out.append(held >> bits & 255)
			held &= (1 << bits) - 1
	return out if out.size() == size else PackedByteArray()


static func _grouped(s: String) -> String:
	var out: Array = []
	var at := 0
	while at < s.length():
		out.append(s.substr(at, 4))
		at += 4
	return "-".join(out)
