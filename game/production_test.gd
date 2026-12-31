extends SceneTree

const MOVEMENT := preload("res://movement.gd")
const ECONOMY := preload("res://economy.gd")
const DATA := preload("res://production_data.gd")
const PRODUCTION := preload("res://production.gd")
const START := Vector4i(200, 200, 100, 0)
const NEXT_ID := 20

var _failures := 0
var _rules := DATA.new()


func _initialize() -> void:
	if not _rules.load_rules("res://rules.cfg"):
		quit(1)
		return
	_placement_progress_and_cancel()
	_multiple_builders()
	_reserved_cell_and_funds()
	_workers_and_queue_limit()
	_queue_limit_matches_original()
	_partial_cancel_refund()
	_blocked_spawn()
	_military_production()
	_population_cap()
	if _failures == 0:
		print("Construction, queue, spawn and cancellation checks passed.")
	quit(0 if _failures == 0 else 1)


func _placement_progress_and_cancel() -> void:
	var sim := MOVEMENT.new(Vector2i(10, 8), [Rect2i(6, 2, 1, 1)])
	var economy := ECONOMY.new(sim, START, 10, 5)
	var production := PRODUCTION.new(sim, economy, _rules, NEXT_ID)
	if not _expect(sim.add_unit(2, Vector2i(2, 3), 1) and economy.add_worker(2, 0), "Cannot seed builder."):
		return
	_expect(production.place(2, "Food Center", Vector2i(6, 2)) == PRODUCTION.Result.BLOCKED
		and production.place(2, "Food Center", Vector2i(9, 6)) == PRODUCTION.Result.BLOCKED
		and production.place(2, "Food Center", Vector2i(1, 2)) == PRODUCTION.Result.BLOCKED
		and economy.stockpile(0) == START, "Obstacle, edge and occupied failures must not spend resources.")
	var anchor := Vector2i(3, 3)
	var depot_cost: Vector4i = _rules.buildings["Food Center"].cost
	var id := production.place(2, "Food Center", anchor)
	if not _expect(id > 0 and economy.stockpile(0) == START - depot_cost, "A Food Center must debit its Carbon cost once."):
		return
	_expect(production.place(2, "Food Center", anchor) == PRODUCTION.Result.BLOCKED,
		"Another order overlapped the reserved depot footprint.")
	var build_ticks: int = _rules.buildings["Food Center"].build_ticks
	_tick(sim, economy, production, build_ticks - 1)
	_expect(production.building_state(id).progress == build_ticks - 1 and not production.building_state(id).complete,
		"A Food Center should be unfinished one adjacent build tick before its configured duration.")
	var move := sim.order_move(PackedInt32Array([2]), Vector2i(1, 3))
	_expect(move.size() == 1, "The builder could not move away from the unfinished site.")
	production.interrupt_workers(move)
	_tick(sim, economy, production, 5)
	_expect(production.building_state(id).progress == build_ticks - 1, "Construction advanced after interruption.")
	_expect(production.resume(id, 2) == PRODUCTION.Result.OK, "Valid builder could not resume.")
	_tick(sim, economy, production, 3)
	_expect(production.building_state(id).progress == build_ticks and production.building_state(id).complete
		and economy.stockpile(0) == START - depot_cost
		and production.cancel_site(id, 0) == PRODUCTION.Result.INVALID,
		"Resuming must finish on the configured build tick without another debit or a cancellation refund.")
	_expect(not economy.add_dropoff(id, 0, Rect2i(anchor, Vector2i(2, 2)), 0),
		"A finished Food Center was not registered as a drop-off.")
	for resource: String in ECONOMY.RESOURCES:
		_expect(_rules.buildings[resource + " Center"].accepts == ECONOMY.RESOURCES.find(resource),
			"The %s Center must accept only %s." % [resource, resource])
	_expect(_rules.buildings["Barracks"].accepts == -1, "A Barracks must not take deliveries.")
	var second := production.place(2, "Food Center", Vector2i(5, 5))
	if not _expect(second > 0 and economy.stockpile(0).y == 0, "Second site failed to reserve independently."):
		return
	_expect(production.cancel_site(second, 1) == PRODUCTION.Result.INVALID
		and production.cancel_site(second, 0) == PRODUCTION.Result.OK
		and production.cancel_site(second, 0) == PRODUCTION.Result.INVALID
		and production.building_state(second).is_empty() and economy.stockpile(0).y == depot_cost.y,
		"Cancel must refund once, release the site and reject orders from the other side.")
	_expect(production.place(2, "Food Center", Vector2i(5, 5)) > 0 and economy.stockpile(0).y == 0,
		"Cancellation did not clear the footprint for another order.")


