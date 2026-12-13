extends Control

const CFG := preload("res://scripts/top_floor/top_floor_config.gd")
const SaveProgress := preload("res://scripts/save_progress.gd")
const UI := preload("res://scripts/ui_typography.gd")
const InspectionTab := preload("res://scripts/top_floor/inspection_tab.gd")
const LightPatternTab := preload("res://scripts/top_floor/light_pattern_tab.gd")
const BearingSpeedTab := preload("res://scripts/top_floor/bearing_speed_tab.gd")
const IgnitionTab := preload("res://scripts/top_floor/ignition_tab.gd")
const SeaObservation := preload("res://scripts/top_floor/sea_observation.gd")

signal closed
signal finished(result: Dictionary)

var state := {}
var tabs: Array[Control] = []
var tab_buttons: Array[Button] = []
var content_root: Control
var sea_page: Control
var title_label: Label
var message_label: Label
var sfx_player: AudioStreamPlayer
var current_view := 0          # 0..3 标签页；4 = 海面
var lower_status: Array = []   # 前六层传入的原始状态
var done_emitted := false

# 标签页名称
const TAB_NAMES := ["全塔巡检", "灯质设置", "航道方位与配重转速", "点火控制"]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_build_audio()
	_build_state()
	_build_ui()


# ---------- 初始化 ----------
func setup(initial_view: int, lower: Array) -> void:
	lower_status = lower
	_derive_inspection()
	current_view = clampi(initial_view, 0, 4)
	_refresh_view()


func _build_audio() -> void:
	sfx_player = AudioStreamPlayer.new()
	sfx_player.bus = "Master"
	add_child(sfx_player)


func play_sfx(relative_path: String, volume := -6.0, pitch := 1.0) -> void:
	var s: AudioStream = load("res://assets/audio/sfx/" + relative_path)
	if s == null:
		return
	sfx_player.stream = s
	sfx_player.volume_db = volume
	sfx_player.pitch_scale = pitch
	sfx_player.play()


func _build_state() -> void:
	state = {
		"inspection": {"statuses": ["none", "none", "none", "none", "none", "none"], "running": false, "done": false},
		"pattern": {"blocks": [], "simulated": false, "sim_ok": false, "confirmed": false, "locked": false, "gap_warn": false},
		"bearing": {"angle": 200.0, "weight": 18.0, "saved": false, "dirty": false, "saved_angle": 200.0, "saved_weight": 18.0},
		"ignition": {"precharge": 0.0, "test_on": false, "main_lit": false, "lever": 0.0},
		"sea": {"response": false, "response_stable": false, "returning": false},
		"drift": false,
		"perfect": false,
	}


# 根据前六层状态推导巡检灯色
func _derive_inspection() -> void:
	var statuses: Array = state.inspection.statuses
	for i in range(CFG.SYSTEMS.size()):
		var info: Dictionary = lower_status[i] if i < lower_status.size() else {"complete": false, "flaw": true}
		if not bool(info.get("complete", false)):
			statuses[i] = "red"
		elif bool(info.get("flaw", false)):
			statuses[i] = "yellow"
		else:
			statuses[i] = "green"


# ---------- UI 构建 ----------
func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.05, 0.09, 0.92)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var panel := Panel.new()
	panel.position = Vector2(98, 60)
	panel.size = Vector2(1340, 900)
	panel.add_theme_stylebox_override("panel", _panel_box(CFG.DARK, CFG.EDGE, 14))
	add_child(panel)

	# 顶部标题
	title_label = Label.new()
	title_label.position = Vector2(140, 78)
	title_label.size = Vector2(500, 44)
	UI.display(title_label, 30)
	title_label.add_theme_color_override("font_color", CFG.GOLD)
	add_child(title_label)

	# 标签页按钮
	var strip := HBoxContainer.new()
	strip.position = Vector2(140, 132)
	strip.add_theme_constant_override("separation", 10)
	add_child(strip)
	for i in range(TAB_NAMES.size()):
		var b := Button.new()
		b.text = TAB_NAMES[i]
		b.custom_minimum_size = Vector2(220, 56)
		UI.button(b, 20)
		var idx := i
		b.pressed.connect(func() -> void: _switch_view(idx))
		strip.add_child(b)
		tab_buttons.append(b)
	# 海面按钮
	var sea_btn := Button.new()
	sea_btn.text = "查看海面"
	sea_btn.custom_minimum_size = Vector2(160, 56)
	UI.button(sea_btn, 20)
	sea_btn.pressed.connect(func() -> void: _switch_view(4))
	strip.add_child(sea_btn)
	tab_buttons.append(sea_btn)

	# 关闭 X
	var close := _make_close_button()
	close.position = Vector2(1362, 72)
	add_child(close)

	# 帮助按钮（三级提示：当前步骤明确指引）
	var help_btn := Button.new()
	help_btn.text = "帮助"
	help_btn.position = Vector2(1284, 72)
	help_btn.custom_minimum_size = Vector2(70, 52)
	help_btn.focus_mode = Control.FOCUS_NONE
	UI.button(help_btn, 20)
	help_btn.pressed.connect(_on_help)
	add_child(help_btn)

	# 内容区
	content_root = Control.new()
	content_root.position = Vector2(128, 208)
	content_root.size = Vector2(1280, 660)
	add_child(content_root)

	# 实例化四个标签页
	var classes := [InspectionTab, LightPatternTab, BearingSpeedTab, IgnitionTab]
	for cls in classes:
		var t: Control = cls.new()
		content_root.add_child(t)
		t.bind(self)
		tabs.append(t)
	# 海面页
	sea_page = SeaObservation.new()
	content_root.add_child(sea_page)
	sea_page.bind(self)

	# 底部消息条
	var msg_box := Panel.new()
	msg_box.position = Vector2(128, 878)
	msg_box.size = Vector2(1280, 62)
	msg_box.add_theme_stylebox_override("panel", _panel_box(CFG.DARK_2, CFG.BLUE, 8))
	add_child(msg_box)
	message_label = Label.new()
	message_label.position = Vector2(150, 890)
	message_label.size = Vector2(1240, 40)
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.body(message_label, 19)
	message_label.add_theme_color_override("font_color", CFG.TEXT)
	add_child(message_label)


