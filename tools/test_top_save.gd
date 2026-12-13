extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _assert(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		print("FAIL: ",label)
		failures += 1


func _make_game() -> Node2D:
	var g: Node2D = load("res://scenes/lighthouse_game.tscn").instantiate()
	root.add_child(g)
	return g


func _cleanup(g: Node2D) -> void:
	g.ambient.stop()
	g.sfx.stop()
	g.ambient.stream = null
	g.sfx.stream = null
	g.queue_free()


func _run() -> void:
	# ---- 第一局：推进到灯质+图纸已保存，未通关 ----
	var g := _make_game()
	await process_frame
	await process_frame
	for f in range(6):
		g._set_floor_completed_count(f, g._floor_task_count(f))
		g.medal_levels[f] = 2
		g.mistakes[f] = 0
	g._load_floor(6)
	g._open_top_console(0)
	await process_frame
	var tc = g.top_console
	tc.state.inspection.done = true
	# 灯质：标称四块
	tc.state.pattern.blocks = [
		{"type": "short", "duration": 1.2},
		{"type": "short", "duration": 1.2},
		{"type": "long", "duration": 3.6},
		{"type": "gap", "duration": 6.0},
	]
	tc.state.pattern.simulated = true
	tc.state.pattern.sim_ok = true
	tc.state.pattern.confirmed = true
	tc.state.pattern.locked = true
	# 方位配重
	tc.state.bearing.angle = 45.0
	tc.state.bearing.weight = 52.0
	tc._save_bearing()
	tc.current_view = 2
	tc.sea_page.drift_rolled = true
	tc.sea_page.drift_active = true
	tc.state.drift = true
	_assert(tc.pattern_correct(), "首局灯质正确")
	_assert(tc.bearing_correct(), "首局方位正确")
	_assert(not g._floor_complete(6), "首局尚未通关")

	var saved: Dictionary = g.export_state()
	_cleanup(g)
	await process_frame
	await process_frame

	# ---- 第二局：读档恢复 ----
	var g2 := _make_game()
	await process_frame
	await process_frame
	g2.import_state(saved)
	await process_frame
	await process_frame
	var tc2 = g2.top_console
	_assert(bool(tc2.state.inspection.done), "读档巡检完成恢复")
	_assert(bool(tc2.state.pattern.confirmed), "读档灯质确认恢复")
	_assert(tc2.state.pattern.blocks.size() == 4, "读档四块恢复")
	_assert(bool(tc2.state.bearing.saved), "读档图纸保存恢复")
	_assert(absf(float(tc2.state.bearing.angle) - 45.0) < 0.01, "读档方位角恢复")
	_assert(absf(float(tc2.state.bearing.weight) - 52.0) < 0.01, "读档配重恢复")
	_assert(tc2.current_view == 2, "读档当前标签恢复")
	_assert(not g2._floor_complete(6), "读档后仍未通关")
	_assert(tc2.sea_conditions_met(), "读档后海面条件仍成立")
	_assert(tc2.sea_page.drift_rolled and tc2.sea_page.drift_active, "读档保留海面漂移")
	tc2.state.ignition.main_lit = true
	tc2.state.ignition.lever = 1.0
	tc2.try_finish()
	var finished_save: Dictionary = g2.export_state()
	g2._reset_floor()
	_assert(not tc2.tabs[3].lever_locked and not tc2.done_emitted, "重置塔顶后可以再次点火")
	_assert(not tc2.sea_page.drift_rolled, "重置后清除漂移记录")
	g2.import_state(finished_save)
	var record: Dictionary = root.get_node("GameData").top_floor_record
	_assert(record.get("drift", false) and record.params.blocks.size() == 4, "读档重建塔顶日志")

	_cleanup(g2)
	await process_frame
	print("TOP_SAVE_TEST_DONE failures=", failures)
	quit(1 if failures > 0 else 0)
