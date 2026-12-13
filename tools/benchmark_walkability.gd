extends SceneTree

# Same deterministic samples on all seven floors. Exclude scene loading from timings.
func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var game = load("res://scenes/lighthouse_game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var samples := PackedVector2Array()
	for y in range(270, 1086, 14):
		for x in range(80, 1448, 14):
			samples.append(Vector2(x, y))
	var passes: Array[int] = [0, 0, 0]
	var results := PackedByteArray()
	for floor_id in range(game.floors.size()):
		game._load_floor(floor_id)
		for i in range(passes.size()):
			var start := Time.get_ticks_usec()
			for point in samples:
				var valid: bool = game._walkable(point)
				if i == 0:
					results.append(int(valid))
			passes[i] += Time.get_ticks_usec() - start
	passes.sort()
	print("WALK_BENCH samples=%d signature=%d median_us=%d" % [results.size(), hash(results), passes[1]])
	game.queue_free()
	await process_frame
	quit()
