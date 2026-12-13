extends Control

const CFG := preload("res://scripts/top_floor/top_floor_config.gd")
const UI := preload("res://scripts/ui_typography.gd")

const CENTER := Vector2(640, 250)
const RADIUS := 230.0
const SWEEP_AMPLITUDE := 22.0
const SEA_BG := Rect2(20, 10, 1240, 500)

var host: Control
var back_btn: Button
var time := 0.0
var drift_rolled := false
var drift_active := false
var drift_offset := 0.0
var wait_t := 0.0
var response_phase := "none"      # none/waiting/flicker/stable
var ship_progress := 0.0
var pat_clock := 0.0


func bind(h: Control) -> void:
	host = h
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(true)
	back_btn = Button.new()
	back_btn.text = "返回控制台面板"
	back_btn.position = Vector2(1040, 520)
	back_btn.custom_minimum_size = Vector2(220, 56)
	UI.button(back_btn, 20)
	back_btn.pressed.connect(func() -> void: host._switch_view(_ignition_or_console()))
	add_child(back_btn)


func _ignition_or_console() -> int:
	# 回到控制台，默认停在当前流程相关页
	return 3 if host.state.ignition.test_on else 2


func restore(rolled: bool) -> void:
	drift_active = host.state.drift
	drift_rolled = rolled or drift_active
	drift_offset = 0.0
	response_phase = "stable" if host.state.sea.response_stable else "none"
	wait_t = 0.0
	ship_progress = 0.05 if host.state.sea.returning else 0.0


func on_show() -> void:
	# 首次进入且有黄瑕疵：概率触发漂移
	if not drift_rolled:
		drift_rolled = true
		if host.has_yellow():
			if randf() < 0.6:
				drift_active = true
				host.state.drift = true
	if drift_active:
		host.show_message("检测到光束漂移，来自下层设备隐患，可以接受，但识别难度上升。", "warn")
	queue_redraw()


func _a2g(a: float) -> float:
	return deg_to_rad(a) - PI / 2.0


func _process(delta: float) -> void:
	if not host.is_visible_in_tree():
		return
	time += delta
	pat_clock += delta
	_update_response(delta)
	# 返航移动
	if bool(host.state.ignition.main_lit):
		ship_progress = clampf(ship_progress + delta / 6.0, 0.0, 1.0)
		host.state.sea.returning = ship_progress >= 0.05
	if visible:
		queue_redraw()


# 船只回应状态机
func _update_response(delta: float) -> void:
	if not host.sea_conditions_met():
		response_phase = "none"
		host.state.sea.response = false
		host.state.sea.response_stable = false
		return
	host.state.sea.response = true
	var flaw: bool = host.has_yellow() or drift_active
	var test_on: bool = host.state.ignition.test_on
	if response_phase == "none":
		response_phase = "waiting"
		wait_t = 0.0
	if response_phase == "waiting":
		wait_t += delta
		var threshold := 4.5 if flaw else 2.0
		if wait_t >= threshold:
			response_phase = "flicker"
	if response_phase == "flicker":
		# 测试光开启后再稳定
		if test_on:
			wait_t += delta
			var stable_t := 2.5 if flaw else 1.2
			if wait_t >= (4.5 if flaw else 2.0) + stable_t:
				response_phase = "stable"
				host.state.sea.response_stable = true
		else:
			host.state.sea.response_stable = false
	if response_phase == "stable":
		host.state.sea.response_stable = true


# 灯质亮灭
func _lit() -> bool:
	var blocks: Array = host.state.pattern.blocks
	if blocks.is_empty() or not host.state.pattern.confirmed:
		return true
	var total := 0.0
	for b in blocks:
		total += float(b.duration)
	var t := fmod(pat_clock, maxf(total, 0.1))
	var acc := 0.0
	for b in blocks:
		var d: float = float(b.duration)
		if t < acc + d:
			return str(b.type) != "gap"
		acc += d
	return false


func _fault(i: int) -> bool:
	return i < host.state.inspection.statuses.size() and host.state.inspection.statuses[i] == "yellow"


