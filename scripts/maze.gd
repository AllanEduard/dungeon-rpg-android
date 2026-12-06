class_name DungeonMaze
extends RefCounted

const COLUMNS := 6
const ROWS := 5
const SPACING := 13
const SIZE := 81
const ROOMS := 30
const REGULAR_RANGE := [Vector2i(75, 85), Vector2i(85, 95), Vector2i(95, 110), Vector2i(110, 125), Vector2i(125, 150)]
const MINION_RANGE := [Vector2i(6, 8), Vector2i(8, 12), Vector2i(12, 16), Vector2i(16, 20), Vector2i(20, 25)]
const TILE := 32
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var open := {}
var rooms: Array[Vector2i] = []
var entrance := Vector2i(7, 7)
var corridors: Array[Vector2i] = []
var arena := Rect2i()
var pillars: Array[Vector2i] = []
var arena_entry_direction := Vector2i.ZERO
var room_radii := {}
var boss := Vector2i.ZERO
var stairs := Vector2i.ZERO
var grid := AStarGrid2D.new()
var approach_grid := AStarGrid2D.new()

func _init(seed_value: int, floor_index: int, party_size: int = 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ (floor_index * 104729)
	var cell_stack: Array[Vector2i] = [Vector2i.ZERO]
	var visited := {Vector2i.ZERO: true}
	var depth := {Vector2i.ZERO: 0}
	var parents := {}
	var farthest := Vector2i.ZERO
	while not cell_stack.is_empty():
		var cell: Vector2i = cell_stack.back()
		var neighbors: Array[Vector2i] = []
		for direction in DIRECTIONS:
			var next: Vector2i = cell + direction
			if Rect2i(0, 0, COLUMNS, ROWS).has_point(next) and not visited.has(next):
				neighbors.append(next)
		if neighbors.is_empty():
			cell_stack.pop_back()
			continue
		var next: Vector2i = neighbors[rng.randi_range(0, neighbors.size() - 1)]
		visited[next] = true
		depth[next] = depth[cell] + 1
		parents[next] = cell
		if depth[next] > depth[farthest]:
			farthest = next
		_carve_connection(_center(cell), _center(next))
		cell_stack.append(next)
	boss = _center(farthest)
	stairs = boss + Vector2i(2, 1)
	arena_entry_direction = (Vector2i(parents[farthest]) - farthest).sign()
	var arena_radius := Vector2i(5, 4)
	if party_size >= 6:
		arena_radius += Vector2i(1, 1) if party_size < 16 else Vector2i(2, 2)
	arena = Rect2i(boss - arena_radius, arena_radius * 2 + Vector2i.ONE)
	for y in range(ROWS):
		for x in range(COLUMNS):
			var cell := Vector2i(x, y)
			var center := _center(cell)
			rooms.append(center)
			if center == boss:
				continue
			var radius := 3 if center == entrance or rng.randf() < 0.17 else 2
			room_radii[center] = radius
			carve(Rect2i(center - Vector2i.ONE * radius, Vector2i.ONE * (radius * 2 + 1)))
			carve_floor_room(center, radius, floor_index, (x + y) % 2 == 0)
	for index in range(4):
		var cell := Vector2i(rng.randi_range(0, COLUMNS - 2), rng.randi_range(0, ROWS - 2))
		var direction: Vector2i = DIRECTIONS[rng.randi_range(0, 1)]
		_carve_connection(_center(cell), _center(cell + direction))
	carve(arena)
	for offset in [Vector2i(-3, -2), Vector2i(3, -2), Vector2i(-3, 2), Vector2i(3, 2)]:
		var pillar: Vector2i = boss + offset
		pillars.append(pillar)
		open.erase(pillar)
	grid.region = Rect2i(0, 0, SIZE, SIZE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	grid.fill_solid_region(grid.region)
	for tile in open:
		grid.set_point_solid(tile, false)
	approach_grid.region = grid.region
	approach_grid.diagonal_mode = grid.diagonal_mode
	approach_grid.update()
	approach_grid.fill_solid_region(approach_grid.region)
	for tile in open:
		if not arena.has_point(tile):
			approach_grid.set_point_solid(tile, false)

var locations: Array[Vector2i] = []

func staging_tiles() -> Array[Vector2i]:
	if not locations.is_empty():
		return locations
	var direction := arena_entry_direction
	var length := (arena.size.x if direction.x != 0 else arena.size.y) / 2.0
	var first := boss + direction * ceili(length)
	var side := Vector2i(-direction.y, direction.x)
	for step in range(4):
		for offset in [0, 1, -1, 2, -2]:
			var tile: Vector2i = first + direction * step + side * offset
			if open.has(tile) and not arena.has_point(tile):
				locations.append(tile)
	return locations

func _center(cell: Vector2i) -> Vector2i:
	return entrance + cell * SPACING

func carve(bounds: Rect2i) -> void:
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			open[Vector2i(x, y)] = true

func carve_floor_room(center: Vector2i, radius: int, floor_index: int, horizontal: bool) -> void:
	# Keep the original spawn area and passages clear inside every room.
	var axis := Vector2i.RIGHT if horizontal else Vector2i.DOWN
	var side := Vector2i(axis.y, axis.x)
	match floor_index:
		0: # A collapsed side chamber in the goblin ruins.
			carve(Rect2i(center + axis * (radius + 1) - Vector2i.ONE, Vector2i(3, 3)))
		1: # Rounded burrows widen in all four directions.
			for direction in DIRECTIONS:
				var edge: Vector2i = center + direction * (radius + 1)
				var tangent := Vector2i(direction.y, direction.x)
				for step in range(1 - radius, radius):
					open[edge + tangent * step] = true
		2: # Long rectangular barracks.
			for end in [-1, 1]:
				for depth in [1, 2]:
					for offset in range(-radius, radius + 1):
						open[center + axis * end * (radius + depth) + side * offset] = true
		3: # Narrow prospecting galleries at opposite corners.
			for end in [-1, 1]:
				var mouth: Vector2i = center + (axis + side) * radius * end
				for depth in [1, 2]:
					open[mouth + axis * depth * end] = true
					open[mouth + axis * depth * end - side * end] = true
		4: # Four transepts give the sanctuary a cruciform plan.
			for direction in DIRECTIONS:
				var arm: Vector2i = center + direction * (radius + 1)
				carve(Rect2i(arm - Vector2i.ONE, Vector2i(3, 3)))

func _carve_connection(a: Vector2i, b: Vector2i) -> void:
	var direction := (b - a).sign()
	var width := Vector2i(-direction.y, direction.x)
	var tile := a
	var midpoint := a + direction * 6
	if not corridors.has(midpoint):
		corridors.append(midpoint)
	while tile != b:
		open[tile] = true
		open[tile + width] = true
		tile += direction

func room_spawn_tiles(center: Vector2i) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	var radius: int = room_radii[center]
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			if x != 0 or y != 0:
				candidates.append(center + Vector2i(x, y))
	return candidates

func minion_tiles() -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	var large := arena.size.x > 11
	for y in range(arena.position.y - boss.y + 1, arena.end.y - boss.y - 1):
		for x in range(arena.position.x - boss.x + 1, arena.end.x - boss.x - 1):
			var offset := Vector2i(x, y)
			var projection := offset.x * arena_entry_direction.x + offset.y * arena_entry_direction.y
			var cell := boss + offset
			if (large or projection <= 1) and offset.length_squared() >= 4 and cell != stairs and open.has(cell):
				candidates.append(cell)
	return candidates

static func tile_at(position: Vector2) -> Vector2i:
	return Vector2i((position / TILE).floor())

static func center_at(tile: Vector2i) -> Vector2:
	return Vector2(tile) * TILE + Vector2.ONE * (TILE * 0.5)

func can_stand(position: Vector2) -> bool:
	var first := tile_at(position - Vector2(7, 7))
	var last := tile_at(position + Vector2(7, 7))
	if not open.has(first):
		return false
	if first == last:
		return true
	if not open.has(last):
		return false
	return first.x == last.x or first.y == last.y or (
		open.has(Vector2i(last.x, first.y)) and open.has(Vector2i(first.x, last.y)))

func visible(from: Vector2, target: Vector2) -> bool:
	var segments := maxi(1, ceili(from.distance_to(target) / 12.0))
	for index in range(segments + 1):
		if not open.has(tile_at(from.lerp(target, float(index) / segments))):
			return false
	return true
