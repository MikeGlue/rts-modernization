extends RefCounted

const MOVEMENT := preload("res://movement.gd")
const ECONOMY := preload("res://economy.gd")
const PRODUCTION := preload("res://production.gd")
const DATA := preload("res://production_data.gd")

signal hit(attacker: int, target: int, damage: int)
signal defeated(id: int, building: bool)

# Genie classes behind the displayed attack and armour values (as in Age of Empires II).
const PIERCE_CLASS := 3
const MELEE_CLASS := 4

class Actor:
	var side: int
	var kind: String
	var hp: int
	var max_hp: int
	## Hit points a building has gained from construction so far (equals max_hp once complete).
	var built_hp := 0
	var armors: Array[Vector2i] = []
	var attack: DATA.UnitRule
	var footprint := Rect2i()
	var target := 0
	var cooldown := 0


var _movement: MOVEMENT
var _economy: ECONOMY
var _production: PRODUCTION
var _rules: DATA
var _actors: Dictionary[int, Actor] = {}


func _init(movement: MOVEMENT, economy: ECONOMY, production: PRODUCTION, rules: DATA) -> void:
	_movement = movement
	_economy = economy
	_production = production
	_rules = rules
	production.building_changed.connect(_observe_building)
	production.building_removed.connect(_forget_actor)
	production.unit_spawned.connect(add_unit)
	production.population_source = population


## Living units of a side; each takes one population place (DAT population storage -1).
func population(side: int) -> int:
	var count := 0
	for actor: Actor in _actors.values():
		if actor.side == side and actor.attack != null:
			count += 1
	return count


func add_unit(id: int, side: int, kind: String) -> bool:
	if not _movement.has_unit(id) or _actors.has(id) or not _rules.units.has(kind):
		return false
	var unit := Actor.new()
	unit.side = side
	unit.kind = kind
	unit.attack = _rules.units[kind]
	unit.armors = unit.attack.armors
	unit.hp = unit.attack.hp
	unit.max_hp = unit.hp
	_actors[id] = unit
	return true


func order_attack(ids: PackedInt32Array, target: int) -> int:
	if not _actors.has(target):
		return 0
	var accepted := 0
	var ordered := ids.duplicate()
	ordered.sort()
	var previous := 0
	for id in ordered:
		if id == previous or not _actors.has(id):
			continue
		previous = id
		var actor: Actor = _actors[id]
		if actor.attack == null or actor.side == _actors[target].side:
			continue
		_movement.stop(id)
		actor.target = target
		accepted += 1
	return accepted


