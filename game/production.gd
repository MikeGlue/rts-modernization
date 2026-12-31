extends RefCounted

const MOVEMENT := preload("res://movement.gd")
const ECONOMY := preload("res://economy.gd")
const DATA := preload("res://production_data.gd")

enum Result { OK = 0, INVALID = -1, BLOCKED = -2, FUNDS = -3, FULL = -4, PREREQUISITE = -5 }
## Construction work per build tick is counted in thirds: n adjacent builders add n + 2, so one
## builder takes the configured time and n take 3 / (n + 2) of it (Genie engine rule, M36-BLD-001).
const WORK_PER_TICK := 3

signal building_changed(id: int)
signal building_removed(id: int)
signal unit_spawned(id: int, side: int, kind: String)
## Emitted once when construction finishes, before building_changed.
signal building_completed(id: int, side: int)
## Emitted once when a research finishes, before building_changed.
signal research_completed(id: int, side: int)

class Building:
	var side: int
	var kind: String
	var footprint: Rect2i
	var work := 0
	var builders: Array[int] = []
	var queue: Array[int] = []
	var research := -1


var _movement: MOVEMENT
var _economy: ECONOMY
var _rules: DATA
var _next_id: int
var _buildings: Dictionary[int, Building] = {}
var _assignments: Dictionary[int, int] = {}
var _research_sites: Dictionary[int, int] = {}
var _upgraded: Dictionary[int, bool] = {}
## side -> number of living units. When unset, the population cap is not enforced.
var population_source: Callable


func _init(movement: MOVEMENT, economy: ECONOMY, rules: DATA, first_dynamic_id: int) -> void:
	_movement = movement
	_economy = economy
	_rules = rules
	_next_id = first_dynamic_id


func add_headquarters(id: int, side: int, footprint: Rect2i) -> bool:
	if id <= 0 or id >= _next_id or _buildings.has(id) or not _economy.add_dropoff(id, side, footprint):
		return false
	var building := Building.new()
	building.side = side
	building.kind = "HQ"
	building.footprint = footprint
	_buildings[id] = building
	building_changed.emit(id)
	return true


func place(worker: int, kind: String, anchor: Vector2i) -> int:
	var side := _economy.worker_side(worker)
	if side < 0 or not _rules.buildings.has(kind) or kind == "HQ":
		return Result.INVALID
	var rule: DATA.BuildingRule = _rules.buildings[kind]
	var footprint := Rect2i(anchor, rule.footprint)
	if not _movement.reserve_site(footprint):
		return Result.BLOCKED
	if not _economy.try_spend(side, rule.cost):
		_movement.release_site(footprint)
		return Result.FUNDS
	var id := _allocate_id()
	var building := Building.new()
	building.side = side
	building.kind = kind
	building.footprint = footprint
	_buildings[id] = building
	_assign_builder(id, worker)
	building_changed.emit(id)
	return id


func resume(id: int, worker: int) -> int:
	if not _buildings.has(id) or _complete(_buildings[id]) \
			or _buildings[id].side != _economy.worker_side(worker):
		return Result.INVALID
	_assign_builder(id, worker)
	building_changed.emit(id)
	return Result.OK


func interrupt_workers(workers: PackedInt32Array) -> void:
	for id in workers:
		if not _assignments.has(id):
			continue
		var site: int = _assignments[id]
		_buildings[site].builders.erase(id)
		_assignments.erase(id)
		building_changed.emit(site)


func cancel_site(id: int, side: int) -> int:
	if not _owns(id, side) or _complete(_buildings[id]):
		return Result.INVALID
	var cost: Vector4i = _rules.buildings[_buildings[id].kind].cost
	var total := _build_work(_buildings[id])
	var unbuilt := total - _buildings[id].work
	destroy_building(id)
	# The original refunds only the unfinished share of the cost (M37-EXE-005, backlog C-23).
	_economy.refund(side, cost * unbuilt / total if total > 0 else cost)
	return Result.OK


func destroy_building(id: int) -> void:
	var building: Building = _buildings[id]
	for worker in building.builders:
		_movement.stop(worker)
		_assignments.erase(worker)
	if _research_sites.get(building.side, 0) == id:
		_research_sites.erase(building.side)
	_buildings.erase(id)
	_economy.remove_dropoff(id)
	_movement.release_site(building.footprint)
	building_removed.emit(id)


func start_research(id: int, side: int) -> int:
	if not _owns(id, side) or _buildings[id].kind != "Barracks" or not _complete(_buildings[id]) \
			or upgraded(side) or _research_sites.has(side):
		return Result.INVALID
	var has_workshop := false
	for building: Building in _buildings.values():
		if building.side == side and building.kind == "Workshop" and _complete(building):
			has_workshop = true
			break
	if not has_workshop:
		return Result.PREREQUISITE
	if not _economy.try_spend(side, _rules.upgrade_cost):
		return Result.FUNDS
	_buildings[id].research = 0
	_research_sites[side] = id
	building_changed.emit(id)
	return Result.OK


func upgraded(side: int) -> bool:
	return _upgraded.has(side)


## Living units plus units whose training has started; queued units wait at 0 and are not counted.
func population(side: int) -> int:
	var count: int = population_source.call(side) if population_source.is_valid() else 0
	for building: Building in _buildings.values():
		if building.side == side and not building.queue.is_empty() and building.queue[0] > 0:
			count += 1
	return count


## Places provided by the side's completed buildings (HQ and Shelters add 5 each, M37-POP-001).
func population_cap(side: int) -> int:
	var cap := 0
	for building: Building in _buildings.values():
		if building.side == side and _complete(building):
			cap += _rules.buildings[building.kind].housing
	return cap


