extends SceneTree

const MOVEMENT := preload("res://movement.gd")
const ECONOMY := preload("res://economy.gd")
const DATA := preload("res://production_data.gd")
const PRODUCTION := preload("res://production.gd")
const COMBAT := preload("res://combat.gd")
const FUNDS := Vector4i(200, 400, 100, 0)

class Fixture:
	var rules := DATA.new()
	var movement: MOVEMENT
	var economy: ECONOMY
	var production: PRODUCTION
	var combat: COMBAT

	func _init(blocks: Array[Rect2i] = []) -> void:
		movement = MOVEMENT.new(Vector2i(12, 12), blocks)
		economy = ECONOMY.new(movement, FUNDS, 10, 5)
		if rules.load_rules("res://rules.cfg"):
			production = PRODUCTION.new(movement, economy, rules, 20)
			combat = COMBAT.new(movement, economy, production, rules)

	func unit(id: int, side: int, kind: String, cell: Vector2i) -> bool:
		if not movement.add_unit(id, cell, rules.units[kind].ticks_per_cell):
			return false
		return combat.add_unit(id, side, kind) and (kind != "Worker" or economy.add_worker(id, side))

	func tick(count: int) -> void:
		for i in count:
			movement.tick()
			economy.tick()
			production.tick()
			combat.tick()


var _failures := 0


func _initialize() -> void:
	_damage_rule()
	_damage_and_cadence()
	_worker_attacks_only_when_ordered()
	_vehicle_range_and_cadence()
	_simultaneous_deaths()
	_moving_target_cleanup()
	_destruction_clears_queue()
	_research()
	_construction_site_hp()
	if _failures == 0:
		print("Combat targeting, combat cleanup and research checks passed.")
	quit(0 if _failures == 0 else 1)


func _damage_rule() -> void:
	var attacks: Array[Vector2i] = [Vector2i(3, 7), Vector2i(4, 2), Vector2i(15, 9)]
	var armors: Array[Vector2i] = [Vector2i(4, 0), Vector2i(3, 5), Vector2i(19, 0)]
	_expect(DATA.damage(attacks, armors) == 4, "Only classes the target lists should add attack minus armour.")
	_expect(DATA.damage(attacks, armors, Vector2i(3, 1)) == 5, "A class bonus should add to the matching attack.")
	_expect(DATA.damage(attacks, [Vector2i(3, 9), Vector2i(4, 9)]) == 1
		and DATA.damage(attacks, [Vector2i(21, 0)]) == 1, "Damage must be at least one.")
	var rules := DATA.new()
	if _expect(rules.load_rules("res://rules.cfg"), "Could not load the original rules."):
		_expect(DATA.damage(rules.units["Infantry"].attacks, rules.buildings["Barracks"].armors) == 1,
			"Original Troopers should deal one damage to a Troop Center.")


func _damage_and_cadence() -> void:
	var arena := Fixture.new()
	if not _expect(arena.combat != null, "Could not load combat definitions."):
		return
	arena.rules.units["Worker"].armors = [Vector2i(3, 2), Vector2i(4, 0)]
	_expect(arena.unit(1, 0, "Infantry", Vector2i(1, 1))
		and arena.unit(2, 1, "Worker", Vector2i(3, 1)), "Could not add the first two combatants.")
	arena.rules.units["Worker"].armors = [Vector2i(3, 9), Vector2i(4, 5)]
	_expect(arena.unit(3, 1, "Worker", Vector2i(1, 3)) and arena.unit(4, 0, "Worker", Vector2i(2, 0)),
		"Could not add the armor and friendly-target fixtures.")
	var ids := PackedInt32Array([1])
	_expect(arena.combat.order_attack(ids, 2) == 1
		and arena.combat.order_attack(ids, 4) == 0 and arena.combat.order_attack(ids, 100) == 0
		and arena.combat.state(1).target == 2, "Invalid attacks should not replace a valid target.")
	arena.tick(1)
	_expect(arena.combat.state(2).hp == 35, "Ranged attack seven minus armour two must deal five damage.")
	arena.tick(19)
	_expect(arena.combat.state(2).hp == 35, "A second attack occurred inside the 20-tick reload.")
	arena.tick(1)
	_expect(arena.combat.state(2).hp == 30, "Infantry did not attack again exactly 20 ticks later.")
	_expect(arena.combat.order_attack(ids, 3) == 1, "Could not switch to the high-armor enemy.")
	arena.tick(20)
	_expect(arena.combat.state(3).hp == 39, "Armour above every attack must still take one damage.")


