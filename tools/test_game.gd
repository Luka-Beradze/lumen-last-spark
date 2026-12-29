extends SceneTree
## Headless logic tests for LUMEN. Run with:
##   godot --headless --fixed-fps 60 --path . -s tools/test_game.gd

const Upgrades = preload("res://scripts/upgrades.gd")

var _failures: Array = []
var _checks := 0


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(label)
		print("  FAIL  ", label)
	else:
		print("  ok    ", label)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var m = scene.instantiate()
	root.add_child(m)
	await process_frame
	await process_frame

	# --- Title / state flow ------------------------------------------------
	_check(m.state == m.State.TITLE, "boots to title screen")
	_check(m.hud.hit_test(Vector2(640, 525)) == "start", "title start button hitbox")
	_check(m.hud.hit_test(Vector2(40, 40)) == "", "title ignores clicks outside buttons")
	m._start_run()
	_check(m.state == m.State.PLAYING, "start_run enters PLAYING")
	_check(is_equal_approx(m.player_hp, 100.0) and m.level == 1, "fresh run stats")
	m._pause_game()
	_check(m.state == m.State.PAUSED, "pause enters PAUSED")
	_check(m.hud.hit_test(Vector2(640, 350)) == "resume", "pause resume hitbox")
	m._resume_game()
	_check(m.state == m.State.PLAYING, "resume enters PLAYING")

	# --- Every upgrade applies cleanly and changes its stat ---------------
	var before := {
		"rapid": m.fire_rate, "power": m.damage, "twin": m.multishot, "pierce": m.pierce,
		"halo": m.halo_count, "speed": m.move_speed, "dash": m.player_dash_cd_max,
		"pulse": m.player_pulse_cd_max, "magnet": m.magnet_radius, "vitality": m.player_max_hp,
		"armor": m.damage_reduction,
	}
	for u in m.upgrades:
		Upgrades_apply(m, u.id)
		var changed := false
		match u.id:
			"rapid": changed = m.fire_rate > before.rapid
			"power": changed = m.damage > before.power
			"twin": changed = m.multishot > before.twin
			"pierce": changed = m.pierce > before.pierce
			"halo": changed = m.halo_count > before.halo
			"speed": changed = m.move_speed > before.speed
			"dash": changed = m.player_dash_cd_max < before.dash and m.dash_damage > 0.0
			"pulse": changed = m.player_pulse_cd_max < before.pulse and m.pulse_radius > 150.0
			"magnet": changed = m.magnet_radius > before.magnet
			"vitality": changed = m.player_max_hp > before.vitality and m.player_hp > 100.0
			"armor": changed = m.damage_reduction > before.armor
		_check(changed, "upgrade applies: %s" % u.id)

	# --- Upgrade rolling respects max levels and distinctness ------------
	for trial in 12:
		var choices: Array = Upgrades.roll(m.upgrade_levels, m._rng, 3)
		_check(choices.size() == 3, "roll returns 3 choices (trial %d)" % trial)
		if choices.size() == 3:
			_check(choices[0].id != choices[1].id and choices[1].id != choices[2].id and choices[0].id != choices[2].id, "roll choices are distinct")

	# --- Level-up choice -> applies upgrade and returns to play -----------
	m._start_run()
	m.pending_levelups = 1
	m._open_level_up()
	var first_id: String = m.upgrade_choices[0].id
	_check(m.state == m.State.LEVELUP, "open_level_up enters LEVELUP")
	_check(m.hud.card_at(Vector2(640, 380)) == 1, "middle upgrade card hitbox")
	_check(m.hud.card_at(Vector2(20, 380)) == -1, "no card outside cards")
	m._choose_upgrade(0)
	_check(m.state == m.State.PLAYING, "choosing upgrade returns to PLAYING")
	_check(int(m.upgrade_levels.get(first_id, 0)) == 1, "chosen upgrade recorded")

	# --- Pickups, XP and level thresholds ---------------------------------
	m._start_run()
	m.xp = 0
	m.pending_levelups = 0
	m._spawn_pickup(m.player_pos, "xp", 3)
	_check(m.pickups.size() == 1, "pickup spawned")
	# Move it onto the player and collect through the normal path.
	m.pickups[0].pos = m.player_pos
	m._update_pickups(1.0 / 60.0)
	_check(m.xp == 3 and m.pickups.is_empty(), "xp pickup collected and removed")
	m.xp = 7
	m._spawn_pickup(m.player_pos + Vector2(150, 0), "xp", 1)
	m.magnet_radius = 300.0
	m._update_pickups(0.2)
	_check(m.level == 2 and m.pending_levelups == 1, "crossing xp threshold grants a level")
	_check(m.xp_needed == 13, "xp curve after first level")
	m._update_pickups(0.2)
	m._check_level_up()
	_check(m.state == m.State.LEVELUP, "pending level up opens picker")
	m._choose_upgrade(0)
	_check(m.state == m.State.PLAYING, "picker closes after last pending level")

	# Healing pickup
	m._start_run()
	m.player_hp = 50.0
	m._spawn_pickup(m.player_pos, "heart", 18)
	m._update_pickups(1.0 / 60.0)
	_check(is_equal_approx(m.player_hp, 68.0), "heart pickup heals 18")
	_check(m.pickups.is_empty(), "heart pickup removed")

	# --- Combat: bullets hit, enemies die, score and drops ----------------
	m._start_run()
	m.player_pos = Vector2(640, 360)
	var e = m._spawn_enemy("drifter", false, Vector2(700, 360))
	var hp0: float = e.hp
	m._damage_enemy(e, 5.0)
	_check(is_equal_approx(e.hp, hp0 - 5.0), "damage reduces enemy hp")
	m._damage_enemy(e, 9999.0, Vector2.RIGHT)
	_check(e.dead, "lethal damage kills enemy")
	_check(m.kills == 1 and m.score == 10, "kill increments kills and score")
	_check(m.pickups.size() >= 1, "kill drops a pickup")
	_check(e.max_hp > 0.0, "enemy has valid max hp")
	m.enemies = m.enemies.filter(func(en): return not en.dead)

	# Brute splits into deferred drifters
	var brute = m._spawn_enemy("brute", false, Vector2(500, 300))
	m._damage_enemy(brute, 99999.0)
	_check(m._deferred_spawns.size() == 3, "brute queues three shard drifters")
	var before_n: int = m.enemies.size()
	m._flush_deferred_spawns()
	_check(m.enemies.size() == before_n + 3, "deferred shards spawn")
	for en in m.enemies:
		en.dead = true
	m.enemies.clear()

	# Player damage + invulnerability frames
	m.player_hp = 100.0
	m.player_invuln = 0.0
	m._damage_player(20.0)
	_check(is_equal_approx(m.player_hp, 80.0), "player takes damage")
	m._damage_player(20.0)
	_check(is_equal_approx(m.player_hp, 80.0), "i-frames block repeat damage")

	# Warden spawns with boss bar data
	m._spawn_warden()
	var w = m.get_warden()
	_check(w != null and w.kind == "warden", "warden spawns and can be found")
	if w != null:
		_check(w.max_hp > 500.0, "warden has boss-sized hp pool")
		m._damage_enemy(w, 99999.0)
		_check(m.get_warden() == null, "warden can be defeated")
		m.enemies.clear()

	# --- Game over, records, restart, title -------------------------------
	m._start_run()
	m.score = 12345
	m.play_time = 91.0
	m.level = 5
	m.player_invuln = 0.0
	m._damage_player(99999.0)
	_check(m.state == m.State.GAME_OVER, "lethal player damage triggers GAME_OVER")
	_check(m.new_best and m.best_score == 12345, "new best score recorded")
	_check(m.hud.hit_test(Vector2(640, 485)) == "restart", "game over restart hitbox")
	_check(m.hud.hit_test(Vector2(640, 546)) == "title", "game over title hitbox")
	m._start_run()
	_check(m.state == m.State.PLAYING and m.score == 0 and m.kills == 0, "restart resets run")
	m._enter_title()
	_check(m.state == m.State.TITLE and m.best_score == 12345, "title keeps best score, clears run")

	# --- End-to-end UI input: real key and mouse events through Godot ----
	m._enter_title()
	await _click(Vector2(640, 527))
	_check(m.state == m.State.PLAYING, "clicking IGNITE starts a run")
	await _tap(KEY_P)
	_check(m.state == m.State.PAUSED, "P pauses")
	await _click(Vector2(640, 350))
	_check(m.state == m.State.PLAYING, "clicking RESUME resumes")
	await _tap(KEY_P)
	await _click(Vector2(640, 410))
	_check(m.state == m.State.PLAYING and m.play_time < 1.0, "clicking RESTART from pause restarts")
	await _tap(KEY_ESCAPE)
	await _click(Vector2(640, 470))
	_check(m.state == m.State.TITLE, "clicking QUIT TO TITLE from pause returns to title")
	await _tap(KEY_ENTER)
	_check(m.state == m.State.PLAYING, "Enter starts a run from title")

	# Pick the middle card with the "2" key.
	m.pending_levelups = 1
	m._open_level_up()
	var key_pick: String = m.upgrade_choices[1].id
	await _tap(KEY_2)
	_check(m.state == m.State.PLAYING and int(m.upgrade_levels.get(key_pick, 0)) == 1, "pressing 2 picks the middle upgrade")

	# Pick the left card with the mouse.
	m.pending_levelups = 1
	m._open_level_up()
	var click_pick: String = m.upgrade_choices[0].id
	await _click(Vector2(276, 371))
	_check(m.state == m.State.PLAYING and int(m.upgrade_levels.get(click_pick, 0)) == 1, "clicking the left card picks that upgrade")

	# Game over: R restarts, Esc returns to title.
	m.player_invuln = 0.0
	m._game_over()
	await _tap(KEY_R)
	_check(m.state == m.State.PLAYING and m.score == 0, "R restarts from game over")
	m._game_over()
	await _tap(KEY_ESCAPE)
	_check(m.state == m.State.TITLE, "Esc returns to title from game over")

	# Restore a clean slate so tests don't leave fake records behind.
	m.best_score = 0
	m.best_time = 0.0
	m.best_level = 1
	m._save_best()

	# Stop audio and let the server retire playbacks before exiting.
	m.sfx.shutdown()
	for i in 4:
		await process_frame

	print("TESTS_DONE checks=%d failures=%d" % [_checks, _failures.size()])
	if not _failures.is_empty():
		print("FAILED: ", _failures)
	quit(0 if _failures.is_empty() else 1)


func Upgrades_apply(m, id: String) -> void:
	Upgrades.apply(id, m)


func _tap(keycode: int) -> void:
	var down := InputEventKey.new()
	down.keycode = keycode
	down.physical_keycode = keycode
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	var up := InputEventKey.new()
	up.keycode = keycode
	up.physical_keycode = keycode
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame


func _click(pos: Vector2) -> void:
	# Injected positions are window pixels, so map the 1280x720 canvas position
	# through the viewport's stretch transform. This keeps the test working with
	# the small letterboxed dummy window used by --headless and at any size.
	var wpos: Vector2 = root.get_final_transform() * pos
	var move := InputEventMouseMotion.new()
	move.position = wpos
	move.global_position = wpos
	Input.parse_input_event(move)
	await process_frame
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = wpos
		ev.global_position = wpos
		Input.parse_input_event(ev)
		await process_frame