## True when the side's next unit cannot start training for lack of housing.
func housed(side: int) -> bool:
	return population_source.is_valid() and population(side) >= population_cap(side)


func queue_unit(id: int, side: int) -> int:
	if not _owns(id, side) or not _complete(_buildings[id]):
		return Result.INVALID
	var building: Building = _buildings[id]
	var kind: String = _rules.buildings[building.kind].trains
	if kind.is_empty():
		return Result.INVALID
	if building.queue.size() >= _rules.queue_limit:
		return Result.FULL
	if not _economy.try_spend(side, _rules.units[kind].cost):
		return Result.FUNDS
	building.queue.append(0)
	building_changed.emit(id)
	return Result.OK


func cancel_queued(id: int, side: int, index: int) -> int:
	if not _owns(id, side) or index < 0 or index >= _buildings[id].queue.size():
		return Result.INVALID
	var building: Building = _buildings[id]
	building.queue.remove_at(index)
	_economy.refund(side, _rules.units[_rules.buildings[building.kind].trains].cost)
	building_changed.emit(id)
	return Result.OK


func building_state(id: int) -> Dictionary:
	if not _buildings.has(id):
		return {}
	var building: Building = _buildings[id]
	var rule: DATA.BuildingRule = _rules.buildings[building.kind]
	return {"kind": building.kind, "side": building.side, "footprint": building.footprint,
		"builders": building.builders.duplicate(), "progress": building.work / WORK_PER_TICK, "work": building.work,
		"build_ticks": rule.build_ticks,
		"complete": _complete(building), "trains": rule.trains, "queue": building.queue.duplicate(),
		"research": building.research}


func snapshot() -> Dictionary:
	var ids := _buildings.keys()
	ids.sort()
	var buildings: Array[Dictionary] = []
	for id in ids:
		var view := building_state(id)
		view["id"] = id
		buildings.append(view)
	return {"buildings": buildings, "upgraded": [upgraded(0), upgraded(1)], "next_id": _next_id}


func tick() -> void:
	var ids := _buildings.keys()
	ids.sort()
	for id in ids:
		var building: Building = _buildings[id]
		if not _complete(building):
			_advance_site(id, building)
		else:
			if not building.queue.is_empty():
				_advance_queue(id, building)
			if building.research >= 0 and building.research < _rules.upgrade_ticks:
				building.research += 1
				if building.research == _rules.upgrade_ticks:
					_upgraded[building.side] = true
					_research_sites.erase(building.side)
					research_completed.emit(id, building.side)
				building_changed.emit(id)


func _assign_builder(site: int, worker: int) -> void:
	interrupt_workers(PackedInt32Array([worker]))
	_movement.stop(worker)
	_economy.interrupt_moves(PackedInt32Array([worker]))
	_buildings[site].builders.append(worker)
	_assignments[worker] = site


func _advance_site(id: int, building: Building) -> void:
	var working := 0
	for worker in building.builders:
		if not _movement.unit_is_idle(worker):
			continue
		if MOVEMENT.distance_to(_movement.cell_of(worker), building.footprint) != 1:
			_movement.order_near(worker, [building.footprint])
		else:
			working += 1
	if working == 0:
		return
	building.work = mini(building.work + working + 2, _build_work(building))
	if _complete(building):
		for worker in building.builders:
			_assignments.erase(worker)
		building.builders.clear()
		var accepts: int = _rules.buildings[building.kind].accepts
		if accepts >= 0 and not _economy.add_dropoff(id, building.side, building.footprint, accepts):
			push_error("Cannot register completed processing centre %d as a drop-off." % id)
		building_completed.emit(id, building.side)
	building_changed.emit(id)


func _advance_queue(id: int, building: Building) -> void:
	var kind: String = _rules.buildings[building.kind].trains
	var unit: DATA.UnitRule = _rules.units[kind]
	var previous := building.queue[0]
	# A unit starts only while the side has a free population place; once started it finishes.
	if previous == 0 and housed(building.side):
		return
	building.queue[0] = mini(previous + 1, unit.train_ticks)
	var spawned := false
	if building.queue[0] == unit.train_ticks:
		for cell in _perimeter(building.footprint):
			if not _movement.add_unit(_next_id, cell, unit.ticks_per_cell):
				continue
			var new_id := _allocate_id()
			if kind == "Worker" and not _economy.add_worker(new_id, building.side):
				push_error("Cannot register trained worker %d." % new_id)
			building.queue.pop_front()
			unit_spawned.emit(new_id, building.side, kind)
			spawned = true
			break
	if spawned or building.queue[0] != previous:
		building_changed.emit(id)


func _perimeter(site: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(site.position.x, site.end.x):
		cells.append(Vector2i(x, site.position.y - 1))
	for y in range(site.position.y, site.end.y):
		cells.append(Vector2i(site.end.x, y))
	for x in range(site.end.x - 1, site.position.x - 1, -1):
		cells.append(Vector2i(x, site.end.y))
	for y in range(site.end.y - 1, site.position.y - 1, -1):
		cells.append(Vector2i(site.position.x - 1, y))
	return cells


func _complete(building: Building) -> bool:
	return building.work >= _build_work(building)


func _build_work(building: Building) -> int:
	return _rules.buildings[building.kind].build_ticks * WORK_PER_TICK


func _owns(id: int, side: int) -> bool:
	return _buildings.has(id) and _buildings[id].side == side


func _allocate_id() -> int:
	var id := _next_id
	_next_id += 1
	return id
