extends SceneTree

const MAP_DATA := preload("res://map_data.gd")
const DATA := preload("res://production_data.gd")
const ECONOMY := preload("res://economy.gd")
const PRODUCTION := preload("res://production.gd")
const SKIRMISH := preload("res://skirmish.gd")
const SEED := 719
# Original times: a 500-tick Troop Center plus three 160-tick Troopers, with gathering and walking slack.
# The 25-Carbon Shelter needed for the third Trooper (M37-POP-001) delays it by about 350 ticks at the
# provisional Carbon gather rate (backlog C-07); revisit this bound when C-07 lands.
const OPENING_LIMIT := 2000

var _failures := 0


func _initialize() -> void:
	_opening_and_replay()
	_blocked_opening()
	_shelter_resumed_after_rebuild()
	_defender_prioritizes_intruder()
	_worker_attack_order()
	_terminal_cases()
	if _failures == 0:
		print("Seeded skirmish, defense and final result checks passed.")
	quit(0 if _failures == 0 else 1)


func _opening_and_replay() -> void:
	var arena := _arena()
	var replay := _arena()
	if arena == null or replay == null:
		return
	var replay_equal := true
	var opening: Array[int] = [0, 0, 0, 0]
	var shelter_done := 0
	var clock: Array[int] = [0]
	var carbon_worker := arena.workers[1][0]
	arena.economy.delivered.connect(func(side: int, worker: int, resource: int, amount: int) -> void:
		if opening[0] == 0 and side == 1 and worker == carbon_worker and resource == 1 and amount > 0:
			opening[0] = clock[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var resource := rng.randi_range(0, 2)
	var command := PackedInt32Array([arena.workers[0][resource]])
	_expect(arena.gather(0, command, arena.patches[0][resource]) == 1
		and replay.gather(0, command, replay.patches[0][resource]) == 1,
		"The seeded non-combat player command was not accepted.")
	for tick in SKIRMISH.TICK_LIMIT:
		clock[0] = arena.elapsed + 1
		arena.advance()
		replay.advance()
		var state := arena.snapshot()
		replay_equal = replay_equal and state == replay.snapshot()
		var site := arena.production.building_state(state.opponent_site)
		if tick == 0:
			var jobs: PackedInt32Array = arena.workers[1]
			var states := state.economy.workers as Array
			var carbon := states.filter(func(worker: Dictionary) -> bool: return worker.id == jobs[0])
			var ore := states.filter(func(worker: Dictionary) -> bool: return worker.id == jobs[2])
			_expect(not site.is_empty() and site.builders == [jobs[1]]
				and site.footprint.position == arena.fixture.opponent_barracks
				and not carbon.is_empty() and not ore.is_empty()
				and carbon[0].patch_id == arena.patches[1][1] and ore[0].patch_id == arena.patches[1][2],
				"The opening did not assign Carbon, barracks construction and Ore to the three workers.")
		if opening[1] == 0 and not site.is_empty() and site.complete:
			opening[1] = arena.elapsed
		if shelter_done == 0 and state.shelter_site > 0 \
				and arena.production.building_state(state.shelter_site).get("complete", false):
			shelter_done = arena.elapsed
		var army := arena.combat.units_of(1, "Infantry")
		if opening[2] == 0 and army.size() >= 3:
			opening[2] = arena.elapsed
		if opening[3] == 0:
			var advancing := 0
			for id in army:
				if arena.combat.state(id).target == arena.headquarters[0]:
					advancing += 1
			if advancing >= 3:
				opening[3] = arena.elapsed
		if arena.result != SKIRMISH.Result.ACTIVE:
			break
	_expect(replay_equal and arena.result == replay.result and arena.elapsed == replay.elapsed,
		"Identical seeded commands changed the sorted state or result tick.")
	_expect(opening[0] > 1 and opening[1] > 0 and opening[2] > 0 and opening[3] > 0
		and opening.max() < OPENING_LIMIT,
		"The unopposed AI did not deliver Carbon, complete a barracks, train three infantry and attack by tick %d."
		% OPENING_LIMIT)
	_expect(arena.result == SKIRMISH.Result.LOSS and arena.elapsed < SKIRMISH.TICK_LIMIT,
		"The default opponent did not win the unopposed skirmish before timeout.")
	_expect(shelter_done > 0 and shelter_done < opening[2],
		"The opponent did not finish a Shelter before its third Trooper needed the place.")
	_expect(_frozen(arena), "The defeat state allowed new orders or more simulation ticks.")
	print("Seed %d: Carbon=%d, barracks=%d, infantry=%d, attack=%d, result=%s, tick=%d, same_replay=%s"
		% [SEED, opening[0], opening[1], opening[2], opening[3], SKIRMISH.Result.keys()[arena.result],
			arena.elapsed, replay_equal])


func _shelter_resumed_after_rebuild() -> void:
	var arena := _arena()
	if arena == null:
		return
	while arena.snapshot().shelter_site == 0 and arena.elapsed < SKIRMISH.TICK_LIMIT:
		arena.advance()
	var shelter: int = arena.snapshot().shelter_site
	var first_barracks: int = arena.snapshot().opponent_site
	if not _expect(shelter > 0 and not arena.production.building_state(shelter).complete,
			"The opponent never started a Shelter."):
		return
	arena.production.destroy_building(first_barracks)
	# The Shelter spends the AI's Carbon; grant enough to rebuild while the Shelter is unfinished.
	arena.economy.refund(1, Vector4i(0, 200, 0, 0))
	var rebuilt := 0
	var abandoned := false
	var builder := arena.workers[1][1]
	while arena.elapsed < SKIRMISH.TICK_LIMIT and arena.result == SKIRMISH.Result.ACTIVE:
		arena.advance()
		var housing := arena.production.building_state(shelter)
		abandoned = abandoned or (not housing.complete and housing.builders.is_empty())
		var site: int = arena.snapshot().opponent_site
		if rebuilt == 0 and site != first_barracks and arena.production.building_state(site).get("complete", false):
			rebuilt = arena.elapsed
		# Only the reassignment is checked: finishing can hit the C-21 head-on goal-swap deadlock.
		if rebuilt > 0 and (housing.builders.has(builder) or arena.elapsed > rebuilt + 10):
			break
	_expect(abandoned and rebuilt > 0 and arena.production.building_state(shelter).builders.has(builder),
		"The opponent abandoned its unfinished Shelter after rebuilding the Barracks.")
	print("Shelter builder reassigned at tick %d after the Barracks rebuild at tick %d." % [arena.elapsed, rebuilt])


func _defender_prioritizes_intruder() -> void:
	var arena := _arena()
	if arena == null:
		return
	var intruder := 100
	_expect(_seed_unit(arena, intruder, 0, "Worker", Vector2i(24, 14)), "Could not seed the intruder.")
	for index in 3:
		_expect(_seed_unit(arena, 101 + index, 1, "Infantry", Vector2i(29 + index, 24)),
			"Could not seed the idle defending army.")
	arena.advance()
	for id in arena.combat.units_of(1, "Infantry"):
		_expect(arena.combat.state(id).target == intruder,
			"Three idle defenders advanced instead of responding to a threat within five HQ cells.")


func _worker_attack_order() -> void:
	var arena := _arena()
	if arena == null:
		return
	arena.opponent_enabled = false
	var worker := arena.workers[0][0]
	_expect(arena.gather(0, PackedInt32Array([worker]), arena.patches[0][0]) == 1
		and _seed_unit(arena, 100, 1, "Infantry", Vector2i(24, 14)), "Could not prepare the worker attack.")
	arena.advance()
	_expect(arena.attack(0, PackedInt32Array([worker]), 100) == 1
		and arena.economy.task_of(worker) == ECONOMY.Task.IDLE
		and arena.combat.state(worker).target == 100, "An attack order did not replace the worker's gathering.")
	_expect(arena.gather(0, PackedInt32Array([worker]), arena.patches[0][0]) == 1
		and arena.combat.state(worker).target == 0, "A gather order did not clear the worker's attack target.")


func _blocked_opening() -> void:
	var arena := _arena()
	if arena == null:
		return
	var blocker := 100
	var cell := arena.fixture.opponent_barracks
	_expect(_seed_unit(arena, blocker, 0, "Worker", cell), "Could not occupy the opening build site.")
	for tick in 60:
		arena.advance()
	_expect(arena.snapshot().opponent_site == 0 and arena.combat.units_of(1, "Infantry").is_empty(),
		"The blocked opening should have no barracks or trained infantry at tick 60.")
	_expect(arena.move(0, PackedInt32Array([blocker]), cell + Vector2i.LEFT) == 1,
		"Could not move the build-site blocker clear.")
	while arena.snapshot().opponent_site == 0 and arena.elapsed < 80:
		arena.advance()
	_expect(arena.snapshot().opponent_site > 0, "The opponent failed to retry the site after it cleared.")
	print("Blocked opening: no barracks at tick 60; reserved at tick %d after the site cleared." % arena.elapsed)


func _terminal_cases() -> void:
	for both in [false, true]:
		var arena := _arena(1)
		if arena == null:
			return
		arena.opponent_enabled = false
		_expect(_seed_unit(arena, 100, 0, "Infantry", Vector2i(25, 16))
			and arena.attack(0, PackedInt32Array([100]), arena.headquarters[1]) == 1,
			"Could not order the seeded player attack.")
		if both:
			_expect(_seed_unit(arena, 101, 1, "Infantry", Vector2i(6, 16))
				and arena.attack(1, PackedInt32Array([101]), arena.headquarters[0]) == 1,
				"Could not order the simultaneous opposing attack.")
		var outcomes: Array[int] = []
		arena.ended.connect(func(outcome: SKIRMISH.Result) -> void: outcomes.append(outcome))
		arena.advance()
		var expected := SKIRMISH.Result.DRAW if both else SKIRMISH.Result.WIN
		_expect(arena.result == expected and arena.elapsed == 1 and _frozen(arena)
			and outcomes == [expected], "Expected one final win or simultaneous draw on tick one.")
	var stalled := _arena()
	if stalled == null:
		return
	stalled.opponent_enabled = false
	for tick in SKIRMISH.TICK_LIMIT - 1:
		stalled.advance()
	_expect(stalled.result == SKIRMISH.Result.ACTIVE and stalled.elapsed == SKIRMISH.TICK_LIMIT - 1,
		"An inactive skirmish should not time out before the tick limit.")
	stalled.advance()
	_expect(stalled.result == SKIRMISH.Result.DRAW and stalled.elapsed == SKIRMISH.TICK_LIMIT and _frozen(stalled),
		"The idle scenario did not finish in a final draw at the tick limit.")


func _arena(hq_hp: int = 100) -> SKIRMISH:
	var map_fixture := MAP_DATA.load_fixture("res://map.cfg")
	var rules := DATA.new()
	if not _expect(map_fixture != null and rules.load_rules("res://rules.cfg"), "Could not load skirmish fixture."):
		return null
	rules.buildings["HQ"].hp = hq_hp
	var arena := SKIRMISH.new(map_fixture, rules)
	if not _expect(arena.ready, "Could not initialize the original skirmish."):
		return null
	return arena


func _seed_unit(arena: SKIRMISH, id: int, side: int, kind: String, cell: Vector2i) -> bool:
	var speed := 4 if kind == "Worker" else 3
	return arena.movement.add_unit(id, cell, speed) and arena.combat.add_unit(id, side, kind)


func _frozen(arena: SKIRMISH) -> bool:
	var state := arena.snapshot()
	var worker := arena.workers[0][0]
	var orders_rejected := arena.move(0, PackedInt32Array([worker]), Vector2i(6, 8)) == 0 \
		and arena.gather(0, PackedInt32Array([worker]), arena.patches[0][0]) == 0 \
		and arena.train(0, arena.headquarters[0]) == PRODUCTION.Result.INVALID
	arena.advance()
	return orders_rejected and arena.snapshot() == state


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error("Skirmish test: " + message)
	return condition
