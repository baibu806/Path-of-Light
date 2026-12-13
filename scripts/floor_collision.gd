extends RefCounted

# These polygons are immutable for the lifetime of the floor. Both damaged and
# repaired artwork use the same walkable space and two-boot footprint.
var footprint: PackedVector2Array
var outline: PackedVector2Array
var obstacles: Array[PackedVector2Array] = []
var obstacle_bounds: Array[Rect2] = []
var foot_bounds: Rect2


func _init(geometry: Dictionary, feet: PackedVector2Array) -> void:
	footprint = feet
	foot_bounds = _bounds(feet)
	outline = polygon(geometry.walk)
	for vertices in geometry.blocked_polygons:
		var shape := polygon(vertices)
		obstacles.append(shape)
		obstacle_bounds.append(_bounds(shape))


static func polygon(vertices: Array) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for vertex in vertices:
		shape.append(Vector2(vertex[0], vertex[1]))
	return shape


static func _bounds(shape: PackedVector2Array) -> Rect2:
	var rect := Rect2(shape[0], Vector2.ZERO)
	for vertex in shape:
		rect = rect.expand(vertex)
	return rect


func walkable(point: Vector2) -> bool:
	var foot := Transform2D(0.0, point) * footprint
	for i in range(foot.size()):
		if not Geometry2D.is_point_in_polygon(foot[i], outline):
			return false
		var midpoint := (foot[i] + foot[(i + 1) % foot.size()]) * 0.5
		if not Geometry2D.is_point_in_polygon(midpoint, outline):
			return false
	var box := Rect2(point + foot_bounds.position, foot_bounds.size)
	for i in range(obstacles.size()):
		# Touching bounds still need the original exact polygon test.
		if box.intersects(obstacle_bounds[i], true):
			if not Geometry2D.intersect_polygons(foot, obstacles[i]).is_empty():
				return false
	return true
