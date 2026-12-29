extends Node2D
## LUMEN: Last Spark — game director, simulation, input and progression.

enum State { TITLE, PLAYING, LEVELUP, PAUSED, GAME_OVER }

const VIEW_W := 1280.0
const VIEW_H := 720.0
const ARENA := Rect2(36.0, 36.0, 1208.0, 648.0)
const PLAYER_RADIUS := 14.0
const C_CYAN := Color(0.44, 0.95, 1.0)
const C_GOLD := Color(1.0, 0.82, 0.42)
const C_CORAL := Color(1.0, 0.42, 0.36)
const C_VIOLET := Color(0.72, 0.52, 1.0)
const C_AMBER := Color(1.0, 0.62, 0.28)
const C_DANGER := Color(1.0, 0.55, 0.32)
const C_PINK := Color(1.0, 0.48, 0.64)
const Upgrades = preload("res://scripts/upgrades.gd")

@onready var bg = $Background
@onready var view = $GameView
@onready var hud = $UI/HUD
@onready var sfx = $Sfx

# --- Flow ---
var state: int = State.TITLE
var state_time := 0.0
var play_time := 0.0
var wave := 1
var score := 0
var score_acc := 0.0
var kills := 0
var level := 1
var xp := 0
var xp_needed := 8
var pending_levelups := 0
var upgrade_choices: Array = []
var upgrade_levels: Dictionary = {}
var upgrades: Array = Upgrades.LIST

# --- Persistence ---
var best_score := 0
var best_time := 0.0
var best_level := 1
var new_best := false

# --- Player ---
var player_pos := Vector2(640.0, 390.0)
var player_vel := Vector2.ZERO
var player_aim := Vector2(900.0, 390.0)
var player_aim_dir := Vector2.RIGHT
var player_hp := 100.0
var player_max_hp := 100.0
var player_invuln := 0.0
var player_fire_cd := 0.0
var player_dash_cd := 0.0
var player_dash_time := 0.0
var player_dash_cd_max := 2.4
var player_pulse_cd := 0.0
var player_pulse_cd_max := 5.0
var player_dash_dir := Vector2.RIGHT
var player_hurt_flash := 0.0
var pulse_flash := 0.0
var dash_hit_ids: Array = []

# --- Derived stats (reset each run, modified by upgrades) ---
var fire_rate := 3.6
var damage := 13.0
var multishot := 1
var pierce := 0
var move_speed := 265.0
var magnet_radius := 105.0
var pulse_radius := 150.0
var dash_damage := 0.0
var damage_reduction := 0.0
var halo_count := 0
var halo_angle := 0.0

# --- Entities & FX ---
var enemies: Array = []
var bullets: Array = []
var enemy_bullets: Array = []
var pickups: Array = []
var particles: Array = []
var shockwaves: Array = []
var floaters: Array = []
var afterimages: Array = []
var _deferred_spawns: Array = []
var _next_enemy_id := 1
var _current_move_dir := Vector2.ZERO
var _trail_timer := 0.0
var _ghost_timer := 0.0
var _pickup_phase := 0.0

# --- Spawning / timers / banners ---
var spawn_timer := 0.8
var next_warden_time := 60.0
var warden_count := 0
var _intro_darter := false
var _intro_brute := false
var shake := 0.0
var banner_text := ""
var banner_sub := ""
var banner_t := 0.0
var banner_dur := 0.0
var toast_text := ""
var toast_t := 0.0

# --- Runtime helpers (testing / bot) ---
var _rng := RandomNumberGenerator.new()
var _seed_set := false
var autoplay := false
var smoke_time := 0.0
var capture_dir := ""
var die_at := 0.0
var _bot_started := false
var _bot_aim := Vector2(900.0, 390.0)
var _bot_move := Vector2.RIGHT
var _bot_choice_timer := 0.0
var _did_die := false
var _smoke_done := false
var _over_wait := 0.0
var _shot_title := false
var _shot_play := false
var _shot_play2 := false
var _shot_boss := false
var _shot_level := false
var _shot_pause := false
var _shot_pause_img := false
var _shot_over := false
var _auto_pause_timer := 0.0
var _auto_pause_arm := 10.0


func _ready() -> void:
	_rng.randomize()
	_parse_args()
	_setup_input()
	bg.main = self
	view.main = self
	hud.main = self
	_load_best()
	if capture_dir != "":
		DirAccess.make_dir_recursive_absolute(capture_dir)
	_enter_title()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--autoplay":
			autoplay = true
		elif arg.begins_with("--smoke="):
			smoke_time = float(arg.get_slice("=", 1))
			autoplay = true
		elif arg.begins_with("--capture-dir="):
			capture_dir = arg.substr(14).strip_edges()
			autoplay = true
		elif arg.begins_with("--die-at="):
			die_at = float(arg.get_slice("=", 1))
		elif arg.begins_with("--seed="):
			_rng.seed = int(arg.get_slice("=", 1))
			_seed_set = true


func _setup_input() -> void:
	_bind_keys("move_left", [KEY_A, KEY_LEFT])
	_bind_keys("move_right", [KEY_D, KEY_RIGHT])
	_bind_keys("move_up", [KEY_W, KEY_UP])
	_bind_keys("move_down", [KEY_S, KEY_DOWN])
	_bind_keys("dash", [KEY_SHIFT])
	_bind_keys("pulse", [KEY_SPACE])
	_bind_keys("pause", [KEY_ESCAPE, KEY_P])


func _bind_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://lumen.cfg") == OK:
		best_score = int(cfg.get_value("records", "best_score", 0))
		best_time = float(cfg.get_value("records", "best_time", 0.0))
		best_level = int(cfg.get_value("records", "best_level", 1))


func _save_best() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("records", "best_score", best_score)
	cfg.set_value("records", "best_time", best_time)
	cfg.set_value("records", "best_level", best_level)
	cfg.save("user://lumen.cfg")


