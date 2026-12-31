extends SceneTree

const MOVEMENT := preload("res://movement.gd")
const MAP_DATA := preload("res://map_data.gd")
const DATA := preload("res://production_data.gd")
const BENCHMARK_LIMIT := 600
# Routing stress uses a fixed pace so the tick budget does not depend on balance values.
const STRESS_TICKS_PER_CELL := 3.0

var _failures := 0


func _initialize() -> void:
	_straight_and_stop()
	_any_angle()
	_detour()
	_no_corner_cutting()
	_crossing_diagonals()
	_corner_closed_after_planning()
	_stop_in_place()
	_unreachable_preserves_order()
	_groups_and_overlapping_orders()
	_expect(_overlap_replay(false) == _overlap_replay(true),
		"Reversed spawn order changed the tick-by-tick replay.")
	_benchmark()
	if _failures == 0:
		print("Movement checks and 40-unit benchmark passed.")
	quit(0 if _failures == 0 else 1)


func _straight_and_stop() -> void:
	var sim := MOVEMENT.new(Vector2i(8, 3), [])
	var start := Vector2i(1, 1)
	var goal := Vector2i(5, 1)
	_expect(sim.add_unit(1, start, 4), "Could not spawn a worker on a clear lane.")
	_expect(sim.order_move(PackedInt32Array([1]), goal).size() == 1, "The clear lane order was rejected.")
	for tick in range(1, 17):
		sim.tick()
		_expect(sim.cell_of(1) == start + Vector2i((tick + 2) >> 2, 0),
			"Worker did not own the cell its centre is in (tick %d)." % tick)
		_expect(sim.position_of(1).is_equal_approx(Vector2(start) + Vector2(tick * 0.25, 0)),
			"The movement sample advanced at the wrong rate.")
	_expect(sim.is_idle(), "The worker did not stop on tick 16.")
	sim.tick()
	_expect(sim.position_of(1) == Vector2(goal), "A stopped worker drifted off its cell.")


func _any_angle() -> void:
	var sim := MOVEMENT.new(Vector2i(10, 6), [])
	var goal := Vector2i(6, 3)
	_expect(sim.add_unit(1, Vector2i.ZERO, 2), "Could not spawn on the open field.")
	_expect(sim.order_move(PackedInt32Array([1]), goal).size() == 1, "The angled order was rejected.")
	var ticks := 0
	var straight := true
	while not sim.is_idle() and ticks < 40:
		sim.tick()
		ticks += 1
		var point := sim.position_of(1)
		straight = straight and absf(Vector2(goal).cross(point)) < 0.0001 \
			and (sim.is_idle() or is_equal_approx(point.length(), ticks * 0.5))
	# Straight-line distance sqrt(45) at half a cell per tick; a grid route would need 15+ ticks.
	_expect(straight and ticks == 14 and sim.position_of(1) == Vector2(goal) and sim.cell_of(1) == goal,
		"The unit did not travel the straight line to an off-axis goal at full speed (%d ticks)." % ticks)


func _detour() -> void:
	var wall := Rect2i(3, 0, 1, 4)
	var sim := MOVEMENT.new(Vector2i(8, 6), [wall])
	_expect(sim.add_unit(1, Vector2i(1, 1), 1), "Could not spawn at the detour start.")
	_expect(sim.order_move(PackedInt32Array([1]), Vector2i(5, 1)).size() == 1, "A reachable target was rejected.")
	var travelled := 0.0
	var previous := sim.position_of(1)
	var outside := true
	for tick in 20:
		sim.tick()
		var point := sim.position_of(1)
		travelled += previous.distance_to(point)
		previous = point
		outside = outside and not wall.has_point(sim.cell_of(1)) \
			and not Rect2(Vector2(wall.position) - Vector2(0.5, 0.5), Vector2(wall.size)).grow(-0.001).has_point(point)
	# The four-direction detour is 10 cells long.
	_expect(outside and sim.is_idle() and sim.cell_of(1) == Vector2i(5, 1) and travelled < 9.0,
		"The wall detour crossed the wall, missed the goal or was not shortened (%.2f cells)." % travelled)


func _no_corner_cutting() -> void:
	var sim := MOVEMENT.new(Vector2i(4, 4), [Rect2i(1, 0, 1, 1), Rect2i(0, 1, 1, 1)])
	_expect(sim.add_unit(1, Vector2i(2, 2), 1), "Could not spawn the corner fixture.")
	_expect(sim.order_move(PackedInt32Array([1]), Vector2i.ZERO).is_empty(),
		"A route squeezed diagonally between two touching blocks.")



