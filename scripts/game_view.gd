extends Node2D
## Draws the entire live arena with vector-style canvas primitives (no sprites needed).

var main = null
var _time := 0.0
var _font: Font


func _ready() -> void:
	_font = load("res://assets/fonts/Rajdhani-Bold.ttf")


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _c(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, clampf(alpha, 0.0, 1.0))


func _draw() -> void:
	if main == null or main.state == main.State.TITLE:
		return
	var shake_vec := Vector2.ZERO
	if main.state == main.State.PLAYING or main.state == main.State.PAUSED or main.state == main.State.LEVELUP:
		shake_vec = Vector2(sin(_time * 91.0), cos(_time * 73.0)) * main.shake * 0.6
	draw_set_transform(shake_vec, 0.0, Vector2.ONE)

	_draw_arena_frame()
	_draw_pickups()
	_draw_afterimages()
	_draw_enemies()
	_draw_enemy_bullets()
	_draw_bullets()
	_draw_shockwaves()
	_draw_player()
	_draw_particles()
	_draw_floaters()
	if main.state == main.State.PLAYING:
		_draw_reticle()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if main.state == main.State.PLAYING:
		_draw_low_health_vignette()


# ---------------------------------------------------------------------------
# Geometry helpers
# ---------------------------------------------------------------------------

