# Music

Looping background music, made from scratch in Python (numpy only, no samples).
Played by `scripts/music.gd`; the cave switches tracks in `scripts/cave/cave.gd`.

| File | Where | Made by |
|---|---|---|
| `cave_calm.ogg` | tutorial cave, from the end of the cutscene, and again after the guardian falls | `python3 cave_music.py M out/` (128 s loop, D minor) |
| `cave_boss.ogg` | the forge guardian fight | `python3 boss_music.py out/` (60 s loop, 128 BPM, D minor) |

The scripts write WAV files. Turn them into Ogg with
`ffmpeg -i in.wav -c:a libvorbis -q:a 6 out.ogg`. Every loop is built on a circular
timeline (notes and reverb wrap round), so the files repeat with no seam.
`cave_music.py A` and `B` are the two earlier drafts the calm track was mixed from.

## The Highlands' tracks (version 136, 19 December)

Darren's approved ElevenLabs tracks, from the music thread's hand-off `/mnt/project-files/audio/game-handoff-v1/`
(read only; originals in `/mnt/project-files/audio/approved-v1/`). Each loop's join is already crossfaded in the file;
`scripts/music.gd` `LOOP_FROM` says where each loops back to. Re-encoded here from the hand-off's quality 6 to quality 4
(`ffmpeg -i in.ogg -c:a libvorbis -q:a 4 out.ogg`; lengths stay sample-exact) to keep the tester download under
GitHub's 100 MB file limit. Where each plays: `scripts/highlands/tunes.gd`.

| File | Where |
|---|---|
| `title_intro.ogg` | the title screen |
| `base_forge.ogg` | home: the safe hills round the cave mouth |
| `highlands_day.ogg`, `highlands_night.ogg`, `highlands_fight.ogg` | the moor, played together on one beat (`Music.MOOR`) |
| `underground.ogg` | the Old Quarry, the Hound Den, the Fault |
| `scrapyard.ogg` | inside the Scrapyard's block |
| `rattlecrown_p1-3.ogg`, `rattlecrown_p4_red.ogg` | his fight; the red track from his knee |
| `sting_death.ogg`, `sting_level_up.ogg`, `sting_waystone.ogg` | played once (`Music.sting`) |

Not here: the Shale Wyrm's track (no Wyrm in the game yet).
`shale_wyrm.ogg` joined them with the recorded sounds (23 December), the same way; the Wyrm's fight had the cave guardian's until then.