func _set_mouse_visible(visible_flag: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible_flag else Input.MOUSE_MODE_HIDDEN


func _show_banner(title: String, sub: String = "", dur: float = 2.2) -> void:
	banner_text = title
	banner_sub = sub
	banner_t = dur
	banner_dur = dur


func _show_toast(text: String) -> void:
	toast_text = text
	toast_t = 2.0


# ---------------------------------------------------------------------------
# State transitions
# ---------------------------------------------------------------------------

func _clear_run() -> void:
	enemies.clear()
	bullets.clear()
	enemy_bullets.clear()
	pickups.clear()
	particles.clear()
	shockwaves.clear()
	floaters.clear()
	afterimages.clear()
	_deferred_spawns.clear()
	_next_enemy_id = 1
	banner_text = ""
	banner_sub = ""
	banner_t = 0.0
	toast_text = ""
	toast_t = 0.0
	shake = 0.0
	pulse_flash = 0.0
	player_hurt_flash = 0.0
	player_invuln = 0.0
	pending_levelups = 0
	dash_hit_ids.clear()
	_auto_pause_timer = 0.0


func _enter_title() -> void:
	_clear_run()
	state = State.TITLE
	state_time = 0.0
	play_time = 0.0
	_bot_started = false
	_shot_play = false
	_shot_play2 = false
	_shot_boss = false
	_shot_level = false
	_shot_over = false
	_set_mouse_visible(true)
	sfx.set_music_ducked(false)
	sfx.set_music_pitch(1.0)
	hud.queue_redraw()


func _start_run() -> void:
	_clear_run()
	state = State.PLAYING
	state_time = 0.0
	play_time = 0.0
	wave = 1
	score = 0
	score_acc = 0.0
	kills = 0
	level = 1
	xp = 0
	xp_needed = _xp_needed_for(1)
	pending_levelups = 0
	upgrade_choices.clear()
	upgrade_levels.clear()
	new_best = false
	# Base stats
	player_pos = Vector2(640.0, 392.0)
	player_vel = Vector2.ZERO
	player_aim = player_pos + Vector2(180.0, 0.0)
	player_aim_dir = Vector2.RIGHT
	player_max_hp = 100.0
	player_hp = 100.0
	player_invuln = 1.0
	player_fire_cd = 0.0
	player_dash_cd = 0.0
	player_dash_time = 0.0
	player_dash_cd_max = 2.4
	player_pulse_cd = 0.0
	player_pulse_cd_max = 5.0
	player_hurt_flash = 0.0
	pulse_flash = 0.0
	fire_rate = 3.6
	damage = 13.0
	multishot = 1
	pierce = 0
	move_speed = 265.0
	magnet_radius = 105.0
	pulse_radius = 150.0
	dash_damage = 0.0
	damage_reduction = 0.0
	halo_count = 0
	halo_angle = 0.0
	spawn_timer = 0.9
	next_warden_time = 60.0
	warden_count = 0
	_intro_darter = false
	_intro_brute = false
	_current_move_dir = Vector2.ZERO
	_bot_started = true
	_did_die = false
	_smoke_done = false
	_over_wait = 0.0
	_shot_play = false
	_shot_play2 = false
	_shot_boss = false
	_shot_level = false
	_shot_over = false
	_shot_pause_img = false
	_shot_pause = false
	_auto_pause_arm = 10.0
	_auto_pause_timer = 0.0
	_set_mouse_visible(false)
	sfx.set_music_ducked(false)
	sfx.set_music_pitch(1.0)
	sfx.play("click", -6.0)
	_show_banner("SURVIVE THE DARK", "Collect stardust. Kindle your spark.", 2.6)
	hud.queue_redraw()


func _xp_needed_for(lvl: int) -> int:
	return 8 + (lvl - 1) * 5


func _pause_game() -> void:
	if state != State.PLAYING:
		return
	state = State.PAUSED
	state_time = 0.0
	_set_mouse_visible(true)
	sfx.play("click", -8.0)
	sfx.set_music_ducked(true)


func _resume_game() -> void:
	if state != State.PAUSED:
		return
	state = State.PLAYING
	state_time = 0.0
	_set_mouse_visible(false)
	sfx.play("click", -8.0)
	sfx.set_music_ducked(false)


func _open_level_up() -> void:
	if pending_levelups <= 0:
		return
	upgrade_choices = Upgrades.roll(upgrade_levels, _rng, 3)
	if upgrade_choices.is_empty():
		pending_levelups = 0
		return
	state = State.LEVELUP
	state_time = 0.0
	_bot_choice_timer = 0.0
	_set_mouse_visible(true)
	sfx.play("levelup", -5.0)
	sfx.set_music_ducked(true)
	hud.queue_redraw()


func _choose_upgrade(index: int) -> void:
	if state != State.LEVELUP or index < 0 or index >= upgrade_choices.size():
		return
	var u: Dictionary = upgrade_choices[index]
	upgrade_levels[u.id] = int(upgrade_levels.get(u.id, 0)) + 1
	Upgrades.apply(u.id, self)
	sfx.play("upgrade", -6.0)
	_show_toast("%s  ·  LV %d" % [u.title, int(upgrade_levels[u.id])])
	pending_levelups = maxi(0, pending_levelups - 1)
	if pending_levelups > 0:
		upgrade_choices = Upgrades.roll(upgrade_levels, _rng, 3)
		state_time = 0.0
		_bot_choice_timer = 0.0
		if upgrade_choices.is_empty():
			pending_levelups = 0
			state = State.PLAYING
			_set_mouse_visible(false)
			sfx.set_music_ducked(false)
		hud.queue_redraw()
		return
	upgrade_choices.clear()
	state = State.PLAYING
	state_time = 0.0
	_set_mouse_visible(false)
	sfx.set_music_ducked(false)
	# Small burst on level up.
	_burst(player_pos, 18, C_GOLD, 210.0, 0.5)
	hud.queue_redraw()


func _game_over() -> void:
	if state == State.GAME_OVER:
		return
	state = State.GAME_OVER
	state_time = 0.0
	_over_wait = 0.0
	new_best = score > best_score
	if new_best:
		best_score = score
	if play_time > best_time:
		best_time = play_time
	if level > best_level:
		best_level = level
	_save_best()
	_set_mouse_visible(true)
	sfx.set_music_ducked(true)
	sfx.play("gameover", -3.0)
	shake = maxf(shake, 18.0)
	_burst(player_pos, 36, C_CYAN, 340.0, 0.9)
	_burst(player_pos, 18, C_GOLD, 240.0, 0.8)
	_show_banner("", "")
	hud.queue_redraw()


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return
		_handle_key(event)
	elif event is InputEventMouseButton:
		if not event.pressed:
			return
		_handle_mouse(event)


func _key_is(event: InputEventKey, keycode: int) -> bool:
	return event.keycode == keycode or event.physical_keycode == keycode or event.unicode == keycode


func _handle_key(event: InputEventKey) -> void:
	match state:
		State.TITLE:
			if _key_is(event, KEY_ENTER) or _key_is(event, KEY_KP_ENTER) or _key_is(event, KEY_SPACE):
				_start_run()
		State.PLAYING:
			if event.is_action_pressed("pause"):
				_pause_game()
		State.PAUSED:
			if event.is_action_pressed("pause"):
				_resume_game()
			elif _key_is(event, KEY_R) or _key_is(event, KEY_ENTER):
				_start_run()
			elif _key_is(event, KEY_Q):
				_enter_title()
		State.LEVELUP:
			if _key_is(event, KEY_1) or _key_is(event, KEY_KP_1):
				_choose_upgrade(0)
			elif _key_is(event, KEY_2) or _key_is(event, KEY_KP_2):
				_choose_upgrade(1)
			elif _key_is(event, KEY_3) or _key_is(event, KEY_KP_3):
				_choose_upgrade(2)
		State.GAME_OVER:
			if _key_is(event, KEY_ENTER) or _key_is(event, KEY_KP_ENTER) or _key_is(event, KEY_R) or _key_is(event, KEY_SPACE):
				_start_run()
			elif event.is_action_pressed("pause") or _key_is(event, KEY_Q):
				_enter_title()


func _handle_mouse(event: InputEventMouseButton) -> void:
	var mp: Vector2 = event.position
	if event.button_index == MOUSE_BUTTON_LEFT:
		match state:
			State.TITLE:
				if hud.hit_test(mp) == "start":
					_start_run()
			State.PAUSED:
				var hit: String = hud.hit_test(mp)
				if hit == "resume":
					_resume_game()
				elif hit == "restart":
					_start_run()
				elif hit == "title":
					_enter_title()
			State.LEVELUP:
				var idx: int = hud.card_at(mp)
				if idx >= 0:
					_choose_upgrade(idx)
			State.GAME_OVER:
				var hit2: String = hud.hit_test(mp)
				if hit2 == "restart":
					_start_run()
				elif hit2 == "title":
					_enter_title()
	elif event.button_index == MOUSE_BUTTON_RIGHT and state == State.PLAYING:
		_try_dash(_current_move_dir)


# ---------------------------------------------------------------------------
# Main loop
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	delta = minf(delta, 0.04)
	state_time += delta
	_runtime_hooks(delta)
	if state == State.PLAYING:
		_update_playing(delta)
	elif state == State.GAME_OVER:
		_update_gameover_fx(delta)
	hud.queue_redraw()


func _update_gameover_fx(delta: float) -> void:
	shake = lerpf(shake, 0.0, 1.0 - exp(-5.0 * delta))
	shake = maxf(shake, -0.001)
	for p in particles:
		p.pos += p.vel * delta
		p.vel *= exp(-2.2 * delta)
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0.0)
	for s in shockwaves:
		s.life -= delta
	shockwaves = shockwaves.filter(func(s): return s.life > 0.0)
	for f in floaters:
		f.pos.y -= 26.0 * delta
		f.life -= delta
	floaters = floaters.filter(func(f): return f.life > 0.0)
	player_hurt_flash = maxf(0.0, player_hurt_flash - delta * 1.5)


