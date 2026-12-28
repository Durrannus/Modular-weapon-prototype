extends "res://tests/cave_playthrough.gd"
## Two copies of the game play the tutorial cave together over the network, each
## with a scripted player, to prove online play keeps the two games identical.
## Start one copy as the host and one as the joiner (see tests/online.sh):
##   godot --headless --path . -s tests/online_cave.gd -- net=host port=24601
##   godot --headless --path . -s tests/online_cave.gd -- net=join port=24601
## Extras:  drop=0.2    lose a fifth of the packets on purpose
##          slow=8      this copy takes 8 ms longer over every tick (a slow computer)
##          lag=40      hold every packet back 40 ms, as if the other computer were far away
##          hard        nobody's health is topped up, and everyone is knocked out once in room 2
##                      and once at the boss, to prove a room starts over on both computers
##          dump=/file  write every checksum and what went into it, to compare the two
##          arena       play the test arena for 40 seconds instead (forge hotkey, the two switches)
##          bow         player one takes the bow from the cave's crate (player two the sword); "bows": both do;
##                      "swap": player one takes the sword and swaps it for the bow once room 1 is clear
##          hammer staff   player one the hammer, player two the staff (any of the four, in player order;
##                      "hammers", "staffs": both the same; "swap=staff": the swap is for the staff)
## Each bot only ever touches its own computer's controls, exactly like a person
## would; everything else has to arrive through the session.

const Session := preload("res://scripts/net/session.gd")
const Net := preload("res://scripts/net/net.gd")

var session
var role := "host"
var port := 24601
var slow := 0
var arena := false
var me := 0
var spare := PlayerInput.make("script")   # where presses for the other computer's player go: nowhere
var wait_frames := 0
var linger := -1        # clock milliseconds to quit at, once this copy has finished
var result_ok := false
var arena_step := 0
var arrows_seen := {}          # every arrow that flew in the arena run
var runes_seen := {}           # the bow's runes that went off in the arena run
var bolts_seen := {}           # the staff's bolts in the arena run
var hammer_ticks := 0          # ticks someone spent swinging a hammer there
var hammer_runes := {}         # the hammer's runes that went off there
var staff_runes := {}          # the staff's runes that went off there
var weak_ticks := 0            # ticks a staff was out of mana
var forged := {}               # the weapons this player changed at the forge there (hammer, staff)
var second_held := 0           # ticks the second ability button stays down
var hard := false
var started := 0
var steam_way := false         # "steam_way": the session as it plays through Steam (session.gd `use_steam`), with a WebSocket
                               # line in Steam's place: a line that is not ENet, the way Steam's is not (28 December 2026)


func _begin() -> void:
	n_players = 2
	mortal = true   # no topping up health from outside the game: the game does it itself (min_hp)
	var drop := 0.0
	var lag := 0
	var dump_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("net="):
			role = a.split("=")[1]
		elif a.begins_with("port="):
			port = int(a.split("=")[1])
		elif a.begins_with("drop="):
			drop = float(a.split("=")[1])
		elif a.begins_with("slow="):
			slow = int(a.split("=")[1])
		elif a.begins_with("dump="):
			dump_path = a.split("=")[1]
		elif a == "arena":
			arena = true
		elif a == "hard":
			hard = true
		elif a == "steam_way":
			steam_way = true
		elif a.begins_with("lag="):
			lag = int(a.split("=")[1])
	session = Session.new()
	session.port = port
	session.use_router = false
	session.test_drop = drop
	session.test_lag = lag
	root.add_child(session)
	Net.session = session
	if dump_path != "":
		session.dump = FileAccess.open(dump_path, FileAccess.WRITE)
	session.start_game.connect(_make_game)
	session.ended.connect(func(reason):
		if linger < 0:
			print("FAIL: the session ended early: %s" % reason)
			quit(1))
	physics_frame.connect(_lobby)


## Before the game: the host waits for the joiner and a few pings, then starts.
func _lobby() -> void:
	if slow > 0:
		OS.delay_msec(slow)
	if linger >= 0:
		if Time.get_ticks_msec() >= linger:
			quit(0 if result_ok else 1)
		return
	if session.playing:
		return
	if session.peer == null and session.error == "":
		# The first frame: the session is in the tree now, so it can connect.
		if steam_way:
			_steam_way()
		elif role == "host":
			session.host()
		else:
			session.join("127.0.0.1")
	if session.error != "":
		print("FAIL: %s" % session.error)
		quit(1)
		return
	if role == "host" and session.linked:
		wait_frames += 1
		if wait_frames == 60:
			print("[%s] ping %.1f ms, delay %d ticks" % [role, session.ping_ms, session.pick_delay()])
			session.start("arena" if arena else "cave")