func _multiple_builders() -> void:
	var sim := MOVEMENT.new(Vector2i(10, 8), [])
	var economy := ECONOMY.new(sim, START, 10, 5)
	var production := PRODUCTION.new(sim, economy, _rules, NEXT_ID)
	if not _expect(sim.add_unit(2, Vector2i(2, 3), 1) and economy.add_worker(2, 0)
			and sim.add_unit(3, Vector2i(5, 3), 1) and economy.add_worker(3, 0), "Cannot seed two builders."):
		return
	var completed: Array[int] = []
	production.building_completed.connect(func(done: int, _side: int) -> void: completed.append(done))
	var id := production.place(2, "Food Center", Vector2i(3, 3))
	_expect(id > 0 and production.resume(id, 3) == PRODUCTION.Result.OK
		and production.building_state(id).builders == [2, 3], "A second worker did not join the first builder.")
	_tick(sim, economy, production, 2)
	_expect(production.building_state(id).work == 8, "Two adjacent builders must add 4 thirds of a tick each tick.")
	production.interrupt_workers(PackedInt32Array([3]))
	_tick(sim, economy, production, 1)
	_expect(production.building_state(id).builders == [2] and production.building_state(id).work == 11,
		"After one builder leaves, the other must continue at the single-builder rate.")
	_expect(production.resume(id, 3) == PRODUCTION.Result.OK, "The builder could not rejoin.")
	# 3t / (n + 2): two builders finish the rest of 3t thirds four at a time.
	var total: int = _rules.buildings["Food Center"].build_ticks * PRODUCTION.WORK_PER_TICK
	var remaining := ceili((total - 11) / 4.0)
	_tick(sim, economy, production, remaining - 1)
	_expect(not production.building_state(id).complete and completed.is_empty(), "Two builders finished early.")
	_tick(sim, economy, production, 1)
	_expect(production.building_state(id).complete and production.building_state(id).work == total
		and production.building_state(id).builders.is_empty() and completed == [id],
		"Two builders did not finish on the 3t/(n+2) tick, or kept their assignment.")


func _reserved_cell_and_funds() -> void:
	var sim := MOVEMENT.new(Vector2i(9, 8), [])
	var economy := ECONOMY.new(sim, Vector4i(30, 100, 0, 0), 10, 5)
	var production := PRODUCTION.new(sim, economy, _rules, NEXT_ID)
	if not _expect(sim.add_unit(2, Vector2i(2, 3), 4) and economy.add_worker(2, 0)
			and sim.add_unit(3, Vector2i(5, 6), 4), "Cannot seed reservation fixture."):
		return
	_expect(sim.order_move(PackedInt32Array([3]), Vector2i(6, 6)).size() == 1, "Cannot reserve a transit cell.")
	sim.tick()
	_expect(production.place(2, "Food Center", Vector2i(6, 6)) == PRODUCTION.Result.BLOCKED,
		"Construction was allowed inside a unit's reserved next cell.")
	var anchor := Vector2i(3, 3)
	_expect(production.place(2, "Workshop", anchor) == PRODUCTION.Result.FUNDS
		and economy.stockpile(0) == Vector4i(30, 100, 0, 0), "An unaffordable order spent resources.")
	_expect(production.place(2, "Food Center", anchor) > 0 and economy.stockpile(0).y == 0,
		"An unaffordable order left its footprint occupied.")