func _crossing_diagonals() -> void:
	var sim := MOVEMENT.new(Vector2i(8, 8), [])
	_expect(sim.add_unit(1, Vector2i(1, 1), 2) and sim.add_unit(2, Vector2i(6, 1), 2),
		"Could not spawn the crossing units.")
	_expect(sim.order_move(PackedInt32Array([1]), Vector2i(6, 6)).size() == 1
		and sim.order_move(PackedInt32Array([2]), Vector2i(1, 6)).size() == 1, "The crossing orders were rejected.")
	var closest := INF
	for tick in 200:
		sim.tick()
		closest = minf(closest, sim.position_of(1).distance_to(sim.position_of(2)))
		if sim.is_idle():
			break
	_expect(closest >= 0.5, "Units on crossing diagonals passed through each other (%.3f apart)." % closest)
	_expect(sim.is_idle() and sim.cell_of(1) == Vector2i(6, 6) and sim.cell_of(2) == Vector2i(1, 6),
		"The crossing units did not both arrive.")


func _corner_closed_after_planning() -> void:
	var sim := MOVEMENT.new(Vector2i(6, 6), [])
	_expect(sim.add_unit(1, Vector2i(1, 1), 1)
		and sim.order_move(PackedInt32Array([1]), Vector2i(4, 4)).size() == 1, "Could not start the corner fixture.")
	_expect(sim.reserve_site(Rect2i(2, 1, 1, 1)) and sim.reserve_site(Rect2i(1, 2, 1, 1)),
		"Could not place the buildings that close the corner.")
	var squeezed := false
	for tick in 100:
		sim.tick()
		squeezed = squeezed or sim.position_of(1).distance_to(Vector2(1.5, 1.5)) < 0.3
		if sim.is_idle():
			break
	_expect(not squeezed, "A unit squeezed between two buildings placed after its route was planned.")
	_expect(sim.is_idle() and sim.cell_of(1) == Vector2i(4, 4), "The unit did not find its way around the buildings.")


func _stop_in_place() -> void:
	var sim := MOVEMENT.new(Vector2i(8, 3), [])
	_expect(sim.add_unit(1, Vector2i(0, 1), 4)
		and sim.order_move(PackedInt32Array([1]), Vector2i(6, 1)).size() == 1, "Could not start the stop fixture.")
	for tick in 5:
		sim.tick()
	sim.stop(1)
	var halted := sim.position_of(1)
	for tick in 3:
		sim.tick()
	_expect(sim.is_idle() and halted.is_equal_approx(Vector2(1.25, 1)) and sim.position_of(1) == halted
		and sim.cell_of(1) == Vector2i(1, 1), "A stopped unit did not halt where it stood.")
	_expect(sim.order_move(PackedInt32Array([1]), Vector2i(0, 1)).size() == 1, "Could not order the halted unit back.")
	for tick in 5:
		sim.tick()
	_expect(sim.is_idle() and sim.position_of(1) == Vector2(0, 1), "The halted unit did not return to its start.")


func _unreachable_preserves_order() -> void:
	var sim := MOVEMENT.new(Vector2i(8, 5), [Rect2i(6, 0, 1, 5)])
	_expect(sim.add_unit(1, Vector2i(0, 2), 4) and sim.add_unit(2, Vector2i(7, 4), 4),
		"Could not spawn the order-replacement workers.")
	var ids := PackedInt32Array([1])
	_expect(sim.order_move(ids, Vector2i(4, 2)).size() == 1
		and sim.order_move(PackedInt32Array([2]), Vector2i(7, 0)).size() == 1,
		"An initial order was rejected.")
	sim.tick()
	_expect(sim.order_move(PackedInt32Array([1, 2]), Vector2i(4, 2)) == ids,
		"A partially reachable order did not identify precisely which worker was redirected.")
	_expect(sim.order_move(ids, Vector2i(7, 2)).is_empty(), "A route crossed an impassable wall.")
	_expect(sim.order_move(ids, Vector2i(6, 2)).is_empty(), "A wall cell was accepted as a destination.")
	for tick in 15:
		sim.tick()
	_expect(sim.cell_of(1) == Vector2i(4, 2) and sim.cell_of(2) == Vector2i(7, 0) and sim.is_idle(),
		"An unreachable replacement canceled the previous order.")


func _groups_and_overlapping_orders() -> void:
	var sim := MOVEMENT.new(Vector2i(8, 5), [])
	_expect(sim.add_unit(1, Vector2i(0, 1), 4) and sim.add_unit(2, Vector2i(0, 3), 4)
		and sim.add_unit(3, Vector2i(6, 4), 4), "Could not spawn the group fixture.")
	var goal := Vector2i(5, 2)
	_expect(sim.order_move(PackedInt32Array([2, 1]), goal) == PackedInt32Array([1, 2]),
		"A group order was not accepted in ID order.")
	sim.tick()
	_expect(sim.order_move(PackedInt32Array([3]), goal).is_empty(), "A different unit stole a reserved goal.")
	var ids := PackedInt32Array([1, 2, 3])
	for tick in 40:
		sim.tick()
		_expect(_no_overlap(sim, ids), "Group movement caused a collision.")
	_expect(sim.is_idle() and sim.cell_of(1) == goal and sim.cell_of(2) != goal
		and (sim.cell_of(2) - goal).abs().x + (sim.cell_of(2) - goal).abs().y == 2
		and sim.cell_of(3) == Vector2i(6, 4), "Group endpoints were not distinct and near the destination.")


