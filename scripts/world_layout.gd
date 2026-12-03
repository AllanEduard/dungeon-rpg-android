extends RefCounted

var doors: Array[Vector2] = []
var gate: Vector2
var village_size: Vector2
var village_bounds: Rect2
var room_bounds: Rect2
var village_obstacles: Array[Rect2] = []
var interiors: Array = []
var counters: Array[Rect2] = []

func _init() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	village_size = Vector2(plan.village_size[0], plan.village_size[1])
	village_bounds = rect_from(plan.village_bounds)
	room_bounds = rect_from(plan.room_bounds)
	for index in plan.doors.size():
		var at: Array = plan.doors[index]
		doors.append(Vector2(at[0], at[1]))
		var size: Array = plan.building_sizes[index]
		village_obstacles.append(Rect2(at[0] - size[0] * 0.5, at[1] - size[1] + 8, size[0], size[1] - 9))
	for prop in plan.village_props:
		village_obstacles.append(rect_from(prop[1]))
	gate = Vector2(plan.gate[0], plan.gate[1])
	village_obstacles.append(Rect2(gate.x - 66, gate.y - 95, 132, 87))
	for furniture in plan.interiors:
		var obstacles: Array[Rect2] = []
		for prop in furniture:
			obstacles.append(rect_from(prop[1]))
		counters.append(obstacles.back())
		interiors.append(obstacles)

static func rect_from(values: Array) -> Rect2:
	return Rect2(values[0], values[1], values[2], values[3])

func walkable(position: Vector2, limits: Rect2, obstacles: Array[Rect2]) -> bool:
	if not limits.has_point(position):
		return false
	for prop in obstacles:
		if prop.grow(4).has_point(position):
			return false
	return true

func village_camera(target: Vector2, viewport_size: Vector2) -> Vector2:
	var radius := viewport_size * 0.5
	return Vector2(
		clampf(target.x, radius.x, village_size.x - radius.x) if viewport_size.x <= village_size.x else village_size.x * 0.5,
		clampf(target.y, radius.y, village_size.y - radius.y) if viewport_size.y <= village_size.y else village_size.y * 0.5
	)
