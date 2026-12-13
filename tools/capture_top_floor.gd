extends SceneTree

var game: Node2D
const Capture := preload("res://tools/capture_output.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = load("res://scenes/lighthouse_game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	# 前六层标记为完美完成
	for f in range(6):
		game._set_floor_completed_count(f, game._floor_task_count(f))
		game.medal_levels[f] = 2
		game.mistakes[f] = 0
	# 进入第七层
	game._load_floor(6)
	await process_frame
	# 打开控制台
	game.player.position = game._vector_from_array(
		game.spacious_geometry.floors[6].service[0])
	game._open_top_console(0)
	await process_frame
	await process_frame

	var names := ["01_全塔巡检", "02_灯质设置", "03_方位配重", "04_点火控制", "05_海面观测"]
	for view in range(5):
		game.top_console.current_view = view
		game.top_console._refresh_view()
		for i in range(8):
			await process_frame
		var img := root.get_texture().get_image()
		if Capture.save(img, "top_floor/" + names[view] + ".png") != OK:
			quit(1)
			return
		print("saved ", names[view])

	# 场景内远离点位的画面（未打开 UI）
	game.player.position = Vector2(360, 400)
	game.top_console_armed = false
	game._on_top_console_closed()
	for i in range(5):
		await process_frame
	var img2 := root.get_texture().get_image()
	if Capture.save(img2, "top_floor/00_塔顶场景.png") != OK:
		quit(1)
		return

	game.ambient.stop()
	game.sfx.stop()
	game.ambient.stream = null
	game.sfx.stream = null
	game.queue_free()
	await process_frame
	print("CAPTURE_TOP_DONE")
	quit()
