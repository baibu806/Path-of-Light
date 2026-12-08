extends SceneTree

var failures := 0
var panel: Panel


func _initialize() -> void:
	_run.call_deferred()


func _assert(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		print("FAIL: ", label)
		failures += 1


func _run() -> void:
	var GD: Node = root.get_node("GameData")
	panel = load("res://scenes/RepairLogPanel.tscn").instantiate()
	root.add_child(panel)
	await process_frame
	await process_frame

	GD.set("completed_levels", [1, 2, 3, 4, 5, 6, 7])
	GD.set("current_level", 7)

	# 情况A：普通通关 + 瑕疵 + 漂移
	GD.set("top_floor_record", {
		"perfect": false,
		"flaw": true,
		"drift": true,
		"params": {
			"blocks": [
				{"type": "short", "duration": 1.2},
				{"type": "short", "duration": 1.3},
				{"type": "long", "duration": 3.6},
				{"type": "gap", "duration": 5.9},
			],
			"weight": 52.0,
			"shake": 0.32,
		},
	})
	panel.refresh_log()
	await process_frame
	var ta: String = panel._top_record_text()
	_assert(ta.contains("普通通关"), "A 普通通关结论")
	_assert(ta.contains("黄色隐患备注"), "A 黄色隐患备注")
	_assert(ta.contains("光束漂移扰动"), "A 光束漂移备注")
	_assert(ta.contains("塔顶观测笔记"), "A 观测笔记标题")
	_assert(ta.contains("短闪") and ta.contains("长闪") and ta.contains("暗间隔"), "A 块类型")
	_assert(ta.contains("配重档位：52.0"), "A 配重档位")
	_assert(ta.contains("光束抖动等级：0.32"), "A 抖动等级")

	# 情况B：完美通关
	GD.set("top_floor_record", {
		"perfect": true,
		"flaw": false,
		"drift": false,
		"params": {
			"blocks": [
				{"type": "short", "duration": 1.2},
				{"type": "short", "duration": 1.2},
				{"type": "long", "duration": 3.6},
				{"type": "gap", "duration": 6.0},
			],
			"weight": 52.0,
			"shake": 0.27,
		},
	})
	panel.refresh_log()
	await process_frame
	var tb: String = panel._top_record_text()
	_assert(tb.contains("完美通关"), "B 完美通关结论")
	_assert(not tb.contains("黄色隐患备注"), "B 无隐患备注")
	_assert(not tb.contains("光束漂移扰动"), "B 无漂移备注")

	panel.queue_free()
	await process_frame
	print("MANUAL_RECORD_TEST_DONE failures=", failures)
	quit(1 if failures > 0 else 0)
