# Highlands enemies

The newest drawing comes first; older notes below it are kept for what they say about how a strip is used.

## The goblins' new colours and their backs (30 Nov 2026, Art builder 2; in the game since version 89)

Darren passed the colours and the facing-away views on 30 November ("Ok good they look better", then "Yep good").
The art's own story is in `goblin-back-and-fit-v1/README.md` in the project files.

- **Colours only** on every strip the goblins had: a darker outline, moss-green skin, darker rags; the red elites keep
  their red. Every frame keeps its shape, box, frame size and feet. The one redraw is the Warlord's `bash` (he lunges
  with the Maw; same 3 frames, 12 fps, frame 0 still the blow). Hounds, bat, wards and shots are pixel for pixel the same.
- **`<anim>_back`** for every strip of goblin, slinger, brute, shaman and the three elites: the same figure facing away,
  with the front's frames, fps and loop. Its outline is the front's turned round, except the brute and the Warlord,
  whose shield is on their far side with the body over it. There are no `_front` strips: the plain strips are the
  front and side views. `origin_feet_back` is the feet in a back frame (the front's, mirrored in the frame).
- **How the game uses them** (`scripts/foes/foe.gd`): a goblin facing up the screen shows `<anim>_back`. The back
  strips have the weapon on the picture's LEFT, so the game mirrors a back strip when the goblin faces RIGHT (the
  other way round from the plain strips): the weapon stays on the side it faces and the blow goes at its target.
  Agreed with Art builder 2. `tests/goblin_backs.gd` checks the sheet and the turning.


## Round 8 goblins, animated (28 Nov 2026, Art builder 2; in the game since version 79)

**21:50Z: made a little smaller** (Darren 21:46Z "Goblins seem a bit too big maybe make them a little smaller"): rows and
columns taken out of bodies, ears and head sides, never the faces. Idle sizes now (w x h): goblin 26x19, slinger 25x20,
brute 42x30, shaman 20x21, Rock Hurler 28x24, Warlord 46x35, Bone Caller 24x43 (with staff). Player is 16x27.

`enemies.png` + `enemies.json` are a drop-in replacement for `art/foes/enemies.png/json` in the game.

- New kind **goblin** (the standard goblin): idle 4, move 6, windup 2, chop 3 (frame 0 is the blow), hit 2, death 4.
- **slinger, brute, shaman** and their elites (**slinger_elite** = Rock Hurler, **brute_elite** = Warlord,
  **shaman_elite** = Bone Caller) redrawn from the round 8 look Darren approved, same strip names as before
  (brute: windup, swing, open, block; Warlord also bash_windup, bash; shaman: cast; Bone Caller: cast, ward).
- Roaming strips on every goblin kind and elite: **sit** (loop), **busy** (loop: goblin whets its cleaver, slinger
  rummages in a scrap heap, brute knocks a dent out of its shield, shaman stirs a bone pot), **notice** (no loop).
- `hound`, `hound_elite`, `bat`, `ward`, `ward_big` and all shots are copied across unchanged.

Changed for the builder:
- Frame sizes and feet are new for every goblin kind: read `frame` and `origin_feet` from the json (each kind is cropped
  to the union of its frames). Feet: bottom outline row = feet y, as before.