# ---------- 绘制 ----------
func _draw() -> void:
	# 海面背景
	draw_rect(SEA_BG, CFG.SEA, true)
	draw_rect(SEA_BG, CFG.BLUE, false, 2)
	# 雷达圈
	for ring in [0.5, 0.75, 1.0]:
		draw_arc(CENTER, RADIUS * ring, 0, TAU, 64, Color(0.2, 0.32, 0.4, 0.6), 1)
	# 礁石区扇形
	_draw_sector(CFG.ROCK_START, CFG.ROCK_END, RADIUS * 0.95, Color(0.16, 0.19, 0.25, 0.9))
	# 安全航道扇形
	_draw_sector(CFG.SAFE_CENTER - CFG.SAFE_HALF, CFG.SAFE_CENTER + CFG.SAFE_HALF, RADIUS * 0.95, Color(0.18, 0.49, 0.36, 0.55))

	# 港口
	var port := _pos_at(CFG.SAFE_CENTER, RADIUS * 0.7)
	draw_rect(Rect2(port - Vector2(12, 12), Vector2(24, 24)), CFG.GOLD, true)
	draw_string(UI.body_font(16), port + Vector2(14, -6), "港口", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CFG.GOLD)

	# 光束与光斑
	var bearing := float(host.state.bearing.angle)
	var weight := float(host.state.bearing.weight)
	var period := CFG.sweep_period(weight)
	var shake := CFG.shake_level(weight, host.has_yellow())
	# 漂移
	if drift_active:
		drift_offset = sin(time * 0.8) * 9.0
	var center_angle := bearing + drift_offset
	var sweep := sin(time / period * TAU) * SWEEP_AMPLITUDE
	var jitter := sin(time * 22.0) * shake * 8.0
	if _fault(0):
		jitter += sin(time*17)*1.3
	if _fault(3):
		sweep += sin(time*4)*2.0
	if _fault(4):
		center_angle += 2.5
	var beam_angle := center_angle + sweep + jitter
	var spot := _pos_at(beam_angle, RADIUS * 0.88)

	# 光束锥体
	var lit := _lit()
	var brightness := 0.5
	if host.state.ignition.test_on:
		brightness = 0.75
	if host.state.ignition.main_lit:
		brightness = 1.0
	if _fault(1):
		brightness *= 0.92 + 0.07*sin(time*2)
	if _fault(2):
		brightness *= 0.72 + 0.23*sin(time*9)
	var beam_col: Color = CFG.WARM if host.state.ignition.main_lit else CFG.GOLD
	if lit:
		_draw_beam(beam_angle, RADIUS * 0.88, Color(beam_col.r, beam_col.g, beam_col.b, 0.16 * brightness))
		# 光斑
		var spot_size := 46.0 + shake * 14.0 + (22.0 if _fault(5) else 0.0)
		var spot_col := Color(beam_col.r, beam_col.g, beam_col.b, 0.55 * brightness)
		draw_circle(spot, spot_size * 0.6, Color(spot_col.r, spot_col.g, spot_col.b, 0.25))
		draw_circle(spot, spot_size * 0.4, spot_col)
	# 灯塔中心
	draw_circle(CENTER, 12, beam_col if lit else Color(0.4, 0.42, 0.45))

	# 船只
	_draw_ship()

	# 三项核验文字
	_check_bearing(520)
	_check_speed(555)
	_check_ship(590)


func _check_bearing(line_y: float) -> void:
	var diff_rock := bearing_in_rock()
	var diff_safe := CFG.angle_diff(float(host.state.bearing.angle), CFG.SAFE_CENTER) <= CFG.SAFE_HALF
	var txt: String
	var col: Color
	if diff_rock:
		txt = "① 光束照到礁石外侧，船只可能误判航道。"
		col = CFG.RED
	elif diff_safe:
		txt = "① 光束落点符合航道要求。"
		col = CFG.GREEN
	else:
		txt = "① 光束未对准安全航道，请回控制台调整方位。"
		col = CFG.YELLOW
	draw_string(UI.body_font(18), Vector2(30, line_y), txt, HORIZONTAL_ALIGNMENT_LEFT, 620, 18, col)


