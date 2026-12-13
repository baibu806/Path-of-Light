extends SceneTree

const ORIGINAL := preload("res://assets/characters/main_character_sprite_frames.tres")
const ALIGNED := preload("res://scripts/scene_aligned_character.gd")


func _initialize() -> void:
	var frames: SpriteFrames = ALIGNED.build_frames(ORIGINAL)
	for name in [&"walk_front", &"walk_side", &"walk_back"]:
		var count := 4 if name == &"walk_side" else 8
		if frames.get_frame_count(name) != count:
			push_error("Expected %d authored frames for %s" % [count,name])
			quit(1)
			return
		if not frames.get_animation_loop(name):
			push_error("Walk animation must loop: " + String(name))
			quit(1)
			return
		for index in range(count):
			var texture := frames.get_frame_texture(name, index)
			if texture == null or texture.get_size() != Vector2(512, 768):
				push_error("Wrong cell dimensions: %s frame %d" % [name, index])
				quit(1)
				return
		print("CHARACTER_WALK_OK %s frames=%d fps=%.1f" % [name,count, frames.get_animation_speed(name)])
	for name in [&"manual_front", &"repair_front", &"success_front", &"failure_front"]:
		var count := 6 if name == &"repair_front" else 4
		if frames.get_frame_count(name) != count:
			push_error("Expected %d action poses for %s" % [count,name])
			quit(1)
			return
		for index in range(count):
			var texture := frames.get_frame_texture(name, index)
			if texture == null or texture.get_size() != Vector2(512, 768):
				push_error("Wrong action cell dimensions: %s frame %d size=%s" % [name, index, texture.get_size() if texture != null else Vector2.ZERO])
				quit(1)
				return
		print("CHARACTER_ACTION_OK %s frames=%d fps=%.1f" % [name,count, frames.get_animation_speed(name)])
	quit()
