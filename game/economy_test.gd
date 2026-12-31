extends SceneTree

const MOVEMENT := preload("res://movement.gd")
const ECONOMY := preload("res://economy.gd")
const START := Vector4i(60, 60, 40, 0)

var _worker_ids := PackedInt32Array([1])
var _failures := 0


func _initialize() -> void:
	_gather_deliver_deplete()
	_missing_dropoff()
	_interrupt_switch_and_snapshot()
	_dropoff_tie()
	_resource_specific_dropoff()
	if _failures == 0:
		print("Economy conservation, interruption, drop-off and snapshot checks passed.")
	quit(0 if _failures == 0 else 1)


func _gather_deliver_deplete() -> void:
	var patch := Rect2i(1, 1, 1, 1)
	var hq := Rect2i(5, 1, 2, 2)
	var sim := MOVEMENT.new(Vector2i(8, 5), [patch, hq])
	var economy := ECONOMY.new(sim, START, 10, 5)
	if not _expect(sim.add_unit(1, Vector2i(1, 2), 1) and economy.add_worker(1, 0)
			and economy.add_patch(10, patch.position, 0, 12) and economy.add_dropoff(11, 0, hq),
			"Could not seed the 12-Food fixture."):
		return
	_expect(economy.order_gather(_worker_ids, 10) == 1, "The patch order was rejected.")
	var credits: Array[int] = []
	var credited := 0
	var early_loads := {4: 0, 5: 1, 50: 10}
	for tick in range(1, 121):
		_tick(sim, economy)
		var worker := _worker(economy)
		var stored := economy.stockpile(0).x - START.x
		_expect(economy.remaining(10) + int(worker.cargo) + stored == 12,
			"Food was lost or created at tick %d." % tick)
		_expect(worker.cargo <= 10, "A worker exceeded carry capacity.")
		if early_loads.has(tick):
			_expect(worker.cargo == early_loads[tick] and stored == 0,
				"Gather cadence or the first return trigger differed from the fixture.")
		if stored != credited:
			credits.append(stored - credited)
			credited = stored
			_expect(MOVEMENT.distance_to(sim.cell_of(1), hq) == 1 and worker.cargo == 0,
				"Food credited without arrival adjacent to the HQ.")
	_expect(credits == [10, 2] and economy.remaining(10) == 0
		and _worker(economy).task == ECONOMY.Task.IDLE and economy.stockpile(1) == START,
		"Expected two deliveries, depletion, an idle worker and unchanged opposing stock.")
	_expect(economy.order_gather(_worker_ids, 10) == 0, "A depleted patch accepted a new task.")


func _missing_dropoff() -> void:
	var patch := Rect2i(1, 1, 1, 1)
	var wall := Rect2i(4, 0, 1, 5)
	var unreachable := Rect2i(5, 2, 2, 2)
	var enemy := Rect2i(0, 3, 2, 2)
	var reachable := Rect2i(2, 2, 2, 2)
	var sim := MOVEMENT.new(Vector2i(8, 5), [patch, wall, unreachable, enemy, reachable])
	var economy := ECONOMY.new(sim, START, 10, 5)
	if not _expect(sim.add_unit(1, Vector2i(1, 2), 1) and economy.add_worker(1, 0)
			and economy.add_patch(10, patch.position, 0, 2) and economy.add_dropoff(11, 1, enemy)
			and economy.add_dropoff(12, 0, unreachable), "Could not seed the isolated depot fixture."):
		return
	_expect(economy.order_gather(_worker_ids, 10) == 1, "Could not order the isolated gather.")
	_tick(sim, economy, 30)
	var worker := _worker(economy)
	_expect(worker.cargo == 2 and worker.task == ECONOMY.Task.WAITING_FOR_DROPOFF
		and economy.remaining(10) == 0 and economy.stockpile(0) == START and economy.stockpile(1) == START,
		"Missing friendly reachable drop-off must preserve the load, without credit.")
	_expect(economy.add_dropoff(13, 0, reachable), "Could not register the late drop-off.")
	_tick(sim, economy)
	_expect(_worker(economy).cargo == 0 and economy.stockpile(0) == START + Vector4i(2, 0, 0, 0),
		"The waiting worker did not deposit when a friendly drop-off became reachable.")