func _update_playing(delta: float) -> void:
	play_time += delta
	# Survival trickle score.
	score_acc += delta * 8.0
	while score_acc >= 1.0:
		score_acc -= 1.0
		score += 1

	# Timers
	player_invuln = maxf(0.0, player_invuln - delta)
	player_dash_cd = maxf(0.0, player_dash_cd - delta)
	player_pulse_cd = maxf(0.0, player_pulse_cd - delta)
	player_hurt_flash = maxf(0.0, player_hurt_flash - delta * 2.4)
	pulse_flash = maxf(0.0, pulse_flash - delta * 2.2)
	banner_t = maxf(0.0, banner_t - delta)
	toast_t = maxf(0.0, toast_t - delta)
	shake = lerpf(shake, 0.0, 1.0 - exp(-8.0 * delta))

	# Story / wave beats
	if not _intro_darter and play_time >= 15.0:
		_intro_darter = true
		_show_banner("DARTERS INCOMING", "Swift shadows hunt in packs.", 2.4)
	if not _intro_brute and play_time >= 45.0:
		_intro_brute = true
		_show_banner("BRUTES APPROACH", "Heavy husks. Keep moving.", 2.4)
	var new_wave := int(play_time / 30.0) + 1
	if new_wave > wave:
		wave = new_wave
		if wave == 2:
			_show_banner("WAVE 02", "Wisps weave through the dark.", 2.4)
		elif wave == 3:
			_show_banner("WAVE 03", "Something ancient stirs.", 2.4)
		else:
			_show_banner("WAVE %02d" % wave, "The dark grows bolder.", 2.4)
		score += 25 * wave

	_update_player(delta)
	if state != State.PLAYING:
		return
	_update_spawning(delta)
	_update_enemies(delta)
	if state != State.PLAYING:
		return
	_update_bullets(delta)
	_update_enemy_bullets(delta)
	if state != State.PLAYING:
		return
	_update_pickups(delta)
	_flush_deferred_spawns()
	_update_fx(delta)
	_check_level_up()


# ---------------------------------------------------------------------------
# Player
# ---------------------------------------------------------------------------

func _read_move_input() -> Vector2:
	if autoplay:
		return _bot_move
	var mv := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	)
	# Gamepad left stick as an optional convenience.
	var jx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var jy := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if Vector2(jx, jy).length() > 0.22:
		mv += Vector2(jx, jy)
	return mv.limit_length(1.0)


func _update_player(delta: float) -> void:
	var mv := _read_move_input()
	_current_move_dir = mv
	player_fire_cd = maxf(0.0, player_fire_cd - delta)

	if autoplay:
		player_aim = _bot_aim
	else:
		player_aim = get_global_mouse_position()
	var aim_delta := player_aim - player_pos
	if aim_delta.length() > 6.0:
		player_aim_dir = aim_delta.normalized()

	# Abilities
	if Input.is_action_just_pressed("pulse") or (autoplay and _bot_wants_pulse()):
		_try_pulse()
	if Input.is_action_just_pressed("dash") or (autoplay and _bot_wants_dash()):
		_try_dash(mv)

	# Movement & dash
	if player_dash_time > 0.0:
		player_dash_time -= delta
		player_pos += player_dash_dir * 920.0 * delta
		_ghost_timer -= delta
		if _ghost_timer <= 0.0:
			_ghost_timer = 0.022
			afterimages.append({"pos": player_pos, "life": 0.28, "max_life": 0.28, "angle": halo_angle * 0.4, "color": C_CYAN})
			_spawn_particle(player_pos - player_dash_dir * 12.0 + _rand_vec(8.0), -player_dash_dir * _rng.randf_range(40.0, 120.0) + _rand_vec(50.0), _rng.randf_range(2.0, 4.0), C_CYAN, _rng.randf_range(0.25, 0.45))
		# Dash scorches anything it passes through.
		for e in enemies:
			if e.dead or dash_hit_ids.has(e.id):
				continue
			var rr: float = e.r + PLAYER_RADIUS + 16.0
			if e.pos.distance_squared_to(player_pos) <= rr * rr:
				dash_hit_ids.append(e.id)
				var nd: Vector2 = (e.pos - player_pos)
				if nd.length() < 0.5:
					nd = player_dash_dir
				_damage_enemy(e, 10.0 + dash_damage, nd.normalized() * 300.0)
				_burst(e.pos, 6, C_CYAN, 150.0, 0.3)
		if player_dash_time <= 0.0:
			player_vel = player_dash_dir * move_speed * 0.8
	else:
		var target_vel := mv * move_speed
		var accel := 1.0 - exp(-17.0 * delta)
		player_vel = player_vel.lerp(target_vel, accel)
		player_pos += player_vel * delta

	player_pos.x = clampf(player_pos.x, ARENA.position.x + PLAYER_RADIUS, ARENA.end.x - PLAYER_RADIUS)
	player_pos.y = clampf(player_pos.y, ARENA.position.y + PLAYER_RADIUS, ARENA.end.y - PLAYER_RADIUS)

	# Gentle engine trail
	_trail_timer -= delta
	if player_vel.length() > 90.0 and _trail_timer <= 0.0:
		_trail_timer = 0.05
		var back := -player_vel.normalized()
		var pc := C_GOLD if _rng.randf() < 0.35 else C_CYAN
		_spawn_particle(player_pos + back * 10.0 + _rand_vec(4.0), back * _rng.randf_range(25.0, 75.0) + _rand_vec(22.0), _rng.randf_range(1.5, 3.2), pc, _rng.randf_range(0.28, 0.5))

	# Halo orbit angle
	halo_angle += delta * 2.15

	# Firing
	var wants_fire := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) if not autoplay else _bot_has_target()
	if wants_fire and player_fire_cd <= 0.0:
		_fire()


