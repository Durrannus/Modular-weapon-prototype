---
name: push-version
description: Put out a new version of Aldervast - stamp, checks, Windows tester copy, tester branch, Bible log, telling the threads. Use when joining builders' work into a version or pushing to `latest`.
---

# Putting out a version

Only the **Prototype builder** thread does this. Other builders hand it a branch and commit; they never stamp,
number or push `latest`.

## Before anything is pushed
1. Join the builders' branches onto `latest` (merge, no force). Read the whole join.
2. Stamp: `godot --headless --path . -s tests/version_check.gd -- stamp` (scripts, art, parts, scenes, shaders).
3. Checks, in this order (see CLAUDE.md "Checks"):
   - `tests/run.sh all`, and `tests/run.sh wide` whenever the painter or land helper changed (or once per version).
   - `tests/online.sh <godot> fast`, `tests/online_highlands.sh <godot> minutes=1`, `tests/online_lobby.sh <godot>`
     ("ONLINE TEST PASSED"), and `tests/online_saves.gd`.
   - `tests/light_cuts.gd` in a window if the light, shader or painter's rock changed.
   - The bot's menu tour (`tests/bot/play.gd`, timed and pictures): it has caught real faults lately.
   - Older worlds open as they were (saves from recent versions).
   - The version check with no arguments.
   Re-run only what failed while fixing; run the whole set once more only on the final commit.
4. Build the Windows copy and check it (below), including a NEW world in the packed copy.
5. Send the Overseer the final commit, what is in it and the check results. The Overseer reads it and asks
   **Darren for his own yes for this version**. Nothing goes to `latest` between versions and nothing without
   that yes.

## The Windows tester copy
- Templates: `Godot_v4.7-stable_export_templates.tpz` from the 4.7-stable release (check sha512 against
  SHA512-SUMS.txt); unzip only `templates/windows_release_x86_64.exe` and `linux_release.x86_64`.
- `godot --headless --path . -s tools/make_exe.gd -- template=<windows_release_x86_64.exe> "out=<dir>/test VersionNNN.exe"`
  (and a Linux one to run).
- Check: cut the pack out and run `tests/version_check.gd` plus a suite with `--main-pack game.pck`; compare the PE
  section table with the last exe; start the Linux build under xvfb about 12 s; a new world through Wine if it is there.
- Zip `test VersionNNN.zip`: the exe, `aldervast_land.dll`, a read-me (controls, VERSION NNN) and
  `test VersionNNN - changes.txt` (plain words for a friend: what changed, Claude's own choices, what to try first).
  Keep it under 100 MB. Copy the zip and a bundle to `/mnt/project-files/builds/version-NNN/`.

## After Darren's yes
1. Push `latest` (ordinary push, never forced).
2. Tester branch `claude/project-thread-y3vy56` keeps **no history** (Darren, 28 Dec: old zips had grown the repo to
   3.8 GB). Make a commit with no parent holding README.md (download steps + changes), `test VersionNNN.zip` and
   `game-prototype.zip` (same bytes), then force-push it:
   ```
   git add -A && T=$(git write-tree) && C=$(git commit-tree "$T" -m "Tester copy: test VersionNNN")
   git push --force origin "$C:refs/heads/claude/project-thread-y3vy56"
   ```
   Never merge or pull the old tester history back. Never force-push anything else.
3. Download both links back and compare sha256 with the built zip:
   `https://github.com/Durrannus/Modular-weapon-prototype/raw/claude/project-thread-y3vy56/game-prototype.zip`
4. Write the version into the Game Bible's "Prototype status and version log" tab and a line in project memory
   (`status-builds-late-dec` or its successor; one note per range of versions, not one per version).
5. Tell the other builder threads the new `latest` commit (start their next branch from it) and anything they must
   know (a changed check, a new rule). Tell the Overseer once, with both commits and the download link; the Overseer
   tells Darren in one message.
