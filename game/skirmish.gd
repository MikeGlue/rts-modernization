extends RefCounted

const MAP_DATA := preload("res://map_data.gd")
const DATA := preload("res://production_data.gd")
const MOVEMENT := preload("res://movement.gd")
const ECONOMY := preload("res://economy.gd")
const PRODUCTION := preload("res://production.gd")
const COMBAT := preload("res://combat.gd")
# Provisional 60 game minutes; original skirmish default appears unlimited (unverified).
const TICK_LIMIT := 36000
const OPPONENT := 1
const ORDER_LIMIT := 4096

enum Result { ACTIVE, WIN, LOSS, DRAW }

signal ended(outcome: Result)

class Start:
	var id: int
	var side: int
	var kind: String
	var cell: Vector2i
	var resource := -1


var fixture: MAP_DATA.Fixture
var movement: MOVEMENT
var economy: ECONOMY
var production: PRODUCTION
var combat: COMBAT
var starts: Array[Start] = []
var headquarters := PackedInt32Array()
var workers: Array[PackedInt32Array] = []
var patches: Array[PackedInt32Array] = []
var ready := false
var opponent_enabled := true
var elapsed := 0
var result := Result.ACTIVE
var _opponent_site := 0
var _food_opened := false
var _shelter_site := 0
var _player_orders: Array = []
var _order_limit_reached := false


func _init(map_fixture: MAP_DATA.Fixture, rules: DATA) -> void:
	fixture = map_fixture
	movement = MOVEMENT.new(fixture.size, fixture.terrain_footprints())
	economy = ECONOMY.new(movement, fixture.starting_stockpile,
		fixture.worker_capacity, fixture.gather_ticks_per_unit)
	var initial_count := 2 * (1 + fixture.workers.size() + fixture.patches.size())
	production = PRODUCTION.new(movement, economy, rules, initial_count + 1)
	combat = COMBAT.new(movement, economy, production, rules)
	for side in 2:
		var anchor := fixture.headquarters if side == 0 else fixture.mirror(fixture.headquarters, 2)
		var hq := _start(side, "HQ", anchor)
		headquarters.append(hq.id)
		if not production.add_headquarters(hq.id, side, Rect2i(anchor, rules.buildings["HQ"].footprint)):
			push_error("Cannot initialize skirmish HQ %d." % hq.id)
			return
		var ids := PackedInt32Array()
		for cell in fixture.workers:
			var worker := _start(side, "Worker", cell if side == 0 else fixture.mirror(cell))
			if not movement.add_unit(worker.id, worker.cell, rules.units["Worker"].ticks_per_cell) \
					or not economy.add_worker(worker.id, side) or not combat.add_unit(worker.id, side, "Worker"):
				push_error("Cannot initialize skirmish worker %d." % worker.id)
				return
			ids.append(worker.id)
		workers.append(ids)
	for side in 2:
		var ids := PackedInt32Array()
		for resource in fixture.patches.size():
			var cell := fixture.patches[resource]
			var patch := _start(side, "Patch", cell if side == 0 else fixture.mirror(cell))
			patch.resource = resource
			if not economy.add_patch(patch.id, patch.cell, resource, fixture.patch_capacity):
				push_error("Cannot initialize skirmish patch %d." % patch.id)
				return
			ids.append(patch.id)
		patches.append(ids)
	ready = true


func advance() -> void:
	if result != Result.ACTIVE:
		return
	if opponent_enabled:
		_run_opponent()
	movement.tick()
	economy.tick()
	production.tick()
	combat.tick()
	elapsed += 1
	var player_alive := combat.side_of(headquarters[0]) >= 0
	var opponent_alive := combat.side_of(headquarters[1]) >= 0
	if not player_alive and not opponent_alive:
		result = Result.DRAW
	elif not player_alive:
		result = Result.LOSS
	elif not opponent_alive:
		result = Result.WIN
	elif elapsed >= TICK_LIMIT:
		result = Result.DRAW
	if result != Result.ACTIVE:
		ended.emit(result)


func move(side: int, ids: PackedInt32Array, target: Vector2i) -> int:
	if result != Result.ACTIVE:
		return 0
	var accepted := movement.order_move(_owned(side, ids), target)
	economy.interrupt_moves(accepted)
	production.interrupt_workers(accepted)
	combat.interrupt_moves(accepted)
	return _record_order(side, "move", [Array(ids), [target.x, target.y]], accepted.size(), accepted.size() > 0)


func gather(side: int, ids: PackedInt32Array, patch: int) -> int:
	if result != Result.ACTIVE:
		return 0
	var owned := _owned(side, ids)
	var accepted := economy.order_gather(owned, patch)
	if accepted > 0:
		production.interrupt_workers(owned)
		var gatherers := PackedInt32Array()
		for id in owned:
			if economy.worker_side(id) == side:
				gatherers.append(id)
		combat.interrupt_moves(gatherers)
	return _record_order(side, "gather", [Array(ids), patch], accepted, accepted > 0)


func attack(side: int, ids: PackedInt32Array, target: int) -> int:
	var accepted := combat.order_attack(_owned(side, ids), target) if result == Result.ACTIVE else 0
	if accepted > 0:
		var attackers := combat.targeting(_owned(side, ids), target)
		economy.interrupt_moves(attackers)
		production.interrupt_workers(attackers)
	return _record_order(side, "attack", [Array(ids), target], accepted, accepted > 0)


