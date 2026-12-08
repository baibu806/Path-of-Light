extends Control

const CFG := preload("res://scripts/top_floor/top_floor_config.gd")
const UI := preload("res://scripts/ui_typography.gd")

const PPS := 42.0                 # 每秒对应像素宽度
const SLOT := Rect2(30, 60, 1180, 120)
const TRAY_Y := 350
const SIM_PANEL := Rect2(840, 210, 370, 110)
const EDGE_GRAB := 10.0

var host: Control
var mouse_pos := Vector2(-100, -100)
var drag_mode := "none"           # none/new/move/resize_l/resize_r
var drag_type := ""
var drag_index := -1
var insert_hint := -1
var ghost_rect := Rect2()
var sim_running := false
var sim_error := false
var sim_t := 0.0
var sim_total := 0.0
var sim_lit := false
var buttons: Dictionary = {}


func bind(h: Control) -> void:
	host = h
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(true)
	_build_buttons()


func _build_buttons() -> void:
	var defs := [
		{"id": "sim", "text": "本地模拟测试", "x": 30},
		{"id": "confirm", "text": "确认灯质", "x": 300},
		{"id": "unlock", "text": "解锁编辑", "x": 570},
	]
	for d in defs:
		var b := Button.new()
		b.text = d.text
		b.position = Vector2(d.x, 500)
		b.custom_minimum_size = Vector2(240, 60)
		UI.button(b, 21)
		b.pressed.connect(_on_button.bind(d.id))
		add_child(b)
		buttons[d.id] = b


func on_show() -> void:
	_update_buttons()
	queue_redraw()


func _update_buttons() -> void:
	var locked: bool = host.state.pattern.locked
	var can_operate: bool = host.inspection_passed() and not locked
	buttons.sim.disabled = not can_operate or sim_running
	buttons.confirm.disabled = not can_operate or sim_running
	buttons.unlock.disabled = not locked
	buttons.confirm.text = "确认灯质"


# ---------- 几何计算 ----------
func _block_color(type: String) -> Color:
	match type:
		"short":
			return CFG.GOLD
		"long":
			return Color("ff9d5c")
		"gap":
			return Color("2a3f52")
	return CFG.BLUE


func _type_label(type: String) -> String:
	match type:
		"short":
			return "短闪"
		"long":
			return "长闪"
		_:
			return "暗间隔"


func _layout_blocks() -> Array:
	# 返回当前应显示的块矩形（move 时排除被拿起的块）
	var rects: Array = []
	var x := SLOT.position.x + 8
	var blocks: Array = host.state.pattern.blocks
	for i in range(blocks.size()):
		if drag_mode == "move" and i == drag_index:
			continue
		var w: float = float(blocks[i].duration) * PPS
		var r := Rect2(x, SLOT.position.y + 14, w, SLOT.size.y - 28)
		rects.append({"index": i, "rect": r})
		x += w + 6
	return rects


func _rect_at(mpos: Vector2) -> Dictionary:
	for item in _layout_blocks():
		if item.rect.has_point(mpos):
			return item
	return {}


func _tray_rects() -> Array:
	var types := ["short", "long", "gap"]
	var labels := ["短闪", "长闪", "暗间隔"]
	var arr: Array = []
	var x := 40.0
	for i in range(3):
		var r := Rect2(x, TRAY_Y, 150, 80)
		arr.append({"type": types[i], "label": labels[i], "rect": r})
		x += 180
	return arr


# ---------- 鼠标交互 ----------
func _gui_input(event: InputEvent) -> void:
	if host.state.pattern.locked:
		return
	if not host.inspection_passed():
		if event is InputEventMouseButton and event.pressed:
			host.show_message("请先在「全塔巡检」完成巡检，再设置灯质。", "warn")
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_press(event.position)
		else:
			_end_press(event.position)
	elif event is InputEventMouseMotion:
		mouse_pos = event.position
		if drag_mode != "none":
			_update_drag(event.position)
		queue_redraw()


func _begin_press(pos: Vector2) -> void:
	# 素材栏：开始新块拖拽
	for t in _tray_rects():
		if t.rect.has_point(pos):
			drag_mode = "new"
			drag_type = t.type
			ghost_rect = Rect2(pos - Vector2(30, 20), Vector2(80, 60))
			host.play_sfx("ui/ui_hover.wav", -12.0)
			return
	# 编排槽内
	var hit := _rect_at(pos)
	if not hit.is_empty():
		var r: Rect2 = hit.rect
		drag_index = hit.index
		if pos.x - r.position.x <= EDGE_GRAB:
			drag_mode = "resize_l"
		elif r.end.x - pos.x <= EDGE_GRAB:
			drag_mode = "resize_r"
		else:
			drag_mode = "move"
		host.play_sfx("ui/ui_hover.wav", -12.0)


