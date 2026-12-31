extends RefCounted

const MOVEMENT := preload("res://movement.gd")

const RESOURCES := ["Food", "Carbon", "Ore", "Nova"]

enum Task { IDLE, TO_PATCH, GATHERING, TO_DROPOFF, WAITING_FOR_DROPOFF, WAITING_FOR_PATCH }

signal delivered(side: int, worker: int, resource: int, amount: int)

class Worker:
	var side: int
	var patch_id := 0
	var cargo_resource := -1
	var cargo := 0
	var progress := 0
	var task := Task.IDLE


class Patch:
	var cell: Vector2i
	var resource: int
	var remaining: int


class Dropoff:
	var side: int
	var footprint: Rect2i
	var accepts: int


var _movement: MOVEMENT
var _capacity: int
var _gather_ticks: int
var _stocks: Array[Vector4i]
var _workers: Dictionary[int, Worker] = {}
var _patches: Dictionary[int, Patch] = {}
var _dropoffs: Dictionary[int, Dropoff] = {}
var _worker_ids := PackedInt32Array()
var _dropoff_ids := PackedInt32Array()


func _init(movement: MOVEMENT, starting_stockpile: Vector4i, capacity: int, gather_ticks: int) -> void:
	_movement = movement
	_stocks = [starting_stockpile, starting_stockpile]
	_capacity = capacity
	_gather_ticks = gather_ticks


func add_worker(id: int, side: int) -> bool:
	if _workers.has(id) or not _movement.has_unit(id) or side < 0 or side >= _stocks.size():
		return false
	var worker := Worker.new()
	worker.side = side
	_workers[id] = worker
	_worker_ids.append(id)
	_worker_ids.sort()
	return true


func add_patch(id: int, cell: Vector2i, resource: int, quantity: int) -> bool:
	if id <= 0 or _patches.has(id) or resource < 0 or resource >= RESOURCES.size() or quantity <= 0:
		return false
	var patch := Patch.new()
	patch.cell = cell
	patch.resource = resource
	patch.remaining = quantity
	_patches[id] = patch
	return true


## accepts is a resource index, or -1 for every resource.
func add_dropoff(id: int, side: int, footprint: Rect2i, accepts := -1) -> bool:
	if id <= 0 or _dropoffs.has(id) or side < 0 or side >= _stocks.size() or not footprint.has_area() \
			or accepts < -1 or accepts >= RESOURCES.size():
		return false
	var dropoff := Dropoff.new()
	dropoff.side = side
	dropoff.footprint = footprint
	dropoff.accepts = accepts
	_dropoffs[id] = dropoff
	_dropoff_ids.append(id)
	_dropoff_ids.sort()
	return true


func order_gather(ids: PackedInt32Array, patch_id: int) -> int:
	if not _patches.has(patch_id) or _patches[patch_id].remaining == 0:
		return 0
	var accepted := 0
	for id in _worker_ids:
		if not ids.has(id):
			continue
		var worker: Worker = _workers[id]
		_movement.stop(id)
		worker.patch_id = patch_id
		worker.progress = 0
		worker.task = Task.TO_PATCH
		accepted += 1
	return accepted


func interrupt_moves(accepted: PackedInt32Array) -> void:
	for id in accepted:
		if _workers.has(id):
			_clear_task(_workers[id])


func tick() -> void:
	for id in _worker_ids:
		var worker: Worker = _workers[id]
		if worker.patch_id == 0 or not _movement.unit_is_idle(id):
			continue
		var patch: Patch = _patches[worker.patch_id]
		if worker.cargo > 0 and (worker.cargo == _capacity
				or patch.remaining == 0 or worker.cargo_resource != patch.resource):
			_deliver(id, worker)
		elif patch.remaining == 0:
			_clear_task(worker)
		else:
			_gather(id, worker, patch)


func stockpile(side: int) -> Vector4i:
	return _stocks[side]


func worker_side(id: int) -> int:
	return _workers[id].side if _workers.has(id) else -1


func task_of(id: int) -> Task:
	return _workers[id].task if _workers.has(id) else Task.IDLE


func has_cargo(id: int) -> bool:
	return _workers.has(id) and _workers[id].cargo > 0


func remove_worker(id: int) -> void:
	if _workers.erase(id):
		_worker_ids.remove_at(_worker_ids.find(id))


func remove_dropoff(id: int) -> void:
	if _dropoffs.erase(id):
		_dropoff_ids.remove_at(_dropoff_ids.find(id))


func try_spend(side: int, cost: Vector4i) -> bool:
	if side < 0 or side >= _stocks.size() or cost != cost.max(Vector4i.ZERO) or cost != cost.min(_stocks[side]):
		return false
	_stocks[side] -= cost
	return true


func refund(side: int, cost: Vector4i) -> void:
	_stocks[side] += cost


func remaining(patch_id: int) -> int:
	return _patches[patch_id].remaining


func snapshot() -> Dictionary:
	var stocks: Array = []
	for stock in _stocks:
		stocks.append([stock.x, stock.y, stock.z, stock.w])
	var workers: Array[Dictionary] = []
	for id in _worker_ids:
		var worker: Worker = _workers[id]
		workers.append({"id": id, "side": worker.side, "patch_id": worker.patch_id,
			"cargo_resource": worker.cargo_resource, "cargo": worker.cargo,
			"progress": worker.progress, "task": worker.task})
	var patches: Array[Dictionary] = []
	var patch_ids := _patches.keys()
	patch_ids.sort()
	for id in patch_ids:
		var patch: Patch = _patches[id]
		patches.append({"id": id, "remaining": patch.remaining})
	return {"stocks": stocks, "workers": workers, "patches": patches}


func _gather(id: int, worker: Worker, patch: Patch) -> void:
	var footprint := Rect2i(patch.cell, Vector2i.ONE)
	if MOVEMENT.distance_to(_movement.cell_of(id), footprint) != 1:
		var nearest := _movement.order_near(id, [footprint])
		worker.task = Task.TO_PATCH if nearest >= 0 else Task.WAITING_FOR_PATCH
		return
	worker.task = Task.GATHERING
	worker.progress += 1
	if worker.progress == _gather_ticks:
		worker.progress = 0
		worker.cargo_resource = patch.resource
		worker.cargo += 1
		patch.remaining -= 1


func _deliver(id: int, worker: Worker) -> void:
	var sites: Array[Rect2i] = []
	for site_id in _dropoff_ids:
		var site: Dropoff = _dropoffs[site_id]
		if site.side == worker.side and site.accepts in [-1, worker.cargo_resource]:
			sites.append(site.footprint)
	var nearest := _movement.order_near(id, sites)
	if nearest < 0:
		worker.task = Task.WAITING_FOR_DROPOFF
		return
	if not _movement.unit_is_idle(id):
		worker.task = Task.TO_DROPOFF
		return
	var stock := _stocks[worker.side]
	var resource := worker.cargo_resource
	var amount := worker.cargo
	stock[resource] += amount
	_stocks[worker.side] = stock
	worker.cargo = 0
	worker.cargo_resource = -1
	worker.task = Task.TO_PATCH
	if _patches[worker.patch_id].remaining == 0:
		_clear_task(worker)
	delivered.emit(worker.side, id, resource, amount)


func _clear_task(worker: Worker) -> void:
	worker.patch_id = 0
	worker.progress = 0
	worker.task = Task.IDLE