func halo_positions() -> Array:
	var out: Array = []
	for i in halo_count:
		var ang := halo_angle + TAU * float(i) / float(maxi(1, halo_count))
		out.append(player_pos + Vector2(cos(ang), sin(ang)) * 76.0)
	return out


func _fire() -> void:
	player_fire_cd = 1.0 / fire_rate
	var base_dir := player_aim_dir
	if base_dir.length() < 0.1:
		base_dir = Vector2.RIGHT
	var n := multishot
	var spread := 0.14
	for i in n:
		var ang := (float(i) - float(n - 1) * 0.5) * spread
		var dir := base_dir.rotated(ang + _rng.randf_range(-0.018, 0.018))
		bullets.append({
			"pos": player_pos + dir * 20.0,
			"vel": dir * 790.0,
			"dir": dir,
			"radius": 5.0,
			"damage": damage,
			"pierce": pierce,
			"life": 1.12,
			"hit_ids": [],
		})
	for i in 3:
		_spawn_particle(player_pos + base_dir * 20.0 + _rand_vec(3.0), base_dir.rotated(_rng.randf_range(-0.5, 0.5)) * _rng.randf_range(90.0, 220.0), _rng.randf_range(1.6, 3.0), Color(1.0, 0.95, 0.75), _rng.randf_range(0.1, 0.22))
	shake = maxf(shake, 1.3)
	sfx.play("shoot", -13.0, 1.0, 0.032, 0.055)


func _try_pulse() -> void:
	if player_pulse_cd > 0.0:
		return
	player_pulse_cd = player_pulse_cd_max
	pulse_flash = 0.65
	shake = maxf(shake, 10.0)
	sfx.play("pulse", -2.0)
	_spawn_shockwave(player_pos, 16.0, pulse_radius * 1.18, 0.5, C_CYAN, 8.0)
	_spawn_ring(player_pos, 24, 280.0, C_CYAN, 0.5)
	_spawn_ring(player_pos, 12, 190.0, C_GOLD, 0.42)
	var blast_dmg := 24.0 + damage * 0.7
	for e in enemies:
		if e.dead:
			continue
		var rr: float = pulse_radius + e.r
		if e.pos.distance_squared_to(player_pos) <= rr * rr:
			var diff: Vector2 = e.pos - player_pos
			if diff.length() < 1.0:
				diff = Vector2.RIGHT
			_damage_enemy(e, blast_dmg, diff.normalized() * 420.0)
	var kept: Array = []
	for b in enemy_bullets:
		if b.pos.distance_squared_to(player_pos) <= pow(pulse_radius * 1.15, 2.0):
			_burst(b.pos, 4, C_DANGER, 130.0, 0.25)
		else:
			kept.append(b)
	enemy_bullets = kept


func _try_dash(dir_hint: Vector2 = Vector2.ZERO) -> void:
	if player_dash_cd > 0.0 or player_dash_time > 0.0:
		return
	var dir := dir_hint
	if dir.length() < 0.2:
		if player_vel.length() > 30.0:
			dir = player_vel.normalized()
		else:
			dir = player_aim_dir
	dir = dir.normalized()
	player_dash_dir = dir
	player_dash_time = 0.16
	player_dash_cd = player_dash_cd_max
	player_invuln = maxf(player_invuln, 0.32)
	dash_hit_ids.clear()
	_ghost_timer = 0.0
	shake = maxf(shake, 4.0)
	sfx.play("dash", -7.0, 1.0, 0.05, 0.06)
	_spawn_shockwave(player_pos, 8.0, 56.0, 0.26, C_CYAN, 4.0)
	_spawn_ring(player_pos, 8, 140.0, C_CYAN, 0.3)


# ---------------------------------------------------------------------------
# Spawning
# ---------------------------------------------------------------------------

func _random_spawn_pos() -> Vector2:
	match _rng.randi_range(0, 3):
		0:
			return Vector2(_rng.randf_range(70.0, 1210.0), -36.0)
		1:
			return Vector2(VIEW_W + 36.0, _rng.randf_range(70.0, 650.0))
		2:
			return Vector2(_rng.randf_range(70.0, 1210.0), VIEW_H + 36.0)
		_:
			return Vector2(-36.0, _rng.randf_range(70.0, 650.0))


func _enemy_base(kind: String) -> Dictionary:
	match kind:
		"darter":
			return {"r": 12.0, "hp": 18.0, "speed": 165.0, "damage": 8.0, "xp": 2, "score": 16, "color": Color(1.0, 0.47, 0.31)}
		"wisp":
			return {"r": 16.0, "hp": 40.0, "speed": 86.0, "damage": 9.0, "xp": 3, "score": 28, "color": Color(1.0, 0.71, 0.32)}
		"brute":
			return {"r": 28.0, "hp": 130.0, "speed": 55.0, "damage": 20.0, "xp": 6, "score": 60, "color": Color(1.0, 0.30, 0.48)}
		"warden":
			return {"r": 46.0, "hp": 560.0, "speed": 54.0, "damage": 26.0, "xp": 30, "score": 500, "color": Color(1.0, 0.36, 0.54)}
		_:
			return {"r": 14.0, "hp": 24.0, "speed": 92.0, "damage": 10.0, "xp": 1, "score": 10, "color": Color(0.69, 0.47, 1.0)}


func _spawn_enemy(kind: String, elite: bool = false, pos_override = Vector2.INF) -> Dictionary:
	var base := _enemy_base(kind)
	var pos: Vector2 = _random_spawn_pos() if pos_override == Vector2.INF else pos_override
	var hp_scale := 1.0 + play_time * 0.008
	if kind == "warden":
		hp_scale = (1.0 + warden_count * 0.28) * (1.0 + play_time * 0.003)
	var dmg_scale := 1.0 + play_time * 0.0022
	var spd_scale := 1.0 + minf(play_time / 300.0, 0.20)
	var r: float = base.r
	var hp: float = base.hp * hp_scale
	var spd: float = base.speed * spd_scale
	var dmg: float = base.damage * dmg_scale
	var xp_val: int = base.xp
	var score_val: int = base.score
	if elite:
		r *= 1.22
		hp *= 2.2
		spd *= 0.95
		dmg *= 1.2
		xp_val *= 2
		score_val *= 3
	var e := {
		"id": _next_enemy_id,
		"kind": kind,
		"pos": pos,
		"r": r,
		"hp": hp,
		"max_hp": hp,
		"speed": spd,
		"damage": dmg,
		"shot_damage": dmg * 0.72,
		"xp": xp_val,
		"score": score_val,
		"color": base.color,
		"elite": elite,
		"age": 0.0,
		"phase": _rng.randf_range(0.0, TAU),
		"hit_flash": 0.0,
		"knock": Vector2.ZERO,
		"shoot_timer": _rng.randf_range(1.0, 2.2),
		"shoot_interval": 2.55,
		"halo_cd": 0.0,
		"enraged": false,
		"dead": false,
	}
	_next_enemy_id += 1
	enemies.append(e)
	return e


