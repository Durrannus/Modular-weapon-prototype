# Code map for Claude

A short guide to where things are, so a session can find code without reading it all.
Keep it current: when a script is added, moved or changes job, change its line here.
The README is the long, plain-words story for Darren; this file is only for finding your way.

## Rules of the repo
- Godot 4.7, GDScript. The newest game is on the branch `latest`. `main` gets the game only when Darren says so.
  `swing-path` is frozen at version 29.
- Every pushed change to the game gets a new version: `godot --headless --path . -s tests/version_check.gd -- stamp`
  (it stamps scripts, art, parts, scenes and shaders; tests, tools and the README are not stamped). Run it with no
  arguments to check the stamp.
- Numbers Darren may tune are `static var` (not `const`) and listed in `scripts/lab.gd`. When he pastes lab lines
  (`Page > Group > Label: old -> new  [script:NAME/key = value]`), the bracket names the variable; `Lab.SCRIPTS`
  maps NAME to its script. Make those the code's own numbers and fix any check that froze the old ones.
- Every choice not made by Darren goes in the README (the version's section and "Choices made here that nobody has
  confirmed") as Claude's.

## Checks
- `tests/run.sh [area ...]` runs the suites quietly: one line each, plus only what failed. Areas: `highlands`,
  `weapons`, `cave`, `all` (the default, about five minutes), or name single suites (`tests/run.sh lab`).
  `--full` prints whole outputs; every suite's whole output is kept in `$CHECKS_LOG` (default `/tmp/checks`).
  Needs `GODOT=/path/to/godot` unless `godot` is on the PATH.
- While working, run the area you changed. Before each push run all of them, `tests/online.sh <godot> fast`
  (look for "ONLINE TEST PASSED") and the version check.
- One suite by hand: `godot --headless --path . --fixed-fps 60 -s tests/<name>.gd`.
- Pictures need a window: `xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 -s <script>`.

## Where things are
| Path | What it holds |
|---|---|
| `scripts/boot.gd` | The game's front door: title screen, then the mode picked. Only it reads the lab file. |
| `scripts/game_base.gd` | What the test arena and the tutorial cave share: players, camera, world. |
| `scripts/main.gd` | The test arena (dummy, endless enemies, forge, lab, spawner). |
| `scripts/player.gd` | The player (about 5,300 lines): moves, dodge, aiming, the combo, every rune's effect, `MOVES` (each attack step). Effect strips: `_strip` (effects layer); something going round you has a half behind the body, `_strip_round` / `_strip_behind` (`<name>_back`, a child drawn under the body: the Spectral Bulwark, version 77). Holding the hammer, staff and bow (version 82): the Art builder's rest poses in `art/body/holds.json` (`_hold_entry`, left facings mirrored by `_hold_pt`/`_hold_angle`), the body strips without lower arms (`_strip_suffix`: `*_two`, `*_bow`), `hold_now` worked out each frame (`_update_hold`, `_work_out_hold`): fists and forearms drawn on `arms_back` / `arms_mid` / `arms_front` round `weapon_group` (`_draw_arms_on`, `forearm_cells`, `forearm_picture`); blows place the hands (`_grip_mid`); `_hides_face`. Which side of a hammer's head is seen (version 83): `_head_view` (by facing at rest, by the aim in a slam, the side in a side swing) and `_head_look`, drawn with `SwordArt.head_scale` (`hand`, `hand_q`, `hand_end`; a mirrored picture via `SwordArt.mirrored`). Checks: `tests/holds.gd`. |
| `scripts/player_input.gd`, `input_setup.gd` | One player's controls per tick; every input action registered in code. |
| `scripts/weapon/swing_build.gd` | Weapon data and rules: metals, blade/bow/hammer/staff shapes, parts, runes and threads (`FITTINGS`), `*_info()`, a rune's forge sentence. |
| `scripts/weapon/*_art.gd` | Drawing swords and bows from `art/swing/`. Hand pictures since version 80 carry a 1 px outline (size + 2): drawn `SwordArt.pad` up and left (the bow's limb frame the same way); the fist (`art/body/hand.png`, 5x4) on floored positions. |
| `scripts/enemy.gd` | Arena and cave enemies (crabs, dummies), damage taking, the Stagger meter. |
| `scripts/cave/` | The tutorial cave (`cave.gd`), its crawler, burrower, forge guardian, hazards, screen furniture. |
| `scripts/highlands/highlands.gd` | The Highlands game: makes the world, players, systems, saving hooks, the Highlands-only shares. Empty hands (version 71): `hands_empty`, `set_hands_empty`, `weapon_stats` ({} while the weapon is taken off; saved as the character's "bare"). |
| `scripts/highlands/world_gen.gd`, `land_map.gd` | Making a map from a seed (rings, places, ore, dressing, pine groves); the map as tiles. Raise `WorldGen.GEN` when the land changes, then `tests/saving.gd -- ref`. Hidden rooms (version 72): every sealed place is VEILED (rock in `kinds` until dug: `LandMap.veils`, `veil_at`, `unveil`, `opened` saved as the changes' "opened"); `WorldGen._veil` makes them and the hidden rooms' tunnels to a fake wall (`p.hidden`, `p.wall`, `p.chest`). Highlands `dug_at` / `find_room` lifts a veil (land_view `hold`, `room_found`; nav `stood`; loot `uncover`). Gathered plants (version 84): `LandMap.picked` (plant_key to the `age` it grows back at, saved as the changes' "picked"; `age` is the world's played seconds, world save "age"), `pick`, `is_picked`, `grow_back`. |
| `scripts/highlands/land_painter.gd`, `land_view.gd`, `veins.gd` | Painting the land from the art kit (and the snow kit round the Den: `_snow_edge`); showing it near the camera; ore veins. |
| `scripts/highlands/land_grow.gd` | The ground answering what grows in it (concept v4, version 65): turf by the damp rule, texture, flower beds, the Scrapyard's trodden yard, plants drawn into the ground, drifts of foliage for each section (`_foliage`, version 66), each thing's mark (`art/highlands/marks.png`). The painter calls `grow` per chunk. Version 84: `flower_clumps(map, tx, ty)` is the bed's two tall clumps (what can be gathered), and `_gathered` draws what a gathered bush or clump leaves (`art/highlands/gathered.png`, `cut_things`/`cut_sheet`, set by the painter). |
| `scripts/highlands/land_light.gd`, `shaders/highlands_light.gdshader` | The Highlands' light (version 68): dark by depth under the hill, lamp pools stopped by rock tops (since version 78 fading in `RING_STEPS` fine steps, dithered as `RING_SOFT` says: `pool`, the shader's `pool`, the painter's `_light`; 0 is the old three hard rings), ore and fungi glow, snow cool, day and night (always on since version 73: `clock`, `phase`, `dark`, `share`; the lab's `ALWAYS_DAY` stops it). `make` per chunk (painting thread), `sample` for things and actors (tinted in `land_view.gd`, `_light`; group "unlit" is never dimmed). |
| `scripts/highlands/charts.gd` | The small map, the whole map on M, the seen land, the lab's map switch, the day strip under the small map (`day_shown`, `day_rect`, `_draw_day`, version 73). |
| `scripts/highlands/night.gd` | Night (version 73): what the dark does (`LandLight.dark()`): foes see further (`Pack.sight_share`) and hit harder (`harder`, asked by the player's `take_damage`), neutral groups turn (`Pack.wild`), hunting packs (`prowlers`, kept in `foes.packs` under keys below 0), more Memory (`memory_share`, asked by loot's `foe_died`), the dusk/dark/dawn lines. The time of day is saved as the world's "day". |
| `scripts/highlands/events.gd` | The land's events (version 74), one at a time (`running`, `next_in`), each marked on the maps (`marks`, drawn by charts `_draw_event`): the rockslide (`start_slide`, `slide_spot`; the rock is `LandMap.fill`, saved as the changes' "filled", ore as `add_vein`) and the ember fall at dusk (`start_embers`, `ember_spots`, `pick`; lights in `LandLight.extra` tagged "ember", land_view `lights_changed`). Since version 76 the land painter draws slid rock as the Art builder's boulders with rubble round its foot (`land_painter.gd` `_slides`, `art/highlands/slide_rock.png`, `slide_skirt.png`); slid rock on a dug floor stays in `filled`. Ember hearts: loot's purse `embers`/`hearts` (character save), gear `refresh` adds `HEART_HEALTH` each. Tests switch events off (`with_events`). Night's hunting packs give up once everybody is in the safe hills (`night.all_home`, pack plan "left"). |
| `scripts/highlands/foes.gd`, `foe_plan.gd`, `nav.gd` | Who lives where (goblin ground round the Scrapyard: `SCRAP_REACH`; hound ground in and near the snow; the moor's creatures everywhere else: `_creatures`), waking and coming back; the way round rock. |
| `scripts/highlands/snow.gd` | The snowy section round the Hound Den: where snow lies (`depth`, `chunk`), the Den's mouth (`stamp`), the falling snow. The painter paints `art/highlands/snow/` there (`bake.py --snow`). |
| `scripts/foes/` | The Highlands enemies (`foe.gd` shared; hound, slinger, scrap brute, shaman, bat, rock), Rattlecrown, the moor's neutral creatures (`creature.gd` shared: ambling, the moor sheet; boar, badger, capercaillie), and the goblins' war dog (`scrap_hound.gd`, a hound from `art/foes/hounds.png`), and the Goblin Warrior (`goblin.gd`, version 81: chops, `CROWD` at once, the rest flank; `foe_plan` `SCRAP_WARRIORS`). `pack.gd`: a group; `neutral` ones wake only when hit. A hound pack keeps spread round its player (`hound.gd` `_nearest_round`, `SPREAD_SHARE`, version 74). Elites (version 69, `foe.gd` `_grow`, `pace`): reach and picture `ELITE_SIZE` bigger (body against rock unchanged; `art_scale`, `art_px()` in `enemy.gd`), walk `ELITE_SPEED` faster. Calm life (version 79, `foe.gd`): `life`/`life_t`, `_doings` per kind (hound.gd its own), `_next_life`, `_fire` (`Foe.fires`, set by highlands.gd), `leash`, `wary` (pack.gd's sight), `noticed` (pack `wake(hit)`), `startled`, `_life_anim` (each kind's `_anim` asks it first); packmates keep `_gap_to` apart (`body_w`, `_make_room`, version 80). The wild hound is drawn from `hounds.json`. |
| `scripts/highlands/crown.gd`, `crown_plan.gd` | The Scrapyard, the Throne Room fight, traps, hoard. |
| `scripts/highlands/loot.gd`, `loot_plan.gd` | Chests (each player's share waits in the chest: `left_in`, `take`, `take_all`), drops, coins, Memory. A hidden room's chest (kind "hidden", version 72) is `veiled` until its room is found. |
| `scripts/highlands/levels.gd`, `perks.gd` | Memory and the forge's levels, the four role trees and every perk. |
| `scripts/highlands/folk.gd`, `folk_plan.gd` | Pip, his cage, the quests and their list, the waystone. |
| `scripts/highlands/bag.gd`, `gear.gd`, `accessories.gd` | The inventory, the Accessory Satchel, what each accessory does. |
| `scripts/highlands/armour.gd` | Scrap armour (version 71): the pieces, where each is worn (`SLOTS`), `DEFENCE`, `cut`. `gear.gd` keeps what each character wears (`Kit.armour`, `put_on`, `take_off`, `defence`, `armoured`: the player's `take_damage` asks it); chests (`loot_plan.gd` `ARMOUR`) and Pip (`folk.gd` `armour_for`) give it. |
| `scripts/highlands/tools.gd` | Pickaxe, axe, mallet: digging, mining, felling; blows by name (`NEED`) and by make (`POWER`). The hotbar (version 70): `HOTBAR` slots, tools in the first three, `USABLE` things in the rest (`Hand.slot`, `Hand.items`, `put_on`, `take_off`, `use`: the healing potion). The inventory screen puts things on it (`pack_screen.gd` `_hotbar`); keys 1 to 8 are `player_input.gd` `slot_pick`. Icons of 24 by 24: `item_art.gd` `icon`, `draw_small` (`art/items/`). Gathering (version 84): `find` falls back to `plants_near` (heather bushes, the beds' flowers: `FLOWERS`) when the tool has nothing of its own in reach; `_strike` calls `_gather`; `grow_back` repaints (`REGROW`). Checks: `tests/highlands_gather.gd`. |
| `scripts/save.gd` | Saved characters and worlds. |
| `scripts/lab.gd`, `scripts/ui/lab_screen.gd` | The lab's list of numbers; its screen, with the Spawn page (arena) and the Bosses page (version 69: any game with `boss_fights()`, `start_boss(id)`, `end_boss(id)`, optional `back_boss(id)`; a new boss only needs an entry there). |
| `scripts/ui/` | Screens: forge (`swing_forge.gd`), the Highlands forge (`forge_hall.gd`), HUD, inventory and a chest's inventory (`pack_screen.gd`: since version 71 its right side has two pages, the satchel and the equipment, `View.page`, `flip`, `eq_rect`, `stats_of`), shop, pause, save pick, title, online menu, version corner. |
| `scripts/net/` | Online play for two (on hold). |
| `scripts/art.gd`, `sfx.gd`, `music.gd`, `sim.gd`, `version.gd` | Loading art by name; sounds made in code; music; the game's dice; the version stamp. |
| `art/`, `parts/`, `scenes/`, `shaders/` | Pictures and their json; weapon parts as `.tres`; scenes; shaders. |
| `tools/` | Bakers and picture makers (map overviews, Rattlecrown kit, perk icons, the Windows exe). Not part of the game. `tools/highlands_kit/bake.py` bakes `art/highlands/` from the Art builder's code (`look.py` loads the concept v4 code and cuts each thing's picture and mark). |
| `tests/` | One suite per area (named after it), `run.sh`, `online.sh`, `version_check.gd`. |