func place(side: int, worker: int, kind: String, cell: Vector2i) -> int:
	if result != Result.ACTIVE or economy.worker_side(worker) != side:
		return PRODUCTION.Result.INVALID
	var placed := production.place(worker, kind, cell)
	if placed > 0:
		combat.interrupt_moves(PackedInt32Array([worker]))
	return _record_order(side, "place", [worker, kind, [cell.x, cell.y]], placed, placed > 0)


func resume(side: int, worker: int, site: int) -> int:
	if result != Result.ACTIVE or economy.worker_side(worker) != side:
		return PRODUCTION.Result.INVALID
	var resumed := production.resume(site, worker)
	if resumed == PRODUCTION.Result.OK:
		combat.interrupt_moves(PackedInt32Array([worker]))
	return _record_order(side, "resume", [worker, site], resumed, resumed == PRODUCTION.Result.OK)


func train(side: int, site: int) -> int:
	var queued := production.queue_unit(site, side) if result == Result.ACTIVE else PRODUCTION.Result.INVALID
	return _record_order(side, "train", [site], queued, queued == PRODUCTION.Result.OK)


func research(side: int, site: int) -> int:
	var started := production.start_research(site, side) if result == Result.ACTIVE else PRODUCTION.Result.INVALID
	return _record_order(side, "research", [site], started, started == PRODUCTION.Result.OK)


func cancel_site(side: int, site: int) -> int:
	var canceled := production.cancel_site(site, side) if result == Result.ACTIVE else PRODUCTION.Result.INVALID
	return _record_order(side, "cancel_site", [site], canceled, canceled == PRODUCTION.Result.OK)


func cancel_unit(side: int, site: int, index: int) -> int:
	var canceled := production.cancel_queued(site, side, index) if result == Result.ACTIVE else PRODUCTION.Result.INVALID
	return _record_order(side, "cancel_unit", [site, index], canceled, canceled == PRODUCTION.Result.OK)


func saved_orders() -> Array:
	return _player_orders.duplicate(true)


func can_save() -> bool:
	return ready and opponent_enabled and not _order_limit_reached


func _record_order(side: int, kind: String, arguments: Array, response: int, accepted: bool) -> int:
	if side == 0 and accepted:
		if _player_orders.size() < ORDER_LIMIT:
			_player_orders.append([elapsed, kind, arguments, response])
		else:
			_order_limit_reached = true
	return response


func snapshot() -> Dictionary:
	return {"tick": elapsed, "result": result, "movement": movement.snapshot(), "economy": economy.snapshot(),
		"production": production.snapshot(), "combat": combat.snapshot(),
		"opponent_site": _opponent_site, "food_opened": _food_opened, "shelter_site": _shelter_site}


func _run_opponent() -> void:
	var jobs: PackedInt32Array = workers[OPPONENT]
	if elapsed == 0:
		gather(OPPONENT, PackedInt32Array([jobs[0]]), patches[OPPONENT][1])
		gather(OPPONENT, PackedInt32Array([jobs[2]]), patches[OPPONENT][2])
	var site := production.building_state(_opponent_site)
	if site.is_empty():
		if elapsed % 10 == 0:
			var placed := place(OPPONENT, jobs[1], "Barracks", fixture.opponent_barracks)
			if placed > 0:
				_opponent_site = placed
	elif site.complete:
		var shelter := production.building_state(_shelter_site)
		# A rebuilt Barracks can take the Shelter's builder; send it back afterwards.
		if not shelter.is_empty() and not shelter.complete and shelter.builders.is_empty() \
				and elapsed % 10 == 0:
			resume(OPPONENT, jobs[1], _shelter_site)
		if not _food_opened and (shelter.is_empty() or shelter.complete):
			gather(OPPONENT, PackedInt32Array([jobs[1]]), patches[OPPONENT][0])
			_food_opened = true
		if shelter.is_empty() and elapsed % 10 == 0 \
				and production.population_cap(OPPONENT) - production.population(OPPONENT) <= 2:
			var housing := place(OPPONENT, jobs[1], "Shelter", fixture.opponent_shelter)
			if housing > 0:
				_shelter_site = housing
				_food_opened = false
		if site.queue.is_empty():
			train(OPPONENT, _opponent_site)

	var idle := PackedInt32Array()
	for id in combat.units_of(OPPONENT, "Infantry"):
		if movement.unit_is_idle(id) and combat.state(id).target == 0:
			idle.append(id)
	if idle.is_empty():
		return
	var hq := production.building_state(headquarters[OPPONENT])
	var threat := combat.enemy_near(OPPONENT, hq.footprint, 5)
	if threat != 0:
		attack(OPPONENT, idle, threat)
	elif idle.size() >= 3:
		attack(OPPONENT, idle, headquarters[0])


func _start(side: int, kind: String, cell: Vector2i) -> Start:
	var value := Start.new()
	value.id = starts.size() + 1
	value.side = side
	value.kind = kind
	value.cell = cell
	starts.append(value)
	return value


func _owned(side: int, ids: PackedInt32Array) -> PackedInt32Array:
	var result_ids := PackedInt32Array()
	if side == 0 or side == 1:
		for id in ids:
			if combat.side_of(id) == side:
				result_ids.append(id)
	return result_ids