func _check_speed(line_y: float) -> void:
	var w := float(host.state.bearing.weight)
	var txt: String
	var col: Color
	if w > CFG.FAST_ABOVE:
		txt = "② 转速过快，请回控制台调配重。"
		col = CFG.RED
	elif w < CFG.SLOW_BELOW:
		txt = "② 转速过慢，请回控制台调配重。"
		col = CFG.YELLOW
	elif w >= CFG.GREEN_START and w <= CFG.GREEN_END:
		txt = "② 转速周期接近 12 秒，转速合格。"
		col = CFG.GREEN
	else:
		txt = "② 转速与抖动未进入合格区间。"
		col = CFG.YELLOW
	draw_string(UI.body_font(18), Vector2(30, line_y), txt, HORIZONTAL_ALIGNMENT_LEFT, 620, 18, col)


func _check_ship(line_y: float) -> void:
	var txt: String
	var col: Color
	if response_phase == "stable":
		txt = "③ 已收到船只稳定回闪。"
		col = CFG.GREEN
	elif response_phase == "flicker" or response_phase == "waiting":
		txt = "③ 正在等待船只回应（瑕疵会使回应变慢、断续）。"
		col = CFG.YELLOW
	else:
		txt = "③ 暂无船只回应，请核对各项参数。"
		col = CFG.RED
	draw_string(UI.body_font(18), Vector2(30, line_y), txt, HORIZONTAL_ALIGNMENT_LEFT, 680, 18, col)


func bearing_in_rock() -> bool:
	var a := float(host.state.bearing.angle)
	return a >= CFG.ROCK_START and a <= CFG.ROCK_END


func _draw_ship() -> void:
	var start_angle := (CFG.ROCK_START + CFG.ROCK_END) * 0.5
	var show_ship := response_phase == "flicker" or response_phase == "stable" or bool(host.state.ignition.main_lit)
	if not show_ship:
		return
	var pos: Vector2
	if bool(host.state.ignition.main_lit):
		# 沿弧线返航
		var ang: float = lerp(start_angle, CFG.SAFE_CENTER, ship_progress)
		var rr: float = lerp(RADIUS * 0.85, RADIUS * 0.7, ship_progress)
		pos = _pos_at(ang, rr)
	else:
		pos = _pos_at(start_angle, RADIUS * 0.85)
	# 闪烁表现
	var alpha := 1.0
	if response_phase == "flicker":
		alpha = 0.4 + 0.6 * (0.5 + 0.5 * sin(time * 6.0))
	if response_phase == "stable" or bool(host.state.ignition.main_lit):
		var phase := fposmod(time,3.6)
		alpha = 1.0 if phase < 1.8 and fposmod(phase,0.6) < 0.28 else 0.28
		draw_circle(pos,23,Color(1,0.72,0.34,0.22*alpha))
	var col := Color(1.0, 0.55, 0.4, alpha)
	draw_circle(pos, 8, col)
	draw_arc(pos, 12, 0, TAU, 16, Color(1, 0.6, 0.4, alpha * 0.5), 2)


func _pos_at(angle: float, r: float) -> Vector2:
	var g := _a2g(angle)
	return CENTER + Vector2(cos(g), sin(g)) * r


func _draw_beam(angle: float, r: float, col: Color) -> void:
	var g := _a2g(angle)
	var half := 0.09
	var pts := PackedVector2Array([
		CENTER,
		CENTER + Vector2(cos(g - half), sin(g - half)) * r,
		CENTER + Vector2(cos(g + half), sin(g + half)) * r,
	])
	draw_colored_polygon(pts, col)


func _draw_sector(from: float, to: float, r: float, col: Color) -> void:
	var pts := PackedVector2Array([CENTER])
	var steps := 24
	for i in range(steps + 1):
		var a: float = lerp(from, to, float(i) / steps)
		pts.append(_pos_at(a, r))
	draw_colored_polygon(pts, col)