func _worker_attacks_only_when_ordered() -> void:
	var arena := Fixture.new()
	if not _expect(arena.combat != null, "Could not load worker attack fixture."):
		return
	_expect(arena.unit(1, 0, "Worker", Vector2i(1, 1)) and arena.unit(2, 1, "Worker", Vector2i(2, 1)),
		"Could not add the adjacent workers.")
	arena.tick(25)
	_expect(arena.combat.state(2).hp == 40 and arena.combat.state(1).hp == 40,
		"Idle workers should not attack on their own.")
	_expect(arena.combat.order_attack(PackedInt32Array([1]), 2) == 1, "Could not order the worker to attack.")
	arena.tick(1)
	_expect(arena.combat.state(2).hp == 37, "An ordered worker should deal its original melee attack of three.")


func _simultaneous_deaths() -> void:
	var arena := Fixture.new()
	if not _expect(arena.combat != null, "Could not load exchange fixture."):
		return
	arena.rules.units["Infantry"].hp = 4
	_expect(arena.unit(1, 1, "Infantry", Vector2i(3, 1)) and arena.unit(2, 0, "Infantry", Vector2i(2, 1)),
		"Could not add the two low-HP combatants.")
	_expect(arena.combat.order_attack(PackedInt32Array([1]), 2) == 1, "Could not order the attacking unit.")
	arena.tick(1)
	_expect(arena.combat.state(1).is_empty() and arena.combat.state(2).is_empty()
		and not arena.movement.has_unit(1) and not arena.movement.has_unit(2),
		"An idle infantry unit did not retaliate, or one same-tick hit failed to apply.")


func _vehicle_range_and_cadence() -> void:
	var arena := Fixture.new()
	if not _expect(arena.combat != null, "Could not load vehicle range fixture."):
		return
	arena.rules.units["Worker"].hp = 60
	_expect(arena.unit(1, 0, "Vehicle", Vector2i(0, 1)) and arena.unit(2, 1, "Worker", Vector2i(7, 1)),
		"Could not add the vehicle and its range target.")
	arena.tick(1)
	_expect(arena.combat.state(2).hp == 60, "A vehicle should not shoot from seven cells away.")
	_expect(arena.combat.order_attack(PackedInt32Array([1]), 2) == 1, "Could not order the vehicle.")
	# The vehicle owns its next cell once its centre crosses the boundary, then halts and fires.
	var approach := 0
	while arena.combat.state(2).hp == 60 and approach < 20:
		arena.tick(1)
		approach += 1
	_expect(arena.movement.cell_of(1) == Vector2i(1, 1) and arena.combat.state(2).hp == 53
		and arena.movement.unit_is_idle(1),
		"The vehicle did not approach to exactly six cells, stop and deal seven damage.")
	arena.tick(17)
	_expect(arena.combat.state(2).hp == 53, "The vehicle shot again before 18 ticks elapsed.")
	arena.tick(1)
	_expect(arena.combat.state(2).hp == 46, "The vehicle did not fire again at the 18-tick interval.")


