extends SceneTree

const Capture := preload("res://tools/capture_output.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var bench := preload("res://scripts/optical_bench.gd").new()
	root.add_child(bench)
	bench.size = Vector2(724,724)
	bench.reset(true)
	assert(not bench.trace().hit)
	bench.size = Vector2(900,600)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = bench.panel(bench.HUBS[0])
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		bench._gui_input(event)
	assert(bench.angles[0] == 90)
	bench.size = Vector2(724,724)
	bench.angles = [135,135,45]
	assert(not bench.trace().hit, "The baffle should block the lower path")
	bench.rail_y = 260
	assert(bench.trace().hit)
	assert(bench.trace().path[-1].distance_to(bench.TARGET) < 0.01)
	await preview(bench,"mirrors")
	bench.angles[1] = 120
	assert(not bench.trace().hit)
	bench.reset(false)
	assert(not bench.locked and not bench.diverging)
	await preview(bench,"lens")
	bench.positions = [210.0,310.0]
	assert(absf(bench.ray(60)[3].y - bench.AXIS) > 3)
	bench.diverging = true
	for h in [-60, -30, 0, 30, 60]:
		assert(is_equal_approx(bench.ray(h)[3].y, bench.AXIS))
	await preview(bench,"focus")
	bench.positions[1] += 40
	assert(absf(bench.ray(60)[3].y - bench.AXIS) > 3)
	if "--preview" in OS.get_cmdline_user_args():
		bench.hide()
		for puzzle in ["pipe_network","circuit_network","gear_train_puzzle"]:
			var control: Control = load("res://scripts/" + puzzle + ".gd").new()
			root.add_child(control)
			control.reset()
			await preview(control,puzzle)
			if puzzle == "pipe_network":
				for gap in control.GAPS:
					control.pieces[gap] = control._best_orientation(gap,3)
				control.check_network()
				control._process(0.4)
				await preview(control,"pipe_flow")
			elif puzzle == "gear_train_puzzle":
				control.slots = [0,1,2]
				control.start_test()
				control._process(0.75)
				await preview(control,"gear_running")
			elif puzzle == "circuit_network":
				control.wires = [[0,2],[3,4],[5,6],[7,1]]
				control.fuse_installed = true
				control.switch_on = true
				control._test_circuit()
				control._process(0.35)
				await preview(control,"circuit_lit")
			control.hide()
	print("OPTICAL_BENCH_OK")
	quit()

func preview(bench: Control, label: String) -> void:
	if not "--preview" in OS.get_cmdline_user_args():
		return
	root.content_scale_size = Vector2i(724,724)
	root.size = Vector2i(724,724)
	bench.size = Vector2(724,724)
	await process_frame
	await RenderingServer.frame_post_draw
	Capture.save(root.get_texture().get_image(), "preview_" + label + ".png")
