extends SceneTree

const Store := preload("res://scripts/save_store.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	# No writes to the player's profile, even when run outside the test runner.
	var path := "res://.godot/test_recovery_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var store := Store.new(path)
	var legacy := {"progress": [3, 1, 0, 0, 0, 0, 0], "floor_index": 1}
	assert(store.read().is_empty())
	var initial_error := store.write(legacy, -15.0)
	if initial_error != OK:
		push_error("Test save failed at %s (%s)" % [ProjectSettings.globalize_path(path), error_string(initial_error)])
		quit(1)
		return
	assert(not legacy.has("master_volume_db"))
	assert(store.read().master_volume_db == -15.0)
	assert(store.write({"progress": [3, 2, 0, 0, 0, 0, 0]}, -12.0) == OK)
	assert(store.read().progress[1] == 2)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	assert(store.read().progress[1] == 1)
	assert(store.write({}, -8.0) == ERR_FILE_CORRUPT)
	assert(store.write({"progress": [null], "task_done": [["bad"]]}, -8.0) == ERR_FILE_CORRUPT)
	assert(store.read().progress[1] == 1)
	assert(store.write(legacy, -12.0) == OK)
	assert(store.read().master_volume_db == -12.0)
	assert(Store.new("").write(legacy, -15.0) == OK)
	assert(Store.new("").read().is_empty())

	var game = load("res://scenes/lighthouse_game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.import_state(store.read())
	assert(game.progress == legacy.progress)
	assert(game.medal_levels == [2, 0, 0, 0, 0, 0, 0])
	assert(game._is_task_done(1, 0) and not game._is_task_done(1, 1))
	var partial := {
		"floor_index": null, "equipped_tool": 9, "keeper_notes": -1,
		"task_done": [[false, true], null, [true, false, false, true]],
		"mistakes": [-1, "bad"], "medal_levels": [2, 2],
		"top_floor": {"current_view": -4, "drift_rolled": "bad", "state": {
			"pattern": {"blocks": [null, {}, {"type":"long", "duration":3.6}], "locked": true},
			"bearing": {"weight": 52.0, "saved_weight": 453.0},
			"ignition": {"precharge": -1.0}, "inspection": {"statuses": [], "running": true}
		}},
	}
	game.import_state(partial)
	assert(game.progress == [1, 0, 1, 0, 0, 0, 0])
	assert(game.floor_index == 0 and game.medal_levels[0] == 0)
	assert(game.dock.equipped == -1 and game.notes_found == 0)
	assert(game.mistakes[0] == 0 and game.mistakes[1] == 0)
	assert(game.task_done[0] == [false, true, false])
	assert(game.task_done[2] == [true, false, false])
	var console = game.top_console
	assert(console.state.bearing.angle == 200 and console.state.bearing.weight == 52)
	assert(console.state.bearing.saved_weight == 100 and console.state.ignition.precharge == 0)
	assert(not console.sea_page.drift_rolled)
	assert(console.state.inspection.statuses.size() == 6 and not console.state.inspection.running)
	assert(console.state.pattern.blocks.size() == 1 and not console.state.pattern.locked)
	var snapshot: Dictionary = game.export_state()
	snapshot.task_done[0][1] = false
	assert(game._is_task_done(0, 1))
	game.import_state(legacy)
	assert(console.state.pattern.blocks.is_empty())
	assert(console.state.bearing.weight == 18)
	game.queue_free()
	await process_frame
	var shell = load("res://scenes/game_shell.tscn").instantiate()
	shell.save_store = store
	root.add_child(shell)
	await shell._start_game(shell._read_save())
	assert(shell.game.progress == legacy.progress)
	assert(Store.new(path + ".bak").read().master_volume_db == -15.0)
	shell.game._equip_tool(3)
	assert(store.read().equipped_tool == 3)
	shell.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	print("SAVE_RECOVERY_OK")
	quit()
