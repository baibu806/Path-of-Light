extends RefCounted

# Only finite numeric JSON values are safe to use as counts or indices.
static func number(value: Variant, fallback := 0) -> int:
	if typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)):
		return int(value)
	return fallback


static func _at(values: Variant, index: int) -> Variant:
	if values is Array and index < values.size():
		return values[index]
	return null


# Rebuild each row to its current task count. Retain non-sequential v2 flags,
# falling back to v1 counts only when an entire row of flags is unavailable.
static func decode(data: Dictionary, floors: Array, tool_count: int) -> Dictionary:
	var tool := number(data.get("equipped_tool"), -1)
	var result := {
		"task_done": [], "progress": [], "medal_levels": [], "mistakes": [],
		"keeper_notes": maxi(0, number(data.get("keeper_notes"))) & ((1 << floors.size()) - 1),
		"equipped_tool": tool if tool >= 0 and tool < tool_count else -1,
		"floor_index": clampi(number(data.get("floor_index")), 0, floors.size() - 1),
	}
	for floor_id in range(floors.size()):
		var flags: Variant = _at(data.get("task_done"), floor_id)
		var count := number(_at(data.get("progress"), floor_id))
		var row: Array[bool] = []
		for task in range(floors[floor_id].tasks.size()):
			if flags is Array:
				var value: Variant = _at(flags, task)
				row.append(value if value is bool else number(value) == 1)
			else:
				row.append(task < count)
		var done := row.count(true)
		var errors := maxi(0, number(_at(data.get("mistakes"), floor_id)))
		var medal := number(_at(data.get("medal_levels"), floor_id))
		if done < row.size():
			medal = 0
		elif medal not in [1, 2]:
			medal = 2 if errors == 0 else 1
		result.task_done.append(row)
		result.progress.append(done)
		result.mistakes.append(errors)
		result.medal_levels.append(medal)
	return result
