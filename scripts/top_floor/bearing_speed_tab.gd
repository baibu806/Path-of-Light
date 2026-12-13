extends Control

const CFG := preload("res://scripts/top_floor/top_floor_config.gd")
const UI := preload("res://scripts/ui_typography.gd")

const CENTER := Vector2(340, 350)
const RADIUS := 268.0
const TRACK := Rect2(700, 330, 500, 26)

var host: Control
var dragging_dial := false
var dragging_weight := false
var save_btn: Button
var t := 0.0


func bind(h: Control) -> void:
	host = h
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(true)
	save_btn = Button.new()
	save_btn.text = "保存图纸参数"
	save_btn.position = Vector2(700, 470)
	save_btn.custom_minimum_size = Vector2(260, 60)
	UI.button(save_btn, 22)
	save_btn.pressed.connect(_on_save)
	add_child(save_btn)


func on_show() -> void:
	save_btn.disabled = not host.inspection_passed()
	queue_redraw()


# 方位角(0=北,顺时针) -> Godot 绘制角
func _a2g(a: float) -> float:
	return deg_to_rad(a) - PI / 2.0


func _gui_input(event: InputEvent) -> void:
	if not host.inspection_passed():
		if event is InputEventMouseButton and event.pressed:
			host.show_message("请先完成全塔巡检，再调节方位与配重。", "warn")
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin(event.position)
		else:
			dragging_dial = false
			dragging_weight = false
	elif event is InputEventMouseMotion and (dragging_dial or dragging_weight):
		if dragging_dial:
			_set_angle_from(event.position)
		else:
			_set_weight_from(event.position)
		queue_redraw()


func _begin(pos: Vector2) -> void:
	# 圆盘内（含把手）开始旋转
	if pos.distance_to(CENTER) <= RADIUS + 18:
		dragging_dial = true
		_set_angle_from(pos)
		host.play_sfx("ui/ui_hover.wav", -12.0)
	# 配重轨道
	var knob := _weight_knob_rect()
	if TRACK.grow(14).has_point(pos) or knob.has_point(pos):
		dragging_weight = true
		_set_weight_from(pos)
		host.play_sfx("ui/ui_hover.wav", -12.0)


func _set_angle_from(pos: Vector2) -> void:
	var g := atan2(pos.y - CENTER.y, pos.x - CENTER.x)
	var bearing := CFG.angle_wrap(rad_to_deg(g) + 90.0)
	host.state.bearing.angle = bearing
	host.state.bearing.dirty = true
	host.state.bearing.saved = false


func _set_weight_from(pos: Vector2) -> void:
	var frac := clampf((pos.x - TRACK.position.x) / TRACK.size.x, 0.0, 1.0)
	host.state.bearing.weight = frac * 100.0
	host.state.bearing.dirty = true
	host.state.bearing.saved = false


func _weight_knob_rect() -> Rect2:
	var frac := float(host.state.bearing.weight) / 100.0
	var kx := TRACK.position.x + TRACK.size.x * frac
	return Rect2(kx - 14, TRACK.position.y - 8, 28, 42)


func _on_save() -> void:
	if not host.inspection_passed():
		return
	host._save_bearing()
	host.show_message("图纸参数已保存，请前往舷窗核验海面实际光束落点与扫海转速。", "ok")
	host.play_sfx("ui/ui_confirm.wav", -9.0)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	queue_redraw()


