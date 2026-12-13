extends SceneTree

const Capture := preload("res://tools/capture_output.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game: Node2D = load("res://scenes/lighthouse_game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var marks := [[1100,520],[1120,590],[1120,475],[1135,550],[1100,590],[1100,560],[1060,680]]
	for i in range(7):
		game._load_floor(i)
		game.player.position = game._vector_from_array(marks[i])
		assert(game._walkable(game.player.position),"blocked note %d" % i)
		await process_frame
		if "--preview" in OS.get_cmdline_user_args() and i in [1,4]:
			await RenderingServer.frame_post_draw
			Capture.save(root.get_texture().get_image(), "room_%d.png" % (i+1))
		game._read_note()
		assert(game.note_overlay.visible and game.working,"note %d" % i)
		game._close_note()
		assert(not game.working)
	var saved: Dictionary = game.export_state()
	game.notes_found = 0
	game.import_state(JSON.parse_string(JSON.stringify(saved)))
	assert(game.notes_found == 127)
	saved.erase("keeper_notes")
	game.import_state(saved)
	assert(game.notes_found == 0)
	game._load_floor(1)
	game._open_challenge(1)
	var pipe: Control = game.challenge_art_overlay.pipe_network
	pipe._change_route()
	if "--preview" in OS.get_cmdline_user_args():
		await create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		Capture.save(root.get_texture().get_image(), "room_pipe.png")
	assert(not pipe.inspect_network().success)
	pipe.pieces[Vector2i(0,2)] = 3
	pipe.pieces[Vector2i(1,2)] = 10
	pipe.pieces[Vector2i(2,2)] = 9
	assert(pipe.inspect_network().success)
	pipe.pieces[Vector2i(1,2)] = 11
	assert(not pipe.inspect_network().success)
	pipe.pieces[Vector2i(1,1)] = 4
	assert(pipe.inspect_network().success)
	pipe._change_route()
	assert(not pipe.inspect_network().success)
	game._close_challenge()
	game._load_floor(2)
	game._open_challenge(1)
	var circuit: Control = game.challenge_art_overlay.circuit_network
	circuit.wires = [[0,4],[5,1]]
	circuit.fuse_installed = true
	circuit.switch_on = true
	circuit._test_circuit()
	assert(not circuit.switch_on and not circuit.fuse_installed and circuit.spark > 0)
	game._close_challenge()
	game._load_floor(3)
	game._open_challenge(1)
	var gears: Control = game.challenge_art_overlay.gear_train
	gears.slots = [0,1,2]
	gears.start_test()
	gears._process(0.75)
	assert(gears.belt_angle > 0)
	game._close_challenge()
	assert(not gears.running)
	await create_timer(0.52).timeout
	assert(game.world_camera.zoom.is_equal_approx(game.overview))
	print("LIGHTHOUSE_DETAILS_OK")
	quit()
