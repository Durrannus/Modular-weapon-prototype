# Code map for Claude

A short guide to where things are, so a session can find code without reading it all. This file is read into
every session in full, so keep it short: one line per script below, and put detail and history in
`docs/code-notes.md` or the README, never here.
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
- Every choice not made by Darren goes in the README (the version's section and "Choices made here that nobody has confirmed") as Claude's.
- The game's shown name is Aldervast (version 138, a working title): `project.godot` `config/name`, `title.gd` `NAME`.
  Saves stay in the folder they always had: `config/use_custom_user_dir` with `custom_user_dir_name`
  "godot/app_userdata/Modular Weapon Prototype". Never change that folder without bringing the saves across
  (`tests/saving.gd` `_name_and_folder` checks it).

## Checks
- `tests/run.sh [area ...]` runs the suites quietly: one line each, plus only what failed. Areas: `highlands`,
  `weapons`, `cave`, `forest`, `all` (the default, about 45 minutes on four cores), `wide` (the land helper over hundreds of chunks, about 25 minutes, not in `all`), or name single suites (`tests/run.sh lab`), with a word for one after a colon (`tests/run.sh highlands_den_small:only=many`).
  `--full` prints whole outputs; every suite's whole output is kept in `$CHECKS_LOG` (default `/tmp/checks`). A suite fails on a `FAIL` line, a bad exit, or (since version 120) a `SCRIPT ERROR` / `Parse Error` line: an error stops only the function it is in, so the suite would otherwise go on and end "0 failed".
  `CUT OFF` (version 168) = stopped by its time limit (15 minutes, an hour for a suite given a word, or `$CHECKS_LIMIT` seconds): it did not finish, and counts as failed. A run by hand under `timeout` says nothing when it is cut off: it has passed only when its own last line ("... 0 failed", "ONLINE TEST PASSED") is there. A new suite goes in one of run.sh's lists (or its `BY_HAND`): any run fails while one is in none. A suite that nears its limit is split (`highlands_den_hunt.gd` extends `highlands_den_maze.gd` with its own `_parts()` and `_what()`).
  Needs `GODOT=/path/to/godot` unless `godot` is on the PATH.
- New functions stay at most 80 lines and 5 blocks deep; the older ones over that may shrink, never grow
  (`tests/code_shape.gd`, under a second). It names what broke it: split it. When a tidy-up made some shorter, or a file
  with long functions moved, write its list afresh in that commit: `-s tests/code_shape.gd -- baseline`.
- While working, run the area you changed. Before each push run all of them, `wide`, `tests/online.sh <godot> fast`, `tests/online_highlands.sh <godot> minutes=1`, `tests/online_lobby.sh <godot>`
  (look for "ONLINE TEST PASSED") and the version check.
- One suite by hand: `godot --headless --path . --fixed-fps 60 -s tests/<name>.gd`.
- Pictures need a window: `xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 -s <script>`.
- `tests/light_cuts.gd` needs a window too, so it is not in `run.sh`: run it by hand (the line above with
  `-s tests/light_cuts.gd`, optional `-- out=<folder>/` for its pictures) whenever the light, the shader or the
  painter's rock changes. It must end "0 failed".


## Rules that bite (each cost a version once; detail in `docs/code-notes.md`)
- **ANY CHANGE TO `painted_land.gd` steps 1 to 6 (`_land`), `_put` or `land_painter.gd` `_light` MUST BE MADE IN `tools/land_helper/land.c` TOO**, then run `tests/run.sh wide`.
- All light fades, never cut off (Darren, 22 Dec). See "NO LIGHT IS CUT OFF" in the notes before touching light.
- Anything solid stood in the middle of a tile must `nav.block` it, however narrow.
- Anything new to take on the land joins `highlands.gd` `_to_take`; a new place's tall pieces join `_own_pieces()`; a new place cut into rock joins `_spark_clear`.
- Whatever draws a body asks `p.dressed(rel)` or `Look.texture(rel, look)`, never `Art.texture`.
- Say `Threat.dealer = <player or null>` just before any `take_hit()`.
- Online: every new place or system needs `net_state()` (plain values) and must follow the README's "Playing online" rules; `tests/highlands_same.gd` finds the first thing that parts.
- Every menu takes the mouse as well as the controller and keyboard (version 166): a new screen's buttons and tabs are clickable.
- **A TILE CAN LIE BELOW ZERO.** "No such tile" is `LandMap.NOWHERE`, never (-1, -1) or `.x < 0`; a place becomes a tile with `LandMap.tile_at`/`chunk_of`, `floori` or `>> 4`, never `int()`, `Vector2i(place)` or `/ 16`; `%` on a tile is `posmod`. `tests/below_zero.gd` finds the rest.
- Saves: one new top-level key per system, never rename or reuse one. Only the Prototype builder raises `Save.FORMAT`.
- How land is made: since version 168 a change goes in as a new form in `WorldGen.FORMS`, so every world saved before stays tile for tile with its digging. `WorldGen.GEN` stays as it is unless the Overseer agrees. `tests/saving_lands.gd` holds a world of every form to the land on file: if it fails, everybody's worlds change. A check that gives a `world_save` without "form" gets the OLD land.
- A new named place joins `WholeLand`'s `missing()`, or a new world may be made without it.
- Before running anything in `tools/new_art/`, read its row in the notes: several overwrite each other's output and have a set order (`cut_hand.py`, then hammer lift, sword edge, bow roll, `cut_stride.py`, new blows, `shrink_png.py`).
- The repo is public: the Sentry key, and Sentry's and Steam's own files, never go in it. They are given to `tools/make_exe.gd` when a copy is made.
- Art Darren has approved is never changed, and new art is shown to him before it goes in.
- In a NEW world the smith speaks first and holds the player: any check or script that starts a new world must hear him out (version 170).

## Repeated jobs
- Putting out a version (stamp, checks, Windows copy, tester branch, Bible log, telling the threads): `.claude/skills/push-version/SKILL.md`.

## Where things are
One line each. The detail, history and gotchas of every row are in `docs/code-notes.md`: grep it for the name, never read it whole.

| Path | What it holds |
|---|---|
| `scripts/boot.gd` | The game's front door: title screen, then the mode picked. Only it reads the lab file. |
| `scripts/game_base.gd` | What the test arena and the tutorial cave share: players, camera, world. |
| `scripts/main.gd` | The test arena (dummy, endless enemies, forge, lab, spawner). |
| `scripts/player.gd` | The player (about 5,300 lines): moves, dodge, aiming, the combo, every rune's effect, `MOVES` (each attack step). |
| `scripts/player_input.gd`, `input_setup.gd` | One player's controls per tick; every input action registered in code. |
| `scripts/weapon/swing_build.gd` | Weapon data and rules: metals, blade/bow/hammer/staff shapes, parts, runes and threads (`FITTINGS`), `*_info()`, a rune's forge sentence (`sentence`, `base_sentence`, `thread_lines`; more in the notes. |
| `scripts/weapon/*_art.gd` | `held_art.gd`: the new bodies' approved standing, walking and attacking frames with the weapon drawn in (see player.gd). |
| `scripts/enemy.gd` | Arena and cave enemies (crabs, dummies), damage taking, the Stagger meter. |
| `scripts/cave/` | The tutorial cave (`cave.gd`), its crawler, burrower, forge guardian, hazards, screen furniture. |
| `scripts/highlands/highlands.gd` | The Highlands game: makes the world, players, systems, saving hooks, the Highlands-only shares. |
| `scripts/highlands/opening.gd` | Opening a Highlands world while the loading screen plays: `start(g)`, `stage` ("land": `game.lay_land()` on a thread; "paint": the first view's chunks on the painting threads, each from `LandMap.frozen()`, never every thread at once; more in the notes. |
| `scripts/highlands/world_gen.gd`, `land_map.gd` | Making a map from a seed (rings, places, ore, dressing, pine groves); the map as tiles. A tile's number is `LandMap.key(x, y)`, and `LandMap.tile(k)` undoes it: never write the sum out (`tests/code_shape.gd` fails). Tiles go from `LOW` (-384) to `END` (1152): the Highlands are 0 to 767. |
| `scripts/highlands/save_count.gd` | How a world save counts its tiles (`"count": 2`), and an older one's numbers brought up to date as it opens. |
| `scripts/highlands/land_painter.gd`, `land_view.gd`, `veins.gd` | Painting the land from the art kit (and the snow kit round the Den: `_snow_edge`); showing it near the camera; ore veins. |
| `scripts/highlands/painted_land.gd` | THE PAINTED LOOK. Static, run on the painting threads: `ON` (a switch, not in the lab), `load_art()` (the pictures in `art/highlands/painted/`, from `tools/new_art/cut_world.py`), `paint(m, cx, cy, art, sheets, glow)` -> {img, floor}; more in the notes. |
| `scripts/highlands/land_helper.gd`, `native/`, `tools/land_helper/` | THE LAND HELPER: the slow half of painting a chunk in C, about 20 times as fast, the same bytes. |
| `scripts/highlands/herd_look.gd` | The painted cow and crow: which move shows and how it is drawn (herd.gd, scenes/kill.gd; version 180). |
| `scripts/highlands/noise.gd`, `herd.gd` | Version 142 (Darren: "animals need to be scared of you, and attempt to run away on sight or noise"). |
| `scripts/highlands/land_grow.gd` | The ground answering what grows in it (concept v4, version 65): turf by the damp rule, texture, flower beds, the Scrapyard's trodden yard, plants drawn into the ground, drifts of foliage for each section (`_foliage`, version 66); more in the notes. |
| `scripts/highlands/land_light.gd`, `shaders/highlands_light.gdshader` | The Highlands' light: dark by depth under the hill, lamp pools stopped by rock tops, ore and fungi glow, snow cool, day and night (always on since version 73: `clock`, `phase`, `dark`, `share`; the lab's `ALWAYS_DAY` stops it). |
| `scripts/highlands/charts.gd` | The small map, the whole map on M, the seen land, the lab's map switch, the day strip under the small map (`day_shown`, `day_rect`, `_draw_day`, version 73). |
| `scripts/highlands/night.gd` | Night: what the dark does (`LandLight.dark()`): foes see further (`Pack.sight_share`) and hit harder (`harder`, asked by the player's `take_damage`), neutral groups turn (`Pack.wild`), hunting packs (`prowlers`; more in the notes. |
| `scripts/highlands/events.gd` | The land's events, one at a time (`running`, `next_in`), each marked on the maps (`marks`, drawn by charts `_draw_event`): the rockslide (`start_slide`, `slide_spot`; the rock is `LandMap.fill`, saved as the changes' "filled"; more in the notes. |
| `scripts/highlands/spark_plan.gd`, `forge_sparks.gd`, `scripts/ui/sparks_page.gd` | THE FORGE SPARKS. `spark_plan.gd` (static, run on the land's thread by `lay_land`, own dice "the Forge Sparks' pockets", changes nothing on the land): `make(map, avoid)` ({spots: [{tile, ring, pocket}], order}; `avoid` tiles or [tile; more in the notes. |
| `scripts/highlands/ember_fall.gd` | EMBERS AT NIGHT: `EVERY`, `MOST` (near), `EVER` (on the land), `MEMORY` (lab), `spot()`, `fall(tile)`, `lands(t)` (tiles), `clear(t)` (no thing's PICTURE touches one; `highlands.gd` `_stood_on`, `_own_pieces`); more in the notes. |
| `scripts/highlands/foes.gd`, `foe_plan.gd`, `nav.gd` | Who lives where (goblin ground round the Scrapyard: `SCRAP_REACH`; hound ground in and near the snow; the moor's creatures everywhere else: `_creatures`; the wildlife, version 85: `_wildlife`, groups of their own added last; more in the notes. |
| `scripts/highlands/snow.gd` | The snowy section round the Hound Den: where snow lies (`depth`, `chunk`), the Den's mouth (`stamp`), the falling snow. |
| `scripts/foes/` | The Highlands enemies (`foe.gd` shared; hound, slinger, scrap brute, shaman, bat, rock), Rattlecrown, the moor's neutral creatures (`creature.gd` shared: ambling, the moor sheet; boar, badger, capercaillie; version 129; more in the notes. |
| Who an enemy goes for (version 156; README "Who the enemies go for") | `scripts/foes/threat.gd`, `enemy.gd` `threat`, `mid_blow()`, `back_line()`; `may_go_for(p)` on a kind that may not go for everybody. |
| Hounds take turns (version 156; README) | `scripts/foes/hound.gd` `_my_turn()`, `TURNS`, `p.hounds_due` (in `net_state()`). |
| A character's look and name (23 December; README "Making your own character") | `scripts/look.gd` (`clean`, `texture`, `keep_only`), `scripts/look_ahead.gd` (what a character carries is read and coloured on a thread: a new sheet of a blow goes into `HandArt.sheets`, of a tool into `tools.gd` `belt_sheets`); more in the notes. |
| Bronze armour (version 151; README) | `scripts/highlands/armour_gifts.gd` (what a piece gives besides defence: only the four weapon helms do; ask `gear.gift(p, what)`), pieces in `armour.gd`, recipes in `stations.gd`. |
| The Bible's small missing things (version 150; README) | `scripts/highlands/night_bats.gd` (held by `night.bats`; a flock's key in `foes.packs` is -100000; `bat.gd` `wild`: `NIGHT_HP`, `CIRCLE`, `NIGHT_REST_*`; when: `night_raids.gd`), `rare_elites.gd` (`foes.rare`; own dice; more in the notes. |
| Pace of a fight (version 149; README) | A foe well off the screen is not drawn afresh: `foe.gd` `far_off()` (`UNSEEN`; Rattlecrown and the Wyrm always are), `_redraw`; anything a foe draws further than that from its feet must not count on it. |
| `scripts/highlands/crown.gd`, `crown_plan.gd`, `yard.gd` | THE PAINTED SCRAPYARD AND THE FOUR-PHASE FIGHT. `crown_plan.gd` (static): `book()` (`art/scrapyard/new/dungeon.json`, from `tools/new_art/cut_scrapyard.py`: size, `rooms` in tiles, `floor` tiles, `blocks` solid boxes, `gates`, `levers`; more in the notes. |
| `scripts/highlands/loot.gd`, `loot_plan.gd` | Chests, drops, coins, Memory. What the wildlife leaves: `Loot.DROPS`. |
| `scripts/highlands/rarity.gd`, `drops.gd` | Version 120. `rarity.gd` (static): `ORDER`, `INK` (common white, rare blue, epic purple, legendary orange, quest green), `OF_PART` (a part table's `found` to a rarity), `of(item)`, `ink`, `DANGER` (the danger marks' red); more in the notes. |
| `scripts/highlands/finds.gd` | The keepers' finds: the Wider thread at the Watchpost (by its cairn, or its posts), the Split thread in the Quarry's cut, the Shale Limbs by the Gorge's cairn (`FINDS`, `plan` worked out from the land like the chests; more in the notes. |
| `scripts/highlands/quarry_plan.gd`, `quarry.gd` | THE OLD QUARRY'S JOBS. `quarry_plan.gd` (static; ONLY the map and plain values, so it may run on the thread that lays the land: no nodes, no `Art.texture`, no `randi()`): `make(map, chest_plan, folk_plan)` -> {ok, cut, camp, dir, way; more in the notes. |
| `scripts/highlands/watchpost_plan.gd`, `watchpost.gd` | THE KEEPER'S WATCHPOST. `watchpost_plan.gd` (static; the map and plain values only, it runs on the land's thread): `make(map, chest_plan, folk_plan)` -> {ok, at, ruin (Rect2i 5 x 4), solid, lectern, camp {fire, cart, banner, barrel, pot}; more in the notes. |
| `scripts/highlands/den_plan.gd`, `den.gd`, `nib.gd` | THE HOUND DEN. `den_plan.gd` (static; the map and plain values only, it runs on the land's thread): `make(map, chest_plan)` -> {ok, yard, caches, mouth, gap, way, side, deep, mid, hole, steps, chest, remains, pup; more in the notes. |
| `scripts/highlands/den_maze.gd`, `den_things.gd`, `den_floor.gd`, `den_rooms.gd`, `den_hunt.gd`, `scripts/foes/hunted.gd` | THE HOUND DEN'S MAZE. ON THE LAND'S THREAD, static, plain values: `den_maze.gd` `make(map, plan, ...)` (places as blobs put down in the rock that is left, joined by cheapest ways 2 tiles wide, loops; `data`/`from_save`; more in the notes. |
| `scripts/highlands/gorge_plan.gd`, `gorge.gd` | ECHO GORGE. `gorge_plan.gd` (static; the map and plain values only, it runs on the land's thread): `make(map, chest_plan, folk_plan)` -> {ok, line, entrance, far, great, bells [{tile, side -1 rock on its left / 1 on its right; more in the notes. |
| `scripts/highlands/cairn_plan.gd`, `cairns.gd` | CAIRN FIELD. `cairn_plan.gd` (static; the map and plain values only, it runs on the land's thread): `make(map, chest_plan, folk_plan)` -> {ok, at, grid (the middle hollow's tile), stone (the carved one's), pattern [9 of "", "tall"; more in the notes. |
| `scripts/highlands/grown_foot.gd`, `shaders/grown_foot.gdshader` | The grass, earth or snow over a thing's foot, in the ground's own light (`over`, `ground`; `land_view.gd` tells it the light). |
| `scripts/highlands/place.gd` | What the places' own scripts share (Cairn Field, the Fault): a Node2D with `game`, `map`, `world`, `players`, `plan`; `Piece` (a node that draws through a Callable), `_load(folder)` (`art/<folder>/<folder>.png` and its json book), `_put(n; more in the notes. |
| `scripts/highlands/fault_plan.gd`, `fault.gd` | THE FAULT. `fault_plan.gd` (static; the map and plain values only, it runs on the land's thread): `make(map, chest_plan, folk_plan)` -> {ok, fall, shut, way, arena, altar, wall, mark, entrance, from, room, middle, seam, crystals, crusts; more in the notes. |
| `scripts/highlands/wild_plants.gd` | WILD PLANTS TO GATHER: `ITEMS` (thistle, toadstool, bog_cotton, bracken, reeds: ingredients nothing uses yet), `item_of`, `near(m, from, reach)` read from the same drifts the painter draws; `tools.gd` `plants_near` adds them; more in the notes. |
| `scripts/highlands/pages_plan.gd`, `pages.gd` | THE KEEPERS' PAGES, the side quest "Who Put the Forge to Sleep?". |
| `scripts/highlands/carry_look.gd` | The keg in your arms: lifting, walking and putting down (told to the player through `tool_look` "layers"). |
| `scripts/highlands/cold_water.gd` | Icy water you go into to the waist (the Den's lake; any place may ask it): the hurt, the wade, climbing out. |
| `scripts/weapon/sky_rock.gd` | One burning rock out of the sky, big or small (the Faultline Blade's shower: `unique_fx.gd` `swung`). |
| `scripts/highlands/deep_quarry_plan.gd`, `deep_quarry.gd` | THE DEEP QUARRY: the Shale Wyrm's round under the Old Quarry. |
| Two computers, one game (23 December; README) | `net_state()` in quarry, watchpost, den (with nib), gorge, cairns, fault, deep_quarry (with `scripts/foes/wyrm.gd`), pages, sites, errands, and `scripts/weapon/unique_fx.gd` (one a player, with its golem): plain values only; more in the notes. |
| Ways that stay open (version 154; README) | `scripts/highlands/way_through.gd` (static, map pixels, runs on the land's thread): `shuts(map, box, solids, own, body)` (would `box` part ground on foot, looked at `ROUND` tiles each way at `STEP` px; more in the notes. |
| No chest half behind something (for version 165; README) | `scripts/highlands/chests_aside.gd` (static, runs on the land's thread, called by `highlands.gd` `lay_land` once everything else is on the land; more in the notes. |
| Everything within reach from the front (version 154; README) | `sites.gd` `AT` (nothing to take stands lower than the site's own foot: its clear ground ends 50 picture pixels below). |
| `scripts/sounds.gd` | THE RECORDED SOUNDS. `BOOK` name to {db, crowd, group, name, files}: ONE LINE TO SWAP A TAKE; files `art/sounds/<file>.ogg` (`voices/`, `wyrm/`, `places/`, `everyday/`, copied as they are from `/mnt/project-files/audio/sounds-v1/`, read only). |
| `scripts/footsteps.gd` | FOOTSTEPS: when a foot comes down and on what ground; never heard by animals or goblins. More in the notes. |
| `scripts/blow_sounds.gd` | What a swing, a blow and a shot sound like: by the weapon and by what was struck (`MADE_OF`). |
| `scripts/rumble.gd` | THE CONTROLLER'S RUMBLE (181) and the only caller of `start_joy_vibration`: `Rumble.feel(p, what)`, `near(at, what)`; `BOOK` holds the strengths. Felt only: no dice, no state. |
| `scripts/highlands/sites_plan.gd`, `sites.gd`, `streams.gd` | THE MOOR'S SMALL SITES AND LITTLE STREAMS. `sites_plan.gd` (static; the map and plain values only, on the land's thread, after every place and granite; its own dice): `make(map, chest_plan, foe_groups, taken, used; more in the notes. |
| `scripts/highlands/long_walks.gd`, `fill_ground.gd`, `beacons_plan.gd`, `beacons.gd` | THE KEEPERS' BEACONS on the long empty walks (README "Beacons, grottos and little scenes"). `long_walks.gd`: how far every tile is from something worth remembering; `highlands.gd` `_fill_out` (last in `lay_land`), `_add_fillers`, `_tick_fillers`; more in the notes. |
| `scripts/highlands/cracks_plan.gd`, `cracks.gd`, `grottos.gd`, `pocket.gd` | THE CRACKS IN THE ROCK AND THE GROTTOS BEHIND THEM (same README section): crystal, bats, cache, frozen. `pocket.gd` opens a room in the rock (the Forge Sparks use it too); more in the notes. |
| `scripts/highlands/critters.gd`, `critters/` | LITTLE CRITTERS, only to look at (README "Little critters"): each screen has its own, their own dice, nothing saved or sent; `critters/spots.gd` where each lives, `crawler.gd`, `flyer.gd`, `hopper.gd` how. Also `perched`: the crows up on cairns, for `herd.gd`. |
| `scripts/highlands/scenes.gd`, `scenes/`, `scripts/foes/thief.gd` | LITTLE SCENES ON THE LONG WAYS (same README section): `rivals`, `kill`, `thief`, one at a time, each a script on `scenes/scene.gd`; more in the notes. |
| `tools/new_art/make_fill.py` | The stand-in pictures of the three rows above, `art/fill/` (`--preview FILE`); from approved pieces where it can, no approved file changed. |
| `scripts/highlands/near_home.gd` | THINGS PUT RIGHT ON A LAND AFTER IT IS MADE, no `WorldGen.GEN`. |
| `scripts/highlands/delver.gd`, `scripts/ui/ore_page.gd` | THE DELVER'S PERKS. `delver.gd` (a Node, `highlands.gd` `delver`, ticked after `levels`): every rule of the tree but Ore Sense's ore (levels.gd `_sense`) and Deep Pockets (gear.gd `size_of`). |
| `scripts/highlands/smoke_word.gd` | THE SMITH TELLS OF THE SMOKE, owned by `folk.gd` (`smoke_word`). |
| `scripts/highlands/hints.gd` | THREE HINTS FOR A NEW PLAYER, owned by `levels.gd` (`levels.hints`). |
| `scripts/highlands/taught.gd` | TIPS TAUGHT ONCE, per character: `Taught.shows(i, id)` for a line that is drawn, `Taught.once(i, id)` for one said once; the store is `levels.hints.taught`, saved as "taught". |
| `scripts/ui/last_touch.gd` | What was touched last, controller or keyboard and mouse, for screens that are nobody's own (`pause_menu.gd`, `settings_screen.gd`): `feed(event)`, `on_pad()`. |
| `scripts/input_setup.gd` (buttons) | THE CONTROLLER'S BUTTONS ARE READ FROM THE INPUTMAP ONLY: static `is_pad(event, action)`, `pad_button(device, action)`, `pad_down(device, action, far)` (triggers too); actions "pause", "inventory", "whole_map" beside the older ones. |
| `scripts/cave/boat_intro.gd`, `boat_sound.gd` | THE NEW OPENING, ON since Darren's yes: `OLD` (the lab, Forge guardian page; 1 plays the old one, `art/cutscene/intro`); `tools/film_opening.gd` films it. |
| `tools/new_art/make_moor.py` | THE MOOR'S LAST OLD PICTURES. Run after `cut_world.py` (it adds to `art/highlands/painted/objects.png` and `painted.json`; running it again changes nothing; `--preview DIR`), then `shrink_png.py` and `--import`. |
| `scripts/highlands/errands.gd`, `reforge.gd`, `pips_trade.gd`, `scripts/ui/smith_screen.gd` | THE SIDE QUESTS, REMAKING AND SELLING PARTS. `errands.gd` (a `place.gd`, `highlands.gd` `errands`): the keepers' tongs (`TONGS` "keepers_tongs", a `Bag.BOSS` thing; `tongs` ""/taken/given, `spot` in the Quarry's own ground); more in the notes. |
| `scripts/foes/wyrm.gd`, `wyrm_part.gd`, `wyrm_art.gd`, `wyrm_fx.gd` | THE SHALE WYRM, the Deep Quarry's optional boss; kind "wyrm" in `make.gd` (no elite), `enemy.gd` `BOSSES`, the arena's Spawn and Bosses lists. |
| `scripts/highlands/uniques.gd` | WHERE THE FOUR UNIQUE PARTS LIE. Static, on the land's thread: `spots(chest_plan, home, seed)` (the chests that say "unique" and far hidden rooms: `SPOTS` 10, `FAR_OUT`, `APART`), `deal(chest_plan, home, seed, saved, opened)` -> {chest id; more in the notes. |
| `scripts/weapon/unique_fx.gd`, `golem.gd` | WHAT THE FOUR UNIQUES DO. `player.gd` `unique_fx` (one a player) is told by one-line hooks: `tick`, `hitting(e)`, `landed(hits, dmg)` (Faultline Blade's rocks: `Rock`), `blocked(amount, by)` (Cairn Head's Bulwark), `boulder(arrow; more in the notes. |
| `scripts/weapon/swing_build.gd`, `player.gd`, `hand_art.gd`, `held_art.gd`, `scripts/ui/swing_forge.gd` (the weapons batch) | THE WEAPONS BATCH OF 22 DECEMBER 2026. TYPES FAR APART: the shapes' tables in `swing_build.gd` (damage, speed, reach, walk, `knock`; bows `quiver`, `flight`; hammers `impact`; staffs `size`, `flight`), `MIDDLE_SHAPE`, `heft(kind; more in the notes. |
| `scripts/highlands/levels.gd`, `perks.gd`, `striker.gd`, `warden.gd`, `mender.gd` (the Delver's `delver.gd` is the quarry builder's) | Memory and the forge's levels, and THE ROLE TREES AS DARREN SETTLED THEM ON 24 DECEMBER 2026 (README "The role trees redone"; older rows and notes about Open, Exposed, Sharp, Plate or Kill Rush no longer hold). |
| `scripts/ui/trees_page.gd` | THE ROLE TREES' SCREEN: FOUR STANDING STONES. A STAND-IN until the banners have proper art; look only, static, called by `forge_hall.gd` for its view "trees": `draw`, `move`, `press`, `click`, `tells(hall, id, shut)` (what the tag says); more in the notes. |
| `scripts/highlands/trees_wait.gd` | THE ROLE TREES WAIT FOR THE SMITH'S JOURNAL. Owned by `levels.gd` (`levels.trees_wait`): `shut()` (nothing learnt or forgotten; ask it before any words that call for a point to spend), `why()`, `aim()`, `quest()`; more in the notes. |
| `scripts/highlands/downed.gd` | A KNOCKED-OUT FRIEND GOT BACK UP (`game.downed`, only with two or more players): `lies(p)`, `near(i)` (who can be helped; `highlands.gd` sets `interact_ready` for it), `UP_TIME`, `UP_HEALTH`, `LIE_TIME`, `GIVE_UP`; `time_of` (Helping Hand). |
| `scripts/highlands/folk.gd`, `folk_plan.gd` | Pip, his cage, the quests and their list, the waystone. The goal: `aim()` is the one line, `aim_lines`, `aim_rect` its plate under the small map and the day strip, `_draw_aim`; the old list (`track_at`; more in the notes. |
| `scripts/highlands/bag.gd`, `gear.gd`, `accessories.gd` | The inventory, the Accessory Satchel, what each accessory does. Whatever reads slots from a save uses `Bag.saved`; a renamed thing goes into `Bag.RENAMED`. |
| `scripts/highlands/armour.gd` | Scrap armour: the pieces, where each is worn (`SLOTS`), `DEFENCE`, `cut`. |
| `scripts/highlands/shovel.gd` | Digging with the shovel from the bar: one for each player, asked by `tools.gd` each tick. |
| `scripts/highlands/new_on_bar.gd` | A new thing flies to its slot on the bar and the slot stays lit (`add`, `still`, `draw`). |
| `scripts/weapon/range_ring.gd` | The lab's circle: how far the weapon in hand reaches. |
| `scripts/ui/turns.gd` | THE WHEEL'S RULE for every list: the wheel moves it, pointing never does (`way`, `top`). A new list goes by it. |
| `scripts/ui/shield_piece.gd` | The Mender's shield on a health bar: silver, past the end of the health; its mark and number. |
| `scripts/highlands/tools.gd` | Pickaxe, axe, mallet: digging, mining, felling; blows by name (`NEED`) and by make (`POWER`). |
| `scripts/highlands/stations.gd`, `scripts/ui/station_screen.gd` | The test smelter, workbench and anvil by the cave mouth: `stamp` puts them on the land as kit things every time it opens (`WANT`, `_fits`: clear of the door, chests, Pip's camp); `setup` adds their interactables; `RECIPES`, `NEEDS`; more in the notes. |
| `scripts/highlands/goblin_split.gd`, `goblin_deal.gd`, `goblin_camp.gd`, `goblin_market.gd`, `goblin_trade.gd`, `his_gate.gd`, `ui/stall.gd` | THE GOBLINS SPLIT once Rattlecrown has fallen: the two gangs and how each feels about the players (0 to 6), who camps where, their rags, the market in the Scrapyard's Gatehouse (a stall for each land: `TRADERS`), Rattlecrown's own gate behind it for a rematch, how far the goblins have grown (`step`). A band's behaviour is `pack.gd` `mood`. |
| `scripts/highlands/market_dress.gd` | The goblin market's bunting (a string hangs once its traders have come) and what stands about in it; README, "The goblins split" |
| `scripts/highlands/memory_rival.gd` | THE RIVAL: at dark a goblin comes for the Memory you dropped; who comes, where he is, who has what (`dropped`, `marks`); README, "Your rival" |
| `scripts/highlands/station_steps.gd` | BETTER STATIONS: the table of what each station becomes, a row a land (`STEPS`, `NEEDS`, `id_at`, `after`); recipes of a step are in `stations.gd` (`"step"`); README, "Better stations, and steel" |
| `scripts/highlands/build_fence.gd` | Oak fences and their gate: how they join (`join`), what stops you, a gate's opening (`use`). |
| `scripts/highlands/steel_helms.gd` | What each steel helm does more than iron's (`crit`, `stun`, `spared`, `kill`, `off`); how much: `armour_gifts.gd` `MORE_MUCH`. |
| `scripts/forest/steel_lesson.gd` | The woodcutter shows how steel tools are made (`shows`, asked by `woodcutter.gd` `talk`). |
| `scripts/foes/memory_goblin.gd` | That goblin: an ordinary warrior on his way, your rival once he has it (`holds`). |
| `scripts/foes/goblin_runes.gd` | The twelve active runes at a goblin's size (`FROM`, `HURT`, `play`, `make`). |
| `scripts/highlands/scenes/gangs.gd`, `scripts/foes/brute_king.gd`, `shaman_king.gd`, `scripts/ui/gang_row.gd` | The gangs' fights near the line, the two would-be kings, Pip's row of faces. |
| `scripts/highlands/world_shape.gd` | WHOSE GROUND IS WHOSE: the ragged shape of every biome round the Highlands, from the world's number, the main way's direction and `rim` (how far out the Highlands go, kept in the save). Who owns a tile: `LandMap` `owns` / `own_map`, by whole chunks, never a box. Checks: `tests/biomes.gd only=laid,stays`, `tests/forest.gd`. |
| `scripts/highlands/forest_side.gd` | WHERE THE FOREST LIES: opposite the Scrapyard's gate through the cave (`line`), how far out the Highlands go (`outline`), where ways could enter it (`gates`). Checks: `tests/biomes.gd only=places`; `tests/forest_spots.gd` helps checks find ground in it. |
| `scripts/highlands/biomes.gd`, `scripts/forest/forest_job.gd`, `forest_ready.gd`, `scripts/breath.gd` | ANOTHER BIOME IN A WORLD, laid while the game runs, on a thread that rests, and copied in on the same ticks on both computers. On since version 177 (`Biomes.ON`). Its own map is `LandMap.own_map(x, y)`; `map.region` is only the Highlands, `map.all_ground()` everything. Checks: `tests/biomes.gd`, `tests/online_biomes.sh`. |
| `scripts/highlands/forest_edge.gd`, `shaders/forest_mound.gdshader` | THE FOREST SEEN COMING along its ways: oaks on the rock, leaves, ferns, shade (looks only). Pictures `art/forest/edge.png`, baked by `tools/new_art/cut_edge.py`. Checks: `tests/biomes.gd only=edge`. |
| `scripts/highlands/forest_ways.gd`, `forest_way_finds.gd`, `scripts/forest/forest_on_map.gd` | THE WAYS from the Highlands into the forest: planned from the forest's gates and cut into the rock on every opening, shut by boulders until the forest is there; what lies along them; the forest's colours on the maps. Checks: `tests/biomes.gd only=ways`. |
| `scripts/forest/forest_life.gd`, `forest_little.gd` | WHAT GOES ON IN THE FOREST IN A WORLD: hangs the forest's tools, finds, chests, Sparks and enemies on the Highlands' own systems (the lab's `forest.gd` keeps them apart); the small things at its bare spots. Checks: `tests/forest_life.gd`. |
| `scripts/forest/`, `shaders/forest_ground.gdshader` | HOLLOWOAK FOREST: a land of its own, opened from the lab, NEVER saved there. `forest_gen.gd` makes it, `forest_cover.gd` fills its woods (no false gaps), `forest_roots.gd`, `forest_sites.gd`, `forest_trees.gd` lay roots, small sites, trees; `forest_ores.gd` iron, coal and what cannot be dug; `forest_plants.gd` what is gathered; `forest_finds.gd` what is done there (`ROOT_AXE`: the one gate), `forest_tools.gd` felling, digging, gathering. |
| `scripts/forest/forest_yard.gd` | THE WORK YARD: iron to try out by the forest's way in (lab only; goes when the lands are joined). |
| `scripts/forest/foes/` | THE FOREST'S ENEMIES (README "Hollowoak Forest's first three enemies"): `forest_foes.gd` keeps them (extends `highlands/foes.gd`), `forest_plan.gd` who lives where, `forest_foe.gd` what they share, `ills.gd` poison, slow, hold, bog, thorns; one script a kind. Pictures `art/forest/foes.json`. |
| `scripts/forest/herbalist.gd` | THE HERBALIST (README "Hollowoak Forest's herbalist"): her words, the satchel, `kept`, `marks()`, `aim()`; `herb_plan.gd` works out a land's favour from its map; `herb_shop.gd` her shop. Pictures `art/forest/folk/`. |
| `scripts/forest/woodcutter.gd` | THE WOODCUTTER (README "Hollowoak Forest's woodcutter"): his hut chopped open, the grabbers the noise brings, his room (`_moves_in()`), the Mossweave Boots. |
| `scripts/forest/stuck_goblin.gd` | THE GOBLIN IN THE ROOTS (README of that name): where he is (`lay`, on the forest's thread, kept in its `folk`), his shouting, and that he walks off once cut free (`goblin_split.gd` `find`). |
| `scripts/highlands/farm.gd` | THE WEE FARM (README "A wee farm"), Highlands and forest alike: beds, growing, seeds. `farm_plants.gd` the table (a row a plant), `farm_look.gd` how it looks, `farm_work.gd` the hoe's and the can's moves. Shops: `herb_shop.gd` `FAVOURS`, `wood_shop.gd`. Two computers: `TEST=online_farm`. |
| `scripts/highlands/traces.gd` | THE GROUND REMEMBERS (README of that name): what each plant leaves in heather and does in a potion, a row a plant; pairs; a mix's name ("mending=sloe"). `mix_art.gd` the bottles' colours, `scripts/ui/brew_shelf.gd` the heather on the brewing stand. |
| `scripts/save.gd` | Saved characters and worlds. Version 155: `own_number(character)` ("uid", sixteen letters and digits, made once), `clean_number` (one from another computer), `write_text`, `only` (while an online game runs the only [kind; more in the notes. |
| `scripts/lab.gd`, `scripts/ui/lab_screen.gd` | The lab's list of numbers (the file says which version wrote it since version 163; `TURNED`: a switch whose default Darren has turned round counts only from a file of that version or later); its screen; more in the notes. |
| `scripts/ui/` | Screens: forge (`swing_forge.gd`; one page since version 167, the `NL_*` one described further down: the old plates, their ring and `NEW_LOOK` are gone; `links` are the threads' arrows, `seat_button` an active rune's button; the ruby seat; more in the notes. |
| `scripts/net/` | ONLINE PLAY FOR TWO (README "Playing online": the rules every new piece of game code must follow). `steam_link.gd`: joining through Steam, only in a copy made with it. |
| `scripts/voice.gd` | Spoken lines: `LINES` (each id's speaker, the Bible's words, loudness, and where the game says it or why not yet), `text`, `length`, `say(node, id)` (on the "Voices" bus, one at a time, the music ducked under it), `stop`, `speaking`, `ON`; more in the notes. |
| `scripts/highlands/tunes.gd` | Which music the Highlands play, asked each tick by `highlands.gd` (`tunes`): `place` ("moor", "home", "underground", "scrapyard", "boss", "red", "hush"), `place_at(at, was_home)`, `_where` (Rattlecrown's fight first: `crown.called_out`; more in the notes. |
| `scripts/settings.gd` | The player's settings: `DEFAULTS`, `values`, kept in `user://settings.cfg` (`file`), read by `boot.gd` before the lab (`start`), `get_value`, `set_value`, `apply` (`DamageNumber.SHOWN`, `Words.SHOWN`, `CameraRig.SHAKE`, the window); more in the notes. |
| `scripts/crash_reports.gd` | Crash reports to Sentry, only from a packed copy made with them (`tools/make_exe.gd` `sentry=`). |
| `scripts/art.gd`, `sfx.gd`, `music.gd`, `sim.gd`, `version.gd` | Loading art by name; sounds made in code; music; the game's dice; the version stamp. |
| `art/`, `parts/`, `scenes/`, `shaders/` | Pictures and their json; weapon parts as `.tres`; scenes; shaders. |
| `tools/` | Bakers and picture makers (map overviews, perk icons, the Windows exe; the old Rattlecrown kit left with version 122). `addons/fetch.sh` fetches Sentry and GodotSteam. |
| `tests/` | One suite per area (named after it), `run.sh`, `online.sh`, `version_check.gd`. `below_zero.gd` (with `below_zero_side.gd`, run inside its copies): the Highlands wholly below zero are the same land. |
| `scripts/highlands/helpers.gd` | THE HELPERS' ROOMS. Static, builds nothing: `HELPERS` (one row a helper: bed, needs, special), `parts`, `look(homes, who, tile)` ({ok, done, bed, own, tiles, special}), `rooms`, `home(among, had)`, `started`, `missing_words`, `stand`. |
| `scripts/highlands/landing.gd` | WHERE A JOURNEY ENDS: `places(game, to, n)` (asked by `folk.gd` `_arrive`): each player's place, the nearest to in front of the stone where they can stand and nothing hides them (`stands`, `hidden`; the land's things by their pictures, another biome's by their `hides`; more in the notes. |
| `scripts/highlands/waystone_plan.gd`, `waystones.gd`, `scripts/ui/waystone_screen.gd` | THE WAYSTONES. The plan is static: `make` (where each stands, after every stamp, never saved), `cost`, `pay`, the words. |
| `scripts/highlands/whole_land.gd`; `world_gen.gd` "The main ways" | THE SMALLER HIGHLANDS. TWO FORMS OF LAND: `WorldGen.FORMS`, `FIRST` 1 (every world saved before: tile for tile, `GEN` stays 8) and `SMALL` 2 = `NEWEST`; `WorldGen.make(seed, form := NEWEST, from := 0)`; `LandMap.form`; more in the notes. |
| `scripts/highlands/granite.gd`, `granite_paint.gd` | GRANITE. `lay` fills `LandMap.granite` each time a world opens, after the stamps and before the save's digging; the tiles stay `ROCK` in the land's kinds. |
| `scripts/highlands/brews.gd` | POTIONS. What works in each player (`left`, seconds; `lasts(i)`: how long one works for player i, longer with a Forge Spark's boost, version 145), `drink` (from `tools.gd` `use`), `pace` and `softened` (asked by `gear.gd`), `charts.sight`; more in the notes. |
| `scripts/weapon/meters.gd`, `scripts/ui/meter_row.gd` | THE WEAPONS' METERS: the sword's Focus and the hammer's Force, one `Meters` for each player (`p.meters`: `blow` before a hit's damage, `landed` after it, `hurt`, `pace`), and the one place all four weapons' resources are drawn; more in the notes. |
| `scripts/cave/crate_screen.gd` | THE SHIP'S CRATE as a chest's own screen. A look in it is part of the cave's ticks (the cursor goes by `input.move`); the mouse and closing go through `Net.command(["crate", ...])`. |
| `scripts/cave/prison.gd` | THE SMITH'S PRISON east of the forge room. `holds` is its floor, `shut_way` the posts, `start`, `tick` and `let_go` the chains (the cave's stage "chains"). |
| `scripts/highlands/forge_room.gd` | THE FORGE ROOM under the door by the cave. SWITCHED OFF since version 163 until it is drawn anew (Darren, 26 December: "Let's just have the menu back on the door for the forge"; it was on in versions 150 to 162): `ON` 0; more in the notes. |
| `scripts/highlands/salvage.gd`, `scripts/ui/salvage_page.gd` | SPARE FOUND PARTS BROKEN DOWN INTO MEMORY: static rules (`parts`, `asks`, `break_down`, `WORTH`) and the forge screen's page "salvage" (`forge_hall.gd` `open(i, page)`); more in the notes. |
| `scripts/highlands/light_move.gd` | A torch or lantern held out to a keg's fuse (`quarry.gd` `lighting`, sheets `art/body/tools/*_light.png`). |
| `scripts/highlands/put_move.gd`, `settle.gd` | PUTTING A THING DOWN: the player's bend (`tools.hands[i].put`, sheets `art/body/tools/*_put.png`) and the thing's own last drop. |
| `scripts/highlands/near_chests.gd` | CRAFTING FROM CHESTS NEARBY and which recipes show. Static: `by` (the placed chests a player can reach into), `inside`, `take` (bag first), `shows`, `ALWAYS` (never hidden). |
| `scripts/highlands/greenwood_light.gd` | FOLLOW THE LIGHT. Fires once `loot.forge_twice` is set and somebody is home; `leads()` is asked by `folk.aim` and `charts.light_tile`; the light on the ground is laid as a mesh whose corners are clear in rock (`_lay`, `_open`). |
| `scripts/highlands/mites.gd`, `scripts/foes/ore_mite.gd` | THE ORE MITES. `make` is static, from the land before a save's digging; each nest is a group in `foes.plan` ("mites", neutral). |
| `scripts/highlands/pips_wares.gd` | What Pip sells besides: the sewn pack and satchel (`TAKES`), Wanderer's Boots, bottles. |
| `scripts/highlands/seed_bag.gd` | PIP'S SEED BAG (README of that name): when he sells it, the goal. The seeds themselves: `bag.gd` `seed_bag`, `seeds`. |
| `scripts/ui/seed_page.gd` | The seed bag on the inventory screen, shut and open (hooks in `pack_screen.gd`, View `seeds`). |
| `scripts/highlands/map_marks.gd`, `map_hills.gd` | The whole map's small marks (`known`, `pins`, `tick`) and its rock drawn as hills (`work`, on a thread); both owned by `charts.gd`. |
| `scripts/highlands/build_rocks.gd` | Raw stone placed as rock from the hotbar: `why_not`, `put`, `_shuts_in`. |
| `scripts/highlands/build.gd`, `build_pieces.gd`, `build_paint.gd`, `build_art.gd` | BASE BUILDING. `build_pieces.gd` (`Pieces`, pure data, no other script): `PIECES` (id to {kind: wall, floor, door, torch, thing, station; mat; size; foot; solid; block; light; sleep; floor}), `ITEMS`; more in the notes. |
| `scripts/highlands/build_front.gd` | Rock below a wall stands half way up in front of it (173, a look only): `edge`, `boxes` (for the painter), `uneven`, `Front`. |
| `scripts/highlands/build_lights.gd` | Torches and lanterns anywhere (173): `why_here`, `keep` (flame, foot), `find` (any tool takes one up), `make` (from the inventory), `reach_in_hand` (lit in the hand). |
| `scripts/highlands/land_dark.gd` | Dark under the hill (173): `put_out` takes the land's own lanterns off each time a world opens; `den_lamps`; the Shale Wyrm's round (`round_dark`, `round_glow`). |
| `scripts/highlands/live_light.gd` | Flames flicker (`flicker`), and whoever moves casts a shadow away from the light (`falls`) (173, a look only). |
| `scripts/fx/fx_new.gd` | The new strips of eight runes (`art/fx_new/`, 179), the player's and the rival's; its cracks are maps for `shaders/ground_crack.gdshader`, which splits the floor. Looks only. |
| `scripts/fx/warn.gd`, `scripts/foes/foe_harm.gd` | How an attack warns on the floor (shadow, grit, cracks, dust; the old red marks only with the lab's `MARKS`); how much harder ordinary enemies hit (`HARDER`). |
| `tools/rune_measure.gd`, `tools/warn_shots.gd`, `tools/shadow_shots.gd`, `tools/armour_blows.gd` | Every rune measured the same way in plain hits a minute (point 39; `pack`: in a pack, as Whirlwind is played); pictures of every warning, new and old; the falling shadow on grass by day; how many of each boss blow a whole set of armour stands. |
| `tests/bot/` | THE TEST BOT. `play.gd` plays from the real title screen on a pretend controller (`pad.gd`: `Input.parse_input_event`, device 0, so menus and the player read it as a Steam Deck's): a new character and world (`seed=`); more in the notes. |
