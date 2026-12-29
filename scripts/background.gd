extends Node2D
## Animated cosmic backdrop: shader nebula + gently drifting parallax dust and a faint arena grid.

var main: Node = null
var _time := 0.0
var _rect: ColorRect
var _mat: ShaderMaterial
var _dust: Array = []
var _rng := RandomNumberGenerator.new()

const VIEW_W := 1280.0
const VIEW_H := 720.0


func _ready() -> void:
	_rng.seed = 90210
	_rect = ColorRect.new()
	_rect.position = Vector2.ZERO
	_rect.size = Vector2(VIEW_W, VIEW_H)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.show_behind_parent = true
	var shader: Shader = load("res://assets/shaders/space.gdshader")
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_rect.material = _mat
	# Keep the ColorRect from resizing with the CanvasLayer; viewport is fixed 1280x720.
	_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
	add_child(_rect)
	for i in 46:
		_dust.append({
			"pos": Vector2(_rng.randf_range(0.0, VIEW_W), _rng.randf_range(0.0, VIEW_H)),
			"vel": Vector2(_rng.randf_range(-7.0, 7.0), _rng.randf_range(-13.0, -3.0)),
			"r": _rng.randf_range(0.8, 2.4),
			"tw": _rng.randf_range(0.0, TAU),
			"hue": _rng.randf(),
		})


func _process(delta: float) -> void:
	_time += delta
	var focus := Vector2(0.5, 0.5)
	var energy := 0.0
	if main != null:
		if main.state == main.State.PLAYING or main.state == main.State.LEVELUP or main.state == main.State.PAUSED:
			focus = Vector2(main.player_pos.x / VIEW_W, main.player_pos.y / VIEW_H)
			energy = 0.45 + 0.35 * (1.0 - main.player_hp / main.player_max_hp) + (0.3 if main.pulse_flash > 0.0 else 0.0)
		elif main.state == main.State.GAME_OVER:
			energy = 0.1
		else:
			energy = 0.25 + 0.1 * sin(_time * 1.2)
	if _mat != null:
		_mat.set_shader_parameter("time", _time)
		_mat.set_shader_parameter("energy", clampf(energy, 0.0, 1.2))
		_mat.set_shader_parameter("focus", focus)
	for d in _dust:
		d.pos += d.vel * delta
		if d.pos.y < -10.0:
			d.pos.y = VIEW_H + 10.0
			d.pos.x = _rng.randf_range(0.0, VIEW_W)
		if d.pos.x < -10.0:
			d.pos.x = VIEW_W + 10.0
		elif d.pos.x > VIEW_W + 10.0:
			d.pos.x = -10.0
	queue_redraw()


func _draw() -> void:
	# Faint arena grid (kept subtle so gameplay elements stay readable).
	var grid_alpha := 0.045
	if main != null and (main.state == main.State.TITLE or main.state == main.State.GAME_OVER):
		grid_alpha = 0.022
	var grid_col := Color(0.45, 0.80, 1.0, grid_alpha)
	for gx in range(80, 1280, 80):
		draw_line(Vector2(gx, 0), Vector2(gx, VIEW_H), grid_col, 1.0)
	for gy in range(80, 720, 80):
		draw_line(Vector2(0, gy), Vector2(VIEW_W, gy), grid_col, 1.0)

	# Drifting dust motes catch the light.
	for d in _dust:
		var tw: float = 0.45 + 0.55 * (0.5 + 0.5 * sin(_time * 0.9 + d.tw))
		var col := Color(0.55, 0.88, 1.0, 0.16 * tw)
		if d.hue > 0.7:
			col = Color(1.0, 0.82, 0.55, 0.15 * tw)
		draw_circle(d.pos, d.r, col)
		if d.r > 1.8:
			draw_circle(d.pos, d.r * 2.6, Color(col.r, col.g, col.b, col.a * 0.25))