func _interrupt_switch_and_snapshot() -> void:
	var food := Rect2i(1, 1, 1, 1)
	var fiber := Rect2i(1, 3, 1, 1)
	var hq := Rect2i(5, 1, 2, 2)
	var sim := MOVEMENT.new(Vector2i(8, 5), [food, fiber, hq])
	var economy := ECONOMY.new(sim, START, 10, 5)
	if not _expect(sim.add_unit(1, Vector2i(1, 2), 1) and economy.add_worker(1, 0)
			and economy.add_patch(10, food.position, 0, 12) and economy.add_patch(11, fiber.position, 1, 2)
			and economy.add_dropoff(12, 0, hq), "Could not seed the task switching fixture."):
		return
	_expect(economy.order_gather(_worker_ids, 10) == 1, "The initial gather order was rejected.")
	_tick(sim, economy, 7)
	var saved := economy.snapshot()
	var decoded: Variant = JSON.parse_string(JSON.stringify(saved))
	_expect(decoded is Dictionary and decoded.workers[0].cargo == 1
		and decoded.workers[0].progress == 2 and decoded.workers[0].patch_id == 10
		and decoded.workers[0].cargo_resource == 0 and decoded.workers[0].task == ECONOMY.Task.GATHERING
		and decoded.patches[0].remaining == 11 and decoded.stocks[0] == [60.0, 60.0, 40.0, 0.0],
		"Economy snapshot omitted data needed to resume a partially completed gather.")
	var accepted := sim.order_move(_worker_ids, Vector2i(3, 2))
	_expect(accepted == _worker_ids, "The interrupting ground order was rejected.")
	economy.interrupt_moves(accepted)
	_tick(sim, economy, 12)
	var worker := _worker(economy)
	_expect(worker.cargo == 1 and worker.progress == 0 and worker.task == ECONOMY.Task.IDLE
		and economy.stockpile(0) == START and economy.remaining(10) == 11
		and sim.cell_of(1) == Vector2i(3, 2) and saved.workers[0].progress == 2,
		"Interrupting a gather lost cargo, continued gathering, altered the snapshot or ignored the move.")
	_expect(economy.order_gather(_worker_ids, 11) == 1, "The replacement resource order was rejected.")
	for tick in 50:
		_tick(sim, economy)
		worker = _worker(economy)
		var stock := economy.stockpile(0) - START
		_expect(economy.remaining(10) + (worker.cargo if worker.cargo_resource == 0 else 0) + stock.x == 12
			and economy.remaining(11) + (worker.cargo if worker.cargo_resource == 1 else 0) + stock.y == 2,
			"A resource was lost or credited to the wrong stockpile after switching.")
		if economy.remaining(11) < 2:
			_expect(stock.x == 1, "A different resource was gathered before the previous load was delivered.")
	_expect(economy.stockpile(0) == START + Vector4i(1, 2, 0, 0),
		"The original load and the replacement load did not both arrive.")


func _dropoff_tie() -> void:
	var food := Rect2i(3, 3, 1, 1)
	var left := Rect2i(0, 2, 1, 1)
	var right := Rect2i(6, 2, 1, 1)
	var sim := MOVEMENT.new(Vector2i(7, 5), [food, left, right])
	var economy := ECONOMY.new(sim, START, 10, 5)
	if not _expect(sim.add_unit(1, Vector2i(3, 2), 1) and economy.add_worker(1, 0)
			and economy.add_patch(10, food.position, 0, 1)
			and economy.add_dropoff(21, 0, left) and economy.add_dropoff(20, 0, right),
			"Could not seed equal-length drop-offs."):
		return
	_expect(economy.order_gather(_worker_ids, 10) == 1, "The tie fixture gather order was rejected.")
	_tick(sim, economy, 12)
	_expect(economy.stockpile(0) == START + Vector4i(1, 0, 0, 0) and sim.cell_of(1) == Vector2i(5, 2),
		"Equal-length drop-off routes must prefer the lowest building ID.")


func _resource_specific_dropoff() -> void:
	var carbon := Rect2i(4, 1, 1, 1)
	var food_center := Rect2i(2, 1, 1, 1)
	var carbon_center := Rect2i(7, 1, 1, 1)
	var sim := MOVEMENT.new(Vector2i(9, 3), [carbon, food_center, carbon_center])
	var economy := ECONOMY.new(sim, START, 10, 5)
	if not _expect(sim.add_unit(1, Vector2i(4, 2), 1) and economy.add_worker(1, 0)
			and economy.add_patch(10, carbon.position, 1, 1) and economy.add_dropoff(20, 0, food_center, 0),
			"Could not seed the processing centre fixture."):
		return
	_expect(not economy.add_dropoff(30, 0, carbon_center, ECONOMY.RESOURCES.size())
		and not economy.add_dropoff(31, 0, carbon_center, -2), "A drop-off accepted an unknown resource.")
	_expect(economy.order_gather(_worker_ids, 10) == 1, "The Carbon gather order was rejected.")
	_tick(sim, economy, 15)
	_expect(_worker(economy).cargo == 1 and _worker(economy).task == ECONOMY.Task.WAITING_FOR_DROPOFF
		and economy.stockpile(0) == START, "A Food centre took a Carbon delivery.")
	_expect(economy.add_dropoff(21, 0, carbon_center, 1), "Could not register the Carbon centre.")
	_tick(sim, economy, 15)
	_expect(_worker(economy).cargo == 0 and economy.stockpile(0) == START + Vector4i(0, 1, 0, 0)
		and MOVEMENT.distance_to(sim.cell_of(1), carbon_center) == 1,
		"Carbon was not delivered to the farther Carbon centre.")


func _tick(sim: MOVEMENT, economy: ECONOMY, count: int = 1) -> void:
	for index in count:
		sim.tick()
		economy.tick()


func _worker(economy: ECONOMY) -> Dictionary:
	return economy.snapshot().workers[0]


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error("Economy test: " + message)
	return condition
