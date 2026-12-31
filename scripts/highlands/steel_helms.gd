extends RefCounted
## WHAT EACH STEEL HELM DOES MORE THAN IRON'S (31 December 2026; the Bible's "Armour" tab, agreed 27 December). How much is in
## armour_gifts.gd (MORE, MORE_MUCH; the lab has it), what is worn is asked with `p._gift`; player.gd, meters.gd and ills.gd call these at
## the moment each is about.
##   sword    a crit fills Focus a little (not while Focused: it never makes Focus longer)
##   hammer   what a hammer stuns, by its Force or its Stagger, stays stunned a bit longer
##   bow      every fifth plain arrow is not taken from the quiver
##   staff    a kill gives back a little mana
##   guard    poison and roots wear off twice as fast, the bog too; with any weapon (snares, when there are any: `off`)
##
## Claude's: every number, a small click when one of them does something, and that a new bow in the hand goes on counting.

const Sfx := preload("res://scripts/sfx.gd")


## A blow of this player's own has been a crit.
static func crit(p) -> void:
	var much: float = p._gift("crit_focus")
	if much > 0.0 and p.meters.kind == "sword" and p.meters.focused <= 0.0:
		p.meters._fill_by(much)
		p.meters.flash = maxf(p.meters.flash, 0.2)


## What a stun of the hammer's is multiplied by.
static func stun(p) -> float:
	return 1.0 + p._gift("stun_longer")


## A plain arrow goes: is it a free one? (`p.arrows_gone` counts them.)
static func spared(p) -> bool:
	var every := roundi(p._gift("free_arrow"))
	if every <= 0:
		return false
	p.arrows_gone += 1
	if p.arrows_gone < every:
		return false
	p.arrows_gone = 0
	Sfx.play(p, "click", -9.0, 1.7)
	return true


## Something this player was the one to kill has died.
static func kill(p) -> void:
	var much: float = p._gift("kill_mana")
	if much > 0.0 and p._is_staff() and p.mana < p.mana_cap():
		p.mana = minf(p.mana + p.mana_cap() * much, p.mana_cap())
		Sfx.play(p, "click", -12.0, 1.9)


## How many times as fast what holds or sickens them wears off.
static func off(p) -> float:
	return maxf(p._gift("shake_off"), 1.0)
