extends RefCounted

## Units move continuously at any angle along straightened paths. Each unit still owns one
## cell (and claims the next cell on its line before passing its own cell's centre), so other
## systems can keep reasoning in cells.

const STEPS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT,
	Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]
const NO_CELL := Vector2i(-1, -1)
const STRAIGHT_COST := 10
const DIAGONAL_COST := 14
const INDEX_BITS := 24
const EPSILON := 0.000001

class Unit:
	var cell: Vector2i
	var position: Vector2
	var speed: float
	var goal := NO_CELL
	var travelled := 0.0
	var claimed := false
	## The two cells a claimed diagonal step passes between, held until the corner is crossed.
	var corners: Array[Vector2i] = []
	## True while waiting at a gate after a reroute found no way to the goal; a unit it meets
	## head-on reroutes instead.
	var stuck := false
	var points: Array[Vector2] = []
	var arcs := PackedFloat64Array()
	## cells[0] is the owned cell while a route is active; enters/gates are arc lengths.
	var cells: Array[Vector2i] = []
	var enters := PackedFloat64Array()
	var gates := PackedFloat64Array()


var _bounds: Rect2i
var _terrain: Dictionary[Vector2i, bool] = {}
var _occupied: Dictionary[Vector2i, int] = {}
var _reserved: Dictionary[Vector2i, int] = {}
var _goals: Dictionary[Vector2i, int] = {}
var _units: Dictionary[int, Unit] = {}
var _ids := PackedInt32Array()
var _costs: Dictionary[Vector2i, int] = {}
var _walkable := PackedByteArray()


func _init(size: Vector2i, obstacles: Array[Rect2i]) -> void:
	_bounds = Rect2i(Vector2i.ZERO, size)
	_walkable.resize(size.x * size.y)
	_walkable.fill(1)
	for block in obstacles:
		for y in range(block.position.y, block.end.y):
			for x in range(block.position.x, block.end.x):
				_set_terrain(Vector2i(x, y), true)


func add_unit(id: int, cell: Vector2i, ticks_per_cell: float) -> bool:
	if id <= 0 or ticks_per_cell <= 0.0 or _units.has(id) or not _is_free(cell, id):
		return false
	var unit := Unit.new()
	unit.cell = cell
	unit.position = Vector2(cell)
	unit.speed = 1.0 / ticks_per_cell
	_units[id] = unit
	_occupied[cell] = id
	_ids.append(id)
	_ids.sort()
	return true


func order_move(ids: PackedInt32Array, target: Vector2i) -> PackedInt32Array:
	var accepted := PackedInt32Array()
	if ids.is_empty() or not _can_walk(target):
		return accepted
	var ordered := PackedInt32Array()
	for id in ids:
		if _units.has(id) and not ordered.has(id):
			ordered.append(id)
	ordered.sort()
	var group := ordered.size() > 1
	var candidates: Array[Vector2i] = [target]
	if group:
		var tight_slots: Array[Vector2i] = []
		candidates.clear()
		# A cell between formation slots leaves lanes open after earlier arrivals stop.
		for cell: Vector2i in _search(target, 0, NO_CELL):
			var offset := cell - target
			if offset.x % 2 == 0 and offset.y % 2 == 0:
				candidates.append(cell)
			else:
				tight_slots.append(cell)
		candidates.append_array(tight_slots)

	for id in ordered:
		var unit: Unit = _units[id]
		var end := target
		if group:
			# Stop at the first free slot; the search only floods further when it is unreachable.
			end = NO_CELL
			for candidate in candidates:
				if _goals.get(candidate, id) == id:
					end = candidate
					break
		var paths := _search(unit.cell, id, end)
		for candidate in candidates:
			if not paths.has(candidate) or _goals.get(candidate, id) != id:
				continue
			_replace_route(id, unit, candidate, _path(paths, unit.cell, candidate))
			accepted.append(id)
			break
	return accepted


