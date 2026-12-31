extends RefCounted

const ECONOMY := preload("res://economy.gd")
const BUILDINGS := ["HQ", "Shelter", "Food Center", "Carbon Center", "Ore Center", "Nova Center", "Barracks", "Workshop"]
const UNITS := ["Worker", "Infantry", "Vehicle"]

class BuildingRule:
	var footprint: Vector2i
	var cost: Vector4i
	var build_ticks: int
	var trains: String
	## Resource index this building takes deliveries of, or -1. The HQ takes every resource.
	var accepts: int
	var hp: int
	var armors: Array[Vector2i]
	## Population places this building adds once complete (DAT population headroom).
	var housing: int


class UnitRule:
	var cost: Vector4i
	var train_ticks: int
	var ticks_per_cell: float
	var hp: int
	var attacks: Array[Vector2i]
	var armors: Array[Vector2i]
	var range_cells: int
	var attack_ticks: int
	var auto_attack: bool


var buildings: Dictionary[String, BuildingRule] = {}
var units: Dictionary[String, UnitRule] = {}
var queue_limit: int
var upgrade_cost: Vector4i
var upgrade_ticks: int
var upgrade_damage: Vector2i


# Genie rule: only attack classes the target lists as armour count; unlisted classes meet base armour 1000.
static func damage(attacks: Array[Vector2i], armors: Array[Vector2i], bonus := Vector2i.ZERO) -> int:
	var total := 0
	for armor in armors:
		for attack in attacks:
			if attack.x == armor.x:
				total += maxi(0, attack.y + (bonus.y if bonus.x == attack.x else 0) - armor.y)
				break
	return maxi(1, total)


func load_rules(path: String) -> bool:
	var config := ConfigFile.new()
	var error := config.load(path)
	if error != OK:
		push_error("Cannot load production rules from %s: %s" % [path, error_string(error)])
		return false
	var limit: Variant = config.get_value("production", "queue_limit", 0)
	if not limit is int or limit <= 0:
		push_error("Invalid production queue limit in %s." % path)
		return false
	queue_limit = limit
	var cost: Variant = config.get_value("infantry_upgrade", "cost", null)
	var research_ticks: Variant = config.get_value("infantry_upgrade", "research_ticks", 0)
	var bonus: Variant = config.get_value("infantry_upgrade", "damage_bonus", null)
	if not (_valid_cost(cost) and research_ticks is int and research_ticks > 0
			and bonus is Vector2i and bonus.x >= 0 and bonus.y > 0):
		push_error("Invalid infantry upgrade settings in %s." % path)
		return false
	upgrade_cost = cost
	upgrade_ticks = research_ticks
	upgrade_damage = bonus
	for kind: String in UNITS:
		cost = config.get_value(kind, "cost", null)
		var ticks: Variant = config.get_value(kind, "train_ticks", 0)
		var speed: Variant = config.get_value(kind, "speed", 0.0)
		var hp: Variant = config.get_value(kind, "hp", 0)
		var attacks: Variant = config.get_value(kind, "attacks", null)
		var armors: Variant = config.get_value(kind, "armors", null)
		var reach: Variant = config.get_value(kind, "range_cells", -1)
		var cooldown: Variant = config.get_value(kind, "attack_ticks", -1)
		if not (_valid_cost(cost) and ticks is int and ticks > 0 and speed is float and speed > 0.0
				and hp is int and hp > 0 and _valid_classes(attacks) and not attacks.is_empty()
				and _valid_classes(armors) and reach is int and reach > 0 and cooldown is int and cooldown > 0):
			push_error("Invalid %s production or combat settings in %s." % [kind, path])
			return false
		var unit := UnitRule.new()
		unit.cost = cost
		unit.train_ticks = ticks
		# One tick is 0.1 original seconds; one cell is one original tile.
		unit.ticks_per_cell = 10.0 / speed
		unit.hp = hp
		unit.attacks.assign(attacks)
		unit.armors.assign(armors)
		unit.range_cells = reach
		unit.attack_ticks = cooldown
		unit.auto_attack = kind != "Worker"
		units[kind] = unit
	for kind: String in BUILDINGS:
		cost = config.get_value(kind, "cost", null)
		var footprint: Variant = config.get_value(kind, "footprint", null)
		var ticks: Variant = config.get_value(kind, "build_ticks", -1)
		var trains: Variant = config.get_value(kind, "trains", null)
		var hp: Variant = config.get_value(kind, "hp", 0)
		var armors: Variant = config.get_value(kind, "armors", null)
		var accepts: Variant = config.get_value(kind, "accepts", "")
		var housing: Variant = config.get_value(kind, "housing", 0)
		if not (accepts is String and (accepts.is_empty() or accepts in ECONOMY.RESOURCES)
				and housing is int and housing >= 0
				and _valid_cost(cost) and footprint is Vector2i and footprint.x > 0 and footprint.y > 0
				and hp is int and hp > 0 and _valid_classes(armors)
				and ticks is int and trains is String and (trains.is_empty() or units.has(trains))
				and (ticks > 0 if kind != "HQ" else ticks == 0 and footprint == Vector2i(2, 2))):
			push_error("Invalid %s construction settings in %s." % [kind, path])
			return false
		var building := BuildingRule.new()
		building.cost = cost
		building.footprint = footprint
		building.build_ticks = ticks
		building.trains = trains
		building.accepts = ECONOMY.RESOURCES.find(accepts) if not accepts.is_empty() else -1
		building.hp = hp
		building.armors.assign(armors)
		building.housing = housing
		buildings[kind] = building
	return true


static func _valid_classes(pairs: Variant) -> bool:
	if not pairs is Array:
		return false
	var seen := {}
	for pair: Variant in pairs:
		if not pair is Vector2i or pair.x < 0 or pair.y < 0 or seen.has(pair.x):
			return false
		seen[pair.x] = true
	return true


static func _valid_cost(cost: Variant) -> bool:
	return cost is Vector4i and cost == cost.max(Vector4i.ZERO)