func _update_drag(pos: Vector2) -> void:
	match drag_mode:
		"new":
			ghost_rect = Rect2(pos - Vector2(40, 25), Vector2(80, 60))
		"move":
			ghost_rect = Rect2(pos - Vector2(40, 25), Vector2(80, 60))
			insert_hint = _insert_index_at(pos)
		"resize_l", "resize_r":
			_apply_resize(pos)


func _insert_index_at(pos: Vector2) -> int:
	var idx := 0
	for item in _layout_blocks():
		var center: float = item.rect.position.x + item.rect.size.x * 0.5
		if pos.x > center:
			idx = item.index + 1
		else:
			break
	return clampi(idx, 0, host.state.pattern.blocks.size())


func _apply_resize(pos: Vector2) -> void:
	var blocks: Array = host.state.pattern.blocks
	if drag_index < 0 or drag_index >= blocks.size():
		return
	var rects := _layout_blocks()
	var target: Rect2 = Rect2()
	for item in rects:
		if item.index == drag_index:
			target = item.rect
	var current: float = float(blocks[drag_index].duration)
	var new_d: float
	if drag_mode == "resize_r":
		new_d = current + (pos.x - (target.position.x + target.size.x)) / PPS
	else:
		new_d = current - (pos.x - target.position.x) / PPS
	blocks[drag_index].duration = clampf(new_d, 0.3, 8.0)
	host.state.pattern.simulated = false
	host.state.pattern.confirmed = false


func _end_press(pos: Vector2) -> void:
	match drag_mode:
		"new":
			if SLOT.has_point(pos):
				var blocks: Array = host.state.pattern.blocks
				var nominal := _nominal(drag_type)
				var insert_at := _insert_index_at(pos)
				blocks.insert(clampi(insert_at, 0, blocks.size()), {"type": drag_type, "duration": nominal})
				_invalidate()
				host.play_sfx("ui/ui_click.wav", -10.0)
		"move":
			if drag_index >= 0 and insert_hint >= 0:
				var blocks2: Array = host.state.pattern.blocks
				var b: Dictionary = blocks2[drag_index]
				blocks2.remove_at(drag_index)
				var to := insert_hint
				if to > drag_index:
					to -= 1
				blocks2.insert(clampi(to, 0, blocks2.size()), b)
				_invalidate()
				host.play_sfx("ui/ui_click.wav", -10.0)
		"resize_l", "resize_r":
			_invalidate()
	drag_mode = "none"
	drag_index = -1
	drag_type = ""
	insert_hint = -1
	queue_redraw()


func _nominal(type: String) -> float:
	match type:
		"short":
			return CFG.SHORT_NOMINAL
		"long":
			return CFG.LONG_NOMINAL
	return CFG.GAP_NOMINAL


func _invalidate() -> void:
	host.state.pattern.simulated = false
	host.state.pattern.sim_ok = false
	host.state.pattern.confirmed = false
	_update_buttons()


# ---------- 按钮 ----------
func _on_button(id: String) -> void:
	match id:
		"sim":
			_start_sim()
		"confirm":
			_confirm()
		"unlock":
			_unlock()


func _start_sim() -> void:
	if sim_running:
		return
	var correct: bool = host.pattern_correct()
	sim_total = 0.0
	for b in host.state.pattern.blocks:
		sim_total += float(b.duration)
	if sim_total <= 0:
		sim_total = CFG.CYCLE_TARGET
	sim_running = true
	sim_t = 0.0
	sim_error = not correct
	sim_lit = false
	_update_buttons()
	host.play_sfx("floor_07/control_beep.wav", -9.0)
	if not correct:
		host.show_message("节奏不对，海上无法识别灯塔，请重新排布闪光序列或调整方块时长。", "error")
	else:
		host.show_message("本地模拟运行中，完整跑完一轮闪光循环…")


func _confirm() -> void:
	if not host.state.pattern.simulated:
		host.show_message("请先执行本地模拟测试。", "warn")
		host.play_sfx("ui/ui_error.wav", -10.0)
		return
	if not host.state.pattern.sim_ok:
		host.show_message("模拟未通过，无法确认灯质。", "error")
		return
	host.state.pattern.confirmed = true
	host.state.pattern.locked = true
	host.show_message("灯质已锁定。", "ok")
	host.play_sfx("ui/ui_confirm.wav", -9.0)
	_update_buttons()


func _unlock() -> void:
	host.state.pattern.locked = false
	host.state.pattern.confirmed = false
	host.state.pattern.simulated = false
	host.show_message("已解锁编辑，修改后需重新模拟。")
	_update_buttons()


# ---------- 模拟动画 ----------
func _process(delta: float) -> void:
	if sim_running:
		sim_t += delta
		if sim_error:
			# 乱跳
			sim_lit = fmod(sim_t * 12.0, 0.3) < 0.15
			if sim_t >= 1.6:
				sim_running = false
				host.state.pattern.simulated = true
				host.state.pattern.sim_ok = false
				_update_buttons()
		else:
			sim_lit = _lit_at(sim_t)
			if sim_t >= sim_total:
				sim_running = false
				sim_lit = false
				host.state.pattern.simulated = true
				host.state.pattern.sim_ok = true
				if host.gap_critical():
					host.state.pattern.gap_warn = true
					host.show_message("暗间隔不足，远海船只难以分辨信号，可以继续，但船只回应速度会变慢。", "warn")
				else:
					host.show_message("模拟通过，闪光节奏可被识别。请确认灯质。", "ok")
				_update_buttons()
		queue_redraw()