func _spawn_random_enemy() -> void:
	var r := _rng.randf()
	var kind := "drifter"
	if play_time < 15.0:
		kind = "drifter"
	elif play_time < 30.0:
		kind = "darter" if r < 0.32 else "drifter"
	elif play_time < 45.0:
		if r < 0.18:
			kind = "wisp"
		elif r < 0.48:
			kind = "darter"
	elif play_time < 75.0:
		if r < 0.14:
			kind = "brute"
		elif r < 0.31:
			kind = "wisp"
		elif r < 0.58:
			kind = "darter"
	else:
		if r < 0.17:
			kind = "brute"
		elif r < 0.34:
			kind = "wisp"
		elif r < 0.62:
			kind = "darter"
	var elite := false
	if play_time >= 35.0 and kind != "drifter":
		elite = _rng.randf() < clampf(0.04 + play_time * 0.0009, 0.04, 0.16)
	_spawn_enemy(kind, elite)


func _spawn_warden() -> void:
	_spawn_enemy("warden")
	_show_banner("THE VOID AWAKENS", "Break its rings. Outlast its hunger.", 3.2)
	shake = maxf(shake, 14.0)
	sfx.play("boss", -2.0)
	sfx.set_music_pitch(1.045)


func _flush_deferred_spawns() -> void:
	if _deferred_spawns.is_empty():
		return
	for d in _deferred_spawns:
		if enemies.size() >= 115:
			break
		var child := _spawn_enemy(d.kind, d.get("elite", false), d.pos)
		child.knock = d.get("knock", Vector2.ZERO)
		var mult: float = d.get("hp_mult", 1.0)
		child.hp *= mult
		child.max_hp = child.hp
	_deferred_spawns.clear()


func get_warden():
	for e in enemies:
		if not e.dead and e.kind == "warden":
			return e
	return null


func _update_spawning(delta: float) -> void:
	if play_time >= next_warden_time and get_warden() == null:
		next_warden_time = play_time + 55.0
		_spawn_warden()
	spawn_timer -= delta
	if spawn_timer > 0.0:
		return
	var interval := clampf(0.86 - play_time * 0.0046, 0.34, 0.86)
	spawn_timer = interval * _rng.randf_range(0.86, 1.14)
	if enemies.size() >= 92:
		return
	var burst := 1 + int(play_time / 45.0)
	burst = mini(burst, 3)
	for i in burst:
		_spawn_random_enemy()


# ---------------------------------------------------------------------------
# Enemies
# ---------------------------------------------------------------------------

func _in_view(pos: Vector2, margin: float = 20.0) -> bool:
	return pos.x > -margin and pos.x < VIEW_W + margin and pos.y > -margin and pos.y < VIEW_H + margin


func _update_enemies(delta: float) -> void:
	var halos := halo_positions()
	for e in enemies:
		if e.dead:
			continue
		e.age += delta
		e.hit_flash = maxf(0.0, e.hit_flash - delta)
		e.halo_cd = maxf(0.0, e.halo_cd - delta)
		e.knock *= exp(-6.5 * delta)
		var to_player: Vector2 = player_pos - e.pos
		var dist: float = to_player.length()
		var nd: Vector2 = to_player / dist if dist > 0.001 else Vector2.RIGHT
		var vel := Vector2.ZERO
		match e.kind:
			"darter":
				var weave := nd.orthogonal() * sin(e.age * 7.5 + e.phase) * 0.72
				vel = (nd + weave).normalized() * e.speed
			"wisp":
				var desired := 250.0
				if dist > desired + 40.0:
					vel = nd * e.speed
				elif dist < desired - 30.0:
					vel = -nd * e.speed * 1.1
				else:
					vel = nd.orthogonal() * e.speed * 0.75 * (1.0 if int(e.phase) % 2 == 0 else -1.0)
				# Keep a little distance from the arena edge.
				if e.pos.x < ARENA.position.x + 30.0 or e.pos.x > ARENA.end.x - 30.0:
					vel.x += nd.x * e.speed
				if e.pos.y < ARENA.position.y + 30.0 or e.pos.y > ARENA.end.y - 30.0:
					vel.y += nd.y * e.speed
				e.shoot_timer -= delta
				if e.shoot_timer <= 0.0 and _in_view(e.pos, 12.0):
					e.shoot_timer = e.shoot_interval * _rng.randf_range(0.86, 1.14)
					_wisp_shoot(e)
			"brute":
				vel = nd * e.speed * (1.0 + 0.12 * sin(e.age * 2.2 + e.phase))
			"warden":
				if not e.enraged and e.hp < e.max_hp * 0.5:
					e.enraged = true
					e.shoot_interval = 1.75
					e.speed *= 1.18
					_show_banner("THE WARDEN RAGES", "Its rings grow hungrier.", 2.4)
					shake = maxf(shake, 12.0)
					sfx.play("boss", -5.0, 1.12)
				var strafe := nd.orthogonal() * (0.5 if e.enraged else 0.35) * (1.0 if int(e.phase) % 2 == 0 else -1.0)
				vel = (nd + strafe).normalized() * e.speed
				e.shoot_timer -= delta
				if e.shoot_timer <= 0.0 and e.pos.x > -20.0 and e.pos.x < VIEW_W + 20.0 and e.pos.y > -20.0 and e.pos.y < VIEW_H + 20.0:
					e.shoot_interval = 1.75 if e.enraged else 2.55
					e.shoot_timer = e.shoot_interval
					_warden_shoot(e)
			_:
				var wobble := nd.orthogonal() * sin(e.age * 3.2 + e.phase) * 0.25
				vel = (nd + wobble).normalized() * e.speed
		e.pos += (vel + e.knock) * delta
		e.pos.x = clampf(e.pos.x, -72.0, VIEW_W + 72.0)
		e.pos.y = clampf(e.pos.y, -72.0, VIEW_H + 72.0)

		# Orbiting stars burn enemies on contact.
		if not e.dead and e.halo_cd <= 0.0 and not halos.is_empty():
			for hp in halos:
				var hr: float = e.r + 13.0
				if hp.distance_squared_to(e.pos) <= hr * hr:
					e.halo_cd = 0.45
					var push: Vector2 = e.pos - hp
					if push.length() < 0.5:
						push = Vector2.RIGHT
					_damage_enemy(e, 17.0, push.normalized() * 170.0)
					_burst(hp, 3, C_GOLD, 130.0, 0.24)
					sfx.play("orb", -16.0, 1.0, 0.06, 0.08)
					break

		# Contact damage.
		if not e.dead and e.kind != "wisp" or (not e.dead and e.kind == "wisp" and dist < 60.0):
			var pr: float = e.r + PLAYER_RADIUS - 2.0
			if e.pos.distance_squared_to(player_pos) <= pr * pr:
				if player_invuln <= 0.0 and player_dash_time <= 0.0:
					_damage_player(e.damage)
					var kick: Vector2 = (e.pos - player_pos)
					if kick.length() < 0.5:
						kick = nd
					e.knock += kick.normalized() * 280.0
					player_vel -= kick.normalized() * 240.0
					if state != State.PLAYING:
						break

	separate_overlapping_enemies()
	enemies = enemies.filter(func(en): return not en.dead)


