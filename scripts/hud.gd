extends Control
## All menus and HUD, custom drawn on a single CanvasLayer control.

const W := 1280.0
const H := 720.0

var main = null
var _time := 0.0
var _f_bold: Font
var _f_semi: Font
var _f_med: Font
var _f_mono: Font
var _hover_card := -1
var _hover_btn := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_f_bold = load("res://assets/fonts/Rajdhani-Bold.ttf")
	_f_semi = load("res://assets/fonts/Rajdhani-SemiBold.ttf")
	_f_med = load("res://assets/fonts/Rajdhani-Medium.ttf")
	_f_mono = load("res://assets/fonts/ShareTechMono-Regular.ttf")


func _process(delta: float) -> void:
	_time += delta
	if main == null:
		return
	var mp := get_local_mouse_position()
	_hover_btn = hit_test(mp)
	_hover_card = card_at(mp)
	var clickable := _hover_btn != "" or _hover_card >= 0
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW
	queue_redraw()


# ---------------------------------------------------------------------------
# Hit testing (shared by Main's mouse handling)
# ---------------------------------------------------------------------------

func _title_buttons() -> Dictionary:
	return {"start": Rect2(540.0, 500.0, 200.0, 54.0)}


func _pause_buttons() -> Dictionary:
	return {
		"resume": Rect2(460.0, 326.0, 360.0, 48.0),
		"restart": Rect2(460.0, 386.0, 360.0, 48.0),
		"title": Rect2(460.0, 446.0, 360.0, 48.0),
	}


func _gameover_buttons() -> Dictionary:
	return {
		"restart": Rect2(420.0, 460.0, 440.0, 50.0),
		"title": Rect2(420.0, 524.0, 440.0, 44.0),
	}


func _state_buttons() -> Dictionary:
	match main.state:
		main.State.TITLE:
			return _title_buttons()
		main.State.PAUSED:
			return _pause_buttons()
		main.State.GAME_OVER:
			return _gameover_buttons()
	return {}


func hit_test(mp: Vector2) -> String:
	for id in _state_buttons():
		if _state_buttons()[id].has_point(mp):
			return id
	return ""


func _card_base_rect(i: int, n: int) -> Rect2:
	var cw := 336.0
	var gap := 28.0
	var count := float(maxi(1, n))
	var total := count * cw + (count - 1.0) * gap
	var x0 := (W - total) * 0.5
	return Rect2(x0 + float(i) * (cw + gap), 206.0, cw, 330.0)


func card_at(mp: Vector2) -> int:
	if main == null or main.state != main.State.LEVELUP:
		return -1
	var n: int = main.upgrade_choices.size()
	for i in n:
		var r := _card_base_rect(i, n).grow_individual(8.0, 14.0, 8.0, 8.0)
		if r.has_point(mp):
			return i
	return -1


# ---------------------------------------------------------------------------
# Drawing helpers
# ---------------------------------------------------------------------------

func _c(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, clampf(alpha, 0.0, 1.0))