func _workers_and_queue_limit() -> void:
	var hq := Rect2i(2, 2, 2, 2)
	var sim := MOVEMENT.new(Vector2i(8, 8), [hq])
	var economy := ECONOMY.new(sim, START, 10, 5)
	var production := PRODUCTION.new(sim, economy, _rules, NEXT_ID)
	var food: int = _rules.units["Worker"].cost.x
	var train_ticks: int = _rules.units["Worker"].train_ticks
	_expect(production.add_headquarters(1, 0, hq), "Cannot seed producing HQ.")
	_expect(production.queue_unit(1, 1) == PRODUCTION.Result.INVALID
		and production.queue_unit(1, 0) == PRODUCTION.Result.OK
		and production.queue_unit(1, 0) == PRODUCTION.Result.OK
		and economy.stockpile(0).x == START.x - 2 * food,
		"The queue must accept workers, charging Food only on acceptance.")
	_expect(production.cancel_queued(1, 0, 1) == PRODUCTION.Result.OK
		and production.cancel_queued(1, 0, 1) == PRODUCTION.Result.INVALID
		and economy.stockpile(0).x == START.x - food, "Queue cancellation must refund one unspawned unit once.")
	_tick(sim, economy, production, train_ticks - 1)
	_expect(not sim.has_unit(NEXT_ID) and production.building_state(1).queue == [train_ticks - 1],
		"A worker must not spawn before its configured training time.")
	_tick(sim, economy, production, 1)
	if _expect(sim.has_unit(NEXT_ID), "A trained worker failed to spawn on its configured tick."):
		_expect(sim.cell_of(NEXT_ID) == Vector2i(2, 1) and economy.worker_side(NEXT_ID) == 0
			and production.building_state(1).queue.is_empty() and economy.stockpile(0).x == START.x - food,
			"Worker did not spawn at the first free cell, join the economy, and preserve the original debit.")


## The original refuses a 16th unit per building (M37-EXE-005, backlog C-10).
func _queue_limit_matches_original() -> void:
	const ORIGINAL_LIMIT := 15
	var hq := Rect2i(2, 2, 2, 2)
	var sim := MOVEMENT.new(Vector2i(8, 8), [hq])
	var food: int = _rules.units["Worker"].cost.x
	var economy := ECONOMY.new(sim, Vector4i((ORIGINAL_LIMIT + 1) * food, 0, 0, 0), 10, 5)
	var production := PRODUCTION.new(sim, economy, _rules, NEXT_ID)
	_expect(production.add_headquarters(1, 0, hq), "Cannot seed producing HQ.")
	var accepted := 0
	while accepted < ORIGINAL_LIMIT and production.queue_unit(1, 0) == PRODUCTION.Result.OK:
		accepted += 1
	_expect(accepted == ORIGINAL_LIMIT and production.queue_unit(1, 0) == PRODUCTION.Result.FULL
		and economy.stockpile(0).x == food,
		"The queue must accept 15 workers and refuse the 16th without charging it (accepted %d)." % accepted)