func _overlap_replay(reverse: bool) -> Array:
	var sim := MOVEMENT.new(Vector2i(7, 5), [])
	var starts := {1: Vector2i(0, 2), 2: Vector2i(3, 0)}
	var ids := PackedInt32Array([2, 1] if reverse else [1, 2])
	for id in ids:
		_expect(sim.add_unit(id, starts[id], 2), "Could not spawn the crossing fixture.")
	var states: Array = []
	for tick in 20:
		if tick == 0:
			_expect(sim.order_move(PackedInt32Array([1]), Vector2i(6, 2)).size() == 1
				and sim.order_move(PackedInt32Array([2]), Vector2i(3, 4)).size() == 1,
				"Separate crossing orders were not accepted.")
		elif tick == 5:
			_expect(sim.order_move(PackedInt32Array([1]), Vector2i(5, 1)).size() == 1,
				"Could not replace the first order during its run.")
		sim.tick()
		_expect(_no_overlap(sim, ids), "Overlapping orders put two units in one place.")
		states.append([sim.cell_of(1), sim.cell_of(2), sim.position_of(1), sim.position_of(2)])
	_expect(sim.is_idle() and sim.cell_of(1) == Vector2i(5, 1)
		and sim.cell_of(2) == Vector2i(3, 4), "Crossing and replacement orders did not both finish.")
	return states


func _benchmark() -> void:
	var fixture := MAP_DATA.load_fixture("res://map.cfg")
	var rules := DATA.new()
	if fixture == null or not rules.load_rules("res://rules.cfg"):
		_expect(false, "Could not load the benchmark map and unit rules.")
		return
	var sim := MOVEMENT.new(fixture.size, fixture.terrain_footprints())
	var speed := STRESS_TICKS_PER_CELL
	var left := PackedInt32Array()
	var right := PackedInt32Array()
	var ids := PackedInt32Array()
	for row in 5:
		for column in 4:
			var id := left.size() + 1
			var cell := Vector2i(1 + column * 2, 6 + row)
			if not sim.add_unit(id, cell, speed) or not sim.add_unit(id + 20,
					Vector2i(fixture.size.x - 1 - cell.x, fixture.size.y - 1 - cell.y), speed):
				_expect(false, "Could not spawn all 40 infantry on the benchmark map.")
				return
			left.append(id)
			right.append(id + 20)
	ids.append_array(left)
	ids.append_array(right)

	var plan_start := Time.get_ticks_usec()
	var accepted_left := sim.order_move(left, Vector2i(23, 12)).size()
	var accepted_right := sim.order_move(right, Vector2i(8, 19)).size()
	var plan_us := Time.get_ticks_usec() - plan_start
	var total_us := 0
	var max_us := 0
	var ticks := 0
	var clear := true
	while not sim.is_idle() and ticks < BENCHMARK_LIMIT:
		var before := Time.get_ticks_usec()
		sim.tick()
		var elapsed := Time.get_ticks_usec() - before
		total_us += elapsed
		max_us = maxi(max_us, elapsed)
		ticks += 1
		clear = _no_overlap(sim, ids) and clear
	var crossed := 0
	for id in ids:
		if (sim.cell_of(id).x >= 16) == (id <= 20):
			crossed += 1
	_expect(accepted_left == 20 and accepted_right == 20, "Not all benchmark orders were accepted.")
	_expect(sim.is_idle() and crossed == 40, "Not all benchmark units reached the opposite side and stopped.")
	_expect(clear, "Benchmark units shared a cell or position.")
	print("40 infantry / %dx%d: accepted=%d+%d, crossed=%d, idle=%s, collision_free=%s, ticks=%d, "
		% [fixture.size.x, fixture.size.y, accepted_left, accepted_right, crossed, sim.is_idle(), clear, ticks]
		+ "plan_us=%d, tick_mean_us=%.2f, tick_max_us=%d" % [plan_us, float(total_us) / maxi(1, ticks), max_us])


func _no_overlap(sim: MOVEMENT, ids: PackedInt32Array) -> bool:
	var cells: Dictionary[Vector2i, bool] = {}
	var positions: Dictionary[Vector2, bool] = {}
	for id in ids:
		var cell := sim.cell_of(id)
		var position := sim.position_of(id)
		if cells.has(cell) or positions.has(position):
			return false
		cells[cell] = true
		positions[position] = true
	return true


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("Movement test: " + message)
