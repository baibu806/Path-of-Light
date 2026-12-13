extends SceneTree

const Capture := preload("res://tools/capture_output.gd")

func _initialize() -> void:
	run.call_deferred()

func click(point: Vector2) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame

func shot(label: String) -> void:
	if "--preview" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		Capture.save(root.get_texture().get_image(), "keeper_" + label + ".png")

func run() -> void:
	root.content_scale_size = Vector2i(1536,1024)
	root.size = Vector2i(1536,1024)
	var game = load("res://scenes/lighthouse_game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for i in range(7):
		assert(not game.medal_icons[i].get_meta("lit"))
	game.import_state({"progress":[3,3,1,0,0,0,0],"mistakes":[1,0,0,0,0,0,0],"floor_index":2,"keeper_notes":5})
	assert(game.medal_levels == [1,2,0,0,0,0,0])
	assert(game.medal_icons[0].texture.resource_path.ends_with("illuminated.png"))
	assert(not game.medal_icons[2].get_meta("lit"))
	await click(Vector2(245,940))
	assert(game.dock.equipped == 2)
	await shot("hud")
	await click(Vector2(1290,940))
	assert(game.bag.visible and game.working)
	await shot("bag")
	await click(Vector2(670,775))
	assert(game.bag.selected == 7)
	await shot("page")
	await click(Vector2(470,364))
	await click(Vector2(760,676))
	assert(not game.bag.visible and not game.working and game.dock.equipped == 0)
	var saved: Dictionary = game.export_state()
	game._equip_tool(4)
	game.import_state(JSON.parse_string(JSON.stringify(saved)))
	assert(game.dock.equipped == 0 and game.notes_found == 5)
	await click(Vector2(1200,937))
	assert(game.repair_log.visible and game.working)
	game.repair_log.hide()
	assert(not game.working)
	await click(Vector2(1380,937))
	assert(game.floor_map_overlay.visible)
	game.toggle_floor_map(false)
	await click(Vector2(1470,940))
	assert(paused and game.local_pause.visible)
	await click(Vector2(760,510))
	assert(not paused)
	for key in [KEY_B,KEY_ESCAPE,KEY_4]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		root.push_input(event,true)
		await process_frame
		assert(game.bag.visible == (key == KEY_B))
	assert(game.dock.equipped == 3)
	game._debug_top()
	game._on_top_finished({"perfect":false})
	for icon in game.medal_icons:
		assert(icon.get_meta("lit"))
	game._reset_floor()
	assert(not game.medal_icons[6].get_meta("lit"))
	print("KEEPER_BAG_OK")
	quit()