func order_near(id: int, sites: Array[Rect2i], reach: int = 1) -> int:
	if sites.is_empty():
		return -1
	var unit: Unit = _units[id]
	var start := unit.cell
	for index in sites.size():
		if _within_reach(start, sites[index], reach):
			_halt(id, unit)
			return index
	var paths := _search(start, id, NO_CELL)
	var best := -1
	var best_cell := NO_CELL
	var best_cost := 0
	for index in sites.size():
		var site := sites[index]
		for cell: Vector2i in paths:
			if not _within_reach(cell, site, reach) or _goals.get(cell, id) != id:
				continue
			if best == -1 or _costs[cell] < best_cost:
				best = index
				best_cost = _costs[cell]
				best_cell = cell
			break
	if best >= 0:
		_replace_route(id, unit, best_cell, _path(paths, start, best_cell))
	return best


## Halts where the unit stands; it keeps owning its current cell.
func stop(id: int) -> void:
	_halt(id, _units[id])


func has_unit(id: int) -> bool:
	return _units.has(id)


func remove_unit(id: int) -> void:
	var unit: Unit = _units[id]
	_occupied.erase(unit.cell)
	_halt(id, unit)
	_units.erase(id)
	_ids.remove_at(_ids.find(id))


func unit_is_idle(id: int) -> bool:
	return _units[id].cells.is_empty()


func reserve_site(footprint: Rect2i) -> bool:
	if not footprint.has_area() or not _bounds.encloses(footprint):
		return false
	for y in range(footprint.position.y, footprint.end.y):
		for x in range(footprint.position.x, footprint.end.x):
			if not _is_free(Vector2i(x, y), 0):
				return false
	for y in range(footprint.position.y, footprint.end.y):
		for x in range(footprint.position.x, footprint.end.x):
			_set_terrain(Vector2i(x, y), true)
	return true


func release_site(footprint: Rect2i) -> void:
	for y in range(footprint.position.y, footprint.end.y):
		for x in range(footprint.position.x, footprint.end.x):
			_set_terrain(Vector2i(x, y), false)


func _set_terrain(cell: Vector2i, blocked: bool) -> void:
	if not _bounds.has_point(cell):
		return
	if blocked:
		_terrain[cell] = true
	else:
		_terrain.erase(cell)
	_walkable[cell.y * _bounds.size.x + cell.x] = 0 if blocked else 1


static func distance_to(cell: Vector2i, site: Rect2i) -> int:
	var nearest := cell.clamp(site.position, site.end - Vector2i.ONE)
	var offset := (cell - nearest).abs()
	return offset.x + offset.y


static func _within_reach(cell: Vector2i, site: Rect2i, reach: int) -> bool:
	var distance := distance_to(cell, site)
	return distance > 0 and distance <= reach


func tick() -> void:
	for id in _ids:
		var unit: Unit = _units[id]
		if not unit.cells.is_empty():
			_advance(id, unit)


func cell_of(id: int) -> Vector2i:
	return _units[id].cell


func position_of(id: int) -> Vector2:
	return _units[id].position


func is_idle() -> bool:
	return _goals.is_empty() and _reserved.is_empty()


func snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in _ids:
		var unit: Unit = _units[id]
		result.append({"id": id, "cell": unit.cell, "position": unit.position, "goal": unit.goal,
			"travelled": unit.travelled, "claimed": unit.claimed, "points": unit.points.duplicate(),
			"cells": unit.cells.duplicate(), "enters": unit.enters.duplicate(), "gates": unit.gates.duplicate()})
	return result