func _moving_target_cleanup() -> void:
	var arena := Fixture.new()
	if not _expect(arena.combat != null, "Could not load moving target fixture."):
		return
	arena.rules.units["Worker"].hp = 1
	_expect(arena.unit(1, 0, "Vehicle", Vector2i(1, 1)) and arena.unit(2, 1, "Worker", Vector2i(3, 1)),
		"Could not add the moving victim.")
	_expect(arena.movement.order_move(PackedInt32Array([2]), Vector2i(6, 1)).size() == 1
		and arena.combat.order_attack(PackedInt32Array([1]), 2) == 1, "Could not issue both orders.")
	arena.tick(1)
	_expect(arena.combat.state(2).is_empty() and arena.combat.state(1).target == 0
		and arena.economy.worker_side(2) == -1 and arena.movement.is_idle(),
		"Death retained an active order, a worker task or an attack target.")
	_expect(arena.movement.add_unit(8, Vector2i(3, 1), 1) and arena.movement.add_unit(9, Vector2i(4, 1), 1),
		"A dead moving unit failed to release its occupied and reserved cells.")


func _destruction_clears_queue() -> void:
	var footprint := Rect2i(5, 5, 2, 2)
	var arena := Fixture.new([footprint])
	if not _expect(arena.combat != null, "Could not load destruction fixture."):
		return
	arena.rules.units["Vehicle"].attacks.assign([Vector2i(3, 5000)])
	_expect(arena.production.add_headquarters(1, 1, footprint)
		and arena.unit(2, 0, "Vehicle", Vector2i(3, 7)), "Could not seed the ranged assault.")
	_expect(arena.production.queue_unit(1, 1) == PRODUCTION.Result.OK
		and arena.combat.order_attack(PackedInt32Array([2]), 1) == 1, "Could not start training and the assault.")
	arena.tick(1)
	_expect(arena.combat.state(1).is_empty() and arena.production.building_state(1).is_empty()
		and arena.combat.state(2).target == 0,
		"Manhattan range to the nearest footprint tile or destroyed building cleanup failed.")
	arena.tick(arena.rules.units["Worker"].train_ticks + 5)
	_expect(not arena.movement.has_unit(20) and arena.economy.stockpile(1).x == FUNDS.x - arena.rules.units["Worker"].cost.x
		and arena.movement.add_unit(10, footprint.position, 1),
		"A destroyed HQ still spawned a queued unit, refunded the order or blocked the map.")