- Elites are **drawn big** (`"drawn_big": true`): draw at scale 1, not 1.5.
- Elites have **no `_rim` strips** any more: the red skin is their mark (Claude's choice). The game skips a missing rim.
- `notice` and `death` carry `"loop": false`.

`hounds.png` + `hounds.json` (drop-in for art/foes/hounds.*): hound and scrap_hound with every strip they had (pixel for
pixel the same) plus **sniff** (loop), **sleep** (loop), **notice** (no loop). The bat in `enemies` has a new **roost**
strip (2 frames, hanging asleep by its feet from the top of the frame).

Not here yet: scrap_hound redrawn for the new look; elite goblin (there is no elite standard goblin
in the plan, so its picture is not animated).

Previews: `../animated/1_camp_unaware.gif`, `../animated/2_attacks.gif` (sprites pasted into a v67 screenshot).
Code: `code/` (rig.py does the cutting and posing on gob12's approved maps; goblin.py, slinger.py, brute.py, shaman.py;
pack.py writes the sheet; preview.py the GIFs). Needs the c3/c4/c5 libraries from `art/art-builder-code-28nov/`.


## Highlands enemies, second drafts (23 November 2026)

Redrawn by the Art builder after Darren, 23 Nov 11:57: "Not a huge fan of the enemies, use the design principles and make
them better, review them also". These replace `highlands-enemies-v1/`, which is now only a placeholder.

- `enemies.png`: the sheet. `enemies.json`: every strip's box. `enemies_preview.png`: every enemy with its telling poses at
  game size. `enemies_before_after.png`: first drafts against these, for Darren.
- `code/hl_enemies2.py` makes all of it (`python3 hl_enemies2.py`); it needs `hl_enemies.py` and `dig_fx.py` beside it.

## For the game: nothing moves

**Every name, strip name, frame count, fps, frame size, feet point and box is the same as in v1. `enemies.png` drops in over
the old one and `enemies.json` only differs in its notes.** Everything still faces RIGHT (mirror for left), no shadows, no
glow layers, and each elite strip still has its `<strip>_rim` twin.

| Enemy | Frame, feet | Strips (frames) |
|---|---|---|
| `hound`, `hound_elite` | 40x32, (19, 28) | idle 4, move 6, crouch 2, lunge 3, hit 2, death 4; elite: howl 3 |
| `slinger`, `slinger_elite` | 32x32, (15, 28) | idle 4, move 6, windup 2, throw 3, hit 2, death 4 |
| `brute`, `brute_elite` (the game's scrap_brute) | 48x48, (21, 44) | idle 4, move 6, windup 2, swing 3, open 2, block 2, hit 2, death 4; elite: bash_windup 2, bash 3 |
| `shaman`, `shaman_elite` | 32x32, (14, 28) | idle 4, move 6, cast 3, hit 2, death 4; elite: ward 3 |
| `bat` | 16x16, middle (8, 8) | fly 4, dive 2, puff 3 |
| `ward`, `ward_big` | 32x32 and 48x48 | back 4, front 4, loop 4 |

What changed in how a strip should be used:

- **No marks on the floor for any of these** (Art principles, rule 24: only bosses get telegraph markers). Each attack is
  told by the body: the sling going round, the hound's rump-up crouch, the boulder over the brute's head, the elite brute
  dropping low with its shield hauled back, the shaman's staff thrust up with its ring lit. `pebble_mark` is still on the
  sheet so nothing that names it breaks, but it should not be drawn.
- slinger_elite: it now carries its rock at its belly in `idle` and `move`, and lifts it over its head only in `windup`
  (before, its idle already looked like a wind-up). `throw` frame 0 is still the heave, frame 1 the release.
- brute: the weapon is a boulder lashed to a pole (it was a cleaver). `open` shows the shield fallen to its side as a
  tipped slab and the whole front bare.
- brute_elite: `bash` no longer flashes the shield (that flash is `block`'s alone); the shield is driven out at arm's length.
  Frame 0 is still the blow.
- The elite `_rim` is now the palest bronze (cu6 fff0b4), because the old amber did not show on the ochre moor.

## The look, and why

One idea each, in big flat shapes like the helm crab and the pike worm:

- **Goblins** have slate-blue skin (the `sl` ramp: its own family, cool against the moor and light against dug floor), big
  ears, ember eyes under dark brows, hide clothes, and scrap gear in the game's old-metal colours (verdigris with bronze).
- **Pebble Slinger**: a big-eared head on a small body, and a leather sling with a stone in it. Elite: an old verdigris cap
  and a rock as big as its head.
- **Cliff Hound**: a lean dark-grey dog with a pale back, a ragged black mane, a long jaw and an ember eye. Elite: white,
  with a thicker ruff, two old slashes on its flank, a scar through its eye, a torn ear and its tail carried high.
- **Scrap Brute**: a wall. Its own heavy face (one brow, small eyes, tusks), eyes over a slab of verdigris scrap. Elite: a
  dark bronze plated shield with a verdigris boss, a horned bronze cap, a shoulder plate.
- **Goblin Shaman**: a horned bone skull for a face with two ember eyes in its sockets (as the helm crab's in its slit), a
  red robe, a staff whose verdigris ring (asleep) lights ember (awake) when it casts. Elite: three uneven bone spikes, a
  broad bronze collar, a bronze ring.
- Stones are weathered mid grey (ln1, ln2 with a thin ln3 edge), never near white.

## Review 1: the Art builder's own check against each principle

1. Same game: stood beside the crew, helm crab, pike worm, anvil and barrel on moor, dug floor and rock. Pass.
2. One pixel size: hand-placed pixel maps, nothing scaled, rotated or blurred. Pass.
3. Not AI-made: no gradient, blur, noise or sprinkle; every pixel is in a map you can read in the code. Pass.
4. Every detail has a reason: each is listed above (who carries what and why). Pass.
5. Outline: a script checks that every drawn pixel in every frame has outline or art on all four sides (the white hit flash
   and the dithered last death frame are the game's own exceptions). Pass.
6. Hard steps from the upper left: three or four steps per material, lit edge on the top and left, shade on the right and
   under. Pass after the independent review (see below).
7. Size against the 16x27 player: slinger 20x20, hound 28x17 (the first redraw was 36x20, longer than the chart's cow),
   shaman 20x23, brute about 24 wide and 29 tall without its boulder (a big goblin, a little over the player). Pass.
8. Own colour families: skin sl, hide hb, scrap pt with cu, stones ln, hounds gy, robe rd, eyes em. One overlap is known:
   the bone mask and loose stone share ln (the mask at its pale end, stones at its grey end). Pass with that note.
12. Readability: checked at game size on moor and on dug floor. Pass.
13. No loud colour: ember is only the eyes and the lit ring. The red robe is the Art builder's choice. Pass, unconfirmed.
24. No floor marks. Pass.
Every colour is checked by script to be on the Bible's ramps.

## Review 2: independent (a reviewer given only the pictures and the Art principles)

It began with a blind test: 22 unlabelled poses, written down before reading any names. 15 were read correctly, 4 partly, 3
not at all. What it found, and what was done:

| Finding | Done |
|---|---|
| Elite brute's bash wind-up was a 2 px shift, invisible | Redrawn: drops low, shield hauled back across its body, boulder let down |
| Elite brute's bash flashed like a block | Flash removed; the shield goes out at arm's length |
| Elite slinger's idle looked like its wind-up | Rock carried at the belly; overhead only in the wind-up |
| Hound boulder-coloured (gy2 against ln2) and cow-sized | Dark grey with a pale back; 28x17 |
| Light not clearly from the upper left ("pillow shading") on heads, legs, bat | Heads, bodies and legs re-shaded: lit left and top, two shade steps right and under; bat has a lit wing edge |
| Elite hound flat, and white like the hit flash | Cream rim (ln4) on gy3 with gy2 and gy1 shade; ruff, torn ear, raised tail |
| Elite rim invisible on the moor | Palest bronze. It stays outside the outline on purpose: it is the elite's mark, not shading |
| Elite shaman only 38 px different, comb-like crown, collar hidden | Three uneven spikes, a broad collar that shows, a bronze ring |
| Elite brute's bronze vanished on the moor | Shield, cap and plate a step darker with a bright rim |
| Sling read as a mace (stone-coloured, rigid) | Leather, with a bend in it; the stone held at the hip in idle |
| Brute `open`: the shield read as a pole | A tipped slab six wide on the ground |
| Bat dim on dug floor; ward shields tiny | Lit wing edge; shields about half as big again |
| Shield looked manufactured | Band askew, a rivet missing, a crack, a bent corner |
| Shaman's staff a black bar | Two px of wood |
| Goblins face-on and sharing one face | Faces turned to the right (eyes and nose set toward it, one ear behind); the brute has its own face |

Left as it is, knowingly: the goblins keep big heads on small bodies (the reviewer found that "cuter" than the crew), the
elite shaman's ward is still the staff levelled at its ally, and the rock burst is still the dug-rock burst.
The fixes were checked by the Art builder, not sent for a second independent pass.

## Not confirmed by Darren

Everything here: slate-blue goblins, the hound's colours, the brute's boulder, the red robe, the skull mask.

## The moor's creatures (version 63)

`moor.png` and `moor.json` are the Art builder's "Neutral moor creatures, first drafts" (25 Nov 2026,
`highlands-moor-creatures-v1/`, made by its `code/hl_moor.py`): the boar, the badger and the capercaillie, in the wildlife
sheet's form (`"actors"` by name, everything facing right, the outline drawn in, no shadows). `scripts/foes/creature.gd`
cuts their strips from it. Copied in unchanged.

## The goblins' war dog (version 64)

`hounds.png` and `hounds.json` are the Art builder's "Cliff Hounds: wild and scrap" (25 Nov 2026, `highlands-hounds-v1/`,
made by its `code/hl_hounds.py`), in the `enemies.json` form. Its "hound" is the wild hound already in `enemies.png`
(unchanged; the game still draws wild hounds from there). Its "scrap_hound" is the goblins' war dog: `scripts/foes/scrap_hound.gd`
cuts its strips from this sheet. Copied in unchanged.

## The wildlife (version 85)

`wildlife.png` and `wildlife.json` are the Art builder's "Highlands wildlife v2" (29 Nov 2026, `highlands-wildlife-v2/`,
redrawn in the land's look from the 23 November drafts with the same names, frames and feet): the rock hare, the
ptarmigan and the mountain goat, in the same form as the moor sheet. `scripts/foes/wild.gd` cuts their strips from it.
Copied in unchanged.