func _advance(id: int, unit: Unit) -> void:
	var budget := unit.speed
	while true:
		if unit.cells.size() > 1 and not unit.claimed:
			_claim(id, unit)
		var limit: float = unit.arcs[-1]
		if unit.cells.size() > 1:
			limit = unit.enters[1] if unit.claimed else unit.gates[0]
		var step := minf(budget, limit - unit.travelled)
		if step > 0.0:
			unit.travelled += step
			budget -= step
		if unit.claimed and unit.travelled >= unit.enters[1] - EPSILON:
			_occupied.erase(unit.cell)
			unit.cell = unit.cells[1]
			_occupied[unit.cell] = id
			_reserved.erase(unit.cell)
			_release_corners(id, unit)
			unit.claimed = false
			unit.cells.pop_front()
			unit.enters.remove_at(0)
			unit.gates.remove_at(0)
			continue
		if unit.cells.size() == 1 and unit.travelled >= unit.arcs[-1] - EPSILON:
			unit.position = unit.points[-1]
			_halt(id, unit)
			return
		if budget <= EPSILON:
			break
		# Waiting at the gate for an occupied cell: look for a way around it. When two units
		# meet head-on, only the higher id reroutes (unless it has no way round), so they cannot
		# mirror each other forever.
		unit.position = _point_at(unit, unit.travelled)
		if not _yields(id, unit):
			_reroute(id, unit)
		return
	unit.position = _point_at(unit, unit.travelled)


## Claims the next cell; a diagonal step also needs, and holds, both cells beside the corner.
func _claim(id: int, unit: Unit) -> void:
	var from := unit.cells[0]
	var to := unit.cells[1]
	if not _is_free(to, id):
		return
	if from.x != to.x and from.y != to.y:
		var sides: Array[Vector2i] = [Vector2i(to.x, from.y), Vector2i(from.x, to.y)]
		for side in sides:
			if not _is_free(side, id):
				return
		for side in sides:
			_reserved[side] = id
		unit.corners = sides
	_reserved[to] = id
	unit.claimed = true
	unit.stuck = false


func _yields(id: int, unit: Unit) -> bool:
	var to := unit.cells[1]
	var blocker: int = _occupied.get(to, _reserved.get(to, 0))
	if blocker <= id or not _units.has(blocker):
		return false
	var other: Unit = _units[blocker]
	return not other.stuck and other.cells.size() > 1 and other.cells[1] == unit.cell


func _release_corners(id: int, unit: Unit) -> void:
	for side in unit.corners:
		if _reserved.get(side, 0) == id:
			_reserved.erase(side)
	unit.corners.clear()


func _reroute(id: int, unit: Unit) -> void:
	var paths := _search(unit.cell, id, unit.goal)
	if paths.has(unit.goal):
		_replace_route(id, unit, unit.goal, _path(paths, unit.cell, unit.goal))
	else:
		unit.stuck = true


func _halt(id: int, unit: Unit) -> void:
	_release_goal(unit)
	if unit.claimed and _reserved.get(unit.cells[1], 0) == id:
		_reserved.erase(unit.cells[1])
	_release_corners(id, unit)
	unit.claimed = false
	unit.stuck = false
	unit.travelled = 0.0
	unit.points.clear()
	unit.arcs.clear()
	unit.cells.clear()
	unit.enters.clear()
	unit.gates.clear()


func _replace_route(id: int, unit: Unit, goal: Vector2i, route: Array[Vector2i]) -> void:
	_halt(id, unit)
	if route.is_empty() and unit.position.is_equal_approx(Vector2(goal)):
		return
	unit.points = _waypoints(id, unit.position, unit.cell, route)
	unit.arcs.append(0.0)
	for index in range(1, unit.points.size()):
		unit.arcs.append(unit.arcs[-1] + unit.points[index - 1].distance_to(unit.points[index]))
	unit.cells.append(unit.cell)
	unit.enters.append(0.0)
	for index in range(1, unit.points.size()):
		for crossing: Array in _cross(unit.points[index - 1], unit.cells[-1], unit.points[index]):
			unit.cells.append(crossing[0])
			unit.enters.append(unit.arcs[index - 1] + crossing[1])
	for index in unit.cells.size():
		var end: float = unit.enters[index + 1] if index + 1 < unit.cells.size() else unit.arcs[-1]
		unit.gates.append(_closest(unit, Vector2(unit.cells[index]), unit.enters[index], end))
	unit.goal = goal
	_goals[goal] = id


