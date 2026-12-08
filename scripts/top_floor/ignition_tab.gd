extends Control

const CFG := preload("res://scripts/top_floor/top_floor_config.gd")
const UI := preload("res://scripts/ui_typography.gd")

const LEVER_SLOT := Rect2(900, 110, 80, 460)
const HANDLE_SIZE := Vector2(70, 48)

var host: Control
var charge_btn: Button
var ignite_btn: Button
var sea_btn: Button
var charging := false
var lever_dragging := false
var lever_locked := false
var status_label: Label


func bind(h: Control) -> void:
	host = h
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(true)
	_build()


func _build() -> void:
	status_label = Label.new()
	status_label.position = Vector2(100, 90)
	status_label.size = Vector2(700, 90)
	UI.body(status_label, 20)
	status_label.add_theme_color_override("font_color", CFG.MUTED)
	add_child(status_label)

	charge_btn = Button.new()
	charge_btn.text = "测试光源预充能（长按）"
	charge_btn.position = Vector2(100, 200)
	charge_btn.custom_minimum_size = Vector2(340, 76)
	UI.button(charge_btn, 21)
	charge_btn.button_down.connect(func() -> void: charging = true)
	charge_btn.button_up.connect(_on_charge_up)
	add_child(charge_btn)

	ignite_btn = Button.new()
	ignite_btn.text = "点燃主灯"
	ignite_btn.position = Vector2(100, 330)
	ignite_btn.custom_minimum_size = Vector2(340, 76)
	UI.button(ignite_btn, 22)
	ignite_btn.pressed.connect(_on_ignite)
	add_child(ignite_btn)

	sea_btn = Button.new()
	sea_btn.text = "查看海面"
	sea_btn.position = Vector2(100, 440)
	sea_btn.custom_minimum_size = Vector2(340, 64)
	UI.button(sea_btn, 20)
	sea_btn.pressed.connect(func() -> void: host._switch_view(4))
	add_child(sea_btn)


func on_show() -> void:
	_refresh()
	queue_redraw()


func _refresh() -> void:
	var ig: Dictionary = host.state.ignition
	# 预充能按钮
	var cond_met: bool = host.sea_conditions_met()
	charge_btn.disabled = bool(ig.test_on) or not cond_met
	# 点燃主灯
	ignite_btn.disabled = bool(ig.main_lit) or not bool(host.state.sea.response_stable) or not bool(ig.test_on)
	# 状态文字
	status_label.text = _status_text()
	status_label.add_theme_color_override("font_color", CFG.MUTED)


func _status_text() -> String:
	if not host.sea_conditions_met():
		return "请先完成灯质、方位与配重的设置并保存，再进行点火。"
	var ig: Dictionary = host.state.ignition
	if not bool(ig.test_on):
		return "长按「测试光源预充能」开启测试光源，再到海面确认船只回闪。"
	if not bool(host.state.sea.response_stable):
		return "测试光源已开启，请到海面确认船只回闪光点稳定出现。"
	if not bool(ig.main_lit):
		return "已收到稳定回闪，可点燃主灯。"
	if not bool(host.state.sea.returning):
		return "主灯已点亮，请到海面观察船只返航。"
	return "船只正在返航，将右侧总控制杆完全下拉锁死，完成最终测试。"


func _on_charge_up() -> void:
	var p := float(host.state.ignition.precharge)
	if p < 1.0:
		host.state.ignition.precharge = 0.0
		charging = false
		host.show_message("需要按住按钮直到充能完成，短按无效。", "warn")
		queue_redraw()


func _on_ignite() -> void:
	if not bool(host.state.sea.response_stable):
		host.show_message("尚未收到海上船只测试回光，请核对各项参数。", "error")
		return
	host.state.ignition.main_lit = true
	host.play_sfx("floor_07/lighthouse_start.wav", -5.0)
	host.show_message("主灯已点亮，画面转暖。请到舷窗观测船只返航状态。", "ok")
	_refresh()
	queue_redraw()


