extends SceneTree

const BOOTSTRAP := preload("res://bootstrap.gd")
# Long enough for the original-speed builder to reach its site and start construction.
const FIXTURE_TICKS := 40
const SCENE := preload("res://bootstrap.tscn")
const SKIRMISH := preload("res://skirmish.gd")
const MAP_DATA := preload("res://map_data.gd")
const RULES := preload("res://production_data.gd")
const STORE := preload("res://match_store.gd")

var _failures := 0
var _fixture := MAP_DATA.load_fixture("res://map.cfg")
var _rules := RULES.new()
var _key := STORE.data_key()
var _slot: String
var _settings: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var folder := OS.get_user_data_dir().path_join("save-test-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_absolute(folder) != OK or _fixture == null or not _rules.load_rules("res://rules.cfg"):
		push_error("Could not initialize the save test fixture.")
		quit(1)
		return
	_slot = folder.path_join("skirmish.json")
	_settings = folder.path_join("settings.cfg")
	await _check_round_trip()
	_check_settings()
	await _check_scene_restore()
	for file in [_slot, _settings]:
		if FileAccess.file_exists(file):
			_expect(DirAccess.remove_absolute(file) == OK, "Could not remove a test-owned file.")
	_expect(DirAccess.remove_absolute(folder) == OK, "Could not remove the test fixture folder.")
	if _failures == 0:
		print("Versioned skirmish save, deterministic continuation and settings checks passed.")
	quit(0 if _failures == 0 else 1)


func _check_round_trip() -> void:
	var match_state := SKIRMISH.new(_fixture, _rules)
	_expect((await STORE.load_match(_slot, _fixture, _rules, _key)).error.contains("No saved"),
		"Missing saves did not give an explicit result.")
	_expect(match_state.gather(0, PackedInt32Array([2]), 9) == 1, "Could not start harvesting in the save fixture.")
	_expect(match_state.move(0, PackedInt32Array([3]), Vector2i(12, 14)) == 1, "Could not route a worker.")
	var canceled := match_state.place(0, 4, "Food Center", Vector2i(8, 17))
	_expect(canceled > 0 and match_state.cancel_site(0, canceled) == 0,
		"Could not prepare a canceled site in the fixture.")
	var site := match_state.place(0, 4, "Barracks", Vector2i(8, 17))
	_expect(site > 0, "Could not place the save fixture barracks.")
	_expect(match_state.move(0, PackedInt32Array([4]), Vector2i(6, 18)) == 1
		and match_state.resume(0, 4, site) == 0, "Could not resume an interrupted site.")
	for i in FIXTURE_TICKS:
		match_state.advance()
	_expect(match_state.train(0, 1) == 0 and match_state.train(0, 1) == 0
		and match_state.cancel_unit(0, 1, 1) == 0, "Could not prepare a partly queued match.")
	_expect(match_state.production.building_state(site).progress > 0
		and not match_state.movement.is_idle(), "Fixture did not contain construction and routing in progress.")
	_expect(STORE.save_match(_slot, match_state, _key).is_empty(), "Could not write the active match.")
	var saved := FileAccess.get_file_as_string(_slot)
	var loaded := await STORE.load_match(_slot, _fixture, _rules, _key)
	_expect(loaded.error.is_empty() and loaded.match_state != null, "Could not reload the active match: " + loaded.error)
	if loaded.match_state == null:
		return
	_expect(match_state.snapshot() == loaded.match_state.snapshot(), "Restored match differs at the save tick.")
	var same := true
	while match_state.result == SKIRMISH.Result.ACTIVE:
		match_state.advance()
		loaded.match_state.advance()
		if match_state.snapshot() != loaded.match_state.snapshot():
			same = false
			break
	_expect(same and match_state.result != SKIRMISH.Result.ACTIVE,
		"Restored match diverged after resume or did not finish.")
	_expect(STORE.save_match(_slot, loaded.match_state, _key).is_empty(), "Could not replace the first save.")
	var terminal := await STORE.load_match(_slot, _fixture, _rules, _key, self)
	_expect(terminal.match_state != null and match_state.snapshot() == terminal.match_state.snapshot(),
		"Terminal result did not survive a second save.")
	print("Restored an active skirmish at tick %d and matched every subsequent tick through %d."
		% [FIXTURE_TICKS, match_state.elapsed])
	var legacy: Dictionary = JSON.parse_string(saved)
	legacy.format = 0
	legacy.erase("state_check")
	_write_fixture(_slot, JSON.stringify(legacy))
	var older := await STORE.load_match(_slot, _fixture, _rules, _key)
	_expect(older.match_state != null and older.match_state.elapsed == FIXTURE_TICKS,
		"The supported version 0 shape could not be loaded.")

	_write_fixture(_slot, "{ this is broken JSON")
	_expect((await STORE.load_match(_slot, _fixture, _rules, _key)).error.contains("JSON"), "Malformed JSON was not rejected.")
	var broken: Dictionary = JSON.parse_string(saved)
	broken.erase("orders")
	_write_fixture(_slot, JSON.stringify(broken))
	_expect((await STORE.load_match(_slot, _fixture, _rules, _key)).error.contains("required"), "Missing orders were not rejected.")
	broken = JSON.parse_string(saved)
	broken.orders[0][2][0] = ["not a unit id"]
	_write_fixture(_slot, JSON.stringify(broken))
	_expect((await STORE.load_match(_slot, _fixture, _rules, _key)).error.contains("malformed"),
		"A corrupted command was not rejected.")
	broken = JSON.parse_string(saved)
	broken.orders[0][2][1] = 100000
	_write_fixture(_slot, JSON.stringify(broken))
	_expect((await STORE.load_match(_slot, _fixture, _rules, _key)).error.contains("replay result"),
		"A well-shaped but impossible command was not rejected.")
	broken = JSON.parse_string(saved)
	broken.format = 9
	_write_fixture(_slot, JSON.stringify(broken))
	_expect((await STORE.load_match(_slot, _fixture, _rules, _key)).error.contains("Unsupported"),
		"An unknown format version was not rejected.")
	broken = JSON.parse_string(saved)
	broken.state_check = "0".repeat(64)
	_write_fixture(_slot, JSON.stringify(broken))
	_expect((await STORE.load_match(_slot, _fixture, _rules, _key)).error.contains("state did not match"),
		"A mismatched state check was not rejected.")
	_write_fixture(_slot, " ".repeat(STORE.MAX_BYTES + 1))
	_expect((await STORE.load_match(_slot, _fixture, _rules, _key)).error.contains("size limit"),
		"An oversized save was not rejected before parsing.")
	_write_fixture(_slot, saved)
	_expect((await STORE.load_match(_slot, _fixture, _rules, "wrong-data")).error.contains("different"),
		"A save from mismatched data was not rejected.")


func _check_settings() -> void:
	var missing := STORE.read_text_size(_settings, 16, 24)
	_expect(missing.points == 16 and missing.status == OK, "A new profile did not start at default text size.")
	_expect(STORE.save_text_size(_settings, 22).is_empty(), "Could not persist text size.")
	var saved := STORE.read_text_size(_settings, 16, 24)
	_expect(saved.points == 22 and saved.status == OK, "The new profile did not reuse the saved text size.")
	_write_fixture(_settings, "[display]\ntext_size=\"invalid\"\n")
	var bad := STORE.read_text_size(_settings, 16, 24)
	_expect(bad.points == 16 and bad.status == ERR_INVALID_DATA, "Invalid text settings did not surface a default.")
	_expect(STORE.save_text_size(_settings, 22).is_empty(), "Could not replace the invalid setting.")
	var no_grid := STORE.read_grid(_settings)
	_expect(not no_grid.visible and no_grid.status == OK, "Grid lines were not hidden by default.")
	_expect(STORE.save_grid(_settings, true).is_empty(), "Could not persist the grid setting.")
	_expect(STORE.read_grid(_settings).visible and STORE.read_text_size(_settings, 16, 24).points == 22,
		"Saving the grid setting lost it or the text size.")
	_expect(STORE.save_text_size(_settings, 20).is_empty() and STORE.read_grid(_settings).visible,
		"Saving the text size lost the grid setting.")
	_write_fixture(_settings, "[display]\ntext_size=22\ngrid=\"yes\"\n")
	var bad_grid := STORE.read_grid(_settings)
	_expect(not bad_grid.visible and bad_grid.status == ERR_INVALID_DATA,
		"An invalid grid setting did not surface the hidden default.")
	_write_fixture(_settings, "[display]\ntext_size=22\n")
	var no_sound := STORE.read_sound(_settings)
	_expect(no_sound.enabled and no_sound.status == OK, "Sound was not on by default.")
	_expect(STORE.save_sound(_settings, false).is_empty() and not STORE.read_sound(_settings).enabled
		and STORE.read_text_size(_settings, 16, 24).points == 22, "Saving the sound setting lost it or the text size.")
	_write_fixture(_settings, "[display]\ntext_size=22\nsound=\"loud\"\n")
	var bad_sound := STORE.read_sound(_settings)
	_expect(bad_sound.enabled and bad_sound.status == ERR_INVALID_DATA,
		"An invalid sound setting did not surface the default.")
	_write_fixture(_settings, "[display]\ntext_size=22\n")
	var no_speed := STORE.read_speed(_settings, 3)
	_expect(no_speed.level == 1 and no_speed.status == OK, "Game speed was not Normal by default.")
	_expect(STORE.save_speed(_settings, 2).is_empty() and STORE.read_speed(_settings, 3).level == 2
		and STORE.read_text_size(_settings, 16, 24).points == 22, "Saving the speed lost it or the text size.")
	for bad_value in ["3", "-1", "\"fast\""]:
		_write_fixture(_settings, "[display]\ntext_size=22\nspeed=%s\n" % bad_value)
		var bad_speed := STORE.read_speed(_settings, 3)
		_expect(bad_speed.level == 1 and bad_speed.status == ERR_INVALID_DATA,
			"An invalid speed setting %s did not surface the Normal default." % bad_value)
	_write_fixture(_settings, "[display]\ntext_size=22\n")


func _check_scene_restore() -> void:
	root.size = Vector2i(1152, 648)
	var scene := SCENE.instantiate() as BOOTSTRAP
	scene._slot_path = _slot
	scene._settings_path = _settings
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	_expect(change_scene_to_node(scene) == OK, "Could not start the test skirmish scene.")
	await scene_changed
	_expect(scene.overlay.text_size == 22 and not scene._grid.visible and scene._sounds.enabled,
		"The new skirmish scene did not apply persisted settings.")
	var before := scene.skirmish.snapshot()
	var valid := FileAccess.get_file_as_string(_slot)
	var save_button: Button = scene.overlay.session_buttons.get_child(0)
	save_button.pressed.emit()
	_expect(scene.hint.text.contains("Skirmish saved locally") and FileAccess.get_file_as_string(_slot) != valid,
		"The visible save command did not replace the synthetic slot.")
	var grow_button: Button = scene.overlay.navigation.get_child(4)
	grow_button.pressed.emit()
	_expect(STORE.read_text_size(_settings, 16, 24).points == 24,
		"Changing text size with the HUD did not update settings on disk.")
	scene._toggle_grid()
	_expect(scene._grid.visible and STORE.read_grid(_settings).visible
		and STORE.read_text_size(_settings, 16, 24).points == 24,
		"Showing the grid did not update settings on disk.")
	scene._toggle_sound()
	_expect(not scene._sounds.enabled and not STORE.read_sound(_settings).enabled and STORE.read_grid(_settings).visible,
		"Turning sound off did not update settings on disk.")
	_write_fixture(_slot, "{}")
	await scene._load_match()
	_expect(current_scene == scene and scene.skirmish.snapshot() == before and scene.hint.text.contains("Load failed"),
		"Loading a malformed save did not preserve the live scene and report the failure.")
	_write_fixture(_slot, valid)
	await scene._load_match()
	if current_scene == scene:
		_expect(false, "The valid save did not schedule a scene replacement.")
		return
	await scene_changed
	var resumed := current_scene as BOOTSTRAP
	resumed.set_process(false)
	_expect(resumed != scene and resumed.skirmish.elapsed == FIXTURE_TICKS and resumed.hint.text.contains("Skirmish restored")
		and resumed.overlay.text_size == 24 and resumed._grid.visible and not resumed._sounds.enabled, "Loading did not rebuild the scene and continue with persisted settings.")
	for building: Dictionary in resumed.production.snapshot().buildings:
		_expect(resumed._building_meshes.has(building.id), "A restored building lacked a view.")
	for side in 2:
		for kind: String in RULES.UNITS:
			for id in resumed.combat.units_of(side, kind):
				_expect(resumed._mobile_meshes.has(id), "A restored mobile unit lacked a view.")


func _write_fixture(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	_expect(file != null and file.store_string(contents), "Could not write a synthetic fixture.")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