func _steam_way() -> void:
	if role == "join":
		OS.delay_msec(1500)     # (a WebSocket line gives up at once where nobody listens yet: the host first)
	var p := WebSocketMultiplayerPeer.new()
	var ok := p.create_server(port) if role == "host" else p.create_client("ws://127.0.0.1:%d" % port)
	if ok != OK:
		print("FAIL: no WebSocket line (%d)" % ok)
		quit(1)
		return
	session.use_steam(p, role == "host")


func _make_game(mode: String) -> void:
	me = session.my_index
	started = Time.get_ticks_msec()
	m = load("res://scripts/cave/cave.gd" if mode == "cave" else "res://scripts/main.gd").new()
	m.inputs = [PlayerInput.make("net"), PlayerInput.make("net")]
	m.min_hp = 0.0 if hard else 60.0
	m.test_commands = true
	m.exit_to_title.connect(func(): finished = true)
	root.add_child(m)
	session.attach(m)
	session.local = PlayerInput.make("script")
	# Player one's bot plays on a controller (it aims with the stick); player two's
	# plays with a mouse (see _fight), so both ways of aiming cross the network.
	session.local.using_pad = me == 0
	session.sampling.connect(_arena_tick if arena else _tick)
	print("[%s] playing as player %d, delay %d ticks" % [role, me + 1, session.delay])


func _inp(i: int):
	return session.local if i == me else spare


func _tick() -> void:
	# (stage_frames still holds last tick's count here, so 149 means the 150th tick.)
	if hard and me == 0 and m.stage in ["fight2", "boss"] and m.stage == last_stage and stage_frames == 149 and not wipes_done.has(m.stage):
		wipes_done[m.stage] = true
		print("        (knocking everyone out in %s)" % m.stage)
		Net.command(["test_ko"])
	super._tick()


func _via(from: Vector2, target: Vector2) -> Vector2:
	return target if arena else super._via(from, target)


func _fight(i: int) -> void:
	super._fight(i)   # (with the bow in the hand it shoots from well out of a sword's reach)
	if i == me and me == 1:
		session.local.aim_offset = session.local.stick_aim * 90.0
		session.local.stick_aim = Vector2.ZERO


## Online each player has their own forge screen: nobody waits for a turn.
func _forge_stage(stage: String) -> void:
	var T: float = m.TILE
	var ok: bool = m._fitted(me) if stage == "forge" else m._tin_done(me)
	if ok or m.is_forging(me):
		session.local.move = Vector2.ZERO
	elif _go(me, Vector2(20.5 + (me - 0.5) * 1.6, 7.75) * T, 22.0) and frame % 10 == 0:
		forge_step = 0
		_press(me, "interact")