## Straightens a cell path into waypoints joined by lines that stay on passable cells.
func _waypoints(id: int, from: Vector2, from_cell: Vector2i, route: Array[Vector2i]) -> Array[Vector2]:
	var points: Array[Vector2] = [from]
	var anchor := from
	var anchor_cell := from_cell
	var index := 0
	while index < route.size():
		var last := index
		while last + 1 < route.size() and _clear(anchor, anchor_cell, Vector2(route[last + 1]), id):
			last += 1
		anchor = Vector2(route[last])
		anchor_cell = route[last]
		points.append(anchor)
		index = last + 1
	if route.is_empty():
		points.append(Vector2(from_cell))
	return points


func _clear(from: Vector2, from_cell: Vector2i, to: Vector2, id: int) -> bool:
	var cell := from_cell
	for crossing: Array in _cross(from, from_cell, to):
		var next: Vector2i = crossing[0]
		if not _passable(next, id):
			return false
		var step := next - cell
		if step.x != 0 and step.y != 0 and (not _passable(cell + Vector2i(step.x, 0), id)
				or not _passable(cell + Vector2i(0, step.y), id)):
			return false
		cell = next
	return true


## Lists [cell, distance] for each cell boundary a segment crosses; cell centres are integers.
static func _cross(from: Vector2, from_cell: Vector2i, to: Vector2) -> Array:
	var result := []
	var length := from.distance_to(to)
	if length <= EPSILON:
		return result
	var direction := (to - from) / length
	var step := Vector2i.ZERO
	if absf(direction.x) > EPSILON:
		step.x = 1 if direction.x > 0.0 else -1
	if absf(direction.y) > EPSILON:
		step.y = 1 if direction.y > 0.0 else -1
	var next_x := INF
	var next_y := INF
	var delta_x := INF
	var delta_y := INF
	if step.x != 0:
		delta_x = absf(1.0 / direction.x)
		next_x = maxf(0.0, (from_cell.x + 0.5 * step.x - from.x) / direction.x)
	if step.y != 0:
		delta_y = absf(1.0 / direction.y)
		next_y = maxf(0.0, (from_cell.y + 0.5 * step.y - from.y) / direction.y)
	var cell := from_cell
	while true:
		var distance := minf(next_x, next_y)
		if distance >= length - EPSILON:
			break
		if absf(next_x - next_y) <= EPSILON:
			cell += step
			next_x += delta_x
			next_y += delta_y
		elif next_x < next_y:
			cell.x += step.x
			next_x += delta_x
		else:
			cell.y += step.y
			next_y += delta_y
		result.append([cell, distance])
	return result


func _closest(unit: Unit, centre: Vector2, start: float, end: float) -> float:
	var best := start
	var best_distance := INF
	for index in range(1, unit.points.size()):
		var low := maxf(start, unit.arcs[index - 1])
		var high := minf(end, unit.arcs[index])
		if low > high + EPSILON:
			continue
		var from := unit.points[index - 1]
		var span := unit.arcs[index] - unit.arcs[index - 1]
		var along := low
		if span > EPSILON:
			along = clampf(unit.arcs[index - 1] + (centre - from).dot((unit.points[index] - from) / span), low, high)
		var distance := _point_at(unit, along).distance_squared_to(centre)
		if distance < best_distance - EPSILON:
			best_distance = distance
			best = along
	return best


func _point_at(unit: Unit, along: float) -> Vector2:
	for index in range(1, unit.points.size()):
		if along <= unit.arcs[index] or index == unit.points.size() - 1:
			var span := unit.arcs[index] - unit.arcs[index - 1]
			if span <= EPSILON:
				return unit.points[index]
			return unit.points[index - 1].lerp(unit.points[index],
				clampf((along - unit.arcs[index - 1]) / span, 0.0, 1.0))
	return unit.position