# ---------- 绘制 ----------
func _draw() -> void:
	draw_string(UI.body_font(19), Vector2(30, 26), "拖动海图外环把手旋转方位，拖动配重滑块在转速与抖动之间寻找平衡。", HORIZONTAL_ALIGNMENT_LEFT, 1200, 19, CFG.MUTED)

	# 黑礁扇形
	_draw_sector(CFG.ROCK_START, CFG.ROCK_END, Color("1d2430"))
	# 安全航道扇形
	_draw_sector(CFG.SAFE_CENTER - CFG.SAFE_HALF, CFG.SAFE_CENTER + CFG.SAFE_HALF, Color("2f7d5c"))
	# 完美中心
	_draw_sector(CFG.SAFE_CENTER - CFG.PERFECT_HALF, CFG.SAFE_CENTER + CFG.PERFECT_HALF, Color("46a87c"))

	# 刻度盘外圈
	draw_arc(CENTER, RADIUS, 0, TAU, 64, CFG.EDGE, 3)
	draw_arc(CENTER, RADIUS - 22, 0, TAU, 64, CFG.BLUE, 1)
	# 刻度与方位
	for a in range(0, 360, 15):
		var g := _a2g(a)
		var major := a % 45 == 0
		var r1 := RADIUS - (16 if major else 9)
		var p1 := CENTER + Vector2(cos(g), sin(g)) * r1
		var p2 := CENTER + Vector2(cos(g), sin(g)) * (RADIUS - 2)
		draw_line(p1, p2, CFG.MUTED if major else CFG.BLUE, 2 if major else 1)
	for a in [0, 45, 90, 135, 180, 225, 270, 315]:
		var g2 := _a2g(a)
		var lp := CENTER + Vector2(cos(g2), sin(g2)) * (RADIUS - 48)
		draw_string(UI.heading_font(18), lp - Vector2(22, 10), _compass_label(a), HORIZONTAL_ALIGNMENT_CENTER, 44, 18, CFG.TEXT)

	# 港口（安全航道外缘）
	var port_g := _a2g(CFG.SAFE_CENTER)
	var port_pos := CENTER + Vector2(cos(port_g), sin(port_g)) * (RADIUS - 70)
	draw_rect(Rect2(port_pos - Vector2(10, 10), Vector2(20, 20)), CFG.GOLD, true)
	draw_string(UI.body_font(15), port_pos + Vector2(12, -4), "港口", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, CFG.GOLD)

	# 迷航船只（黑礁附近）
	var ship_g := _a2g((CFG.ROCK_START + CFG.ROCK_END) * 0.5)
	var ship_pos := CENTER + Vector2(cos(ship_g), sin(ship_g)) * (RADIUS - 90) + Vector2(0, sin(t * 2.0) * 2)
	draw_circle(ship_pos, 7, CFG.RED)
	draw_string(UI.body_font(15), ship_pos + Vector2(10, 6), "迷航船", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, CFG.RED)

	# 当前指针
	var cur := float(host.state.bearing.angle)
	var pg := _a2g(cur)
	draw_line(CENTER, CENTER + Vector2(cos(pg), sin(pg)) * (RADIUS - 30), CFG.GOLD, 4)
	draw_circle(CENTER, 8, CFG.GOLD)
	# 外环把手
	var handle := CENTER + Vector2(cos(pg), sin(pg)) * RADIUS
	draw_circle(handle, 14, CFG.GOLD)
	draw_arc(handle, 18, 0, TAU, 24, Color(1, 0.85, 0.5, 0.5), 2)
	draw_string(UI.body_font(16), CENTER + Vector2(40, 30), "方位 " + "%.1f" % cur + "°", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CFG.TEXT)

	# 方位状态提示
	if cur >= CFG.ROCK_START and cur <= CFG.ROCK_END:
		draw_string(UI.body_font(17), Vector2(30, 620), "⚠ 图纸方位指向礁石，实地照射会存在风险，请前往舷窗核验。", HORIZONTAL_ALIGNMENT_LEFT, 700, 17, CFG.YELLOW)
	elif CFG.angle_diff(cur, CFG.SAFE_CENTER) <= CFG.SAFE_HALF:
		draw_string(UI.body_font(17), Vector2(30, 620), "方位指向安全航道。", HORIZONTAL_ALIGNMENT_LEFT, 700, 17, CFG.GREEN)

	# ---- 配重滑块 ----
	draw_string(UI.heading_font(20), Vector2(700, 250), "配重旋钮（影响转速与抖动）", HORIZONTAL_ALIGNMENT_LEFT, 400, 20, CFG.TEXT)
	# 区间底色
	_draw_weight_zone(0, CFG.SLOW_BELOW, CFG.YELLOW)
	_draw_weight_zone(CFG.SLOW_BELOW, CFG.GREEN_START, Color("8a7d3f"))
	_draw_weight_zone(CFG.GREEN_START, CFG.GREEN_END, CFG.GREEN)
	_draw_weight_zone(CFG.GREEN_END, CFG.FAST_ABOVE, Color("8a7d3f"))
	_draw_weight_zone(CFG.FAST_ABOVE, 100, CFG.RED)
	draw_rect(TRACK, Color("0a141f"), true)
	# 重新叠区间（半透明）
	_draw_weight_zone(CFG.GREEN_START, CFG.GREEN_END, Color(CFG.GREEN.r, CFG.GREEN.g, CFG.GREEN.b, 0.85))
	var knob := _weight_knob_rect()
	draw_rect(knob, CFG.GOLD, true)
	draw_rect(knob, CFG.EDGE, false, 2)

	var w := float(host.state.bearing.weight)
	var period := CFG.sweep_period(w)
	var shake := CFG.shake_level(w, host.has_yellow())
	draw_string(UI.body_font(18), Vector2(700, 392), "配重 " + "%.1f" % w + "  扫海周期 " + "%.1f" % period + " 秒", HORIZONTAL_ALIGNMENT_LEFT, 500, 18, CFG.TEXT)

	# 抖动仪表盘
	draw_string(UI.body_font(17), Vector2(700, 430), "抖动等级", HORIZONTAL_ALIGNMENT_LEFT, 120, 17, CFG.MUTED)
	var gauge := Rect2(810, 414, 200, 18)
	draw_rect(gauge, Color("0a141f"), true)
	draw_rect(Rect2(gauge.position, Vector2(gauge.size.x * shake, gauge.size.y)), _shake_color(shake), true)
	# 抖动光束示意
	var base_x := 1050.0
	var jitter_px := shake * 12.0
	draw_line(Vector2(base_x + sin(t * 18) * jitter_px, 414), Vector2(base_x + 30 + sin(t * 18) * jitter_px, 432), CFG.GOLD, 3)

	# 配重状态文字
	if w > CFG.FAST_ABOVE:
		draw_string(UI.body_font(17), Vector2(700, 560), "转速过快，扫海周期太短，抖动剧烈。", HORIZONTAL_ALIGNMENT_LEFT, 500, 17, CFG.RED)
	elif w < CFG.SLOW_BELOW:
		draw_string(UI.body_font(17), Vector2(700, 560), "转速过慢，扫海周期太长。", HORIZONTAL_ALIGNMENT_LEFT, 500, 17, CFG.YELLOW)
	elif w >= CFG.GREEN_START and w <= CFG.GREEN_END:
		draw_string(UI.body_font(17), Vector2(700, 560), "转速与抖动处于平衡区间。", HORIZONTAL_ALIGNMENT_LEFT, 500, 17, CFG.GREEN)

	# 保存状态
	if host.state.bearing.saved:
		draw_string(UI.body_font(16), Vector2(980, 490), "✓ 已保存", HORIZONTAL_ALIGNMENT_LEFT, 200, 16, CFG.GREEN)


func _draw_weight_zone(from: float, to: float, col: Color) -> void:
	var x1 := TRACK.position.x + TRACK.size.x * (from / 100.0)
	var x2 := TRACK.position.x + TRACK.size.x * (to / 100.0)
	draw_rect(Rect2(x1, TRACK.position.y, x2 - x1, TRACK.size.y), col, true)


func _shake_color(s: float) -> Color:
	if s > 0.65:
		return CFG.RED
	if s > 0.4:
		return CFG.YELLOW
	return CFG.GREEN


func _compass_label(a: int) -> String:
	match a:
		0:
			return "北"
		45:
			return "东北"
		90:
			return "东"
		135:
			return "东南"
		180:
			return "南"
		225:
			return "西南"
		270:
			return "西"
		315:
			return "西北"
	return str(a)


func _draw_sector(from: float, to: float, col: Color) -> void:
	var pts := PackedVector2Array([CENTER])
	var steps := 24
	for i in range(steps + 1):
		var a: float = lerp(from, to, float(i) / steps)
		var g := _a2g(a)
		pts.append(CENTER + Vector2(cos(g), sin(g)) * (RADIUS - 26))
	draw_colored_polygon(pts, col)