func _make_close_button() -> Button:
	var b := Button.new()
	b.text = "✕"
	b.custom_minimum_size = Vector2(52, 52)
	b.focus_mode = Control.FOCUS_NONE
	UI.button(b, 26)
	var normal := _panel_box(Color(0.20, 0.13, 0.08), CFG.GOLD, 8)
	var hover := _panel_box(Color(0.34, 0.23, 0.12), CFG.GOLD.lightened(0.2), 8)
	var pressed := _panel_box(Color(0.13, 0.08, 0.05), CFG.GOLD, 8)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_color_override("font_color", CFG.GOLD)
	b.pressed.connect(_on_close)
	return b


func _panel_box(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


# ---------- 视图切换 ----------
func _switch_view(index: int) -> void:
	# 离开方位页且有未保存改动 → 确认弹窗
	if current_view == 2 and index != 2 and state.bearing.dirty:
		var ok := await _confirm_discard()
		if not ok:
			return
	current_view = index
	_refresh_view()
	play_sfx("ui/ui_click.wav", -10.0)


func _confirm_discard() -> bool:
	var dlg := ConfirmationDialog.new()
	dlg.dialog_text = "当前修改尚未保存，是否放弃本次修改？"
	dlg.ok_button_text = "放弃修改"
	dlg.cancel_button_text = "留在本页"
	add_child(dlg)
	dlg.popup_centered()
	var accepted := false
	dlg.confirmed.connect(func() -> void: accepted = true, CONNECT_ONE_SHOT)
	while dlg.visible:
		await get_tree().process_frame
	dlg.queue_free()
	if accepted:
		_restore_bearing()
	return accepted


# 保存图纸参数：记录快照
func _save_bearing() -> void:
	state.bearing.saved = true
	state.bearing.dirty = false
	state.bearing.saved_angle = state.bearing.angle
	state.bearing.saved_weight = state.bearing.weight


func _restore_bearing() -> void:
	if state.bearing.saved:
		state.bearing.angle = state.bearing.saved_angle
		state.bearing.weight = state.bearing.saved_weight
	else:
		state.bearing.angle = 200.0
		state.bearing.weight = 18.0
	state.bearing.dirty = false


func _refresh_view() -> void:
	for i in range(tabs.size()):
		tabs[i].visible = (current_view == i)
		if tabs[i].visible:
			tabs[i].on_show()
	sea_page.visible = (current_view == 4)
	if sea_page.visible:
		sea_page.on_show()
	# 按钮高亮
	for i in range(tab_buttons.size()):
		var b: Button = tab_buttons[i]
		var active := (i == current_view) or (current_view == 4 and i == 4)
		b.modulate = Color.WHITE if active else Color(0.72, 0.78, 0.85, 0.9)
	# 标题
	if current_view == 4:
		title_label.text = "海面观测页"
	else:
		title_label.text = "塔顶综合控制台"


# ---------- 消息提示（三级提示统一出口） ----------
func show_message(text: String, level := "info") -> void:
	message_label.text = text
	match level:
		"error":
			message_label.add_theme_color_override("font_color", CFG.RED)
		"warn":
			message_label.add_theme_color_override("font_color", CFG.YELLOW)
		"ok":
			message_label.add_theme_color_override("font_color", CFG.GREEN)
		_:
			message_label.add_theme_color_override("font_color", CFG.TEXT)


func _on_close() -> void:
	play_sfx("ui/ui_cancel.wav", -9.0)
	closed.emit()


# 主动求助：根据当前视图与进度给出明确操作指引
func _on_help() -> void:
	show_message(help_text())
	play_sfx("ui/ui_click.wav", -10.0)


func help_text() -> String:
	match current_view:
		0:
			return _help_inspection()
		1:
			return _help_pattern()
		2:
			return _help_bearing()
		3:
			return _help_ignition()
		4:
			return _help_sea()
	return ""


func _help_inspection() -> String:
	if not state.inspection.done:
		return "点击「下发巡检信号」，等待约2秒读取各层指示灯。"
	if has_red():
		return "存在红色故障，请关闭面板走楼梯下楼修复，再回来巡检。"
	return "巡检通过，切换到「灯质设置」标签页。"


func _help_pattern() -> String:
	var blocks: Array = state.pattern.blocks
	if blocks.size() < CFG.PATTERN_TARGET.size():
		return "从素材栏依次拖入：短闪、短闪、长闪、暗间隔；可拖方块边缘调时长。"
	if not state.pattern.simulated:
		return "点击「本地模拟测试」，完整跑完一轮12秒循环。"
	if not state.pattern.confirmed:
		return "模拟通过后点击「确认灯质」锁定节奏。"
	return "节奏已锁定，切换到「航道方位与配重转速」。"


func _help_bearing() -> String:
	var diff := CFG.angle_diff(float(state.bearing.angle), CFG.SAFE_CENTER)
	if diff > CFG.SAFE_HALF:
		return "拖动海图外环把手，把指针转到东北方向绿色安全航道。"
	var w := float(state.bearing.weight)
	if w < CFG.GREEN_START or w > CFG.GREEN_END:
		return "拖动配重滑块到绿色平衡区间，兼顾转速与抖动。"
	if not state.bearing.saved:
		return "点击「保存图纸参数」，再点「查看海面」核验。"
	return "参数已保存，点击「查看海面」核验光束与转速。"


func _help_ignition() -> String:
	if not sea_conditions_met():
		return "先完成灯质、方位配重并保存，再回到本页。"
	var ig: Dictionary = state.ignition
	if not bool(ig.test_on):
		return "长按「测试光源预充能」直到进度条读满。"
	if not bool(state.sea.response_stable):
		return "到海面确认船只稳定回闪，再回来点火。"
	if not bool(ig.main_lit):
		return "点击「点燃主灯」，随后到海面观察返航。"
	if not bool(state.sea.returning):
		return "到海面观察船只向港口移动，再回来操作。"
	return "把右侧总控制杆向下拖到底部卡槽，完成测试。"


func _help_sea() -> String:
	if not sea_conditions_met():
		return "按下方三项核验提示，点「返回控制台面板」调整参数。"
	if not state.ignition.main_lit:
		return "参数已达标，等待船只回闪光点；随后回控制台预充能。"
	return "确认船只向港口移动，点「返回控制台面板」拉控制杆。"


# ---------- 流程判定 ----------
func has_red() -> bool:
	return state.inspection.statuses.has("red")


func has_yellow() -> bool:
	return state.inspection.statuses.has("yellow")


func inspection_passed() -> bool:
	return state.inspection.done and not has_red()


# 灯质是否正确（顺序 + 时长区间）
func pattern_correct() -> bool:
	var blocks: Array = state.pattern.blocks
	if blocks.size() != CFG.PATTERN_TARGET.size():
		return false
	for i in range(blocks.size()):
		var b: Dictionary = blocks[i]
		if str(b.type) != str(CFG.PATTERN_TARGET[i]):
			return false
		if not _duration_in_range(b):
			return false
	return true


func _duration_in_range(b: Dictionary) -> bool:
	var d := float(b.duration)
	match str(b.type):
		"short":
			return d >= CFG.SHORT_MIN and d <= CFG.SHORT_MAX and d < CFG.TYPE_BOUNDARY
		"long":
			return d >= CFG.LONG_MIN and d <= CFG.LONG_MAX and d >= CFG.TYPE_BOUNDARY
		"gap":
			return d >= CFG.GAP_MIN and d <= CFG.GAP_MAX
	return false


# 暗间隔是否临界偏短
func gap_critical() -> bool:
	for b in state.pattern.blocks:
		if str(b.type) == "gap" and float(b.duration) < CFG.GAP_WARN_BELOW:
			return true
	return false


func bearing_correct() -> bool:
	var diff := CFG.angle_diff(float(state.bearing.angle), CFG.SAFE_CENTER)
	var w := float(state.bearing.weight)
	return diff <= CFG.SAFE_HALF and w >= CFG.GREEN_START and w <= CFG.GREEN_END


# 海面三项达标 → 船只回闪
func sea_conditions_met() -> bool:
	return inspection_passed() and state.pattern.confirmed and state.bearing.saved and pattern_correct() and bearing_correct()


func evaluate_perfect() -> bool:
	if has_yellow() or state.drift:
		return false
	# 方位在完美中心
	if CFG.angle_diff(float(state.bearing.angle), CFG.SAFE_CENTER) > CFG.PERFECT_HALF:
		return false
	# 配重在完美区间
	var w := float(state.bearing.weight)
	if w < CFG.PERFECT_START or w > CFG.PERFECT_END:
		return false
	# 暗间隔不临界，且各块接近标称
	if gap_critical():
		return false
	return true


# ---------- 通关 ----------
func stage_count() -> int:
	var n := 0
	if inspection_passed():
		n += 1
	if state.pattern.confirmed:
		n += 1
	if state.bearing.saved:
		n += 1
	if state.sea.response_stable:
		n += 1
	if state.ignition.main_lit:
		n += 1
	return n


func stage_hint() -> String:
	if not inspection_passed():
		return "走到中央控制台，下发全塔巡检信号"
	if not state.pattern.confirmed:
		return "在灯质设置中编排「两短一长」并模拟确认"
	if not state.bearing.saved:
		return "调整航道方位与配重，保存图纸参数"
	if not state.sea.response_stable:
		return "前往海面观测，等待船只稳定回闪"
	if not state.ignition.main_lit:
		return "长按预充能，确认回闪后点燃主灯"
	return "确认船只返航，将总控制杆拉到底"


func try_finish() -> void:
	if done_emitted:
		return
	if float(state.ignition.lever) < 0.999:
		return
	state.perfect = evaluate_perfect()
	done_emitted = true
	play_sfx("floor_07/full_success.wav", -4.0)
	finished.emit(completion_record())


func completion_record() -> Dictionary:
	return {
		"perfect": state.perfect,
		"drift": state.drift,
		"flaw": has_yellow(),
		"params": {
			"blocks": state.pattern.blocks.duplicate(true),
			"weight": state.bearing.weight,
			"angle": state.bearing.angle,
			"shake": CFG.shake_level(float(state.bearing.weight), has_yellow()),
		},
	}


# ---------- 存档 ----------
func serialize() -> Dictionary:
	return {
		"state": state.duplicate(true),
		"current_view": current_view,
		"drift_rolled": sea_page.drift_rolled,
	}


func apply_saved(data: Dictionary) -> void:
	_build_state()
	done_emitted = false
	var source: Variant = data.get("state")
	if source is Dictionary:
		_restore_fields(state, source)
		var pattern: Variant = source.get("pattern")
		if pattern is Dictionary and pattern.get("blocks") is Array:
			for block in pattern.blocks:
				if not block is Dictionary or block.get("type") not in ["short", "long", "gap"]:
					continue
				var duration: Variant = block.get("duration")
				if typeof(duration) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(duration)):
					state.pattern.blocks.append({"type": block.type, "duration": clampf(duration, 0.3, 8.0)})
	for key in ["angle", "saved_angle"]:
		state.bearing[key] = CFG.angle_wrap(state.bearing[key])
	for key in ["weight", "saved_weight"]:
		state.bearing[key] = clampf(state.bearing[key], CFG.WEIGHT_MIN, CFG.WEIGHT_MAX)
	state.ignition.precharge = clampf(state.ignition.precharge, 0.0, 1.0)
	state.ignition.lever = clampf(state.ignition.lever, 0.0, 1.0)
	# An in-progress timer cannot be resumed. Inspection colors derive from the lower floors.
	state.inspection.running = false
	_derive_inspection()
	var rolled: Variant = data.get("drift_rolled")
	sea_page.restore(rolled is bool and rolled)
	tabs[0].running = false
	tabs[1].sim_running = false
	tabs[3].lever_locked = state.ignition.lever >= 1.0
	tabs[3].lever_dragging = false
	tabs[3].charging = false
	if not pattern_correct():
		state.pattern.locked = false
		state.pattern.confirmed = false
	current_view = clampi(SaveProgress.number(data.get("current_view")), 0, 4)
	if visible:
		_refresh_view()


# Overlay only recognized scalars. Keep new defaults even for partial older saves.
func _restore_fields(target: Dictionary, saved: Dictionary) -> void:
	for key in target:
		var value: Variant = saved.get(key)
		match typeof(target[key]):
			TYPE_DICTIONARY:
				if value is Dictionary:
					_restore_fields(target[key], value)
			TYPE_BOOL:
				if value is bool:
					target[key] = value
			TYPE_FLOAT:
				if typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)):
					target[key] = float(value)