func _tw(font: Font, text: String, size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _txt(font: Font, pos: Vector2, text: String, size: int, color: Color) -> void:
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _txt_c(font: Font, cx: float, baseline: float, text: String, size: int, color: Color) -> void:
	draw_string(font, Vector2(cx - _tw(font, text, size) * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _txt_r(font: Font, x_right: float, baseline: float, text: String, size: int, color: Color) -> void:
	draw_string(font, Vector2(x_right - _tw(font, text, size), baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _cut_rect(rect: Rect2, cut: float) -> PackedVector2Array:
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	var c := minf(cut, minf(w, h) * 0.5)
	return PackedVector2Array([
		Vector2(x + c, y), Vector2(x + w - c, y), Vector2(x + w, y + c),
		Vector2(x + w, y + h - c), Vector2(x + w - c, y + h), Vector2(x + c, y + h),
		Vector2(x, y + h - c), Vector2(x, y + c),
	])


func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out


func _panel(rect: Rect2, fill: Color, border: Color, cut: float = 12.0, border_w: float = 1.5) -> void:
	var pts := _cut_rect(rect, cut)
	draw_colored_polygon(pts, fill)
	if border.a > 0.0:
		draw_polyline(_closed(pts), border, border_w, true)


func _bar(rect: Rect2, frac: float, fill: Color, bg: Color = Color(1.0, 1.0, 1.0, 0.08)) -> void:
	frac = clampf(frac, 0.0, 1.0)
	draw_rect(rect, bg, true)
	if frac > 0.0:
		var fr := Rect2(rect.position, Vector2(rect.size.x * frac, rect.size.y))
		draw_rect(fr, fill, true)
		draw_rect(Rect2(fr.position, Vector2(fr.size.x, minf(2.0, fr.size.y))), Color(1.0, 1.0, 1.0, 0.26), true)
		if fr.size.x > 2.0:
			draw_rect(Rect2(fr.position.x + fr.size.x - 2.0, fr.position.y, 2.0, fr.size.y), Color(1.0, 1.0, 1.0, 0.55), true)


func _star(center: Vector2, outer: float, inner: float, points: int, rot: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points * 2:
		var a := rot + PI * float(i) / float(points)
		var rad := outer if i % 2 == 0 else inner
		pts.append(center + Vector2(cos(a), sin(a)) * rad)
	return pts


func _ngon(center: Vector2, radius: float, sides: int, rot: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in sides:
		var a := rot + TAU * float(i) / float(sides)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	return pts


func _wrap(text: String, font: Font, size: int, max_w: float) -> Array:
	var words := text.split(" ")
	var lines: Array = []
	var cur := ""
	for w in words:
		var trial: String = w if cur == "" else cur + " " + w
		if _tw(font, trial, size) <= max_w:
			cur = trial
		else:
			if cur != "":
				lines.append(cur)
			cur = w
	if cur != "":
		lines.append(cur)
	return lines


func _fmt_num(n: int) -> String:
	var s := str(maxi(0, n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out


func _fmt_time(t: float) -> String:
	var total := int(t)
	return "%02d:%02d" % [total / 60, total % 60]


func _keycap(center: Vector2, text: String, color: Color, alpha: float = 1.0, size: int = 15) -> float:
	var tw := _tw(_f_bold, text, size)
	var w := maxf(58.0, tw + 26.0)
	var h := 28.0
	var r := Rect2(center.x - w * 0.5, center.y - h * 0.5, w, h)
	_panel(r, Color(0.08, 0.14, 0.24, 0.55 * alpha), _c(color, 0.45 * alpha), 6.0, 1.4)
	draw_line(Vector2(r.position.x + 6.0, r.end.y - 2.0), Vector2(r.end.x - 6.0, r.end.y - 2.0), _c(color, 0.35 * alpha), 2.0, true)
	_txt_c(_f_bold, center.x, center.y + 5.0, text, size, _c(Color(0.9, 0.96, 1.0), alpha))
	return w


func _button(rect: Rect2, title: String, hint: String, accent: Color, primary: bool, hovered: bool) -> void:
	var fill := Color(0.06, 0.09, 0.17, 0.88)
	var border := _c(accent, 0.42)
	var title_col := Color(0.93, 0.97, 1.0, 1.0)
	var hint_col := _c(accent, 0.82)
	if hovered and primary:
		fill = _c(accent, 0.94)
		border = accent.lightened(0.25)
		title_col = Color(0.03, 0.06, 0.12, 1.0)
		hint_col = Color(0.03, 0.06, 0.12, 0.72)
	elif hovered:
		fill = _c(accent, 0.2)
		border = _c(accent, 0.92)
		title_col = Color(1.0, 1.0, 1.0, 1.0)
	if hovered:
		draw_rect(Rect2(rect.position.x + 8.0, rect.position.y - 4.0, rect.size.x - 16.0, rect.size.y + 2.0), _c(accent, 0.08), true)
	_panel(rect, fill, border, 10.0, 1.8)
	var title_size := 22
	var hint_size := 12
	var t_w := _tw(_f_bold, title, title_size)
	var h_w := _tw(_f_mono, hint, hint_size)
	var gap := 14.0
	var start_x := rect.position.x + (rect.size.x - (t_w + gap + h_w)) * 0.5
	var baseline := rect.position.y + rect.size.y * 0.5 + 8.0
	_txt(_f_bold, Vector2(start_x, baseline), title, title_size, title_col)
	_txt(_f_mono, Vector2(start_x + t_w + gap, baseline - 1.0), hint, hint_size, hint_col)


# ---------------------------------------------------------------------------
# Canvas dispatch
# ---------------------------------------------------------------------------

func _draw() -> void:
	if main == null:
		return
	match main.state:
		main.State.TITLE:
			_draw_title()
		main.State.PLAYING:
			_draw_hud()
		main.State.LEVELUP:
			_draw_hud()
			_draw_levelup()
		main.State.PAUSED:
			_draw_hud()
			_draw_pause()
		main.State.GAME_OVER:
			_draw_hud()
			_draw_gameover()


# ---------------------------------------------------------------------------
# Title screen
# ---------------------------------------------------------------------------

func _draw_title() -> void:
	var cyan: Color = main.C_CYAN
	var gold: Color = main.C_GOLD
	var dim: float = 0.25 + 0.07 * main.state_time
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.012, 0.018, 0.048, minf(dim, 0.6)), true)

	# Ambient orbit dust
	for i in 22:
		var ang := float(i) * 2.399 + _time * (0.035 + float(i % 5) * 0.008)
		var rad := 96.0 + float(i % 6) * 27.0 + sin(_time * 0.6 + float(i)) * 6.0
		var p := Vector2(640.0, 150.0) + Vector2(cos(ang), sin(ang) * 0.82) * rad
		var tw := 0.35 + 0.4 * (0.5 + 0.5 * sin(_time * 1.3 + float(i) * 1.7))
		var dc: Color = gold if i % 3 == 0 else (cyan if i % 3 == 1 else Color(0.72, 0.58, 1.0))
		draw_circle(p, 1.2 + float(i % 3) * 0.5, _c(dc, 0.5 * tw))

	# Emblem
	var ec := Vector2(640.0, 150.0)
	var breathe := 1.0 + 0.035 * sin(_time * 1.5)
	draw_circle(ec, 116.0, _c(cyan, 0.035))
	draw_circle(ec, 86.0, _c(cyan, 0.055))
	draw_circle(ec, 58.0, _c(gold, 0.07))
	# Outer dashed orbit
	for i in 16:
		var a0 := _time * 0.18 + TAU * float(i) / 16.0
		draw_arc(ec, 88.0, a0, a0 + 0.24, 10, _c(cyan, 0.3), 1.6, true)
	draw_arc(ec, 70.0, -_time * 0.32, -_time * 0.32 + 2.1, 30, _c(cyan, 0.62), 2.2, true)
	draw_arc(ec, 70.0, -_time * 0.32 + PI, -_time * 0.32 + PI + 2.1, 30, _c(cyan, 0.62), 2.2, true)
	draw_arc(ec, 104.0, _time * 0.22 + 0.6, _time * 0.22 + 1.6, 24, _c(gold, 0.4), 1.8, true)
	draw_arc(ec, 104.0, _time * 0.22 + PI + 0.6, _time * 0.22 + PI + 1.6, 24, _c(gold, 0.4), 1.8, true)
	for i in 3:
		var oa := _time * (0.5 + i * 0.17) * (1.0 if i % 2 == 0 else -1.0) + TAU * float(i) / 3.0
		var op := ec + Vector2(cos(oa), sin(oa) * 0.9) * (88.0 if i != 1 else 104.0)
		draw_circle(op, 8.0, _c(gold if i == 1 else cyan, 0.16))
		draw_circle(op, 3.2, Color(1.0, 0.96, 0.86, 0.95))
	# Star body
	var star_rot := -PI * 0.5 + 0.04 * sin(_time * 0.8)
	draw_colored_polygon(_star(ec, 62.0 * breathe, 16.0 * breathe, 4, star_rot), _c(cyan, 0.34))
	draw_polyline(_closed(_star(ec, 62.0 * breathe, 16.0 * breathe, 4, star_rot)), _c(cyan.lightened(0.3), 0.85), 2.2, true)
	draw_colored_polygon(_star(ec, 46.0 * breathe, 12.0 * breathe, 4, star_rot), Color(1.0, 0.93, 0.72, 0.98))
	draw_colored_polygon(_star(ec, 26.0 * breathe, 7.0 * breathe, 4, star_rot + PI * 0.25 + _time * 0.25), Color(1.0, 0.99, 0.94, 1.0))
	draw_circle(ec, 8.0, Color(0.22, 0.72, 0.92, 0.9))
	draw_circle(ec, 4.6, Color(1.0, 1.0, 0.98, 1.0))

	# Text block
	_txt_c(_f_mono, 640.0, 272.0, "A  N E O N  S U R V I V A L  A R C A D E", 15, _c(cyan, 0.85))
	# Title shadow layers
	_txt_c(_f_bold, 642.0, 380.0, "LUMEN", 142, _c(cyan, 0.2))
	_txt_c(_f_bold, 640.0, 376.0, "LUMEN", 142, Color(0.95, 0.985, 1.0, 1.0))
	# Subtle inner highlight
	draw_line(Vector2(496.0, 386.0), Vector2(784.0, 386.0), _c(cyan, 0.0), 1.0)
	# Subtitle row
	var sub_y := 416.0
	var sub_w := _tw(_f_bold, "LAST SPARK", 23)
	_txt_c(_f_bold, 640.0, sub_y, "LAST SPARK", 23, gold)
	draw_line(Vector2(640.0 - sub_w * 0.5 - 116.0, sub_y - 8.0), Vector2(640.0 - sub_w * 0.5 - 18.0, sub_y - 8.0), _c(gold, 0.38), 1.4, true)
	draw_line(Vector2(640.0 + sub_w * 0.5 + 18.0, sub_y - 8.0), Vector2(640.0 + sub_w * 0.5 + 116.0, sub_y - 8.0), _c(gold, 0.38), 1.4, true)
	draw_colored_polygon(PackedVector2Array([Vector2(640.0 - sub_w * 0.5 - 126.0, sub_y - 8.0), Vector2(640.0 - sub_w * 0.5 - 122.0, sub_y - 12.0), Vector2(640.0 - sub_w * 0.5 - 118.0, sub_y - 8.0), Vector2(640.0 - sub_w * 0.5 - 122.0, sub_y - 4.0)]), _c(gold, 0.75))
	draw_colored_polygon(PackedVector2Array([Vector2(640.0 + sub_w * 0.5 + 118.0, sub_y - 8.0), Vector2(640.0 + sub_w * 0.5 + 122.0, sub_y - 12.0), Vector2(640.0 + sub_w * 0.5 + 126.0, sub_y - 8.0), Vector2(640.0 + sub_w * 0.5 + 122.0, sub_y - 4.0)]), _c(gold, 0.75))

	_txt_c(_f_med, 640.0, 458.0, "Outlast the dark. Kindle the light.", 21, Color(0.79, 0.87, 0.97, 0.92))

	# Start button
	var sr: Rect2 = _title_buttons()["start"]
	var hovered := _hover_btn == "start"
	var pulse := 0.5 + 0.5 * sin(_time * 2.8)
	if not hovered:
		draw_rect(Rect2(sr.position.x - 4.0 - pulse * 2.0, sr.position.y - 4.0 - pulse * 2.0, sr.size.x + 8.0 + pulse * 4.0, sr.size.y + 8.0 + pulse * 4.0), _c(cyan, 0.05 + 0.05 * (1.0 - pulse)), true)
	_button(sr, "IGNITE", "[ENTER]", cyan, true, hovered)
	_txt_c(_f_mono, 640.0, 582.0, "or click IGNITE  ·  best score %s" % _fmt_num(main.best_score), 13, _c(Color(0.68, 0.8, 0.92), 0.66))

	# Controls strip
	draw_line(Vector2(120.0, 604.0), Vector2(1160.0, 604.0), Color(1.0, 1.0, 1.0, 0.08), 1.0)
	var controls := [
		{"key": "WASD", "label": "MOVE", "cx": 236.0},
		{"key": "MOUSE", "label": "AIM  +  FIRE", "cx": 506.0},
		{"key": "SPACE", "label": "PULSE", "cx": 772.0},
		{"key": "SHIFT", "label": "DASH", "cx": 1040.0},
	]
	for item in controls:
		var cx: float = item.cx
		_keycap(Vector2(cx, 636.0), item.key, cyan, 0.9, 15)
		_txt_c(_f_semi, cx, 678.0, item.label, 15, _c(Color(0.78, 0.86, 0.96), 0.78))
	for sx in [370.0, 640.0, 908.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(sx, 626.0), Vector2(sx + 4.0, 630.0), Vector2(sx, 634.0), Vector2(sx - 4.0, 630.0)]), _c(cyan, 0.33))
	_txt(_f_mono, Vector2(36.0, 704.0), "LUMEN  //  v1.0", 12, Color(0.62, 0.74, 0.9, 0.45))
	_txt_r(_f_mono, 1244.0, 704.0, "powered by Godot 4.8", 12, Color(0.62, 0.74, 0.9, 0.45))
	if main.best_score > 0:
		_txt_r(_f_mono, 1244.0, 44.0, "BEST  %s" % _fmt_num(main.best_score), 15, _c(gold, 0.82))
		draw_circle(Vector2(1244.0 - _tw(_f_mono, "BEST  %s" % _fmt_num(main.best_score), 15) - 14.0, 39.0), 3.2, _c(gold, 0.8))


# ---------------------------------------------------------------------------
# In-game HUD
# ---------------------------------------------------------------------------

func _draw_hud() -> void:
	var cyan: Color = main.C_CYAN
	var gold: Color = main.C_GOLD
	var pink: Color = main.C_PINK
	var hi := Color(0.93, 0.97, 1.0, 1.0)
	var muted := Color(0.62, 0.75, 0.9, 0.68)
	var panel_fill := Color(0.018, 0.032, 0.075, 0.72)
	var panel_border := _c(cyan, 0.22)

	# Soft top shade so the HUD reads over action.
	draw_rect(Rect2(0.0, 0.0, W, 98.0), Color(0.01, 0.02, 0.05, 0.34), true)
	draw_rect(Rect2(0.0, 618.0, W, 102.0), Color(0.01, 0.02, 0.05, 0.34), true)

	# --- Top-left: level + XP
	var lp := Rect2(34.0, 26.0, 316.0, 64.0)
	_panel(lp, panel_fill, panel_border, 10.0, 1.4)
	var badge := Vector2(66.0, 58.0)
	draw_colored_polygon(_ngon(badge, 23.0, 6, PI / 6.0), Color(0.05, 0.10, 0.21, 0.95))
	draw_polyline(_closed(_ngon(badge, 23.0, 6, PI / 6.0)), _c(cyan, 0.72), 2.0, true)
	_txt_c(_f_bold, badge.x, badge.y + 8.0, str(main.level), 24, hi)
	_txt(_f_mono, Vector2(100.0, 46.0), "SPARK LEVEL", 12, _c(cyan, 0.8))
	var xp_frac := float(main.xp) / float(maxi(1, main.xp_needed))
	_bar(Rect2(100.0, 54.0, 228.0, 8.0), xp_frac, cyan)
	_txt(_f_mono, Vector2(100.0, 80.0), "NEXT  LV %d" % (main.level + 1), 11, muted)
	_txt_r(_f_mono, 334.0, 80.0, "%d / %d XP" % [main.xp, main.xp_needed], 11, _c(cyan, 0.8))

	# --- Top-center: wave + timer
	_txt_c(_f_mono, 640.0, 42.0, "WAVE  %02d" % main.wave, 14, _c(gold, 0.9))
	draw_line(Vector2(556.0, 37.0), Vector2(596.0, 37.0), _c(gold, 0.3), 1.2, true)
	draw_line(Vector2(684.0, 37.0), Vector2(724.0, 37.0), _c(gold, 0.3), 1.2, true)
	draw_colored_polygon(PackedVector2Array([Vector2(550.0, 37.0), Vector2(554.0, 33.0), Vector2(558.0, 37.0), Vector2(554.0, 41.0)]), _c(gold, 0.6))
	draw_colored_polygon(PackedVector2Array([Vector2(722.0, 37.0), Vector2(726.0, 33.0), Vector2(730.0, 37.0), Vector2(726.0, 41.0)]), _c(gold, 0.6))
	_txt_c(_f_bold, 641.0, 86.0, _fmt_time(main.play_time), 42, Color(0.0, 0.0, 0.0, 0.45))
	_txt_c(_f_bold, 640.0, 84.0, _fmt_time(main.play_time), 42, hi)

	# --- Top-right: score
	var rp := Rect2(930.0, 26.0, 316.0, 64.0)
	_panel(rp, panel_fill, panel_border, 10.0, 1.4)
	_txt(_f_mono, Vector2(950.0, 49.0), "SCORE", 12, muted)
	_txt_r(_f_bold, 1228.0, 51.0, _fmt_num(main.score), 27, hi)
	_txt(_f_mono, Vector2(950.0, 76.0), "BEST", 11, muted)
	_txt_r(_f_mono, 1228.0, 77.0, _fmt_num(main.best_score), 14, _c(gold, 0.86))

	# --- Boss bar
	var warden = main.get_warden()
	var banner_base := 138.0
	if warden != null:
		banner_base = 166.0
		var bw := 420.0
		var bx := (W - bw) * 0.5
		var bf: float = clampf(float(warden.hp) / float(warden.max_hp), 0.0, 1.0)
		var enraged: bool = warden.enraged
		var bcol: Color = Color(1.0, 0.3, 0.38) if enraged else pink
		var label := "WARDEN OF THE VOID" + ("  ·  ENRAGED" if enraged else "")
		_txt_c(_f_bold, 640.0, 112.0, label, 16, bcol.lightened(0.2))
		draw_rect(Rect2(bx, 118.0, bw, 10.0), Color(0.04, 0.02, 0.06, 0.82), true)
		if bf > 0.0:
			draw_rect(Rect2(bx, 118.0, bw * bf, 10.0), _c(bcol, 0.95), true)
			draw_rect(Rect2(bx, 118.0, bw * bf, 2.0), Color(1.0, 0.85, 0.85, 0.35), true)
		draw_rect(Rect2(bx, 118.0, bw, 10.0), _c(bcol, 0.55), false, 1.2)
		for q in range(1, 4):
			draw_line(Vector2(bx + bw * q / 4.0, 118.0), Vector2(bx + bw * q / 4.0, 128.0), Color(0.02, 0.02, 0.05, 0.65), 1.4)

	# --- Banner text
	if float(main.banner_t) > 0.0 and String(main.banner_text) != "":
		var t: float = float(main.banner_t)
		var dur: float = maxf(0.01, float(main.banner_dur))
		var age: float = dur - t
		var a_in: float = clampf(age / 0.28, 0.0, 1.0)
		var a_out: float = clampf(t / 0.45, 0.0, 1.0)
		var alpha: float = minf(a_in, a_out)
		var slide: float = (1.0 - a_in) * -10.0
		var ty: float = banner_base + slide
		draw_rect(Rect2(340.0, ty - 42.0, 600.0, 78.0), Color(0.01, 0.02, 0.05, 0.42 * alpha), true)
		_txt_c(_f_bold, 641.0, ty + 1.0, main.banner_text, 34, Color(0.0, 0.0, 0.0, 0.55 * alpha))
		_txt_c(_f_bold, 640.0, ty, main.banner_text, 34, _c(Color(0.96, 0.985, 1.0), alpha))
		var hw := _tw(_f_bold, main.banner_text, 34) * 0.5 + 26.0
		draw_line(Vector2(640.0 - hw - 56.0, ty - 11.0), Vector2(640.0 - hw, ty - 11.0), _c(cyan, 0.55 * alpha), 2.0, true)
		draw_line(Vector2(640.0 + hw, ty - 11.0), Vector2(640.0 + hw + 56.0, ty - 11.0), _c(cyan, 0.55 * alpha), 2.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(640.0 - hw - 62.0, ty - 11.0), Vector2(640.0 - hw - 57.0, ty - 16.0), Vector2(640.0 - hw - 52.0, ty - 11.0), Vector2(640.0 - hw - 57.0, ty - 6.0)]), _c(gold, 0.8 * alpha))
		draw_colored_polygon(PackedVector2Array([Vector2(640.0 + hw + 52.0, ty - 11.0), Vector2(640.0 + hw + 57.0, ty - 16.0), Vector2(640.0 + hw + 62.0, ty - 11.0), Vector2(640.0 + hw + 57.0, ty - 6.0)]), _c(gold, 0.8 * alpha))
		if String(main.banner_sub) != "":
			_txt_c(_f_med, 640.0, ty + 25.0, main.banner_sub, 19, _c(Color(0.78, 0.9, 0.99), alpha * 0.88))

	# Toast (recent upgrade)
	if float(main.toast_t) > 0.0 and String(main.toast_text) != "" and float(main.banner_t) <= 0.0:
		var ta: float = clampf(float(main.toast_t) / 0.45, 0.0, 1.0)
		var tt: String = "UPGRADED  //  " + String(main.toast_text)
		var tw := _tw(_f_mono, tt, 14) + 44.0
		var tr := Rect2(640.0 - tw * 0.5, 594.0, tw, 28.0)
		_panel(tr, Color(0.02, 0.04, 0.085, 0.8 * ta), _c(gold, 0.45 * ta), 7.0, 1.3)
		_txt_c(_f_mono, 640.0, 613.0, tt, 14, _c(gold, 0.95 * ta))

	# --- Bottom-left: vitality
	var hp_rects := Rect2(34.0, 632.0, 330.0, 60.0)
	_panel(hp_rects, panel_fill, panel_border, 10.0, 1.4)
	var hp_frac: float = clampf(main.player_hp / maxf(1.0, main.player_max_hp), 0.0, 1.0)
	var hp_col: Color = Color(0.45, 0.98, 0.82) if hp_frac > 0.5 else (gold if hp_frac > 0.25 else main.C_CORAL)
	if hp_frac <= 0.25:
		hp_col = hp_col.lerp(Color(1.0, 0.25, 0.28), 0.45 + 0.35 * sin(_time * 7.0))
	# Heart glyph
	var hc := Vector2(63.0, 662.0)
	draw_circle(hc + Vector2(-5.2, -3.5), 6.4, _c(pink, 0.96))
	draw_circle(hc + Vector2(5.2, -3.5), 6.4, _c(pink, 0.96))
	draw_colored_polygon(PackedVector2Array([hc + Vector2(-11.0, 0.0), hc + Vector2(11.0, 0.0), hc + Vector2(0.0, 12.5)]), _c(pink, 0.96))
	draw_line(hc + Vector2(0.0, -7.5), hc + Vector2(0.0, 3.0), Color(1.0, 0.94, 0.96, 0.85), 2.4, true)
	draw_line(hc + Vector2(-5.2, -2.2), hc + Vector2(5.2, -2.2), Color(1.0, 0.94, 0.96, 0.85), 2.4, true)
	_txt(_f_mono, Vector2(90.0, 653.0), "VITALITY", 12, muted)
	_txt_r(_f_bold, 344.0, 655.0, "%d / %d" % [int(ceil(main.player_hp)), int(main.player_max_hp)], 19, hp_col.lightened(0.15))
	var hbar := Rect2(90.0, 663.0, 254.0, 13.0)
	_bar(hbar, hp_frac, hp_col, Color(1.0, 1.0, 1.0, 0.08))
	for q in range(1, 5):
		draw_line(Vector2(hbar.position.x + hbar.size.x * q / 5.0, hbar.position.y + 1.0), Vector2(hbar.position.x + hbar.size.x * q / 5.0, hbar.end.y - 1.0), Color(0.01, 0.02, 0.05, 0.45), 1.4)

	# --- Bottom-right: abilities
	var ap := Rect2(900.0, 632.0, 346.0, 60.0)
	_panel(ap, panel_fill, panel_border, 10.0, 1.4)
	_draw_ability(Vector2(914.0, 640.0), 150.0, "PULSE", "SPACE", "NOVA BURST", main.player_pulse_cd, main.player_pulse_cd_max, cyan)
	_draw_ability(Vector2(1084.0, 640.0), 150.0, "DASH", "SHIFT", "PHASE STEP", main.player_dash_cd, main.player_dash_cd_max, Color(0.68, 0.68, 1.0))
	draw_line(Vector2(1074.0, 644.0), Vector2(1074.0, 680.0), Color(1.0, 1.0, 1.0, 0.09), 1.2)


func _draw_ability(origin: Vector2, width: float, title: String, key_text: String, caption: String, cd: float, cd_max: float, color: Color) -> void:
	var ready: bool = cd <= 0.0
	var frac: float = 1.0 - clampf(cd / maxf(0.01, cd_max), 0.0, 1.0)
	if not ready or frac < 1.0:
		_bar(Rect2(origin.x, origin.y + 17.0, width, 9.0), frac, _c(color, 0.88), Color(1.0, 1.0, 1.0, 0.08))
	else:
		_bar(Rect2(origin.x, origin.y + 17.0, width, 9.0), 1.0, _c(color, 0.88), Color(1.0, 1.0, 1.0, 0.08))
	if ready:
		var pulse := 0.5 + 0.5 * sin(_time * 4.2)
		_txt(_f_bold, Vector2(origin.x, origin.y + 12.0), title, 18, Color(0.95, 0.98, 1.0, 1.0))
		_txt_r(_f_mono, origin.x + width, origin.y + 11.0, key_text, 11, _c(color, 0.85))
		draw_circle(Vector2(origin.x + width - _tw(_f_mono, key_text, 11) - 9.0, origin.y + 7.0), 2.1, _c(color, 0.55 + 0.45 * pulse))
	else:
		_txt(_f_bold, Vector2(origin.x, origin.y + 12.0), title, 18, Color(0.66, 0.74, 0.86, 0.82))
		_txt_r(_f_mono, origin.x + width, origin.y + 11.0, "%.1fs" % cd, 12, _c(color, 0.88))
	_txt(_f_mono, Vector2(origin.x, origin.y + 42.0), caption, 10, Color(0.6, 0.73, 0.88, 0.55))


# ---------------------------------------------------------------------------
# Level-up card picker
# ---------------------------------------------------------------------------

func _draw_levelup() -> void:
	var cyan: Color = main.C_CYAN
	var gold: Color = main.C_GOLD
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.01, 0.018, 0.045, 0.84), true)

	# Soft light shafts behind the heading
	draw_colored_polygon(PackedVector2Array([Vector2(430.0, 0.0), Vector2(850.0, 0.0), Vector2(980.0, 196.0), Vector2(300.0, 196.0)]), _c(cyan, 0.028))
	for i in 12:
		var lx := 160.0 + float(i) * 87.0
		var alpha := 0.05 + 0.04 * (0.5 + 0.5 * sin(_time * 1.1 + float(i) * 0.9))
		draw_line(Vector2(lx, 70.0), Vector2(lx + (lx - 640.0) * 0.12, 178.0), _c(gold if i % 3 == 0 else cyan, alpha), 1.4, true)

	# Heading
	var kicker := "SPARK  LEVEL  %d" % main.level
	_txt_c(_f_mono, 640.0, 92.0, kicker, 15, _c(gold, 0.92))
	var kw := _tw(_f_mono, kicker, 15) * 0.5 + 20.0
	draw_line(Vector2(640.0 - kw - 78.0, 87.0), Vector2(640.0 - kw, 87.0), _c(gold, 0.4), 1.4, true)
	draw_line(Vector2(640.0 + kw, 87.0), Vector2(640.0 + kw + 78.0, 87.0), _c(gold, 0.4), 1.4, true)
	for sgn in [-1.0, 1.0]:
		var dx: float = 640.0 + sgn * (kw + 90.0)
		draw_colored_polygon(PackedVector2Array([Vector2(dx, 82.0), Vector2(dx + 5.0, 87.0), Vector2(dx, 92.0), Vector2(dx - 5.0, 87.0)]), _c(gold, 0.8))
	_txt_c(_f_bold, 642.0, 155.0, "LEVEL UP", 64, _c(cyan, 0.22))
	_txt_c(_f_bold, 640.0, 152.0, "LEVEL UP", 64, Color(0.96, 0.985, 1.0, 1.0))
	_txt_c(_f_med, 640.0, 184.0, "Choose a gift to kindle.", 21, Color(0.8, 0.88, 0.98, 0.9))

	# Cards
	var n: int = main.upgrade_choices.size()
	for i in n:
		var rect := _card_base_rect(i, n)
		var u: Dictionary = main.upgrade_choices[i]
		_draw_upgrade_card(i, u, rect, _hover_card == i)

	# Footer hint
	_txt_c(_f_mono, 640.0, 580.0, "PRESS  1  ·  2  ·  3   OR CLICK A CARD", 14, Color(0.68, 0.82, 0.94, 0.7))
	var hint_y := 582.0
	draw_line(Vector2(420.0, hint_y - 5.0), Vector2(504.0, hint_y - 5.0), Color(1.0, 1.0, 1.0, 0.12), 1.2, true)
	draw_line(Vector2(776.0, hint_y - 5.0), Vector2(860.0, hint_y - 5.0), Color(1.0, 1.0, 1.0, 0.12), 1.2, true)


func _draw_upgrade_card(i: int, u: Dictionary, base: Rect2, hovered: bool) -> void:
	var accent: Color = u.accent
	var lift := -8.0 if hovered else 0.0
	var bob := 0.0 if hovered else sin(_time * 1.4 + float(i) * 0.9) * 1.5
	var r := Rect2(base.position.x, base.position.y + lift + bob, base.size.x, base.size.y)
	var cx := r.position.x + r.size.x * 0.5
	var fill := Color(0.042, 0.062, 0.13, 0.97) if not hovered else Color(0.058, 0.085, 0.17, 0.985)
	if hovered:
		draw_rect(Rect2(r.position.x - 6.0, r.position.y - 6.0, r.size.x + 12.0, r.size.y + 12.0), _c(accent, 0.07), true)
		draw_rect(Rect2(r.position.x - 3.0, r.position.y - 3.0, r.size.x + 6.0, r.size.y + 6.0), _c(accent, 0.12), true)
	_panel(r, fill, _c(accent, 0.95 if hovered else 0.4), 16.0, 2.2 if hovered else 1.6)
	# Top accent trim
	draw_line(Vector2(r.position.x + 26.0, r.position.y + 1.5), Vector2(r.end.x - 26.0, r.position.y + 1.5), _c(accent, 0.95 if hovered else 0.55), 3.0, true)
	if hovered:
		draw_line(Vector2(r.position.x + 26.0, r.end.y - 1.5), Vector2(r.end.x - 26.0, r.end.y - 1.5), _c(accent, 0.95), 3.0, true)

	# Hotkey badge + category tag
	var kr := Rect2(r.position.x + 22.0, r.position.y + 20.0, 38.0, 28.0)
	_panel(kr, _c(accent, 0.16), _c(accent, 0.7), 6.0, 1.4)
	_txt_c(_f_bold, kr.position.x + 19.0, kr.position.y + 21.5, str(i + 1), 19, accent.lightened(0.18))
	_txt_r(_f_mono, r.end.x - 22.0, r.position.y + 40.0, String(u.tag), 12, Color(0.64, 0.77, 0.92, 0.64))

	# Icon medallion
	var ic := Vector2(cx, r.position.y + 96.0)
	draw_circle(ic, 58.0, _c(accent, 0.045))
	draw_circle(ic, 41.0, _c(accent, 0.075))
	draw_circle(ic, 34.0, Color(0.024, 0.043, 0.092, 0.95))
	draw_arc(ic, 34.0, 0.0, TAU, 36, _c(accent, 0.64), 2.2, true)
	var ring_rot := _time * 0.8
	draw_arc(ic, 41.0, -ring_rot, -ring_rot + 1.25, 18, _c(accent, 0.45), 1.8, true)
	draw_arc(ic, 41.0, -ring_rot + PI, -ring_rot + PI + 1.25, 18, _c(accent, 0.45), 1.8, true)
	_draw_icon(String(u.icon), ic, 21.0, accent)

	# Title
	_txt_c(_f_bold, cx + 1.0, r.position.y + 166.0, String(u.title), 31, Color(0.0, 0.0, 0.0, 0.4))
	_txt_c(_f_bold, cx, r.position.y + 165.0, String(u.title), 31, Color(0.97, 0.985, 1.0, 1.0))

	# Level pips
	var cur: int = int(main.upgrade_levels.get(u.id, 0))
	var maxl: int = int(u.max_level)
	var pip_gap := 16.0
	var px0 := cx - float(maxl - 1) * pip_gap * 0.5
	for p in maxl:
		var pp := Vector2(px0 + float(p) * pip_gap, r.position.y + 186.0)
		var s := 4.6
		var pts := PackedVector2Array([pp + Vector2(0.0, -s), pp + Vector2(s, 0.0), pp + Vector2(0.0, s), pp + Vector2(-s, 0.0)])
		if p < cur:
			draw_colored_polygon(pts, accent)
		elif p == cur:
			draw_colored_polygon(pts, _c(accent.lightened(0.42), 0.7 + 0.3 * sin(_time * 4.0)))
		else:
			draw_colored_polygon(pts, Color(1.0, 1.0, 1.0, 0.14))
	_txt_c(_f_mono, cx, r.position.y + 209.0, "LV %d  >>  LV %d" % [cur, cur + 1], 13, _c(accent, 0.95))

	# Description
	var lines := _wrap(String(u.desc), _f_med, 22, r.size.x - 56.0)
	var ly := r.position.y + 244.0
	for line in lines:
		_txt_c(_f_med, cx, ly, String(line), 22, Color(0.85, 0.9, 0.98, 0.95))
		ly += 26.0


func _draw_icon(kind: String, c: Vector2, s: float, col: Color) -> void:
	var w := 3.0
	match kind:
		"rapid":
			for i in 3:
				var ox := c.x - s * 0.62 + float(i) * s * 0.48
				draw_polyline(PackedVector2Array([
					Vector2(ox - s * 0.28, c.y - s * 0.58), Vector2(ox + s * 0.2, c.y), Vector2(ox - s * 0.28, c.y + s * 0.58),
				]), col if i == 1 else _c(col, 0.62), w, true)
		"power":
			draw_colored_polygon(_star(c, s * 1.06, s * 0.47, 8, _time * 0.35), col)
			draw_circle(c, s * 0.28, Color(0.025, 0.045, 0.095, 0.95))
		"twin":
			draw_line(c + Vector2(-s * 0.18, s * 0.62), c + Vector2(-s * 0.62, -s * 0.45), col, w, true)
			draw_line(c + Vector2(s * 0.18, s * 0.62), c + Vector2(s * 0.62, -s * 0.45), col, w, true)
			draw_colored_polygon(_star(c + Vector2(-s * 0.68, -s * 0.5), s * 0.28, s * 0.1, 4, 0.0), col.lightened(0.25))
			draw_colored_polygon(_star(c + Vector2(s * 0.68, -s * 0.5), s * 0.28, s * 0.1, 4, 0.0), col.lightened(0.25))
			draw_circle(c + Vector2(0.0, s * 0.62), s * 0.14, col.lightened(0.3))
		"pierce":
			draw_arc(c + Vector2(-s * 0.12, 0.0), s * 0.5, 0.0, TAU, 24, col, w, true)
			draw_line(c + Vector2(-s * 1.0, 0.0), c + Vector2(s * 0.8, 0.0), col.lightened(0.2), w, true)
			draw_polyline(PackedVector2Array([
				c + Vector2(s * 0.45, -s * 0.4), c + Vector2(s * 0.92, 0.0), c + Vector2(s * 0.45, s * 0.4),
			]), col.lightened(0.3), w, true)
		"halo":
			var pts := PackedVector2Array()
			for i in 28:
				var a := TAU * float(i) / 28.0
				pts.append(c + Vector2(cos(a) * s * 0.95, sin(a) * s * 0.5))
			draw_polyline(_closed(pts), _c(col, 0.6), 2.2, true)
			draw_colored_polygon(_star(c, s * 0.62, s * 0.22, 4, _time * 0.8), col)
			draw_circle(c, s * 0.16, Color(1.0, 1.0, 0.94, 0.95))
			var oa := _time * 1.4
			var op := c + Vector2(cos(oa) * s * 0.95, sin(oa) * s * 0.5)
			draw_circle(op, s * 0.22 + 4.0, _c(col, 0.18))
			draw_colored_polygon(_star(op, s * 0.3, s * 0.11, 4, oa), col.lightened(0.3))
		"speed":
			draw_polyline(PackedVector2Array([
				c + Vector2(-s * 0.2, -s * 0.62), c + Vector2(s * 0.62, 0.0), c + Vector2(-s * 0.2, s * 0.62),
			]), col, w + 0.4, true)
			draw_polyline(PackedVector2Array([
				c + Vector2(-s * 0.78, -s * 0.62), c + Vector2(s * 0.04, 0.0), c + Vector2(-s * 0.78, s * 0.62),
			]), _c(col, 0.5), w, true)
			draw_line(c + Vector2(-s * 0.95, s * 0.62), c + Vector2(-s * 0.35, s * 0.62), _c(col, 0.4), 2.0, true)
		"dash":
			for i in 3:
				var off := (float(i) - 1.0) * s * 0.52
				draw_line(c + Vector2(-s * 0.95 + off, s * 0.62), c + Vector2(-s * 0.2 + off, -s * 0.62), col if i == 1 else _c(col, 0.52), w, true)
		"pulse":
			draw_circle(c, s * 0.2, col.lightened(0.3))
			draw_arc(c, s * 0.56, 0.0, TAU, 24, _c(col, 0.9), w, true)
			draw_arc(c, s * 0.94, 0.0, TAU, 32, _c(col, 0.45), 2.4, true)
			for i in 4:
				var a := TAU * float(i) / 4.0 + PI * 0.25
				draw_line(c + Vector2(cos(a), sin(a)) * s * 0.72, c + Vector2(cos(a), sin(a)) * s * 0.9, _c(col.lightened(0.2), 0.8), 2.2, true)
		"magnet":
			var mc := c + Vector2(-s * 0.08, -s * 0.05)
			draw_arc(mc, s * 0.78, PI * 0.08, PI * 1.08, 24, col, w + 0.4, true)
			draw_arc(mc, s * 0.42, PI * 0.08, PI * 1.08, 18, _c(col, 0.55), w, true)
			var ta := PI * 1.08
			draw_line(mc + Vector2(cos(ta), sin(ta)) * s * 0.78, mc + Vector2(cos(ta), sin(ta)) * s * 0.1, _c(col, 0.0), 1.0)
			draw_colored_polygon(_star(c + Vector2(s * 0.55, s * 0.55), s * 0.34, s * 0.12, 4, _time * 0.6), col.lightened(0.3))
		"vitality":
			draw_line(c + Vector2(-s * 0.72, 0.0), c + Vector2(s * 0.72, 0.0), col, 6.0, true)
			draw_line(c + Vector2(0.0, -s * 0.72), c + Vector2(0.0, s * 0.72), col, 6.0, true)
			draw_line(c + Vector2(-s * 0.3, 0.0), c + Vector2(s * 0.3, 0.0), Color(1.0, 0.95, 0.96, 0.95), 2.6, true)
			draw_line(c + Vector2(0.0, -s * 0.3), c + Vector2(0.0, s * 0.3), Color(1.0, 0.95, 0.96, 0.95), 2.6, true)
		"armor":
			var sh := PackedVector2Array([
				c + Vector2(-s * 0.62, -s * 0.72), c + Vector2(s * 0.62, -s * 0.72), c + Vector2(s * 0.72, -s * 0.05),
				c + Vector2(0.0, s * 0.8), c + Vector2(-s * 0.72, -s * 0.05),
			])
			draw_colored_polygon(sh, _c(col, 0.18))
			draw_polyline(_closed(sh), col, w, true)
			draw_polyline(PackedVector2Array([
				c + Vector2(-s * 0.28, 0.0), c + Vector2(-s * 0.04, s * 0.26), c + Vector2(s * 0.34, -s * 0.2),
			]), col.lightened(0.3), w, true)


# ---------------------------------------------------------------------------
# Pause overlay
# ---------------------------------------------------------------------------

func _draw_pause() -> void:
	var cyan: Color = main.C_CYAN
	var hi := Color(0.94, 0.98, 1.0, 1.0)
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.01, 0.018, 0.042, 0.76), true)
	var panel := Rect2(400.0, 150.0, 480.0, 420.0)
	_panel(panel, Color(0.032, 0.046, 0.10, 0.97), _c(cyan, 0.4), 18.0, 1.8)
	draw_line(Vector2(440.0, 151.5), Vector2(840.0, 151.5), _c(cyan, 0.7), 2.6, true)
	_txt_c(_f_mono, 640.0, 197.0, "S Y S T E M   H A L T E D", 13, _c(cyan, 0.82))
	_txt_c(_f_bold, 642.0, 266.0, "PAUSED", 58, Color(0.0, 0.0, 0.0, 0.45))
	_txt_c(_f_bold, 640.0, 263.0, "PAUSED", 58, hi)
	draw_line(Vector2(456.0, 282.0), Vector2(824.0, 282.0), Color(1.0, 1.0, 1.0, 0.1), 1.2)
	_txt_c(_f_mono, 640.0, 307.0, "TIME  %s    ·    SCORE  %s    ·    LEVEL  %d" % [_fmt_time(main.play_time), _fmt_num(main.score), main.level], 13, Color(0.74, 0.85, 0.96, 0.76))

	var buttons := _pause_buttons()
	_button(buttons["resume"], "RESUME", "[P / ESC]", cyan, true, _hover_btn == "resume")
	_button(buttons["restart"], "RESTART", "[R]", main.C_GOLD, false, _hover_btn == "restart")
	_button(buttons["title"], "QUIT TO TITLE", "[Q]", Color(0.68, 0.76, 0.95), false, _hover_btn == "title")

	draw_line(Vector2(470.0, 512.0), Vector2(810.0, 512.0), Color(1.0, 1.0, 1.0, 0.08), 1.0)
	_txt_c(_f_med, 640.0, 540.0, "Tip: Dash grants brief invulnerability — slip through rings.", 17, Color(0.72, 0.82, 0.94, 0.72))