func targeting(ids: PackedInt32Array, target: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	for id in ids:
		if _actors.has(id) and _actors[id].target == target and not result.has(id):
			result.append(id)
	return result


func interrupt_moves(accepted: PackedInt32Array) -> void:
	for id in accepted:
		if _actors.has(id):
			_actors[id].target = 0


func state(id: int) -> Dictionary:
	if not _actors.has(id):
		return {}
	var actor: Actor = _actors[id]
	return {"hp": actor.hp, "max_hp": actor.max_hp, "target": actor.target,
		"side": actor.side, "kind": actor.kind, "cooldown": actor.cooldown}


## Panel values: state() plus melee/pierce armour and, for units, attack and range.
## Kept out of state() because snapshot() and save checksums use that schema.
func details(id: int) -> Dictionary:
	var result := state(id)
	if result.is_empty():
		return result
	var actor: Actor = _actors[id]
	result["melee_armor"] = _class_amount(actor.armors, MELEE_CLASS)
	result["pierce_armor"] = _class_amount(actor.armors, PIERCE_CLASS)
	if actor.attack != null:
		var bonus := _rules.upgrade_damage if actor.kind == "Infantry" and _production.upgraded(actor.side) \
			else Vector2i.ZERO
		var melee := _class_amount(actor.attack.attacks, MELEE_CLASS)
		var pierce := _class_amount(actor.attack.attacks, PIERCE_CLASS)
		melee += bonus.y if bonus.x == MELEE_CLASS else 0
		pierce += bonus.y if bonus.x == PIERCE_CLASS else 0
		result["attack"] = maxi(melee, pierce)
		result["range"] = actor.attack.range_cells if pierce > 0 else 0
	return result


## Amount listed for one attack or armour class, or 0 when the class is absent.
static func _class_amount(pairs: Array[Vector2i], kind: int) -> int:
	for pair in pairs:
		if pair.x == kind:
			return pair.y
	return 0


func side_of(id: int) -> int:
	return _actors[id].side if _actors.has(id) else -1


func units_of(side: int, kind: String) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for id in _actors:
		var actor: Actor = _actors[id]
		if actor.side == side and actor.kind == kind and actor.attack != null:
			ids.append(id)
	ids.sort()
	return ids


func enemy_near(side: int, area: Rect2i, radius: int) -> int:
	var closest := 0
	var best := radius + 1
	for id in _actors:
		if _actors[id].side == side:
			continue
		var shape := _footprint(id)
		var probe := shape.position.clamp(area.position, area.end - Vector2i.ONE)
		var distance := MOVEMENT.distance_to(probe, shape)
		if distance < best or (closest != 0 and distance == best and id < closest):
			closest = id
			best = distance
	return closest


func snapshot() -> Array[Dictionary]:
	var ids := _actors.keys()
	ids.sort()
	var result: Array[Dictionary] = []
	for id in ids:
		var view := state(id)
		view["id"] = id
		result.append(view)
	return result


func tick() -> void:
	var ids: Array[int] = []
	ids.assign(_actors.keys())
	ids.sort()
	var pending: Dictionary[int, int] = {}
	for id in ids:
		var actor: Actor = _actors[id]
		if actor.attack == null:
			continue
		actor.cooldown = maxi(0, actor.cooldown - 1)
		var cell := _movement.cell_of(id)
		var target := actor.target
		if target == 0:
			if not actor.attack.auto_attack or not _movement.unit_is_idle(id):
				continue
			target = _nearest_in_range(ids, actor, cell)
			if target == 0:
				continue
		var footprint := _footprint(target)
		if MOVEMENT.distance_to(cell, footprint) > actor.attack.range_cells:
			if _movement.unit_is_idle(id):
				_movement.order_near(id, [footprint], actor.attack.range_cells)
			continue
		if not _movement.unit_is_idle(id):
			_movement.stop(id)
			if not _movement.unit_is_idle(id):
				continue
		if actor.cooldown == 0:
			var bonus := _rules.upgrade_damage if actor.kind == "Infantry" and _production.upgraded(actor.side) \
				else Vector2i.ZERO
			var damage := DATA.damage(actor.attack.attacks, _actors[target].armors, bonus)
			pending[target] = pending.get(target, 0) + damage
			actor.cooldown = actor.attack.attack_ticks
			hit.emit(id, target, damage)

	# All attackers alive at the start of this tick can contribute, even on a lethal exchange.
	var dead := PackedInt32Array()
	for id in ids:
		if pending.has(id):
			_actors[id].hp -= pending[id]
			if _actors[id].hp <= 0:
				dead.append(id)
	for id in dead:
		_destroy(id)


func _nearest_in_range(ids: Array[int], actor: Actor, cell: Vector2i) -> int:
	var target := 0
	var best := actor.attack.range_cells + 1
	for id in ids:
		if _actors[id].side == actor.side:
			continue
		var distance := MOVEMENT.distance_to(cell, _footprint(id))
		if distance < best:
			best = distance
			target = id
	return target


func _footprint(id: int) -> Rect2i:
	var actor: Actor = _actors[id]
	return actor.footprint if actor.attack == null else Rect2i(_movement.cell_of(id), Vector2i.ONE)


## A construction site starts at 1 HP and gains the rest in step with its progress; damage
## taken meanwhile is kept (M37-EXE-005, backlog C-23).
func _observe_building(id: int) -> void:
	var site := _production.building_state(id)
	var actor: Actor = _actors.get(id)
	if actor == null:
		actor = Actor.new()
		actor.side = site.side
		actor.kind = site.kind
		actor.footprint = site.footprint
		actor.armors = _rules.buildings[actor.kind].armors
		actor.max_hp = _rules.buildings[actor.kind].hp
		_actors[id] = actor
	elif actor.built_hp == actor.max_hp:
		return
	var total: int = site.build_ticks * PRODUCTION.WORK_PER_TICK
	var built := actor.max_hp if site.complete or total <= 0 \
		else 1 + (actor.max_hp - 1) * int(site.work) / total
	actor.hp += built - actor.built_hp
	actor.built_hp = built


func _destroy(id: int) -> void:
	var building := _actors[id].attack == null
	if building:
		_production.destroy_building(id)
	else:
		_production.interrupt_workers(PackedInt32Array([id]))
		_economy.remove_worker(id)
		_movement.remove_unit(id)
		_forget_actor(id)
	defeated.emit(id, building)


func _forget_actor(id: int) -> void:
	if not _actors.erase(id):
		return
	for attacker in _actors:
		if _actors[attacker].target == id:
			_actors[attacker].target = 0
			_movement.stop(attacker)