func separate_overlapping_enemies() -> void:
	var n := enemies.size()
	if n < 2 or n > 90:
		return
	for i in range(n):
		var a: Dictionary = enemies[i]
		if a.dead:
			continue
		for j in range(i + 1, n):
			var b: Dictionary = enemies[j]
			if b.dead:
				continue
			var diff: Vector2 = b.pos - a.pos
			var min_d: float = a.r + b.r - 6.0
			var d2 := diff.length_squared()
			if d2 < 0.01 or d2 >= min_d * min_d:
				continue
			var d := sqrt(d2)
			var push := diff / d * (min_d - d)
			var aw := 0.18 if a.kind == "warden" else (0.35 if a.kind == "brute" else 1.0)
			var bw := 0.18 if b.kind == "warden" else (0.35 if b.kind == "brute" else 1.0)
			var total := aw + bw
			a.pos -= push * (aw / total)
			b.pos += push * (bw / total)


func _wisp_shoot(e: Dictionary) -> void:
	var base_dir: Vector2 = (player_pos - e.pos)
	if base_dir.length() < 0.5:
		base_dir = Vector2.DOWN
	base_dir = base_dir.normalized()
	var speed := minf(205.0 + play_time * 0.35, 290.0)
	if e.elite or play_time >= 70.0:
		for ang in [-0.17, 0.0, 0.17]:
			_spawn_enemy_bullet(e.pos + base_dir.rotated(ang) * e.r, base_dir.rotated(ang), speed, e.shot_damage, C_AMBER, 6.0)
	else:
		_spawn_enemy_bullet(e.pos + base_dir * e.r, base_dir, speed, e.shot_damage, C_AMBER, 6.0)


func _warden_shoot(e: Dictionary) -> void:
	var count := 18 if e.enraged else 14
	var offset: float = float(e.age) * 0.7
	var speed: float = 185.0 if e.enraged else 165.0
	for i in count:
		var ang: float = offset + TAU * float(i) / float(count)
		var dir := Vector2.from_angle(ang)
		_spawn_enemy_bullet(e.pos + dir * (e.r * 0.8), dir, speed, e.shot_damage, C_PINK, 7.5)
	_spawn_ring(e.pos, 8, 90.0, C_PINK, 0.4)
	sfx.play("hit", -10.0, 0.55, 0.1)


func _spawn_enemy_bullet(pos: Vector2, dir: Vector2, speed: float, dmg: float, color: Color, radius: float) -> void:
	if enemy_bullets.size() >= 150:
		return
	enemy_bullets.append({
		"pos": pos,
		"vel": dir * speed,
		"radius": radius,
		"damage": dmg,
		"life": 6.0,
		"age": 0.0,
		"color": color,
	})


func _damage_enemy(e: Dictionary, amount: float, knock: Vector2 = Vector2.ZERO) -> void:
	if e.dead:
		return
	e.hp -= amount
	e.hit_flash = 0.09
	e.knock += knock
	if e.hp <= 0.0:
		_kill_enemy(e)


func _kill_enemy(e: Dictionary) -> void:
	if e.dead:
		return
	e.dead = true
	e.hp = 0.0
	kills += 1
	score += int(e.score)
	var big: bool = e.elite or e.kind == "brute" or e.kind == "warden"
	sfx.play("kill", -10.0 + (3.0 if big else 0.0), 1.0, 0.045, 0.1)
	_burst(e.pos, 10 + (8 if big else 0), e.color.lightened(0.28), 230.0, 0.5)
	_spawn_shockwave(e.pos, e.r, e.r * 2.5, 0.34, e.color, 3.0)

	var drop_count := 1
	var xp_each: int = int(e.xp)
	if e.kind == "brute":
		drop_count = 3
		xp_each = int(ceil(float(e.xp) / 3.0))
	elif e.kind == "warden":
		drop_count = 8
		xp_each = int(ceil(float(e.xp) / 8.0))
		_spawn_pickup(e.pos + _rand_vec(34.0), "heart", 20)
		_show_toast("WARDEN PURIFIED")
		shake = maxf(shake, 16.0)
		sfx.set_music_pitch(1.0)
	for i in drop_count:
		_spawn_pickup(e.pos + _rand_vec(minf(e.r, 24.0)), "xp", xp_each)

	# Occasional healing mote when hurting.
	if e.kind != "warden" and player_hp < player_max_hp * 0.72 and _rng.randf() < 0.055:
		_spawn_pickup(e.pos + _rand_vec(16.0), "heart", 18)

	# Brutes burst into three drifters.
	if e.kind == "brute":
		for i in 3:
			var off := Vector2.from_angle(TAU * float(i) / 3.0 + _rng.randf() * 0.5) * 26.0
			_deferred_spawns.append({
				"kind": "drifter", "pos": e.pos + off, "elite": false,
				"hp_mult": 0.72, "knock": off.normalized() * 230.0,
			})


func _damage_player(amount: float) -> void:
	if state != State.PLAYING or player_invuln > 0.0 or player_dash_time > 0.0:
		return
	var final_amount: float = amount * (1.0 - damage_reduction)
	player_hp -= final_amount
	player_invuln = 0.85
	player_hurt_flash = 1.0
	shake = maxf(shake, 12.0)
	sfx.play("hurt", -4.0, 1.0, 0.07, 0.04)
	_burst(player_pos, 12, C_CORAL, 220.0, 0.45)
	if final_amount < 500.0:
		_add_floater(player_pos + Vector2(0.0, -24.0), "-%d" % int(round(final_amount)), C_CORAL)
	if player_hp <= 0.0:
		player_hp = 0.0
		_game_over()


# ---------------------------------------------------------------------------
# Projectiles
# ---------------------------------------------------------------------------

func _update_bullets(delta: float) -> void:
	var kept: Array = []
	for b in bullets:
		b.pos += b.vel * delta
		b.life -= delta
		if b.life <= 0.0 or b.pos.x < -20.0 or b.pos.x > VIEW_W + 20.0 or b.pos.y < -20.0 or b.pos.y > VIEW_H + 20.0:
			continue
		var hit := false
		for e in enemies:
			if e.dead or b.hit_ids.has(e.id):
				continue
			var rr: float = e.r + b.radius
			if b.pos.distance_squared_to(e.pos) <= rr * rr:
				b.hit_ids.append(e.id)
				var dir: Vector2 = b.dir
				_damage_enemy(e, b.damage, dir * 150.0)
				_burst(b.pos, 4, e.color.lightened(0.35), 170.0, 0.25)
				sfx.play("hit", -17.0, 1.0, 0.03, 0.12)
				if b.pierce > 0:
					b.pierce -= 1
				else:
					hit = true
					break
		if not hit:
			kept.append(b)
	bullets = kept