# ---------------------------------------------------------------------------
# Game over overlay
# ---------------------------------------------------------------------------

func _draw_gameover() -> void:
	var cyan: Color = main.C_CYAN
	var gold: Color = main.C_GOLD
	var coral: Color = main.C_CORAL
	var accent: Color = gold if main.new_best else cyan
	var hi := Color(0.94, 0.98, 1.0, 1.0)
	var muted := Color(0.62, 0.75, 0.9, 0.66)
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.01, 0.016, 0.04, 0.82), true)
	# Faint rays behind the panel
	draw_circle(Vector2(640.0, 180.0), 300.0, _c(coral, 0.025))
	draw_circle(Vector2(640.0, 180.0), 180.0, _c(accent, 0.03))

	var panel := Rect2(370.0, 96.0, 540.0, 528.0)
	_panel(panel, Color(0.032, 0.042, 0.09, 0.97), _c(coral if not main.new_best else gold, 0.4), 20.0, 1.8)
	draw_line(Vector2(412.0, 97.5), Vector2(868.0, 97.5), _c(coral if not main.new_best else gold, 0.7), 2.6, true)

	_txt_c(_f_mono, 640.0, 143.0, "S I G N A L   L O S T", 14, _c(coral, 0.9))
	_txt_c(_f_bold, 642.0, 212.0, "THE LIGHT FADES", 56, Color(0.0, 0.0, 0.0, 0.45))
	_txt_c(_f_bold, 640.0, 209.0, "THE LIGHT FADES", 56, hi)
	if main.new_best:
		_txt_c(_f_semi, 640.0, 244.0, "A new record burns in the dark.", 21, _c(gold, 0.96))
	else:
		_txt_c(_f_med, 640.0, 244.0, "Every spark leaves a mark.", 21, Color(0.8, 0.88, 0.97, 0.82))
	draw_line(Vector2(420.0, 264.0), Vector2(860.0, 264.0), Color(1.0, 1.0, 1.0, 0.1), 1.2)

	# Stats 2x2
	var lc := 506.0
	var rc := 774.0
	_txt_c(_f_mono, lc, 294.0, "TIME SURVIVED", 12, muted)
	_txt_c(_f_bold, lc, 338.0, _fmt_time(main.play_time), 38, hi)
	_txt_c(_f_mono, rc, 294.0, "FINAL SCORE", 12, muted)
	_txt_c(_f_bold, rc, 338.0, _fmt_num(main.score), 38, gold if main.new_best else hi)
	if main.new_best:
		_txt_c(_f_mono, rc, 358.0, "NEW BEST", 11, _c(gold, 0.92))
	_txt_c(_f_mono, lc, 384.0, "ENEMIES PURIFIED", 12, muted)
	_txt_c(_f_bold, lc, 424.0, str(main.kills), 34, hi)
	_txt_c(_f_mono, rc, 384.0, "SPARK LEVEL", 12, muted)
	_txt_c(_f_bold, rc, 424.0, str(main.level), 34, hi)

	# Divider columns
	draw_line(Vector2(640.0, 300.0), Vector2(640.0, 432.0), Color(1.0, 1.0, 1.0, 0.07), 1.0)
	draw_line(Vector2(430.0, 368.0), Vector2(850.0, 368.0), Color(1.0, 1.0, 1.0, 0.07), 1.0)

	var buttons := _gameover_buttons()
	_button(buttons["restart"], "REIGNITE", "[ENTER]", accent, true, _hover_btn == "restart")
	_button(buttons["title"], "TITLE", "[ESC]", Color(0.68, 0.78, 0.96), false, _hover_btn == "title")

	_txt_c(_f_mono, 640.0, 604.0, "BEST  %s   ·   LONGEST  %s   ·   TOP LEVEL  %d" % [_fmt_num(main.best_score), _fmt_time(main.best_time), main.best_level], 12, Color(0.64, 0.76, 0.9, 0.56))