func _process(delta: float) -> void:
	var ig: Dictionary = host.state.ignition
	if charging and float(ig.precharge) < 1.0:
		ig.precharge = clampf(float(ig.precharge) + delta / 1.0, 0.0, 1.0)
		if float(ig.precharge) >= 1.0:
			ig.test_on = true
			charging = false
			host.play_sfx("floor_07/control_beep.wav", -7.0)
			host.show_message("测试光源已开启，海面光斑亮度提升。请到海面确认回闪。", "ok")
			_refresh()
		queue_redraw()
	if lever_dragging:
		queue_redraw()


# ---------- 总控制杆 ----------
func _gui_input(event: InputEvent) -> void:
	var ig: Dictionary = host.state.ignition
	if lever_locked or not bool(ig.main_lit) or not bool(host.state.sea.returning):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _handle_rect().has_point(event.position):
			lever_dragging = true
			host.play_sfx("ui/ui_hover.wav", -12.0)
		elif not event.pressed and lever_dragging:
			_release_lever()
	elif event is InputEventMouseMotion and lever_dragging:
		var frac := clampf((event.position.y - LEVER_SLOT.position.y) / (LEVER_SLOT.size.y - HANDLE_SIZE.y), 0.0, 1.0)
		ig.lever = frac
		queue_redraw()


func _handle_rect() -> Rect2:
	var frac := float(host.state.ignition.lever)
	var y := LEVER_SLOT.position.y + (LEVER_SLOT.size.y - HANDLE_SIZE.y) * frac
	return Rect2(LEVER_SLOT.position.x + 5, y, HANDLE_SIZE.x, HANDLE_SIZE.y)


func _release_lever() -> void:
	lever_dragging = false
	var p := float(host.state.ignition.lever)
	if p >= 0.95:
		host.state.ignition.lever = 1.0
		lever_locked = true
		host.play_sfx("floor_07/main_breaker.wav", -6.0)
		host.try_finish()
	else:
		host.state.ignition.lever = 0.0
		host.show_message("请将总控制杆完全拉下锁死。", "warn")
	queue_redraw()


func _draw() -> void:
	draw_string(UI.heading_font(20), Vector2(LEVER_SLOT.position.x - 10, LEVER_SLOT.position.y - 24), "总控制杆", HORIZONTAL_ALIGNMENT_LEFT, 120, 20, CFG.TEXT)
	# 槽
	draw_rect(LEVER_SLOT, Color("0a141f"), true)
	draw_rect(LEVER_SLOT, CFG.BLUE, false, 2)
	# 底部卡槽
	var catch := Rect2(LEVER_SLOT.position.x - 6, LEVER_SLOT.end.y - 14, LEVER_SLOT.size.x + 12, 18)
	draw_rect(catch, CFG.EDGE, true)
	draw_string(UI.body_font(14), LEVER_SLOT.position + Vector2(-40, LEVER_SLOT.size.y + 24), "卡槽（拉到底）", HORIZONTAL_ALIGNMENT_LEFT, 160, 14, CFG.MUTED)
	# 把手
	var enabled := bool(host.state.ignition.main_lit) and bool(host.state.sea.returning)
	var hr := _handle_rect()
	var col := CFG.GOLD if enabled else Color(0.4, 0.42, 0.45)
	draw_rect(hr, col, true)
	draw_rect(hr, CFG.EDGE, false, 2)
	draw_string(UI.body_font(15), hr.position + Vector2(0, 30), "拉", HORIZONTAL_ALIGNMENT_CENTER, hr.size.x, 15, CFG.DARK)

	# 充能进度条
	var bar := Rect2(100, 286, 340, 22)
	draw_rect(bar, Color("0a141f"), true)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(host.state.ignition.precharge), bar.size.y)), CFG.GOLD, true)
	draw_rect(bar, CFG.BLUE, false, 1)
