extends RefCounted

const SKIRMISH := preload("res://skirmish.gd")
const MAP_DATA := preload("res://map_data.gd")
const DATA := preload("res://production_data.gd")
const FORMAT := 1
# 3: original combat values, the 36,000-tick limit and resource-specific processing centres.
# 5: construction sites start at 1 HP and cancelling refunds the unbuilt share (C-23).
const SIMULATION := 5
const MAX_BYTES := 2 * 1024 * 1024
const REPLAY_SLICE_MS := 8
const ID_LIMIT := 2147483647

class LoadResult:
	var match_state: SKIRMISH
	var error := ""

class TextSetting:
	var points: int
	var status := OK


class GridSetting:
	var visible := false
	var status := OK


class SoundSetting:
	var enabled := true
	var status := OK


## Game speed index: 0 Slow, 1 Normal, 2 Fast.
class SpeedSetting:
	var level := 1
	var status := OK


static func data_key() -> String:
	var map_hash := FileAccess.get_sha256("res://map.cfg")
	var rules_hash := FileAccess.get_sha256("res://rules.cfg")
	return "%s:%s" % [map_hash, rules_hash] if not map_hash.is_empty() and not rules_hash.is_empty() else ""


static func save_match(path: String, arena: SKIRMISH, key: String) -> String:
	if key.is_empty():
		return "Cannot identify the current map and rules."
	if not arena.can_save():
		return "This skirmish is not saveable (command history limit or test mode)."
	var payload := {"format": FORMAT, "simulation": SIMULATION, "data": key, "tick": arena.elapsed,
		"orders": arena.saved_orders(), "state_check": _state_check(arena)}
	return _write(path, JSON.stringify(payload))


static func load_match(path: String, fixture: MAP_DATA.Fixture, rules: DATA, key: String,
		tree: SceneTree = null) -> LoadResult:
	var output := LoadResult.new()
	if not FileAccess.file_exists(path):
		output.error = "No saved skirmish exists."
		return output
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		output.error = "Cannot read the saved skirmish: %s." % error_string(FileAccess.get_open_error())
		return output
	if file.get_length() > MAX_BYTES:
		output.error = "Saved skirmish exceeds the size limit."
		return output
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		output.error = "Saved skirmish is not a valid JSON record."
		return output
	var record: Dictionary = json.data
	var format: Variant = record.get("format")
	if not _integer(format, 0, FORMAT):
		output.error = "Unsupported save format."
		return output
	var saved_key: Variant = record.get("data")
	var saved_simulation: Variant = record.get("simulation")
	if key.is_empty() or not saved_key is String or saved_key != key \
			or not _integer(saved_simulation, SIMULATION, SIMULATION):
		output.error = "The save requires a different map, rules, or simulation revision."
		return output
	var tick: Variant = record.get("tick")
	var orders: Variant = record.get("orders")
	var check: Variant = record.get("state_check")
	if not _integer(tick, 0, SKIRMISH.TICK_LIMIT) or not orders is Array or orders.size() > SKIRMISH.ORDER_LIMIT \
			or (format == FORMAT and (not check is String or check.length() != 64)):
		output.error = "Saved skirmish is missing required fields or has invalid limits."
		return output
	var last_tick := 0
	for entry: Variant in orders:
		if not _valid_order(entry, last_tick, int(tick), fixture.size):
			output.error = "Saved skirmish contains a malformed or out-of-order command."
			return output
		last_tick = int(entry[0])

	var arena := SKIRMISH.new(fixture, rules)
	if not arena.ready:
		output.error = "Could not initialize the saved skirmish."
		return output
	var index := 0
	var frame_start := Time.get_ticks_msec()
	while true:
		if tree != null and Time.get_ticks_msec() - frame_start >= REPLAY_SLICE_MS:
			await tree.process_frame
			frame_start = Time.get_ticks_msec()
		if index < orders.size() and int(orders[index][0]) == arena.elapsed:
			var entry: Array = orders[index]
			if arena.result != SKIRMISH.Result.ACTIVE or _apply_order(arena, entry) != int(entry[3]):
				output.error = "A saved command does not match the replay result."
				return output
			index += 1
		elif arena.elapsed == int(tick):
			break
		elif arena.result != SKIRMISH.Result.ACTIVE:
			output.error = "The save goes past the match result."
			return output
		else:
			arena.advance()
	if format == FORMAT and _state_check(arena) != check:
		output.error = "Saved state did not match the replay."
	else:
		output.match_state = arena
	return output


static func read_text_size(path: String, default_size: int, maximum: int) -> TextSetting:
	var setting := TextSetting.new()
	setting.points = default_size
	var config := ConfigFile.new()
	var status := config.load(path)
	if status != OK:
		setting.status = OK if status == ERR_FILE_NOT_FOUND else status
		return setting
	var size: Variant = config.get_value("display", "text_size", default_size)
	if not size is int or size < default_size or size > maximum:
		setting.status = ERR_INVALID_DATA
	else:
		setting.points = size
	return setting


static func save_text_size(path: String, points: int) -> String:
	return _save_display(path, "text_size", points)


