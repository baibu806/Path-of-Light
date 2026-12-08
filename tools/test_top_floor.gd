extends SceneTree

const CONSOLE := preload("res://scripts/top_floor/top_floor_console.gd")
const CFG := preload("res://scripts/top_floor/top_floor_config.gd")

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, cond: bool) -> void:
	if cond:
		print("PASS: ", label)
	else:
		print("FAIL: ", label)
		failures += 1


func _make_console(lower: Array) -> Control:
	var c: Control = CONSOLE.new()
	root.add_child(c)
	await process_frame
	await process_frame
	c.setup(0, lower)
	await process_frame
	return c


func _green_lower() -> Array:
	var arr: Array = []
	for i in range(6):
		arr.append({"complete": true, "flaw": false})
	return arr


func _yellow_lower() -> Array:
	var arr: Array = _green_lower()
	arr[3] = {"complete": true, "flaw": true}
	return arr


func _red_lower() -> Array:
	var arr: Array = _green_lower()
	arr[2] = {"complete": false, "flaw": true}
	return arr


func _perfect_blocks() -> Array:
	return [
		{"type": "short", "duration": 1.2},
		{"type": "short", "duration": 1.2},
		{"type": "long", "duration": 3.6},
		{"type": "gap", "duration": 6.0},
	]


func _run() -> void:
	# ===== 场景 A：全绿 + 完美参数，完整跑通 =====
	var c: Control = await _make_console(_green_lower())
	_check("A 全绿无红", not c.has_red())
	_check("A 全绿无黄", not c.has_yellow())
	c.state.inspection.done = true
	c.state.pattern.blocks = _perfect_blocks()
	_check("A 正确灯质", c.pattern_correct())
	_check("A 暗间隔不临界", not c.gap_critical())
	c.state.pattern.confirmed = true
	c.state.bearing.angle = 45.0
	c.state.bearing.weight = 52.0
	c._save_bearing()
	_check("A 方位配重合格", c.bearing_correct())
	_check("A 海面条件满足", c.sea_conditions_met())
	_check("A 完美评价", c.evaluate_perfect())
	# 让界面实际显示并跑帧，验证 _draw/_process 不崩溃
	c.show()
	for i in range(120):
		await process_frame
	c.state.ignition.test_on = true
	for i in range(420):
		await process_frame
	_check("A 收到稳定回闪", c.state.sea.response_stable)
	c.state.ignition.main_lit = true
	for i in range(400):
		await process_frame
	_check("A 船只返航", c.state.sea.returning)
	var finish_box := [false]
	c.finished.connect(func(_r) -> void: finish_box[0] = true, CONNECT_ONE_SHOT)
	c.state.ignition.lever = 1.0
	c.try_finish()
	_check("A 触发通关", finish_box[0])
	_check("A 完美通关", bool(c.state.perfect))
	c.queue_free()
	await process_frame

	# ===== 场景 B：黄瑕疵 + 合格参数 → 普通通关 =====
	var b: Control = await _make_console(_yellow_lower())
	_check("B 检测到黄", b.has_yellow())
	_check("B 无红", not b.has_red())
	b.state.inspection.done = true
	b.state.pattern.blocks = _perfect_blocks()
	b.state.pattern.confirmed = true
	b.state.bearing.angle = 45.0
	b.state.bearing.weight = 52.0
	b._save_bearing()
	_check("B 海面条件满足", b.sea_conditions_met())
	_check("B 非完美", not b.evaluate_perfect())
	b.queue_free()
	await process_frame

	# ===== 场景 C：红故障 → 锁死 =====
	var r: Control = await _make_console(_red_lower())
	_check("C 检测到红", r.has_red())
	_check("C 海面条件不满足", not r.sea_conditions_met())
	r.queue_free()
	await process_frame

	# ===== 场景 D：错误灯质序列 / 时长 =====
	var d: Control = await _make_console(_green_lower())
	d.state.inspection.done = true
	# 顺序错误
	d.state.pattern.blocks = [
		{"type": "long", "duration": 3.6},
		{"type": "short", "duration": 1.2},
		{"type": "short", "duration": 1.2},
		{"type": "gap", "duration": 6.0},
	]
	_check("D 顺序错误被识别", not d.pattern_correct())
	# 短闪拉太长
	d.state.pattern.blocks = [
		{"type": "short", "duration": 1.2},
		{"type": "short", "duration": 2.4},
		{"type": "long", "duration": 3.6},
		{"type": "gap", "duration": 6.0},
	]
	_check("D 短闪过长被识别", not d.pattern_correct())
	# 暗间隔临界
	d.state.pattern.blocks = [
		{"type": "short", "duration": 1.2},
		{"type": "short", "duration": 1.2},
		{"type": "long", "duration": 3.6},
		{"type": "gap", "duration": 3.8},
	]
	_check("D 暗间隔临界警告", d.gap_critical())
	_check("D 临界仍属有效序列", d.pattern_correct())
	d.queue_free()
	await process_frame

	# ===== 场景 E：方位/配重边界 =====
	var e: Control = await _make_console(_green_lower())
	e.state.bearing.angle = 130.0
	e.state.bearing.weight = 90.0
	_check("E 指向礁石判定", e.sea_page.bearing_in_rock())
	_check("E 配重过快不合格", not e.bearing_correct())
	e.state.bearing.angle = 45.0
	e.state.bearing.weight = 20.0
	_check("E 配重过慢不合格", not e.bearing_correct())
	e.queue_free()
	await process_frame

	print("TOP_FLOOR_TEST_DONE failures=", failures)
	quit(1 if failures > 0 else 0)