func _blocked_spawn() -> void:
	var hq := Rect2i(3, 3, 2, 2)
	var sim := MOVEMENT.new(Vector2i(8, 8), [hq, Rect2i(4, 2, 1, 1), Rect2i(5, 3, 1, 2),
		Rect2i(3, 5, 2, 1), Rect2i(2, 3, 1, 2)])
	var worker: DATA.UnitRule = _rules.units["Worker"]
	var economy := ECONOMY.new(sim, worker.cost, 10, 5)
	var production := PRODUCTION.new(sim, economy, _rules, NEXT_ID)
	_expect(production.add_headquarters(1, 0, hq) and sim.add_unit(2, Vector2i(3, 2), 1),
		"Cannot seed the blocked HQ.")
	_expect(production.queue_unit(1, 0) == PRODUCTION.Result.OK
		and production.queue_unit(1, 0) == PRODUCTION.Result.FUNDS, "Queue should reject an unaffordable second order.")
	_tick(sim, economy, production, worker.train_ticks + 5)
	_expect(not sim.has_unit(NEXT_ID) and production.building_state(1).queue == [worker.train_ticks]
		and economy.stockpile(0).x == 0, "A fully blocked queue must wait at full progress without another charge.")
	_expect(sim.order_move(PackedInt32Array([2]), Vector2i(3, 1)).size() == 1,
		"Could not move the unit blocking the last spawn cell.")
	_tick(sim, economy, production, 1)
	if _expect(sim.has_unit(NEXT_ID), "A waiting unit did not spawn after a cell cleared."):
		_expect(sim.cell_of(NEXT_ID) == Vector2i(3, 2) and economy.stockpile(0).x == 0,
			"A waiting order spawned in the wrong cell or spent again.")


func _military_production() -> void:
	var funds := Vector4i(300, 300, 300, 0)
	for pair in [["Barracks", "Infantry"], ["Workshop", "Vehicle"]]:
		var building: DATA.BuildingRule = _rules.buildings[pair[0]]
		var unit: DATA.UnitRule = _rules.units[pair[1]]
		var example := [pair[0], pair[1], building.build_ticks, unit.train_ticks, building.cost, unit.cost]
		var sim := MOVEMENT.new(Vector2i(8, 8), [])
		var economy := ECONOMY.new(sim, funds, 10, 5)
		var production := PRODUCTION.new(sim, economy, _rules, NEXT_ID)
		var spawned: Array[String] = []
		production.unit_spawned.connect(func(_id: int, _side: int, kind: String) -> void: spawned.append(kind))
		var completed: Array = []
		production.building_completed.connect(func(done: int, side: int) -> void: completed.append([done, side]))
		_expect(sim.add_unit(2, Vector2i(2, 3), 1) and economy.add_worker(2, 0), "Cannot seed the military builder.")
		var id := production.place(2, example[0], Vector2i(3, 3))
		var after_build: Vector4i = funds - example[4]
		if not _expect(id > 0 and economy.stockpile(0) == after_build,
				"%s must debit its exact construction cost." % example[0]):
			continue
		_tick(sim, economy, production, example[2] - 1)
		_expect(not production.building_state(id).complete and production.queue_unit(id, 0) == PRODUCTION.Result.INVALID
			and economy.stockpile(0) == after_build and completed.is_empty(), "An unfinished building offered production.")
		_tick(sim, economy, production, 1)
		_expect(production.building_state(id).complete and production.queue_unit(id, 0) == PRODUCTION.Result.OK,
			"A completed building could not train its configured unit.")
		var after_queue: Vector4i = after_build - example[5]
		_expect(economy.stockpile(0) == after_queue, "%s must debit its exact training cost." % example[1])
		_tick(sim, economy, production, example[3] - 1)
		_expect(spawned.is_empty(), "A military unit spawned before its configured training time.")
		_tick(sim, economy, production, 1)
		_expect(spawned == [example[1]] and economy.stockpile(0) == after_queue,
			"Wrong military unit, training duration or balance after spawning.")
		_expect(completed == [[id, 0]], "%s completion was not announced exactly once: %s." % [example[0], completed])