func _update_enemy_bullets(delta: float) -> void:
	var kept: Array = []
	for b in enemy_bullets:
		b.pos += b.vel * delta
		b.life -= delta
		b.age += delta
		if b.life <= 0.0 or b.pos.x < -40.0 or b.pos.x > VIEW_W + 40.0 or b.pos.y < -40.0 or b.pos.y > VIEW_H + 40.0:
			continue
		var rr: float = b.radius + PLAYER_RADIUS - 3.0
		var d2: float = b.pos.distance_squared_to(player_pos)
		if d2 <= rr * rr:
			if player_dash_time > 0.0:
				_burst(b.pos, 3, C_CYAN, 120.0, 0.22)
				continue
			if player_invuln <= 0.0:
				_burst(b.pos, 5, b.color, 150.0, 0.28)
				_damage_player(b.damage)
				if state != State.PLAYING:
					break
				continue
		kept.append(b)
	enemy_bullets = kept


# ---------------------------------------------------------------------------
# Pickups & progression
# ---------------------------------------------------------------------------

func _spawn_pickup(pos: Vector2, kind: String, value: int) -> void:
	var p := Vector2(
		clampf(pos.x, ARENA.position.x + 16.0, ARENA.end.x - 16.0),
		clampf(pos.y, ARENA.position.y + 16.0, ARENA.end.y - 16.0)
	)
	pickups.append({
		"pos": p,
		"vel": _rand_vec(_rng.randf_range(40.0, 115.0)),
		"kind": kind,
		"value": value,
		"r": 7.0 if kind == "xp" else 11.0,
		"age": 0.0,
		"phase": _rng.randf_range(0.0, TAU),
		"life": 45.0,
	})


func _update_pickups(delta: float) -> void:
	_pickup_phase += delta
	var kept: Array = []
	for p in pickups:
		p.age += delta
		p.life -= delta
		var to_player: Vector2 = player_pos - p.pos
		var dist: float = to_player.length()
		if dist <= magnet_radius:
			var pull: float = 235.0 + (magnet_radius - dist) * 4.6 + float(p.age) * 30.0
			p.pos = p.pos.move_toward(player_pos, pull * delta)
		else:
			p.pos += p.vel * delta
			p.vel = p.vel.move_toward(Vector2.ZERO, 260.0 * delta)
			p.pos.x = clampf(p.pos.x, ARENA.position.x + 10.0, ARENA.end.x - 10.0)
			p.pos.y = clampf(p.pos.y, ARENA.position.y + 10.0, ARENA.end.y - 10.0)
		if p.pos.distance_to(player_pos) <= PLAYER_RADIUS + 12.0:
			_collect_pickup(p)
			continue
		if p.life > 0.0:
			kept.append(p)
	pickups = kept


func _collect_pickup(p: Dictionary) -> void:
	if p.kind == "xp":
		xp += int(p.value)
		score += int(p.value) * 2
		while xp >= xp_needed:
			xp -= xp_needed
			level += 1
			xp_needed = _xp_needed_for(level)
			pending_levelups += 1
		sfx.play_pickup()
		var col := C_CYAN if int(p.value) < 3 else C_GOLD
		_burst(p.pos, 4, col, 120.0, 0.3)
	else:
		var heal: float = minf(float(p.value), player_max_hp - player_hp)
		player_hp += heal
		score += 30
		_add_floater(player_pos + Vector2(0.0, -28.0), "+%d" % int(round(heal)), C_PINK)
		sfx.play("pickup2", -8.0, 0.78, 0.05)
		_burst(p.pos, 9, C_PINK, 160.0, 0.42)


func _check_level_up() -> void:
	if pending_levelups > 0 and state == State.PLAYING:
		_open_level_up()


# ---------------------------------------------------------------------------
# FX
# ---------------------------------------------------------------------------

func _rand_vec(mag: float) -> Vector2:
	return Vector2.from_angle(_rng.randf_range(0.0, TAU)) * _rng.randf_range(mag * 0.35, mag)


func _spawn_particle(pos: Vector2, vel: Vector2, r: float, color: Color, life: float, drag: float = 2.6) -> void:
	if particles.size() >= 600:
		return
	particles.append({
		"pos": pos, "vel": vel, "r": r, "color": color,
		"life": life, "max_life": life, "drag": drag,
	})


func _burst(pos: Vector2, count: int, color: Color, speed: float, life: float) -> void:
	for i in count:
		var dir := Vector2.from_angle(_rng.randf_range(0.0, TAU))
		var spd := _rng.randf_range(speed * 0.3, speed)
		_spawn_particle(pos + _rand_vec(4.0), dir * spd, _rng.randf_range(1.6, 3.8), color, life * _rng.randf_range(0.55, 1.0), 2.8)


func _spawn_ring(pos: Vector2, count: int, speed: float, color: Color, life: float) -> void:
	for i in count:
		var dir := Vector2.from_angle(TAU * float(i) / float(count))
		_spawn_particle(pos + dir * 8.0, dir * speed * _rng.randf_range(0.75, 1.05), _rng.randf_range(1.8, 3.4), color, life * _rng.randf_range(0.7, 1.0), 3.2)


func _spawn_shockwave(pos: Vector2, r0: float, r1: float, life: float, color: Color, width: float) -> void:
	shockwaves.append({"pos": pos, "r0": r0, "r1": r1, "life": life, "max_life": life, "color": color, "width": width})


func _add_floater(pos: Vector2, text: String, color: Color) -> void:
	floaters.append({"pos": pos, "text": text, "color": color, "life": 0.9, "max_life": 0.9})


func _update_fx(delta: float) -> void:
	var kept_p: Array = []
	for p in particles:
		p.pos += p.vel * delta
		p.vel *= exp(-float(p.drag) * delta)
		p.life -= delta
		if p.life > 0.0:
			kept_p.append(p)
	particles = kept_p

	var kept_s: Array = []
	for s in shockwaves:
		s.life -= delta
		if s.life > 0.0:
			kept_s.append(s)
	shockwaves = kept_s

	var kept_f: Array = []
	for f in floaters:
		f.pos.y -= 30.0 * delta
		f.life -= delta
		if f.life > 0.0:
			kept_f.append(f)
	floaters = kept_f

	var kept_a: Array = []
	for a in afterimages:
		a.life -= delta
		if a.life > 0.0:
			kept_a.append(a)
	afterimages = kept_a


# ---------------------------------------------------------------------------
# Runtime hooks: autoplay bot, screenshot captures, smoke tests
# ---------------------------------------------------------------------------

func _runtime_hooks(delta: float) -> void:
	if capture_dir != "":
		_capture_hooks(delta)
	if die_at > 0.0 and not _did_die and state == State.PLAYING and play_time >= die_at:
		_did_die = true
		player_invuln = 0.0
		player_dash_time = 0.0
		_game_over()
	if autoplay:
		_bot_tick(delta)
	if smoke_time > 0.0 and not _smoke_done and play_time >= smoke_time and state != State.TITLE and state != State.GAME_OVER:
		_finish_test("time_limit")


