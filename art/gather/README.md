# Gatherable heather and flowers (29 Nov 2026, for version 84)

The builder's ask: the moor's heather and flowers can be picked. This folder has what is left in the ground after,
and the pictures of what you carry.

## Kit pieces: what is left in the ground (kit_things_cut.png, kit_things_cut.json)
- `heath_cut_0` to `heath_cut_2`: where a heather bush was pulled. Bark stubs in bare earth, with a stray sprig.
- `flower_cut_0` to `flower_cut_2`: where a flower was picked. A low leaf rosette, with a snapped stalk or two.
- Each has its `~` shade picture: every colour two steps down its own ramp, like the kit's other things.
- Feet follow the plants they replace:
  - heath foot on the bottom row (like `heath_*`);
  - flower foot one row below the picture (like `flower_*`).
- Add the json entries to `things` in BOTH `art/highlands/kit.json` and `art/highlands/snow/kit.json`, with their
  rects pointing into this png (or paste the png into things.png and move the rects). The snow kit's heather is the
  same picture as the moor's, so the same leftovers serve it.
- Draw them with the same soft rule as the plants (`land_grow.gd` `_soft`).
- Colours are the kit palette only (f_bark, earth, heath, turf, f_stem).

## What you carry (gatherables.png, gatherables.json, in loot.json's form)
- `item_<id>`: 16x16, for the bag. `drop_<id>`: 12x12, 2 frames, foot (6,12), a glint on frame 1.
- 1 px outline #19142a, like the loot art.
- `items` in the json gives each id its name and which kit plant it comes from:

| id | name | from |
|---|---|---|
| heather | Heather | heath_* (moor and snow) |
| harebell | Harebell | flower_0 |
| yarrow | Yarrow | flower_1 |
| thrift | Thrift | flower_2 |
| tormentil | Tormentil | flower_3 |
| scabious | Devil's-bit Scabious | flower_4 |
| eyebright | Eyebright | flower_5 |

## Claude's choices (nobody has confirmed them)
- The names are real Highland moor flowers that match the kit's colours.
- Heather is one item for every heather bush; each flower kind is its own item.
- Three leftover shapes of each, not one per plant.

## Preview
`preview_gathering_day.png`: a heather patch and a flower bed on moor turf cut from a day shot (version 79),
before and after gathering, at 4x. The plants are put down with a simpler shading than the game's, so the game will
look a touch softer. Below: the icons in the game's 24 px inventory wells, and the drops on turf.

## Code
`code/gatherables.py` (the pieces and icons) and `code/gatherables_preview.py`. Also in art-builder-code-28nov/c7/.
