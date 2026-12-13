extends SceneTree

const Capture := preload("res://tools/capture_output.gd")
var game: Node2D
var total_shots := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var single := not args.is_empty()
	var floor_id := -1
	var task_id := -1
	game = load("res://scenes/lighthouse_game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	if single:
		var parts := args[0].split(":")
		if parts.size() == 2:
			floor_id = parts[0].to_int() - 1
			task_id = parts[1].to_int() - 1
		if floor_id < 0 or floor_id >= game.floors.size() or task_id < 0 or task_id >= game._floor_task_count(floor_id):
			push_error("Use -- floor:task, starting at 1")
			quit(1)
			return
	for index in range(game.floors.size()):
		if single and index != floor_id:
			continue
		if index == 6:
			game._debug_top()
		else:
			game._load_floor(index)
		await process_frame
		for task in range(game._floor_task_count(index)):
			if single and task != task_id:
				continue
			if not await _capture_task(index, task):
				quit(1)
				return
	game.queue_free()
	await process_frame
	print("VERIFY_ONE_DONE" if single else "ALL_PANELS_CAPTURED", " shots=", total_shots)
	quit()


func _capture_task(index: int, task: int) -> bool:
	# The four top-floor tabs share a console. There are only two world positions.
	if index == 6:
		game._open_top_console(task)
	else:
		game.player.position = game._vector_from_array(game.spacious_geometry.floors[index].service[task])
		game._open_challenge(task)
		await game.panel_tween.finished
	var steps: int = 0 if index == 6 else game.repair_interaction.done_flags.size()
	var art = game.challenge_art_overlay
	if index < 6 and (art.optics.visible or art.pipe_network.visible or art.gear_train.visible or art.circuit_network.visible):
		steps = 0
	for stage in range(steps + 1):
		for i in range(steps):
			game.repair_interaction.done_flags[i] = i < stage
		art.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var filename := "panels/f%02d_t%02d_s%02d.png" % [index + 1, task + 1, stage]
		if Capture.save(root.get_texture().get_image(), filename) != OK:
			return false
		total_shots += 1
	if index == 6:
		game._on_top_console_closed()
	else:
		game._close_challenge()
	return true