## The arena: fight, open the forge with the hotkey, change the sword, close it,
## pause the enemies and let them go, switch Invincible off and on. Ends after
## 40 seconds of game time.
func _arena_tick() -> void:
	frame += 1
	_clear_presses()
	for a in get_nodes_in_group("arrows"):
		arrows_seen[a.get_instance_id()] = true
		if a.rune != "":
			runes_seen[a.rune] = true
	for a in get_nodes_in_group("arrows"):
		if a.bolt != "":
			bolts_seen[a.get_instance_id()] = true
	for p in m.players:
		if p.rains.size() > 0:
			runes_seen["arrow_rain"] = true
		if p.weapon.get("weapon") == "hammer" and p.current_step >= 0:
			hammer_ticks += 1
		if p.weapon.get("weapon") == "hammer":
			if not p.rumbles.is_empty():
				hammer_runes["aftershock"] = true
			if p.bulwark_left > 0.0:
				hammer_runes["bulwark"] = true
			if p.momentum > 0:
				hammer_runes["momentum"] = true
			for e in get_nodes_in_group("enemies"):
				if e.stagger > 0.0 or e.staggered > 0.0:
					hammer_runes["stagger"] = true
			var buttons: Array = p.weapon.get("abilities", [])
			for b in buttons.size():
				if p.game_time - float(p.ability_used[b]) < 0.1:
					hammer_runes[str(buttons[b]["id"])] = true
		if p.weapon.get("weapon") == "staff" and p.cast_weak:
			weak_ticks += 1
		if p.weapon.get("weapon") == "staff":
			if not p.orbs.is_empty():
				staff_runes["orbit"] = true
			if p.chain_jumps > 0:
				staff_runes["chain"] = true
			if p.overflow_count > 0:
				staff_runes["overflow"] = true
			var casts: Array = p.weapon.get("abilities", [])
			for b in casts.size():
				if p.game_time - float(p.ability_used[b]) < 0.1:
					staff_runes[str(casts[b]["id"])] = true
	if frame > 60 * 40:
		session.sampling.disconnect(_arena_tick)
		var runes := true
		for id in ["volley", "snipe", "arrow_rain", "ricochet"]:
			if not runes_seen.has(id):
				print("FAIL: the bow's %s never went off" % id)
				runes = false
		for id in ["quake", "bulwark", "hook", "aftershock", "momentum", "stagger"]:
			if not hammer_runes.has(id):
				print("FAIL: the hammer's %s never went off" % id)
				runes = false
		for id in ["nova", "lance", "spectre", "chain", "orbit", "overflow"]:
			if not staff_runes.has(id):
				print("FAIL: the staff's %s never went off" % id)
				runes = false
		if bolts_seen.size() < 6 or hammer_ticks < 60:
			print("FAIL: the hammer or the staff was hardly used (%d ticks of swinging, %d bolts)" % [hammer_ticks, bolts_seen.size()])
			runes = false
		# Both computers must agree on what each changed at the forge: player 1's
		# hammer is a warhammer on a studded haft, player 2's staff an orb staff with
		# a tin crystal (their presets B), waiting while they hold something else.
		var hammer: Array = m.builds[0].stowed.get("hammer", [])
		var staff: Array = m.builds[1].stowed.get("staff", [])
		if hammer.slice(0, 3) != ["iron_warhammer", "studded_haft", "keen_weight"] or staff.slice(0, 3) != ["iron_orb", "twisted_shaft", "keen_cap"] or staff[-1] != "tin_crystal":
			print("FAIL: the hammer or the staff wasn't changed at the forge (%s, %s)" % [hammer, staff])
			runes = false
		if not forged.has("hammer" if me == 0 else "staff"):
			print("FAIL: this player never stood at the forge with a %s" % ("hammer" if me == 0 else "staff"))
			runes = false
		if m.builds[0].weapon() != "sword" or m.builds[1].weapon() != "bow":
			print("FAIL: the swaps didn't all happen (%s, %s at the end)" % [m.builds[0].weapon(), m.builds[1].weapon()])
			runes = false
		_report(m.kills > 0 and arrows_seen.size() > 10 and runes)
		return
	if m.build_menu.is_open:
		forge_wait += 1
		if forge_wait % 25 == 0:
			var forge = m.build_menu
			if forge.finishing >= 0.0:
				forge._really_close()
			elif forge.build.weapon() == "bow":
				# A bow on the anvil: other limbs, a band, then its own preset B with other arrows.
				if arena_step == 0:
					forge.build.set_blade("iron_longbow" if me == 0 else "iron_shortbow")
					forge.build.set_grip("horn_bow_grip")
					arena_step = 1
				elif arena_step == 1:
					forge._set_tab(2)
					forge.selected = 1 + me
					forge._use_card(me)
					arena_step = 2
				elif arena_step == 2:
					forge._use_preset(1 - forge.build.preset)
					forge.build.set_arrows("tin_arrows" if forge.build.preset == 1 else "iron_arrows")
					forge.build.set_pommel("keen_string")
					arena_step = 3
				else:
					forge.close()
					arena_step = 0
			elif forge.build.weapon() in ["hammer", "staff"]:
				# A hammer or a staff on the anvil: another head and grip, a band, then
				# its own preset B with another counterweight (or cap and crystal).
				var staff: bool = forge.build.weapon() == "staff"
				forged[forge.build.weapon()] = true
				if arena_step == 0:
					forge.build.set_blade("iron_orb" if staff else "iron_warhammer")
					forge.build.set_grip("twisted_shaft" if staff else "studded_haft")
					arena_step = 1
				elif arena_step == 1:
					forge._set_tab(2)
					forge.selected = 1 + me
					forge._use_card(me)
					arena_step = 2
				elif arena_step == 2:
					forge._use_preset(1 - forge.build.preset)
					if staff:
						forge.build.set_arrows("tin_crystal")
					forge.build.set_pommel("keen_cap" if staff else "keen_weight")
					if not staff:
						# The hammer's two runes that build up, so both computers
						# count the same Momentum and fill the same Stagger meters.
						forge.selected = 2
						forge._put("momentum")
						forge.selected = 1
						forge._put("stagger")
					else:
						# The staff's two that the test staff doesn't carry: Orbit in
						# the storm staff's fifth slot, Overflow in place of Nova (the
						# other player's staff keeps Nova, Lance and Spectre).
						forge.selected = 4
						forge._put("orbit")
						forge.selected = 0
						forge._put("overflow")
					arena_step = 3
				else:
					forge.close()
					arena_step = 0
			elif arena_step == 0:
				forge._load_test("B" if me == 0 else "A")
				arena_step = 1
			elif arena_step == 1:
				forge._set_tab(1)
				forge.selected = 0
				forge._use_card(1 + me)
				arena_step = 2
			elif arena_step == 2:
				# A loadout preset: the first visit starts B as a copy and changes it,
				# the second switches back to A (the whole sword changes at once).
				forge._use_preset(1 - forge.build.preset)
				if forge.build.preset == 1:
					forge.build.set_blade("iron_greatsword" if me == 0 else "iron_dagger")
				arena_step = 3
			else:
				forge.close()
				arena_step = 0
		return
	# Each player opens their forge at a different moment, and once at the same one.
	if frame in [300 + me * 140, 1200] or (me == 1 and frame == 1800):
		Net.command(["forge_open"])
	if me == 0 and frame in [700, 900]:
		Net.command(["pause_enemies"])
	if me == 1 and frame in [500, 1500]:
		Net.command(["invincible"])
	# The four weapons: each player goes round them at their own moments (sword,
	# bow, hammer, staff), never while at the forge. Player 1 has the hammer out
	# when both ask for the forge at 1200, and player 2 the staff at 1800: each
	# changes it there (see above). Player 1 ends the run with the sword, player 2
	# with the bow.
	if me == 0 and frame in [650, 1000, 1500, 2150]:
		Net.command(["weapon"])
	if me == 1 and frame in [700, 1450, 1700, 2100, 2110]:
		Net.command(["weapon"])
	_fight(me)
	# The active runes: a press on each button now and then, the first one held
	# for a while (a Whirlwind there spins on), at different moments for each player.
	# The second is held too: with the bow that draws a Snipe, let go as its ring
	# closes by player 1 and held until it goes by itself by player 2 (who presses
	# the third button, Arrow Rain, in the middle of that draw).
	var beat := (frame + me * 55) % 200
	if beat == 120:
		second_held = 44 if me == 0 else 170
	second_held -= 1
	# Player 2's staff (ticks 1700 to 2100) keeps its mana: the two passive runes it
	# is given at the forge need it (Orbit 5 each time, Overflow a full bar), and
	# since version 34 the buttons would spend it all. Player 1's staff has used
	# Nova, Lance and Spectre by then.
	var saving: bool = me == 1 and frame >= 1700 and frame < 2100
	session.local.ability_pressed = [beat == 40 and not saving, beat == 120 and not saving, beat == 160 and not saving]
	session.local.ability_held = [beat >= 40 and beat < 85 and not saving, second_held >= 0 and not saving, beat == 160 and not saving]


