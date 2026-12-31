extends RefCounted
## HOW HARD THE ENEMIES HIT (point 38, Darren 29 December 2026: "all enemies have to do a bit more damage because even
## in scrap it felt quite easy"). Every blow of an ordinary enemy (Highlands and arena; elites too) lands HARDER times
## as hard, before what the player wears. The bosses (Enemy.BOSSES: the forge guardian, Rattlecrown, the Shale Wyrm)
## keep their own numbers, tuned to "very hard in tin, hard in copper, tricky in bronze"; traps, falls, blasts and
## rockslides keep theirs. The tutorial cave's crawlers and burrowers say no dealer, so they stay as gentle as they were.
## Asked once by player.gd take_damage(). The lab: Highlands enemies, "Every enemy".

static var HARDER := 1.2      # Claude's number in Darren's "a bit" (15 to 25%): one fifth harder


## `amount` from `by`: harder when `by` is an ordinary enemy.
static func of(amount: float, by) -> float:
	if by == null or not is_instance_valid(by) or not (by is Node) or not (by as Node).is_in_group("enemies"):
		return amount
	if by.has_method("is_boss") and by.is_boss():
		return amount
	var pack = by.get("pack")
	return amount * HARDER * (1.0 + pack.STEP_HIT * pack.grown(by) if pack != null else 1.0)