func _research() -> void:
	var arena := Fixture.new()
	if not _expect(arena.combat != null, "Could not load research fixture."):
		return
	arena.rules.units["Worker"].hp = 200
	_expect(arena.unit(1, 0, "Worker", Vector2i(2, 3)) and arena.unit(2, 0, "Worker", Vector2i(2, 6))
		and arena.unit(3, 0, "Infantry", Vector2i(0, 0)) and arena.unit(4, 1, "Worker", Vector2i(1, 0))
		and arena.production.add_headquarters(5, 0, Rect2i(9, 9, 2, 2)),
		"Could not seed the builders, test combatants and the HQ that houses training.")
	var barracks_ticks: int = arena.rules.buildings["Barracks"].build_ticks
	var workshop_ticks: int = arena.rules.buildings["Workshop"].build_ticks
	# Start the Workshop late enough that it is one tick short when the Barracks completes.
	var head_start := barracks_ticks - workshop_ticks + 1
	var barracks := arena.production.place(1, "Barracks", Vector2i(3, 3))
	var workshop := 0
	for i in barracks_ticks:
		if i == maxi(head_start, 0):
			workshop = arena.production.place(2, "Workshop", Vector2i(3, 6))
		arena.production.tick()
	_expect(barracks > 0 and workshop > 0, "Could not place both research prerequisite buildings.")
	_expect(arena.production.building_state(barracks).complete
		and not arena.production.building_state(workshop).complete,
		"The research fixture needs a complete Barracks and an incomplete Workshop.")
	var stock := arena.economy.stockpile(0)
	_expect(arena.production.start_research(barracks, 0) == PRODUCTION.Result.PREREQUISITE
		and arena.economy.stockpile(0) == stock, "An incomplete Workshop allowed early research.")
	while workshop > 0 and not arena.production.building_state(workshop).complete:
		arena.production.tick()
	arena.combat.tick()
	_expect(arena.combat.state(4).hp == 193, "The existing infantry should start at seven damage.")
	_expect(arena.production.queue_unit(barracks, 0) == PRODUCTION.Result.OK
		and arena.production.start_research(barracks, 0) == PRODUCTION.Result.OK, "Research cannot run alongside training.")
	var after := stock - arena.rules.units["Infantry"].cost - arena.rules.upgrade_cost
	_expect(arena.economy.stockpile(0) == after
		and arena.production.start_research(barracks, 0) == PRODUCTION.Result.INVALID,
		"An in-progress upgrade allowed duplicate spending.")
	var trooper: int = arena.combat.units_of(0, "Infantry")[0]
	var shown: int = arena.combat.details(trooper).attack
	var researched: Array = []
	arena.production.research_completed.connect(func(id: int, side: int) -> void: researched.append([id, side]))
	for i in 29:
		arena.production.tick()
	_expect(not arena.production.upgraded(0) and researched.is_empty()
		and arena.production.building_state(barracks).queue == [29],
		"Research must be unfinished at tick 29 and must not occupy the training queue.")
	arena.production.tick()
	_expect(arena.production.upgraded(0) and not arena.production.upgraded(1)
		and arena.economy.stockpile(0) == after
		and arena.production.start_research(barracks, 0) == PRODUCTION.Result.INVALID,
		"Upgrade completed at the wrong time, affected both sides or charged twice.")
	arena.production.tick()
	_expect(researched == [[barracks, 0]], "Research completion was not announced exactly once: %s." % [researched])
	var details := arena.combat.details(trooper)
	_expect(shown == 7 and details.attack == 8 and details.range == 3 and details.pierce_armor == 0
		and not arena.combat.state(trooper).has("attack"),
		"The displayed infantry attack, range or armour did not follow the rules and upgrade.")
	for i in 20:
		arena.combat.tick()
	_expect(arena.combat.state(4).hp == 185, "Research did not increase an existing infantry attack by one.")


## C-23 (M37-EXE-005): a site starts at 1 HP, grows with work, keeps earlier damage, and reaches
## full HP when complete.
func _construction_site_hp() -> void:
	var arena := Fixture.new()
	if not _expect(arena.combat != null and arena.unit(2, 0, "Worker", Vector2i(2, 3)),
			"Cannot seed the construction-HP fixture."):
		return
	var rule: DATA.BuildingRule = arena.rules.buildings["Barracks"]
	var site := arena.production.place(2, "Barracks", Vector2i(3, 5))
	if not _expect(site > 0, "Cannot place the Barracks site."):
		return
	_expect(arena.combat.state(site).hp == 1, "A new site should start at 1 HP, not %d." % arena.combat.state(site).hp)
	var total := rule.build_ticks * PRODUCTION.WORK_PER_TICK
	var guard := 0
	while arena.production.building_state(site).work * 2 < total and guard < rule.build_ticks * 4:
		arena.tick(1)
		guard += 1
	var work: int = arena.production.building_state(site).work
	var expected := 1 + (rule.hp - 1) * work / total
	_expect(work < total and arena.combat.state(site).hp == expected,
		"A half-built site should have %d HP for %d/%d work, not %d." % [expected, work, total,
		arena.combat.state(site).hp])
	arena.combat._actors[site].hp -= 5
	arena.tick(1)
	var after: int = arena.production.building_state(site).work
	_expect(arena.combat.state(site).hp == 1 + (rule.hp - 1) * after / total - 5,
		"Damage taken during construction should persist as the site grows.")
	guard = 0
	while not arena.production.building_state(site).complete and guard < rule.build_ticks * 4:
		arena.tick(1)
		guard += 1
	_expect(arena.combat.state(site).hp == rule.hp - 5,
		"A finished building should reach full HP minus earlier damage, not %d." % arena.combat.state(site).hp)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error("Combat test: " + message)
	return condition