func _done(ok: bool) -> void:
	if session.sampling.is_connected(_tick):
		session.sampling.disconnect(_tick)
	super._done(ok)


func _quit(ok: bool) -> void:
	if hard and m.knockouts < 4:
		print("FAIL: the knock-outs didn't happen (%d)" % m.knockouts)
		ok = false
	_report(ok)


## Says how it went, then stays connected for a moment so the other copy can
## finish its last ticks too.
func _report(ok: bool) -> void:
	if session.desynced:
		print("FAIL: the two games went out of sync (see user://out_of_sync_player%d.txt)" % (me + 1))
		ok = false
	if arena:
		print("        bow runes that went off: %s" % ", ".join(runes_seen.keys()))
		print("        hammer: %d ticks of swinging, runes that went off: %s; staff: %d bolts, %d ticks out of mana, runes that went off: %s" % [hammer_ticks, ", ".join(hammer_runes.keys()), bolts_seen.size(), weak_ticks, ", ".join(staff_runes.keys())])
		print("%s: arena, %d kills, %d arrows shot, weapons %s" % ["PASS" if ok else "FAIL", m.kills, arrows_seen.size(), str([m.builds[0].get_data(), m.builds[1].get_data()])])
	print("[%s] %s at tick %d (waited on %d frames, %.0f s on the clock), last checksum %d" % [role, "ok" if ok else "FAILED", session.tick, session.waits, float(Time.get_ticks_msec() - started) / 1000.0, int(session._hashes.get(session._last_hash_tick, 0))])
	result_ok = ok
	linger = Time.get_ticks_msec() + 2500
