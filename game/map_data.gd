extends RefCounted

const ECONOMY := preload("res://economy.gd")

class Fixture:
	var size: Vector2i
	var obstacle: Rect2i
	var headquarters: Vector2i
	var opponent_barracks: Vector2i
	var opponent_shelter: Vector2i
	var worker_capacity: int
	var gather_ticks_per_unit: int
	var starting_stockpile: Vector4i
	var patch_capacity: int
	var workers: Array[Vector2i] = []
	var patches: Array[Vector2i] = []

	func mirror(cell: Vector2i, width: int = 1) -> Vector2i:
		return Vector2i(size.x - cell.x - width, cell.y)

	func world_center(cell: Vector2i, footprint: Vector2i = Vector2i.ONE) -> Vector3:
		var point := Vector2(cell) + (Vector2(footprint) - Vector2(size)) * 0.5
		return Vector3(point.x, 0.0, point.y)

	func terrain_footprints() -> Array[Rect2i]:
		var blocks: Array[Rect2i] = [obstacle,
			Rect2i(headquarters, Vector2i(2, 2)), Rect2i(mirror(headquarters, 2), Vector2i(2, 2))]
		for cell in patches:
			blocks.append(Rect2i(cell, Vector2i.ONE))
			blocks.append(Rect2i(mirror(cell), Vector2i.ONE))
		return blocks

	func has_valid_footprints() -> bool:
		var board := Rect2i(Vector2i.ZERO, size)
		var opening_site := Rect2i(opponent_barracks, Vector2i(2, 2))
		var shelter_site := Rect2i(opponent_shelter, Vector2i(2, 2))
		if not board.encloses(opening_site) or not board.encloses(shelter_site) \
				or opening_site.intersects(shelter_site):
			return false
		var starts := terrain_footprints()
		for cell in workers:
			starts.append(Rect2i(cell, Vector2i.ONE))
			starts.append(Rect2i(mirror(cell), Vector2i.ONE))
		for index in starts.size():
			var start := starts[index]
			if not start.has_area() or not board.encloses(start) or opening_site.intersects(start) \
					or shelter_site.intersects(start):
				return false
			for previous in range(index):
				if starts[previous].intersects(start):
					return false
		return true


static func load_fixture(path: String) -> Fixture:
	var config := ConfigFile.new()
	var result := config.load(path)
	if result != OK:
		push_error("Cannot load map data from %s: %s" % [path, error_string(result)])
		return null

	var width: Variant = config.get_value("map", "width", 0)
	var depth: Variant = config.get_value("map", "depth", 0)
	if not (width is int and depth is int):
		push_error("Map width and depth in %s must be integers." % path)
		return null
	var size := Vector2i(int(width), int(depth))
	if size.x <= 0 or size.y <= 0 or size.x != width or size.y != depth:
		push_error("Map width and depth in %s must be positive 32-bit integers." % path)
		return null

	var obstacle: Variant = config.get_value("map", "obstacle", Rect2i())
	var headquarters: Variant = config.get_value("map", "headquarters", null)
	var opponent_barracks: Variant = config.get_value("map", "opponent_barracks", null)
	var opponent_shelter: Variant = config.get_value("map", "opponent_shelter", null)
	var worker_capacity: Variant = config.get_value("map", "worker_capacity", 0)
	var gather_ticks: Variant = config.get_value("map", "gather_ticks_per_unit", 0)
	var stockpile: Variant = config.get_value("map", "starting_stockpile", null)
	var patch_capacity: Variant = config.get_value("map", "patch_capacity", 0)
	var workers: Variant = config.get_value("map", "workers", [])
	var patches: Variant = config.get_value("map", "patches", [])
	if not (obstacle is Rect2i and headquarters is Vector2i and opponent_barracks is Vector2i
				and opponent_shelter is Vector2i and _is_coordinate_list(workers, 3) and _is_coordinate_list(patches, ECONOMY.RESOURCES.size())):
		push_error("Invalid obstacle or starting coordinates in %s." % path)
		return null
	if not (worker_capacity is int and worker_capacity > 0
			and gather_ticks is int and gather_ticks > 0
			and stockpile is Vector4i and stockpile == stockpile.max(Vector4i.ZERO)
			and patch_capacity is int and patch_capacity > 0):
		push_error("Invalid economy settings in %s." % path)
		return null

	var fixture := Fixture.new()
	fixture.size = size
	fixture.obstacle = obstacle
	fixture.headquarters = headquarters
	fixture.opponent_barracks = opponent_barracks
	fixture.opponent_shelter = opponent_shelter
	fixture.worker_capacity = worker_capacity
	fixture.gather_ticks_per_unit = gather_ticks
	fixture.starting_stockpile = stockpile
	fixture.patch_capacity = patch_capacity
	fixture.workers.assign(workers)
	fixture.patches.assign(patches)
	if not fixture.has_valid_footprints():
		push_error("Map starts overlap or are out of bounds in %s." % path)
		return null
	return fixture


static func _is_coordinate_list(value: Variant, count: int) -> bool:
	if not value is Array or value.size() != count:
		return false
	for cell: Variant in value:
		if not cell is Vector2i:
			return false
	return true