func _population_cap() -> void:
	var hq := Rect2i(2, 2, 2, 2)
	var sim := MOVEMENT.new(Vector2i(12, 10), [hq])
	var economy := ECONOMY.new(sim, START, 10, 5)
	var production := PRODUCTION.new(sim, economy, _rules, NEXT_ID)
	var living := [4]
	production.population_source = func(side: int) -> int: return living[0] if side == 0 else 0
	production.unit_spawned.connect(func(_id: int, _side: int, _kind: String) -> void: living[0] += 1)
	var train_ticks: int = _rules.units["Worker"].train_ticks
	_expect(production.add_headquarters(1, 0, hq) and sim.add_unit(2, Vector2i(6, 6), 1)
		and economy.add_worker(2, 0), "Cannot seed the housing fixture.")
	_expect(production.population_cap(0) == 5 and production.population(0) == 4 and not production.housed(0),
		"An HQ must house 5 and four living units must leave one place.")
	_expect(production.queue_unit(1, 0) == PRODUCTION.Result.OK and production.queue_unit(1, 0) == PRODUCTION.Result.OK,
		"Queuing must stay possible regardless of housing.")
	_tick(sim, economy, production, 1)
	_expect(production.population(0) == 5 and production.housed(0),
		"A started unit must take a population place.")
	_tick(sim, economy, production, train_ticks + 20)
	_expect(living[0] == 5 and production.building_state(1).queue == [0],
		"The second unit must wait unstarted while the population equals the cap.")
	var shelter_rule: DATA.BuildingRule = _rules.buildings["Shelter"]
	var shelter := production.place(2, "Shelter", Vector2i(7, 6))
	if not _expect(shelter > 0 and economy.stockpile(0).y == START.y - shelter_rule.cost.y,
			"A Shelter must debit its Carbon cost."):
		return
	_tick(sim, economy, production, shelter_rule.build_ticks - 1)
	_expect(production.population_cap(0) == 5 and production.building_state(1).queue == [0],
		"An unfinished Shelter must not add housing.")
	_tick(sim, economy, production, 1)
	_expect(production.building_state(shelter).complete and production.population_cap(0) == 10,
		"A finished Shelter must add 5 places.")
	_tick(sim, economy, production, 1)
	_expect(production.building_state(1).queue == [1], "Training must resume once housing is free.")
	production.destroy_building(shelter)
	_expect(production.population_cap(0) == 5, "A destroyed Shelter must remove its places.")
	_tick(sim, economy, production, train_ticks)
	_expect(living[0] == 6 and production.building_state(1).queue.is_empty(),
		"A unit already in training must finish after the cap drops.")


## C-23 (M37-EXE-005): cancelling a site refunds only the unbuilt share of its cost.
func _partial_cancel_refund() -> void:
	var sim := MOVEMENT.new(Vector2i(10, 8), [])
	var economy := ECONOMY.new(sim, START, 10, 5)
	var production := PRODUCTION.new(sim, economy, _rules, NEXT_ID)
	if not _expect(sim.add_unit(2, Vector2i(2, 3), 1) and economy.add_worker(2, 0), "Cannot seed builder."):
		return
	var cost: Vector4i = _rules.buildings["Food Center"].cost
	var id := production.place(2, "Food Center", Vector2i(3, 3))
	if not _expect(id > 0, "Cannot place the Food Center site."):
		return
	var total: int = _rules.buildings["Food Center"].build_ticks * PRODUCTION.WORK_PER_TICK
	_tick(sim, economy, production, _rules.buildings["Food Center"].build_ticks / 2)
	var work: int = production.building_state(id).work
	var refund := cost * (total - work) / total
	_expect(work > 0 and work < total and production.cancel_site(id, 0) == PRODUCTION.Result.OK
		and economy.stockpile(0) == START - cost + refund and refund.y < cost.y,
		"A half-built site should refund %s of %s, leaving %s, not %s." % [refund, cost, START - cost + refund,
		economy.stockpile(0)])


func _tick(sim: MOVEMENT, economy: ECONOMY, production: PRODUCTION, count: int) -> void:
	for index in count:
		sim.tick()
		economy.tick()
		production.tick()


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error("Production test: " + message)
	return condition