func _release_goal(unit: Unit) -> void:
	if unit.goal != NO_CELL:
		_goals.erase(unit.goal)
		unit.goal = NO_CELL


func _can_walk(cell: Vector2i) -> bool:
	return _bounds.has_point(cell) and not _terrain.has(cell)


func _is_free(cell: Vector2i, id: int) -> bool:
	return _can_walk(cell) and _occupied.get(cell, id) == id and _reserved.get(cell, id) == id


func _passable(cell: Vector2i, id: int) -> bool:
	return _can_walk(cell) if id == 0 else _is_free(cell, id)


## Dijkstra over eight directions without cutting blocked corners. The result lists reached
## cells in increasing cost order (ties by row-major index); _costs holds their costs.
func _search(start: Vector2i, id: int, end: Vector2i) -> Dictionary[Vector2i, Vector2i]:
	var width := _bounds.size.x
	var height := _bounds.size.y
	var open := _walkable.duplicate()
	if id != 0:
		for cell: Vector2i in _occupied:
			if _occupied[cell] != id:
				open[cell.y * width + cell.x] = 0
		for cell: Vector2i in _reserved:
			if _reserved[cell] != id:
				open[cell.y * width + cell.x] = 0
	var best := PackedInt32Array()
	best.resize(width * height)
	best.fill(0x7fffffff)
	var parents := PackedInt32Array()
	parents.resize(width * height)
	var done := PackedByteArray()
	done.resize(width * height)
	var origin := start.y * width + start.x
	best[origin] = 0
	parents[origin] = origin
	var order := PackedInt32Array()
	var heap: Array[int] = [origin]
	var target := end.y * width + end.x if _bounds.has_point(end) else -1
	var mask := (1 << INDEX_BITS) - 1
	while not heap.is_empty():
		var key := _pop(heap)
		var index := key & mask
		if done[index]:
			continue
		done[index] = 1
		order.append(index)
		if index == target:
			break
		var cost := key >> INDEX_BITS
		var x := index % width
		var y := index / width
		for step in STEPS:
			var nx := x + step.x
			var ny := y + step.y
			if nx < 0 or ny < 0 or nx >= width or ny >= height:
				continue
			var next := ny * width + nx
			if done[next] or not open[next]:
				continue
			var next_cost := cost + STRAIGHT_COST
			if step.x != 0 and step.y != 0:
				if not open[y * width + nx] or not open[ny * width + x]:
					continue
				next_cost = cost + DIAGONAL_COST
			if next_cost < best[next]:
				best[next] = next_cost
				parents[next] = index
				_push(heap, (next_cost << INDEX_BITS) | next)
	var reached: Dictionary[Vector2i, Vector2i] = {}
	_costs = {}
	for index in order:
		var parent := parents[index]
		var cell := Vector2i(index % width, index / width)
		reached[cell] = Vector2i(parent % width, parent / width)
		_costs[cell] = best[index]
	return reached


static func _push(heap: Array[int], key: int) -> void:
	heap.append(key)
	var child := heap.size() - 1
	while child > 0:
		var parent := (child - 1) >> 1
		if heap[parent] <= key:
			break
		heap[child] = heap[parent]
		child = parent
	heap[child] = key


static func _pop(heap: Array[int]) -> int:
	var top := heap[0]
	var last: int = heap.pop_back()
	if heap.is_empty():
		return top
	var parent := 0
	var size := heap.size()
	while true:
		var child := parent * 2 + 1
		if child >= size:
			break
		if child + 1 < size and heap[child + 1] < heap[child]:
			child += 1
		if heap[child] >= last:
			break
		heap[parent] = heap[child]
		parent = child
	heap[parent] = last
	return top


func _path(reached: Dictionary[Vector2i, Vector2i], start: Vector2i, end: Vector2i) -> Array[Vector2i]:
	var steps: Array[Vector2i] = []
	var cell := end
	while cell != start:
		steps.append(cell)
		cell = reached[cell]
	steps.reverse()
	return steps