func _capture_hooks(delta: float) -> void:
	match state:
		State.TITLE:
			if not _shot_title and state_time > 0.6:
				_shot_title = true
				_capture("01_title.png")
		State.PLAYING:
			if not _shot_play and play_time > 2.2:
				_shot_play = true
				_capture("02_gameplay.png")
			if not _shot_play2 and play_time > 32.0:
				_shot_play2 = true
				_capture("05_gameplay_late.png")
			if not _shot_boss and play_time > 62.0 and get_warden() != null:
				_shot_boss = true
				_capture("06_boss.png")
			if not _shot_pause and _shot_level and play_time > _auto_pause_arm:
				_shot_pause = true
				_auto_pause_timer = 1.0
				_pause_game()
		State.LEVELUP:
			if not _shot_level and state_time > 0.4:
				_shot_level = true
				_capture("03_levelup.png")
		State.PAUSED:
			if _auto_pause_timer > 0.0:
				_auto_pause_timer -= delta
				if not _shot_pause_img and state_time > 0.32:
					_shot_pause_img = true
					_capture("04_pause.png")
				if _auto_pause_timer <= 0.0:
					_resume_game()
		State.GAME_OVER:
			if not _shot_over and state_time > 0.55:
				_shot_over = true
				_capture("07_gameover.png")


func _capture(file_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return
	var path := capture_dir.path_join(file_name)
	img.save_png(path)
	print("CAPTURED ", path)


func _finish_test(reason: String) -> void:
	if _smoke_done:
		return
	_smoke_done = true
	print("SMOKE_OK reason=%s state=%d time=%.1f level=%d kills=%d score=%d hp=%.0f enemies=%d bullets=%d eb=%d pickups=%d particles=%d upgrades=%s" % [
		reason, state, play_time, level, kills, score, player_hp, enemies.size(), bullets.size(),
		enemy_bullets.size(), pickups.size(), particles.size(), str(upgrade_levels),
	])
	sfx.shutdown()
	_quit_clean()


func _quit_clean() -> void:
	# Let the audio server retire stopped playbacks before exiting.
	for i in 4:
		await get_tree().process_frame
	get_tree().quit(0)


func _bot_tick(delta: float) -> void:
	match state:
		State.TITLE:
			var start_delay := 1.4 if capture_dir != "" else 0.2
			if not _bot_started and state_time > start_delay:
				_start_run()
		State.LEVELUP:
			if upgrade_choices.is_empty():
				state = State.PLAYING
				return
			_bot_choice_timer += delta
			var pick_delay: float = 0.95 if capture_dir != "" else 0.16
			if _bot_choice_timer >= pick_delay and state_time >= pick_delay:
				_choose_upgrade(_bot_pick_upgrade())
		State.PLAYING:
			_bot_update(delta)
		State.GAME_OVER:
			if capture_dir != "" and state_time > 1.15:
				_finish_test("gameover_capture")
			elif smoke_time > 0.0 and state_time > 0.9:
				_finish_test("game_over")


func _bot_has_target() -> bool:
	for e in enemies:
		if not e.dead and _in_view(e.pos, 50.0):
			return true
	return false


func _bot_pick_upgrade() -> int:
	if upgrade_choices.is_empty():
		return 0
	var priority := ["twin", "halo", "power", "rapid", "vitality", "pierce", "pulse", "magnet", "speed", "dash", "armor"]
	if player_hp < player_max_hp * 0.55:
		priority = ["vitality", "armor", "halo", "power", "rapid", "twin", "pierce", "pulse", "magnet", "speed", "dash"]
	for wanted in priority:
		for i in upgrade_choices.size():
			if upgrade_choices[i].id == wanted:
				return i
	return 0


func _bot_wants_pulse() -> bool:
	if player_pulse_cd > 0.0:
		return false
	var near := 0
	var radius: float = pulse_radius * 0.88
	for e in enemies:
		if not e.dead and e.pos.distance_to(player_pos) <= radius + e.r:
			near += 2 if e.kind == "warden" else 1
	var close_bullets := 0
	for b in enemy_bullets:
		if b.pos.distance_to(player_pos) <= pulse_radius:
			close_bullets += 1
	return near >= 3 or close_bullets >= 3 or (near >= 2 and player_hp < player_max_hp * 0.6)


func _bot_wants_dash() -> bool:
	if player_dash_cd > 0.0:
		return false
	for e in enemies:
		if e.dead:
			continue
		var panic_dist := 92.0 if e.kind == "warden" else 48.0
		if e.pos.distance_to(player_pos) < panic_dist + e.r * 0.5:
			return true
	for b in enemy_bullets:
		if b.pos.distance_to(player_pos) < 46.0:
			return true
	return false


func _bot_update(_delta: float) -> void:
	var force := Vector2.ZERO
	var danger := 0.0
	var target = null
	var target_dist := 1e9
	var center := Vector2(640.0, 392.0)
	var spin := 1.0 if int(play_time / 6.0) % 2 == 0 else -1.0

	for e in enemies:
		if e.dead:
			continue
		var d: float = e.pos.distance_to(player_pos)
		if d < target_dist and _in_view(e.pos, 40.0):
			target = e
			target_dist = d
		var sense: float = 230.0 if e.kind == "warden" else 200.0
		if d < sense:
			var away: Vector2 = (player_pos - e.pos)
			if away.length() < 0.5:
				away = Vector2.RIGHT
			away = away.normalized()
			var w: float = (sense - d) / sense
			force += away * (w * w * 2.6)
			force += away.orthogonal() * spin * w * 1.15
			danger += w * (1.8 if e.kind == "warden" else 1.0)

	for b in enemy_bullets:
		var bp: Vector2 = b.pos + b.vel * 0.14
		var d: float = bp.distance_to(player_pos)
		if d < 105.0:
			var w: float = (105.0 - d) / 105.0
			var away: Vector2 = (player_pos - bp)
			if away.length() < 0.5:
				away = b.vel.orthogonal()
			force += away.normalized() * (w * w * 4.5)
			danger += w * 2.0

	# Collect loose stardust when it's reasonably safe.
	if danger < 1.25:
		var best_p = null
		var best_d := 460.0
		for p in pickups:
			var pd: float = p.pos.distance_to(player_pos)
			if pd < best_d:
				best_d = pd
				best_p = p
		if best_p != null:
			force += (best_p.pos - player_pos).normalized() * (1.9 if danger < 0.6 else 1.3)

	# Drift back toward the middle of the arena.
	var off_center: Vector2 = player_pos - center
	var center_pull := clampf(off_center.length() / 430.0, 0.0, 1.0)
	if off_center.length() > 8.0:
		force += -off_center.normalized() * (0.22 + center_pull * 0.9)

	# Hard wall avoidance.
	if player_pos.x < 96.0:
		force.x += 1.4
	elif player_pos.x > VIEW_W - 96.0:
		force.x -= 1.4
	if player_pos.y < 96.0:
		force.y += 1.4
	elif player_pos.y > VIEW_H - 96.0:
		force.y -= 1.4

	if force.length() < 0.05:
		force = Vector2.from_angle(play_time * 0.9)
	_bot_move = force.normalized()

	if target != null:
		_bot_aim = target.pos
	else:
		_bot_aim = player_pos + Vector2.RIGHT

