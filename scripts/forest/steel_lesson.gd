extends RefCounted
## THE WOODCUTTER SHOWS HOW STEEL TOOLS ARE MADE (31 December 2026; Darren, 27 December: "He can teach you steel tools not iron", once you
## bring him your first steel bars). He says so himself whenever his shop opens ("When you've steel, bring me the first bars"), so nothing
## else tells you: come to him with a bar in the inventory and he teaches it before anything else. woodcutter.gd asks `shows` as somebody
## talks to him; "steel" in his `kept` is that he has, so everybody in that world knows, whoever comes later too.
##
## Claude's: one bar is enough, and he gives it back.

const WHAT := "steel_tools"          # as loot.gd keeps it; the recipes that wait for it: stations.gd
const BAR := "steel_bar"
const SAYS := ["Steel! Let me hold it. Aye. That rings true.", "Keep it. Two bars and a bit of oak make a pick, or an axe that'll go through anything that grows."]
const TAUGHT := "You can make steel tools now."


## Player i talks to him (`his`: woodcutter.gd): true if this was the moment.
static func shows(his, i: int) -> bool:
	if his.kept.has("steel"):
		for k in his.players.size():
			his.loot.learn(k, WHAT)
		return false
	if his.tools.bag_of(i).count(BAR) < 1:
		return false
	his.kept["steel"] = true
	for k in his.players.size():
		his.loot.learn(k, WHAT)
	his._say(SAYS, i, func(): his.loot.say(TAUGHT))
	his._save()
	return true
