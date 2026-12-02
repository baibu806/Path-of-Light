extends SceneTree

var game: Node2D
var output_dir := "D:/遗迹光路/修复后截图/"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(output_dir)
	game = load("res://scenes/lighthouse_game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var total_shots := 0
	for floor_index in range(7):
		game._set_floor_completed_count(floor_index, 0)
		game._load_floor(floor_index)
		await process_frame
		await process_frame
		var task_count: int = game.floors[floor_index].tasks.size()
		for task_index in range(task_count):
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
				var filename := "f%02d_t%02d_s%02d.png" % [floor_index + 1, task_index + 1, stage]
				img.save_png(output_dir + filename)
				total_shots += 1
			game._close_challenge()
			await process_frame
	game.ambient.stop()
	game.sfx.stop()
	game.ambient.stream = null
	game.sfx.stream = null
	game.queue_free()
	await process_frame
	print("ALL_PANELS_CAPTURED shots=", total_shots)
	quit()