func _poly(center: Vector2, radius: float, sides: int, rot: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in sides:
		var a := rot + TAU * float(i) / float(sides)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	return pts


func _star(center: Vector2, outer: float, inner: float, points: int, rot: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points * 2:
		var a := rot + PI * float(i) / float(points)
		var rad := outer if i % 2 == 0 else inner
		pts.append(center + Vector2(cos(a), sin(a)) * rad)
	return pts


func _diamond(center: Vector2, rx: float, ry: float, rot: float = 0.0) -> PackedVector2Array:
	var dir := Vector2(cos(rot), sin(rot))
	var side := Vector2(-dir.y, dir.x)
	return PackedVector2Array([
		center + dir * rx,
		center + side * ry,
		center - dir * rx,
		center - side * ry,
	])


func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out


func _glow(center: Vector2, radius: float, color: Color, strength: float = 1.0) -> void:
	draw_circle(center, radius * 2.1, _c(color, 0.035 * strength))
	draw_circle(center, radius * 1.55, _c(color, 0.065 * strength))
	draw_circle(center, radius * 1.12, _c(color, 0.12 * strength))


# ---------------------------------------------------------------------------
# Arena
# ---------------------------------------------------------------------------

func _draw_arena_frame() -> void:
	var arena: Rect2 = main.ARENA
	# Soft perimeter glow
	draw_rect(arena.grow(3.0), _c(main.C_CYAN, 0.05), false, 7.0)
	draw_rect(arena, _c(main.C_CYAN, 0.16), false, 1.4)
	# Corner brackets
	var corners := [
		[arena.position, Vector2(1, 1)],
		[Vector2(arena.end.x, arena.position.y), Vector2(-1, 1)],
		[arena.end, Vector2(-1, -1)],
		[Vector2(arena.position.x, arena.end.y), Vector2(1, -1)],
	]
	for cnr in corners:
		var p: Vector2 = cnr[0]
		var d: Vector2 = cnr[1]
		var col := _c(main.C_CYAN, 0.6)
		draw_line(p + Vector2(-d.x * 4.0, -d.y * 4.0), p + Vector2(d.x * 30.0, -d.y * 4.0), col, 2.4, true)
		draw_line(p + Vector2(-d.x * 4.0, -d.y * 4.0), p + Vector2(-d.x * 4.0, d.y * 30.0), col, 2.4, true)
		draw_circle(p + Vector2(d.x * 8.0, d.y * 8.0), 2.4, _c(main.C_GOLD, 0.8))
	# Mid-edge ticks
	var mids := [
		[Vector2(arena.position.x, arena.get_center().y), Vector2(1, 0)],
		[Vector2(arena.end.x, arena.get_center().y), Vector2(-1, 0)],
		[Vector2(arena.get_center().x, arena.position.y), Vector2(0, 1)],
		[Vector2(arena.get_center().x, arena.end.y), Vector2(0, -1)],
	]
	for md in mids:
		var mp: Vector2 = md[0]
		var md_dir: Vector2 = md[1]
		var perp := Vector2(-md_dir.y, md_dir.x)
		draw_line(mp - perp * 10.0, mp + perp * 10.0, _c(main.C_CYAN, 0.35), 1.6, true)
		draw_line(mp, mp + md_dir * 7.0, _c(main.C_CYAN, 0.35), 1.6, true)


# ---------------------------------------------------------------------------
# Pickups
# ---------------------------------------------------------------------------

func _draw_pickups() -> void:
	for p in main.pickups:
		var bob := sin(_time * 3.6 + float(p.phase)) * 2.2
		var pos: Vector2 = p.pos + Vector2(0.0, bob)
		if p.life < 5.0 and fmod(p.life, 0.32) < 0.16:
			continue
		if p.kind == "xp":
			var col: Color = main.C_GOLD if int(p.value) >= 3 else main.C_CYAN
			var r := 6.0 + (1.5 if int(p.value) >= 3 else 0.0)
			_glow(pos, r * 1.6, col, 1.1)
			var rot := _time * 1.2 + float(p.phase)
			var pts := _diamond(pos, r * 1.35, r * 0.95, rot)
			draw_colored_polygon(pts, _c(col.darkened(0.45), 0.95))
			draw_polyline(_closed(pts), col.lightened(0.15), 2.0, true)
			draw_colored_polygon(_diamond(pos, r * 0.62, r * 0.42, rot), Color(1.0, 0.98, 0.9, 0.96))
		else:
			var pulse := 1.0 + 0.08 * sin(_time * 5.0 + float(p.phase))
			_glow(pos, 17.0 * pulse, main.C_PINK, 1.4)
			var w := 16.0 * pulse
			var t := 5.2
			draw_rect(Rect2(pos.x - w * 0.5, pos.y - t * 0.5, w, t), main.C_PINK, true)
			draw_rect(Rect2(pos.x - t * 0.5, pos.y - w * 0.5, t, w), main.C_PINK, true)
			draw_rect(Rect2(pos.x - w * 0.28, pos.y - t * 0.24, w * 0.56, t * 0.48), Color(1.0, 0.95, 0.96, 0.95), true)
			draw_rect(Rect2(pos.x - t * 0.24, pos.y - w * 0.28, t * 0.48, w * 0.56), Color(1.0, 0.95, 0.96, 0.95), true)


# ---------------------------------------------------------------------------
# Player
# ---------------------------------------------------------------------------

func _draw_afterimages() -> void:
	for a in main.afterimages:
		var k: float = clampf(float(a.life) / float(a.max_life), 0.0, 1.0)
		var pts := _star(a.pos, 21.0, 7.5, 4, float(a.angle))
		draw_colored_polygon(pts, _c(a.color, 0.22 * k))
		draw_polyline(_closed(pts), _c(a.color, 0.42 * k), 1.6, true)


func _draw_player() -> void:
	var pos: Vector2 = main.player_pos
	var invuln_blink := 1.0
	if main.player_invuln > 0.0 and main.player_dash_time <= 0.0:
		invuln_blink = 0.62 + 0.38 * sin(_time * 34.0)
	var glow_boost: float = 1.0 + main.pulse_flash * 1.6

	# Soft aura
	draw_circle(pos, 118.0 * glow_boost, _c(main.C_CYAN, 0.028 * invuln_blink))
	draw_circle(pos, 74.0 * glow_boost, _c(main.C_CYAN, 0.055 * invuln_blink))
	draw_circle(pos, 44.0, _c(main.C_CYAN, 0.11 * invuln_blink))
	draw_circle(pos, 28.0, _c(main.C_GOLD, 0.12 * invuln_blink))

	# Orbit rings
	var rot := _time * 1.5
	var ring_col := _c(main.C_CYAN, 0.55 * invuln_blink)
	draw_arc(pos, 27.0, rot, rot + 1.7, 22, ring_col, 2.2, true)
	draw_arc(pos, 27.0, rot + PI, rot + PI + 1.7, 22, ring_col, 2.2, true)
	draw_arc(pos, 33.0, -rot * 0.8, -rot * 0.8 + 0.9, 14, _c(main.C_CYAN, 0.24), 1.4, true)

	# Star body — long points point along the aim direction, short ones across.
	var aim_angle: float = main.player_aim_dir.angle()
	var outer := _star(pos, 23.0, 8.0, 4, aim_angle + PI * 0.25 * 0.0)
	draw_colored_polygon(outer, _c(Color(0.36, 0.9, 1.0), 0.55 * invuln_blink))
	draw_polyline(_closed(outer), _c(Color(0.8, 0.99, 1.0), 0.95 * invuln_blink), 1.8, true)
	var inner := _star(pos, 15.0, 5.2, 4, aim_angle + _time * 1.6)
	draw_colored_polygon(inner, _c(Color(1.0, 0.93, 0.72), invuln_blink))
	var core := _star(pos, 8.5, 3.2, 4, aim_angle - _time * 2.2)
	draw_colored_polygon(core, Color(1.0, 1.0, 0.97, invuln_blink))
	draw_circle(pos, 4.2, Color(1.0, 0.99, 0.9, invuln_blink))

	# Tiny aim chevron
	var tip: Vector2 = pos + main.player_aim_dir * 36.0
	var side: Vector2 = main.player_aim_dir.orthogonal() * 5.0
	draw_line(tip - main.player_aim_dir * 8.0, tip, _c(main.C_GOLD, 0.85 * invuln_blink), 2.4, true)
	draw_line(tip + side - main.player_aim_dir * 6.0, tip, _c(main.C_GOLD, 0.5 * invuln_blink), 1.6, true)
	draw_line(tip - side - main.player_aim_dir * 6.0, tip, _c(main.C_GOLD, 0.5 * invuln_blink), 1.6, true)

	# Guarding stars
	var halos: Array = main.halo_positions()
	for i in halos.size():
		var hp: Vector2 = halos[i]
		var ang: float = main.halo_angle + TAU * float(i) / float(maxi(1, halos.size()))
		var prev: Vector2 = pos + Vector2(cos(ang - 0.25), sin(ang - 0.25)) * 76.0
		draw_line(prev, hp, _c(main.C_GOLD, 0.22), 2.0, true)
		_glow(hp, 14.0, main.C_GOLD, 1.7)
		draw_colored_polygon(_star(hp, 11.5, 4.0, 4, _time * 3.2 + float(i)), Color(1.0, 0.94, 0.72, 1.0))
		draw_circle(hp, 3.2, Color(1.0, 1.0, 0.94, 1.0))


func _draw_reticle() -> void:
	var pos: Vector2 = main.player_aim
	if pos.x < 0.0 or pos.x > main.VIEW_W or pos.y < 0.0 or pos.y > main.VIEW_H:
		return
	var col: Color = main.C_CYAN
	# Warm up when hovering near an enemy.
	for e in main.enemies:
		if not e.dead and e.pos.distance_to(pos) < e.r + 14.0:
			col = main.C_GOLD
			break
	var rot := _time * 1.8
	draw_arc(pos, 12.0, rot, rot + 1.15, 12, _c(col, 0.9), 2.0, true)
	draw_arc(pos, 12.0, rot + PI, rot + PI + 1.15, 12, _c(col, 0.9), 2.0, true)
	draw_circle(pos, 2.3, _c(col, 0.96))
	for i in 4:
		var d := Vector2.from_angle(rot + PI * 0.5 * float(i) + PI * 0.25)
		draw_line(pos + d * 15.0, pos + d * 20.0, _c(col, 0.55), 1.6, true)


# ---------------------------------------------------------------------------
# Enemies
# ---------------------------------------------------------------------------

func _draw_enemies() -> void:
	for e in main.enemies:
		if e.dead:
			continue
		var pos: Vector2 = e.pos
		var r: float = e.r
		if pos.x < -r * 2.0 - 10.0 or pos.x > main.VIEW_W + r * 2.0 + 10.0 or pos.y < -r * 2.0 - 10.0 or pos.y > main.VIEW_H + r * 2.0 + 10.0:
			continue
		var col: Color = e.color
		var flash: float = clampf(float(e.hit_flash) / 0.09, 0.0, 1.0)
		var to_p: Vector2 = main.player_pos - pos
		var toward: Vector2 = to_p.normalized() if to_p.length() > 0.5 else Vector2.RIGHT
		var ang := toward.angle()

		if e.elite and e.kind != "warden":
			draw_arc(pos, r * 1.62, _time * 1.3, _time * 1.3 + TAU * 0.82, 26, _c(main.C_GOLD, 0.58), 1.8, true)
			draw_arc(pos, r * 1.62, _time * 1.3 + PI, _time * 1.3 + PI + TAU * 0.28, 14, _c(main.C_GOLD, 0.5), 1.8, true)

		match e.kind:
			"darter":
				_glow(pos, r * 1.55, col, 0.85)
				# Speed streak
				draw_line(pos - toward * r * 3.4, pos - toward * r * 1.2, _c(col, 0.22), 2.4, true)
				var dir := toward
				var side := dir.orthogonal()
				var pts := PackedVector2Array([
					pos + dir * r * 1.65,
					pos - dir * r * 0.25 + side * r * 0.86,
					pos - dir * r * 0.95,
					pos - dir * r * 0.25 - side * r * 0.86,
				])
				draw_colored_polygon(pts, _c(col.darkened(0.72), 0.95))
				draw_polyline(_closed(pts), col.lightened(0.12), 2.3, true)
				draw_colored_polygon(PackedVector2Array([
					pos + dir * r * 0.95,
					pos + side * r * 0.32,
					pos - dir * r * 0.42,
					pos - side * r * 0.32,
				]), _c(col.lightened(0.45), 0.92))
				draw_circle(pos - dir * r * 0.55, r * 0.26, Color(1.0, 0.9, 0.82, 0.9))

			"wisp":
				_glow(pos, r * 1.5, col, 0.95)
				for k in 2:
					var ra: float = _time * (1.1 + k * 0.6) * (1.0 if k == 0 else -1.0) + float(e.phase)
					draw_arc(pos, r * 1.38, ra, ra + 1.35, 18, _c(col, 0.6), 2.2, true)
				draw_circle(pos, r * 0.92, _c(col.darkened(0.76), 0.95))
				draw_arc(pos, r * 0.92, 0.0, TAU, 28, col, 2.8, true)
				var eye: Vector2 = pos + toward * r * 0.26
				draw_circle(eye, r * 0.47, _c(col.lightened(0.55), 0.96))
				draw_circle(eye + toward * r * 0.14, r * 0.22, Color(0.2, 0.08, 0.02, 0.95))
				draw_circle(eye - toward * r * 0.08 + toward.orthogonal() * r * 0.12, r * 0.09, Color(1.0, 1.0, 0.9, 0.95))

			"brute":
				_glow(pos, r * 1.35, col, 1.1)
				var pts := PackedVector2Array()
				var lobes := 10
				for i in lobes * 2:
					var a := float(e.phase) + float(e.age) * 0.35 * (1.0 if int(e.phase) % 2 == 0 else -1.0) + TAU * float(i) / float(lobes * 2)
					var rad := r * (1.08 if i % 2 == 0 else 0.8)
					pts.append(pos + Vector2(cos(a), sin(a)) * rad)
				draw_colored_polygon(pts, _c(col.darkened(0.74), 0.96))
				draw_polyline(_closed(pts), col.lightened(0.08), 2.8, true)
				draw_circle(pos, r * 0.52, _c(col.darkened(0.85), 0.95))
				draw_arc(pos, r * 0.52, 0.0, TAU, 24, _c(col.lightened(0.2), 0.75), 2.0, true)
				var pulse := 0.8 + 0.2 * sin(_time * 5.0 + float(e.phase))
				draw_circle(pos, r * 0.25 * pulse, _c(col.lightened(0.5), 0.95))
				draw_circle(pos, r * 0.11, Color(1.0, 0.93, 0.9, 0.95))

			"warden":
				_draw_warden(e, pos, r, col, toward, ang)

			_:
				_glow(pos, r * 1.55, col, 0.85)
				var rot := float(e.phase) + float(e.age) * 1.2
				var pts := _star(pos, r * 1.2, r * 0.58, 5, rot)
				draw_colored_polygon(pts, _c(col.darkened(0.74), 0.95))
				draw_polyline(_closed(pts), col.lightened(0.08), 2.2, true)
				draw_arc(pos, r * 0.58, -rot * 1.5, -rot * 1.5 + PI * 1.5, 16, _c(col, 0.55), 1.6, true)
				draw_circle(pos, r * 0.33, _c(col.lightened(0.4), 0.95))
				draw_circle(pos + toward * r * 0.1, r * 0.15, Color(0.15, 0.06, 0.26, 0.95))

		if e.kind != "warden" and e.hp < e.max_hp - 0.5:
			var ratio: float = clampf(float(e.hp) / float(e.max_hp), 0.0, 1.0)
			draw_arc(pos, r + 7.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 24, _c(main.C_GOLD if e.elite else col.lightened(0.3), 0.88), 2.6, true)

		if flash > 0.0:
			draw_circle(pos, r * 1.02, Color(1.0, 1.0, 1.0, 0.62 * flash))

		# Wisps glow briefly before firing.
		if e.kind == "wisp" and float(e.shoot_timer) < 0.45:
			var k: float = 1.0 - clampf(float(e.shoot_timer) / 0.45, 0.0, 1.0)
			draw_arc(pos, r * 1.1 + k * 8.0, 0.0, TAU, 24, _c(main.C_AMBER, 0.7 * k), 2.6, true)


func _draw_warden(e: Dictionary, pos: Vector2, r: float, col: Color, toward: Vector2, ang: float) -> void:
	var rage: bool = e.enraged
	var pulse: float = 1.0 + 0.05 * sin(_time * (7.0 if rage else 3.5))
	_glow(pos, r * 1.25 * pulse, col, 1.5 if rage else 1.15)
	# Outer rotating ring segments
	var ring_r := r * (1.52 if rage else 1.42)
	for k in 4:
		var ra: float = _time * (1.2 if not rage else 2.1) + TAU * float(k) / 4.0
		draw_arc(pos, ring_r, ra, ra + 0.95, 24, _c(col.lightened(0.18), 0.8), 3.2, true)
		draw_arc(pos, ring_r + 7.0, ra + 0.35, ra + 0.65, 10, _c(main.C_GOLD, 0.65), 2.0, true)
	# Rotating spiked body
	var pts := PackedVector2Array()
	var rot := float(e.age) * (0.42 if not rage else 0.9) + float(e.phase)
	for i in 24:
		var a := rot + TAU * float(i) / 24.0
		var rad := r * (1.06 if i % 2 == 0 else 0.88)
		pts.append(pos + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, _c(col.darkened(0.8), 0.97))
	draw_polyline(_closed(pts), col.lightened(0.12), 3.4, true)
	# Armoured inner rings
	draw_circle(pos, r * 0.66, _c(col.darkened(0.88), 0.96))
	draw_arc(pos, r * 0.66, 0.0, TAU, 40, _c(col.lightened(0.15), 0.85), 2.6, true)
	draw_arc(pos, r * 0.48, -_time * 1.3, -_time * 1.3 + TAU * 0.72, 28, _c(main.C_GOLD, 0.7), 2.2, true)
	# The eye
	var eye: Vector2 = pos + toward * r * 0.16
	var core_col: Color = Color(1.0, 0.25, 0.35) if rage else Color(1.0, 0.52, 0.68)
	draw_circle(eye, r * 0.31 * pulse, _c(core_col, 0.28))
	draw_circle(eye, r * 0.22 * pulse, _c(core_col, 0.95))
	draw_circle(eye + toward * r * 0.05, r * 0.1, Color(1.0, 0.95, 0.9, 0.98))
	# Crown shards
	for k in 3:
		var a2: float = -PI * 0.5 + (k - 1) * 0.42
		var base: Vector2 = pos + Vector2(cos(a2 + PI * 0.5), sin(a2 + PI * 0.5)) * r * 0.0 + Vector2(cos(a2), sin(a2)) * r * 1.04
		var tip: Vector2 = pos + Vector2(cos(a2), sin(a2)) * r * (1.42 + 0.06 * sin(_time * 4.0 + k))
		var perp := Vector2(-sin(a2), cos(a2)) * r * 0.11
		draw_colored_polygon(PackedVector2Array([base - perp, tip, base + perp]), _c(main.C_GOLD, 0.9 if rage else 0.75))


# ---------------------------------------------------------------------------
# Projectiles & FX
# ---------------------------------------------------------------------------

func _draw_bullets() -> void:
	for b in main.bullets:
		var pos: Vector2 = b.pos
		var dir: Vector2 = b.dir
		var tail: Vector2 = pos - dir * 30.0
		var head: Vector2 = pos + dir * 3.0
		draw_line(tail, head, _c(main.C_CYAN, 0.22), 11.0, true)
		draw_line(tail + dir * 7.0, head, _c(main.C_CYAN, 0.62), 5.0, true)
		draw_line(pos - dir * 16.0, head, Color(1.0, 0.96, 0.82, 0.98), 2.2, true)
		draw_circle(pos, 7.5, _c(main.C_CYAN, 0.14))
		draw_circle(pos + dir * 1.5, 3.3, Color(1.0, 0.99, 0.92, 1.0))


func _draw_enemy_bullets() -> void:
	for b in main.enemy_bullets:
		var pos: Vector2 = b.pos
		var col: Color = b.color
		var r: float = b.radius
		var vel_dir: Vector2 = b.vel.normalized() if b.vel.length() > 0.1 else Vector2.RIGHT
		draw_line(pos - vel_dir * 19.0, pos, _c(col, 0.22), r * 0.9, true)
		_glow(pos, r * 1.55, col, 1.35)
		var pts := _diamond(pos, r * 1.45, r * 0.92, float(b.age) * 3.4)
		draw_colored_polygon(pts, _c(col.darkened(0.62), 0.96))
		draw_polyline(_closed(pts), col.lightened(0.18), 2.2, true)
		draw_circle(pos, r * 0.46, Color(1.0, 0.96, 0.88, 0.95))


func _draw_shockwaves() -> void:
	for s in main.shockwaves:
		var t: float = clampf(1.0 - float(s.life) / float(s.max_life), 0.0, 1.0)
		var ease: float = 1.0 - pow(1.0 - t, 2.2)
		var radius: float = lerpf(float(s.r0), float(s.r1), ease)
		var alpha: float = 1.0 - t
		var col: Color = s.color
		draw_arc(s.pos, radius, 0.0, TAU, 56, _c(col, alpha * 0.8), float(s.width) * (1.0 - t) + 0.8, true)
		draw_arc(s.pos, radius * 0.86, 0.0, TAU, 48, _c(col.lightened(0.3), alpha * 0.38), float(s.width) * 0.45 * (1.0 - t) + 0.5, true)


func _draw_particles() -> void:
	for p in main.particles:
		var k: float = clampf(float(p.life) / float(p.max_life), 0.0, 1.0)
		var col: Color = p.color
		var rr: float = float(p.r) * (0.35 + 0.65 * k)
		if rr > 2.0:
			draw_circle(p.pos, rr * 2.1, _c(col, 0.14 * k))
		draw_circle(p.pos, rr, _c(col, 0.9 * k))
		if rr > 1.6:
			draw_circle(p.pos, rr * 0.45, Color(1.0, 1.0, 1.0, 0.65 * k))


func _draw_floaters() -> void:
	if _font == null:
		return
	for f in main.floaters:
		var k: float = clampf(float(f.life) / float(f.max_life), 0.0, 1.0)
		var text: String = f.text
		var size_px := 26
		var w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		var p: Vector2 = f.pos - Vector2(w * 0.5, 0.0)
		draw_string(_font, p + Vector2(1.5, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(0.0, 0.0, 0.0, 0.55 * k))
		draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, _c(f.color, k))


func _draw_low_health_vignette() -> void:
	if main.player_max_hp <= 0.0:
		return
	var frac: float = main.player_hp / main.player_max_hp
	if frac >= 0.32:
		return
	var intensity: float = clampf((0.32 - frac) / 0.32, 0.0, 1.0)
	var pulse: float = 0.65 + 0.35 * sin(_time * 5.5)
	var w: float = main.VIEW_W
	var h: float = main.VIEW_H
	for i in 5:
		var a: float = (0.035 + 0.045 * (1.0 - float(i) / 5.0)) * intensity * pulse
		var inset: float = float(i) * 9.0
		draw_rect(Rect2(inset, inset, w - inset * 2.0, h - inset * 2.0), Color(1.0, 0.16, 0.24, a), false, 16.0)