func _lit_at(t: float) -> bool:
	var acc := 0.0
	for b in host.state.pattern.blocks:
		var d: float = float(b.duration)
		if t < acc + d:
			return str(b.type) != "gap"
		acc += d
	return false


# ---------- 绘制 ----------
func _draw() -> void:
	# 说明
	var hint := "从素材栏拖拽闪光块到编排槽，按「短闪 → 短闪 → 长闪 → 暗间隔」排列；拖动方块左右边缘可拉伸时长。"
	draw_string(UI.body_font(19), Vector2(30, 28), hint, HORIZONTAL_ALIGNMENT_LEFT, 1180, 19, CFG.MUTED)

	# 编排槽
	draw_rect(SLOT, Color("0d1b29"), true)
	draw_rect(SLOT, CFG.BLUE, false, 2)
	draw_string(UI.body_font(16), SLOT.position + Vector2(8, -6), "时间编排槽（目标 12 秒循环）", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CFG.MUTED)

	# 已排布块
	for item in _layout_blocks():
		_draw_block(item.rect, host.state.pattern.blocks[item.index])
	# 插入线
	if insert_hint >= 0 and drag_mode == "move":
		var line_x := _insert_line_x(insert_hint)
		draw_line(Vector2(line_x, SLOT.position.y + 10), Vector2(line_x, SLOT.end.y - 10), CFG.GOLD, 3)
	# 幽灵块
	if drag_mode == "new" or drag_mode == "move":
		draw_rect(ghost_rect, _block_color(drag_type if drag_mode == "new" else host.state.pattern.blocks[drag_index].type), true)
		draw_rect(ghost_rect, CFG.GOLD, false, 2)

	# 素材栏
	draw_string(UI.body_font(18), Vector2(30, TRAY_Y - 12), "素材栏", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, CFG.MUTED)
	for t in _tray_rects():
		draw_rect(t.rect, _block_color(t.type), true)
		draw_rect(t.rect, CFG.EDGE, false, 2)
		var fc := CFG.DARK if str(t.type) == "gap" else Color("2a1c0a")
		draw_string(UI.heading_font(20), t.rect.position + Vector2(48, 48), t.label, HORIZONTAL_ALIGNMENT_CENTER, 60, 20, fc)

	# 模拟预览面板
	draw_rect(SIM_PANEL, CFG.DARK_2, true)
	draw_rect(SIM_PANEL, CFG.EDGE, false, 2)
	draw_string(UI.body_font(17), SIM_PANEL.position + Vector2(16, 26), "模拟指示灯", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, CFG.MUTED)
	var lamp_ctr := SIM_PANEL.position + Vector2(70, 70)
	var lamp_col: Color = CFG.GOLD if sim_lit else Color(0.32, 0.34, 0.36)
	if sim_error and sim_running:
		lamp_col = CFG.RED if sim_lit else Color(0.32, 0.34, 0.36)
	draw_circle(lamp_ctr, 22, lamp_col)
	draw_arc(lamp_ctr, 27, 0, TAU, 28, Color(lamp_col.r, lamp_col.g, lamp_col.b, 0.5), 2)
	# 进度
	if sim_running:
		var frac: float = clampf(sim_t / maxf(sim_total, 0.01), 0, 1)
		var bar := Rect2(SIM_PANEL.position + Vector2(120, 62), Vector2(230, 14))
		draw_rect(bar, Color("0a141f"), true)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), CFG.GOLD, true)


func _insert_line_x(insert_at: int) -> float:
	var rects := _layout_blocks()
	if insert_at == 0:
		return SLOT.position.x + 8
	for item in rects:
		if item.index == insert_at - 1 or (item.index + 1 == insert_at):
			return item.rect.end.x + 3
	return SLOT.end.x - 4


func _draw_block(r: Rect2, b: Dictionary) -> void:
	var col := _block_color(str(b.type))
	draw_rect(r, col, true)
	draw_rect(r, CFG.EDGE, false, 2)
	# 边缘拉伸提示
	draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(col.r, col.g, col.b, 0.5), true)
	draw_rect(Rect2(r.end.x - 4, r.position.y, 4, r.size.y), Color(col.r, col.g, col.b, 0.5), true)
	var label: String = _type_label(str(b.type))
	var fc := CFG.DARK if str(b.type) == "gap" else Color("2a1c0a")
	draw_string(UI.heading_font(17), r.position + Vector2(0, r.size.y * 0.5 - 6), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 17, fc)
	draw_string(UI.body_font(15), r.position + Vector2(0, r.size.y * 0.5 + 16), "%.1f" % float(b.duration) + " 秒", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, fc)
