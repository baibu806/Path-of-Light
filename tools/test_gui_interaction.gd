extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _assert(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		print("FAIL: ", label)
		failures += 1


func _mb(pos: Vector2, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = pos
	e.pressed = pressed
	return e


func _mm(pos: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = pos
	return e


func _run() -> void:
	var g: Node2D = load("res://scenes/lighthouse_game.tscn").instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	for f in range(6):
		g._set_floor_completed_count(f, g._floor_task_count(f))
		g.medal_levels[f] = 2
	g._load_floor(6)
	g._open_top_console(0)
	await process_frame
	var tc = g.top_console
	tc.state.inspection.done = true

	# ---- 灯质：从素材栏拖一个短闪到编排槽 ----
	var pat: Control = tc.tabs[1]
	tc.current_view = 1
	tc._refresh_view()
	pat._gui_input(_mb(Vector2(115, 390), true))
	pat._gui_input(_mm(Vector2(200, 120)))
	_assert(pat.drag_mode == "new", "灯质进入拖拽态")
	pat._gui_input(_mb(Vector2(200, 120), false))
	_assert(tc.state.pattern.blocks.size() == 1, "拖入一个闪光块")
	_assert(str(tc.state.pattern.blocks[0].type) == "short", "拖入的是短闪")

	# ---- 方位：圆盘旋转 ----
	var bs: Control = tc.tabs[2]
	tc.current_view = 2
	tc._refresh_view()
	bs._gui_input(_mb(Vector2(340, 200), true))
	bs._gui_input(_mm(Vector2(400, 200)))
	_assert(bs.dragging_dial, "方位盘进入拖拽")
	_assert(float(tc.state.bearing.angle) > 0.0, "方位角发生变化")
	bs._gui_input(_mb(Vector2(400, 200), false))
	# 配重滑块：拖到 frac=0.2
	bs._gui_input(_mb(Vector2(800, 343), true))
	bs._gui_input(_mm(Vector2(800, 343)))
	_assert(bs.dragging_weight, "配重进入拖拽")
	_assert(absf(float(tc.state.bearing.weight) - 20.0) < 0.5, "配重被设为约20")
	bs._gui_input(_mb(Vector2(800, 343), false))

	# ---- 点火：控制杆拖到底 ----
	var ig: Control = tc.tabs[3]
	tc.state.ignition.main_lit = true
	tc.state.sea.returning = true
	tc.current_view = 3
	tc._refresh_view()
	ig._gui_input(_mb(Vector2(935, 110), true))
	ig._gui_input(_mm(Vector2(935, 560)))
	_assert(ig.lever_dragging, "控制杆进入拖拽")
	ig._gui_input(_mb(Vector2(935, 560), false))
	_assert(absf(float(tc.state.ignition.lever) - 1.0) < 0.01, "控制杆拉到底")
	_assert(tc.done_emitted, "控制杆拉到底触发通关")

	g.ambient.stop()
	g.sfx.stop()
	g.ambient.stream = null
	g.sfx.stream = null
	g.queue_free()
	await process_frame
	print("GUI_INTERACTION_TEST_DONE failures=", failures)
	quit(1 if failures > 0 else 0)
