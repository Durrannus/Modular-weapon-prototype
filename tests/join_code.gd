extends SceneTree
## Checks the join code (scripts/net/join_code.gd): what goes in comes out, a slip is caught, a plain address still
## works, and which of a computer's own addresses it takes.
##   godot --headless --path . -s tests/join_code.gd

const Code := preload("res://scripts/net/join_code.gd")

var failed := 0
var passed := 0


func check(what: String, ok: bool, more := "") -> void:
	if ok:
		passed += 1
		print("ok   ", what)
	else:
		failed += 1
		print("FAIL ", what, "  ", more)


func _init() -> void:
	seed(7)
	var six := "2a00:23c5:1:7:a:0:0:1f"
	for t in [["the internet and the house", {"internet": "81.2.69.160", "home": "192.168.1.20"}, 19],
			["all four", {"internet": "81.2.69.160", "home": "10.0.0.4", "vpn": "26.4.5.6", "six": six}, -1],
			["only the house", {"home": "192.168.0.7"}, -1], ["only a new-style address", {"six": six}, -1]]:
		var c: String = Code.make(t[1], 24565, 24565)
		var got: Dictionary = Code.read(c, 24565)
		var same: bool = got["ok"] and int(got["port"]) == 24565
		for k in ["internet", "home", "vpn", "six"]:
			same = same and got[k] == str((t[1] as Dictionary).get(k, ""))
		check("a code holds %s: %s" % [t[0], c], same, str(got))
		if t[2] > 0:
			check("and is four groups of four letters", c.length() == t[2])
	var code: String = Code.make({"internet": "81.2.69.160", "home": "192.168.1.20", "six": six}, 24565, 24565)
	var got: Dictionary = Code.read(code.left(19), 24565)
	check("the first four groups are enough by themselves", got["ok"] and got["internet"] == "81.2.69.160" and got["home"] == "192.168.1.20" and got["six"] == "")
	got = Code.read(" " + code.to_lower().replace("-", " ").replace("0", "o").replace("1", "l") + "\n", 24565)
	check("small letters, spaces, O for 0 and L for 1 are read", got["ok"] and got["internet"] == "81.2.69.160" and got["six"] == six, str(got))
	got = Code.read(Code.make({"home": "192.168.1.20"}, 24999, 24565), 24565)
	check("another port goes with it", got["ok"] and int(got["port"]) == 24999)
	# One letter wrong, anywhere in the first part: caught nearly always (one check byte lets 1 in 256 by).
	var by := 0
	var tries := 0
	var short: String = code.left(19)
	for at in short.length():
		if short[at] == "-":
			continue
		for c in Code.LETTERS:
			if c == short[at]:
				continue
			tries += 1
			var r: Dictionary = Code.read(short.left(at) + c + short.substr(at + 1), 24565)
			if r["ok"] and (r["internet"] != "81.2.69.160" or r["home"] != "192.168.1.20" or int(r["port"]) != 24565):
				by += 1
	check("a wrong letter is caught (%d of %d got by)" % [by, tries], by * 100 <= tries)
	check("a short one says so", not Code.read(short.left(12), 24565)["ok"] and "missing" in str(Code.read(short.left(12), 24565)["why"]))
	check("nothing at all says so", not Code.read("  ", 24565)["ok"])
	for t in [["81.2.69.160", "81.2.69.160", 24565], ["192.168.1.5:4000", "192.168.1.5", 4000], ["[2001:db8::1]:24570", "2001:db8::1", 24570],
			["2001:db8::1", "2001:db8::1", 24565], ["home.example.org", "home.example.org", 24565]]:
		got = Code.read(t[0], 24565)
		check("an address typed as it is: %s" % t[0], got["ok"] and got["plain"] == t[1] and int(got["port"]) == t[2], str(got))
	check("no address, no code", Code.make({}, 24565, 24565) == "")
	# This computer's own.
	var m: Dictionary = Code.mine(["127.0.0.1", "169.254.3.4", "172.20.0.1", "192.168.1.20", "26.1.2.3", "fe80:0:0:0:1:2:3:4", "0:0:0:0:0:0:0:1", "2a00:23c5:0:0:0:0:0:1"], "81.2.69.160")
	check("which of its own addresses it takes", m["home"] == "192.168.1.20" and m["vpn"] == "26.1.2.3" and m["six"] == "2a00:23c5:0:0:0:0:0:1" and m["internet"] == "81.2.69.160", str(m))
	check("one on the internet itself needs no router", Code.mine(["81.9.9.9"], "")["internet"] == "81.9.9.9")
	check("the same house", Code.same_house("192.168.1.9", ["127.0.0.1", "192.168.1.20"]) and not Code.same_house("192.168.0.9", ["192.168.1.20"]))
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
