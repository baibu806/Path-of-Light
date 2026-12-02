extends SceneTree

var game: Node2D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	assert(args.size() >= 1, "用法: -- floor:task")
	var parts := args[0].split(":")
	var floor_index := int(parts[0]) - 1
	var task_index := int(parts[1]) - 1
	var out_dir := "D:/遗迹光路/修复验证/"
	DirAccess.make_dir_recursive_absolute(out_dir)
	game = load("res://scenes/lighthouse_game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._set_floor_completed_count(floor_index, 0)
	game._load_floor(floor_index)
	await process_frame
	game.player.position = game._vector_from_array(
		game.spacious_geometry.floors[floor_index].service[task_index])
	game._open_challenge(task_index)
	await process_frame
	await process_frame
	var step_count: int = game.repair_interaction.done_flags.size()
	var phases: int = step_count + 1 if step_count > 0 else 1
	for stage in range(phases):
		for i in range(step_count):
			game.repair_interaction.done_flags[i] = i < stage
		game.challenge_art_overlay.queue_redraw()
		await process_frame
		await process_frame
		var img := root.get_texture().get_image()
		img.save_png("%sverify_f%02d_t%02d_s%02d.png" % [out_dir, floor_index + 1, task_index + 1, stage])
	game.ambient.stop()
	game.sfx.stop()
	game.ambient.stream = null
	game.sfx.stream = null
	game.queue_free()
	await process_frame
	print("VERIFY_ONE_DONE")
	quit()