static func read_grid(path: String) -> GridSetting:
	var setting := GridSetting.new()
	var config := ConfigFile.new()
	var status := config.load(path)
	if status != OK:
		setting.status = OK if status == ERR_FILE_NOT_FOUND else status
		return setting
	var shown: Variant = config.get_value("display", "grid", false)
	if shown is bool:
		setting.visible = shown
	else:
		setting.status = ERR_INVALID_DATA
	return setting


static func save_grid(path: String, visible: bool) -> String:
	return _save_display(path, "grid", visible)


static func read_sound(path: String) -> SoundSetting:
	var setting := SoundSetting.new()
	var config := ConfigFile.new()
	var status := config.load(path)
	if status != OK:
		setting.status = OK if status == ERR_FILE_NOT_FOUND else status
		return setting
	var enabled: Variant = config.get_value("display", "sound", true)
	if enabled is bool:
		setting.enabled = enabled
	else:
		setting.status = ERR_INVALID_DATA
	return setting


static func save_sound(path: String, enabled: bool) -> String:
	return _save_display(path, "sound", enabled)


static func read_speed(path: String, levels: int) -> SpeedSetting:
	var setting := SpeedSetting.new()
	var config := ConfigFile.new()
	var status := config.load(path)
	if status != OK:
		setting.status = OK if status == ERR_FILE_NOT_FOUND else status
		return setting
	var level: Variant = config.get_value("display", "speed", 1)
	if level is int and level >= 0 and level < levels:
		setting.level = level
	else:
		setting.status = ERR_INVALID_DATA
	return setting


static func save_speed(path: String, level: int) -> String:
	return _save_display(path, "speed", level)


## Keeps the other settings in the file; an unreadable file is replaced.
static func _save_display(path: String, key: String, value: Variant) -> String:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		config = ConfigFile.new()
	config.set_value("display", key, value)
	return _write(path, config.encode_to_text())


static func _write(path: String, content: String) -> String:
	if content.to_utf8_buffer().size() > MAX_BYTES:
		return "Save exceeds the size limit."
	var temp := "%s.%s.%s.tmp" % [path, OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return "Cannot open the temporary file: %s." % error_string(FileAccess.get_open_error())
	var written := file.store_string(content)
	file.flush()
	var status := file.get_error()
	file.close()
	if not written or status != OK:
		DirAccess.remove_absolute(temp)
		return "Could not finish writing the file."
	status = DirAccess.rename_absolute(temp, path)
	if status != OK:
		DirAccess.remove_absolute(temp)
		return "Could not replace the file: %s." % error_string(status)
	return ""


static func _integer(value: Variant, lower: int, upper: int) -> bool:
	return (value is int or value is float) and value >= lower and value <= upper and value == floor(value)


static func _valid_order(order: Variant, previous: int, tick: int, size: Vector2i) -> bool:
	if not order is Array or order.size() != 4 or not _integer(order[0], previous, tick) \
			or not order[1] is String or not order[2] is Array or not _integer(order[3], 0, ID_LIMIT):
		return false
	var args: Array = order[2]
	match order[1]:
		"move", "gather", "attack":
			if args.size() != 2 or not args[0] is Array or args[0].is_empty() or args[0].size() > size.x * size.y:
				return false
			for id: Variant in args[0]:
				if not _integer(id, 1, ID_LIMIT):
					return false
			return order[3] > 0 and (_cell(args[1], size) if order[1] == "move" else _integer(args[1], 1, ID_LIMIT))
		"place":
			return args.size() == 3 and _integer(args[0], 1, ID_LIMIT) \
				and args[1] is String and args[1] != "HQ" and args[1] in DATA.BUILDINGS \
				and _cell(args[2], size) and order[3] > 0
		"resume", "cancel_unit":
			return args.size() == 2 and _integer(args[0], 1, ID_LIMIT) and order[3] == 0 \
				and _integer(args[1], 0 if order[1] == "cancel_unit" else 1, ID_LIMIT)
		"train", "research", "cancel_site":
			return args.size() == 1 and _integer(args[0], 1, ID_LIMIT) and order[3] == 0
	return false


static func _cell(value: Variant, size: Vector2i) -> bool:
	return value is Array and value.size() == 2 \
		and _integer(value[0], 0, size.x - 1) and _integer(value[1], 0, size.y - 1)


static func _apply_order(arena: SKIRMISH, order: Array) -> int:
	var args: Array = order[2]
	match order[1]:
		"move": return arena.move(0, _ids(args[0]), Vector2i(int(args[1][0]), int(args[1][1])))
		"gather": return arena.gather(0, _ids(args[0]), int(args[1]))
		"attack": return arena.attack(0, _ids(args[0]), int(args[1]))
		"place": return arena.place(0, int(args[0]), args[1], Vector2i(int(args[2][0]), int(args[2][1])))
		"resume": return arena.resume(0, int(args[0]), int(args[1]))
		"train": return arena.train(0, int(args[0]))
		"research": return arena.research(0, int(args[0]))
		"cancel_site": return arena.cancel_site(0, int(args[0]))
		"cancel_unit": return arena.cancel_unit(0, int(args[0]), int(args[1]))
	return -1


static func _ids(values: Array) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for id: Variant in values:
		ids.append(int(id))
	return ids


static func _state_check(arena: SKIRMISH) -> String:
	return var_to_bytes(arena.snapshot()).hex_encode().sha256_text()
