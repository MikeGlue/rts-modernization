extends SceneTree

const BOOTSTRAP := preload("res://bootstrap.gd")
const PIECE := preload("res://art/piece.gd")
const STORE := preload("res://match_store.gd")
const CONTROLS := preload("res://view_controls.gd")
const DATA := preload("res://production_data.gd")
const SKIRMISH := preload("res://skirmish.gd")

var _failures := 0
var _capture_directory := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		if args.size() != 2 or args[0] != "--render" or DisplayServer.get_name() == "headless" \
				or not args[1].is_absolute_path() or not DirAccess.dir_exists_absolute(args[1]):
			push_error("Use no arguments, or --render <existing absolute output folder> with a display.")
			quit(1)
			return
		_capture_directory = args[1]
	root.size = Vector2i(1152, 648)
	create_timer(10.0).timeout.connect(func() -> void:
		_expect(false, "Scene did not become ready.")
		quit(1)
	)
	if change_scene_to_file("res://bootstrap.tscn") != OK:
		_expect(false, "Could not load the first-slice scene.")
		quit(1)
		return
	await scene_changed
	var scene := current_scene as BOOTSTRAP
	if scene == null or scene.fixture == null:
		_expect(false, "The scene has no map fixture.")
		quit(1)
		return
	scene.set_process(false)
	scene.overlay.set_text_size(16)
	scene.skirmish.opponent_enabled = false
	_check_fixture(scene)
	await _check_original_panel(scene)
	await _check_keyboard_and_scale(scene)
	_check_camera_input(scene)
	_check_selection_input(scene)
	_check_move_input(scene)
	_check_gather_input(scene)
	await _check_production_input(scene)
	_check_attack_input(scene)
	# The audio server releases stopped playbacks on its own clock.
	scene._sounds.enabled = false
	await create_timer(0.3).timeout
	if _failures == 0:
		print("Map, controls, production, attack and result HUD checks passed.")
	quit(0 if _failures == 0 else 1)


func _check_fixture(scene: BOOTSTRAP) -> void:
	var fixture := scene.fixture
	_expect(fixture.size == Vector2i(32, 32) and fixture.obstacle == Rect2i(14, 11, 4, 10),
		"Expected the specified map size and central obstacle.")
	_expect(fixture.headquarters == Vector2i(4, 14)
		and fixture.mirror(fixture.headquarters, 2) == Vector2i(26, 14),
		"HQ mirroring did not account for the two-cell footprint.")
	_expect(fixture.workers == [Vector2i(6, 13), Vector2i(6, 15), Vector2i(6, 17)]
		and fixture.patches == [Vector2i(4, 10), Vector2i(8, 13), Vector2i(4, 20), Vector2i(2, 17)],
		"Worker or patch starts differ from the approved fixture.")


func _check_camera_input(scene: BOOTSTRAP) -> void:
	var screen := Rect2(0, 0, 800, 600)
	_expect(CONTROLS.edge_direction(Vector2(4, 300), screen) == Vector2.LEFT
		and CONTROLS.edge_direction(Vector2(799, 300), screen) == Vector2.RIGHT
		and CONTROLS.edge_direction(Vector2(800, 300), screen) == Vector2.ZERO,
		"Edge pan should work inside the viewport only.")

	var bounds := Rect2(-16, -16, 32, 32)
	var right := CONTROLS.pan_focus(Vector2.ZERO, Vector2.RIGHT, 1.0, bounds)
	_expect(right.x > 0.0 and right.y < 0.0 and is_equal_approx(right.length(), 1.0),
		"Pan should follow the projected isometric screen axes.")
	_expect(CONTROLS.pan_focus(Vector2.ZERO, Vector2(1, -1), 100.0, bounds)
		.is_equal_approx(Vector2(0, -16)), "Camera focus left the map bounds.")

	var before := scene.camera.rotation
	_wheel(MOUSE_BUTTON_WHEEL_UP, 20.0)
	_expect(scene.zoom == 2.0 and is_equal_approx(scene.camera.size, 16.0),
		"Wheel zoom did not stop at 2x.")
	_wheel(MOUSE_BUTTON_WHEEL_DOWN, 20.0)
	_expect(scene.zoom == 0.75 and is_equal_approx(scene.camera.size, 32.0 / 0.75)
		and scene.camera.rotation == before, "Minimum zoom or fixed angle changed.")


func _check_keyboard_and_scale(scene: BOOTSTRAP) -> void:
	_expect(scene._sounds.requested.is_empty(), "Starting pieces requested sounds: %s." % [scene._sounds.requested])
	_key(KEY_F1)
	_expect(scene.overlay.help.visible, "F1 did not expose the keyboard and mouse controls.")
	_key(KEY_ESCAPE)
	_expect(not scene.overlay.help.visible, "Escape did not dismiss the guide.")
	_expect(not scene._grid.visible, "Grid lines were shown by default.")
	scene._settings_path = OS.get_user_data_dir().path_join(
		"controls-test-%s-%s.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
	_key(KEY_G)
	_expect(scene._grid.visible and scene.hint.text.contains("Grid lines shown"), "G did not show the grid lines.")
	_key(KEY_G)
	_expect(not scene._grid.visible and scene.hint.text.contains("Grid lines hidden"), "G did not hide the grid lines.")
	_expect(scene._sounds.enabled, "Sound was off by default.")
	_key(KEY_N)
	_expect(not scene._sounds.enabled and scene.hint.text.contains("Sound off"), "N did not turn sound off.")
	var heard := scene._sounds.requested.size()
	_key(KEY_HOME)
	_expect(scene._sounds.requested.size() == heard, "A muted selection still requested a sound.")
	_key(KEY_N)
	_expect(scene._sounds.enabled and scene.hint.text.contains("Sound on"), "N did not turn sound back on.")
	_expect(scene._speed == 1, "Game speed was not Normal by default.")
	scene._tick_time = 0.0
	var elapsed := scene.skirmish.elapsed
	scene._advance_skirmish(0.601)
	_expect(scene.skirmish.elapsed - elapsed == 9, "Normal speed did not run 1.5x the Slow tick rate.")
	for expected: String in ["Fast", "Slow", "Normal"]:
		_key(KEY_V)
		_expect(scene.hint.text.contains(expected + " speed") and scene._speed_button.text == expected + " [V]",
			"V did not switch to and show %s speed." % expected)
		_expect(STORE.read_speed(scene._settings_path, 3).level == scene._speed, "V did not remember the speed.")
		if expected == "Fast":
			scene._tick_time = 0.0
			elapsed = scene.skirmish.elapsed
			scene._advance_skirmish(0.601)
			_expect(scene.skirmish.elapsed - elapsed == 12, "Fast speed did not run 2x the Slow tick rate.")
			_expect(PIECE.time_scale == 2.0, "Fast speed did not speed up sprite animation.")
	_expect(DirAccess.remove_absolute(scene._settings_path) == OK, "Could not remove the test settings file.")
	_key(KEY_HOME)
	_expect(scene.selected_ids == PackedInt32Array([1]) and scene.focus.x < 0.0,
		"Home did not select and center HQ.")
	_expect(_heard(scene, "HQ/select/0"), "Selecting HQ did not request its selection sound.")
	var camera_before := scene.camera.position
	_key(KEY_M)
	_expect(scene.focus == Vector2.ZERO and scene.camera.position != camera_before and scene.zoom == 0.75,
		"M did not center and zoom out to the map overview.")
	_key(KEY_F)
	_expect(scene.camera.position == camera_before, "F did not center the selection.")
	_key(KEY_T)
	_expect(scene.production.building_state(1).queue == [0] and scene.action_status.text.contains("Queue 1/"),
		"The visible Train shortcut did not update the queue.")
	await _capture("queue.png")
	_expect(scene.skirmish.cancel_unit(0, 1, 0) == 0, "Could not reset the test queue.")
	_key(KEY_W)
	_expect(scene.selected_ids == PackedInt32Array([2]) and scene._keyboard_aim,
		"W did not select and aim at the first worker.")
	_key(KEY_W)
	_expect(scene.selected_ids == PackedInt32Array([3]), "W did not cycle to the next worker.")
	_key(KEY_D)
	_expect(scene._placement_kind == "Food Center" and scene.hint.text.contains("Space"),
		"A displayed construction shortcut did not start keyboard placement.")
	_key(KEY_ESCAPE)
	_expect(scene._placement_kind.is_empty() and scene.hint.text.contains("Placement canceled"),
		"Escape did not cancel placement without spending resources.")
	_key(KEY_C)
	_expect(scene.selected_ids == PackedInt32Array([3]), "C did not select the worker under the reticle.")
	scene.focus = Vector2(-4.5, 0.5)
	scene._update_camera()
	_key(KEY_SPACE)
	_expect(scene.hint.text.contains("Move order accepted"), "Space did not issue an order at the reticle.")
	_expect(scene.skirmish.move(0, PackedInt32Array([3]), scene.fixture.workers[1]) == 1,
		"Could not reset the keyboard movement fixture.")
	root.size = Vector2i(800, 480)
	var larger_text: Button = scene.overlay.navigation.get_child(4)
	scene.overlay.set_text_size(24)
	await process_frame
	await process_frame
	var window := root.get_visible_rect()
	_expect(scene.overlay.text_size == 24 and window.encloses(larger_text.get_global_rect())
		and window.encloses(scene.overlay.command_panel.get_global_rect()),
		"150% text or the command panel clipped in an 800x480 window.")
	_key(KEY_TAB)
	_expect(root.gui_get_focus_owner() is Button, "Tab could not reach a visible HUD button.")
	_key(KEY_F1)
	await process_frame
	await process_frame
	var guide := scene.overlay.help.get_global_rect()
	var command_panel := scene.overlay.command_panel.get_global_rect()
	var nav := scene.overlay.navigation.get_global_rect()
	_expect(window.encloses(guide) and not guide.intersects(command_panel) and not guide.intersects(nav),
		"Controls help %s overlapped panels %s or %s or clipped in %s at 150%% text." %
		[guide, command_panel, nav, window])
	var brief_panel: Rect2 = scene.overlay.get_node("Brief").get_global_rect()
	_expect(not command_panel.intersects(brief_panel),
		"Command panel %s overlapped the brief %s at 150%% text." % [command_panel, brief_panel])
	await _capture("keyboard-and-text-150.png")
	_key(KEY_TAB)
	_expect(root.gui_get_focus_owner() == scene._selection_jump, "Tab did not advance to the next visible control.")
	_key(KEY_TAB, true)
	_expect(root.gui_get_focus_owner() == scene._home_jump, "Shift+Tab did not reverse focus.")
	_key(KEY_ENTER)
	_expect(scene.selected_ids == PackedInt32Array([1]), "Enter did not activate the focused HQ button.")
	_key(KEY_ESCAPE)
	_expect(root.gui_get_focus_owner() == null, "Escape could not return keyboard focus to the map.")
	scene.overlay.set_text_size(16)
	root.size = Vector2i(1152, 648)
	_key(KEY_M)
	await process_frame


## With imported interface content the original panel fills the bottom of the window, keeps
## clicks from reaching the world beneath it, and the prototype boxes stay above it.
func _check_original_panel(scene: BOOTSTRAP) -> void:
	var panel := scene._panel
	if not panel.is_active():
		return
	await process_frame
	var window := root.get_visible_rect()
	var area := panel.panel_rect()
	_expect(panel.panel_height() > 0.0 and is_equal_approx(area.end.y, window.end.y)
		and is_equal_approx(area.get_center().x, window.get_center().x),
		"The original panel %s did not fill the bottom centre of %s." % [area, window])
	scene.selected_ids = PackedInt32Array([2])
	scene._update_actions()
	_mouse_gesture(area.get_center(), area.get_center())
	_expect(scene.selected_ids == PackedInt32Array([2]), "A click on the original panel reached the world.")
	var zoom := scene.zoom
	_expect(zoom < 2.0, "The panel scroll check needs room to zoom in.")
	for target: Vector2 in [area.get_center(), panel.button("Menu").get_global_rect().get_center()]:
		_wheel(MOUSE_BUTTON_WHEEL_UP, 1.0, target)
	_expect(scene.zoom == zoom, "Scrolling over the original panel zoomed the world.")
	await process_frame
	var commands := scene.overlay.command_panel.get_global_rect()
	_expect(scene.action_status.is_visible_in_tree() and area.encloses(scene.action_status.get_global_rect())
		and commands.end.y <= area.position.y, "The status text %s or the command box %s was not placed with the panel %s."
		% [scene.action_status.get_global_rect(), commands, area])
	scene.selected_ids = PackedInt32Array()
	scene._update_actions()


func _center_on(scene: BOOTSTRAP, point: Vector3) -> void:
	scene.focus = Vector2(point.x, point.z)
	scene._update_camera()


func _check_selection_input(scene: BOOTSTRAP) -> void:
	var camera := scene.camera
	var fixture := scene.fixture
	var worker := camera.unproject_position(fixture.world_center(fixture.workers[0])
		+ Vector3(0, 0.45, 0))
	_mouse_gesture(worker, worker)
	_expect(scene.selected_ids == PackedInt32Array([2]),
		"Clicking a friendly worker did not select only that worker.")

	var hq := camera.unproject_position(fixture.world_center(fixture.headquarters, Vector2i(2, 2))
		+ Vector3(0, 0.85, 0))
	_mouse_gesture(hq, hq)
	_expect(scene.selected_ids == PackedInt32Array([1]),
		"Clicking the HQ did not replace the worker selection.")

	var enemy := camera.unproject_position(fixture.world_center(fixture.mirror(fixture.workers[2]))
		+ Vector3(0, 0.45, 0))
	_mouse_gesture(enemy, enemy)
	var inspected := scene.inspected_id
	_expect(scene.selected_ids.is_empty(), "An opposing worker was selected.")
	_expect(scene.combat.side_of(inspected) == 1 and scene.action_status.text.contains("Enemy Worker  /  HP 40/40")
		and scene.action_status.text.contains("Attack 3  /  Armor 0/0  /  Range 0"),
		"Clicking an opposing worker did not show its details: %s" % scene.action_status.text)
	var commands := scene.actions.find_children("*", "Button", true, false).filter(
		func(button: Button) -> bool: return button.is_visible_in_tree())
	_expect(scene.action_status.is_visible_in_tree() and commands.is_empty() and scene._markers[inspected].visible,
		"An inspected enemy must show its panel and ring but no commands: %s" % [commands])
	var cell := scene.movement.cell_of(inspected)
	_button(MOUSE_BUTTON_RIGHT, camera.unproject_position(fixture.world_center(Vector2i(10, 15))))
	_expect(scene.movement.unit_is_idle(inspected) and scene.movement.cell_of(inspected) == cell,
		"Right-click must not command an inspected enemy.")
	var enemy_hq := camera.unproject_position(fixture.world_center(fixture.mirror(fixture.headquarters, 2),
		Vector2i(2, 2)) + Vector3(0, 0.85, 0))
	_mouse_gesture(enemy_hq, enemy_hq)
	_expect(scene.action_status.text.begins_with("Enemy HQ  /  HP ") and scene.action_status.text.contains("Armor 3/6")
		and not scene.action_status.text.contains("Attack") and not scene._markers[inspected].visible,
		"Clicking the opposing HQ did not replace the inspected worker: %s" % scene.action_status.text)
	var patch: SKIRMISH.Start
	for start in scene.skirmish.starts:
		if start.kind == "Patch":
			patch = start
			break
	var patch_point := camera.unproject_position(fixture.world_center(patch.cell) + Vector3(0, 0.2, 0))
	_mouse_gesture(patch_point, patch_point)
	_expect(scene.inspected_id == patch.id and scene._markers[patch.id].visible
		and scene.action_status.text == "%s  /  %d remaining" % [BOOTSTRAP.ECONOMY.RESOURCES[patch.resource],
			scene.economy.remaining(patch.id)],
		"Clicking a resource did not show what remains: %s" % scene.action_status.text)

	var size := root.get_visible_rect().size
	_mouse_gesture(size - Vector2.ONE, Vector2.ZERO)
	_expect(scene.selected_ids == PackedInt32Array([2, 3, 4]),
		"Reverse drag should select friendly workers but exclude both HQs and enemy workers.")
	_expect(scene.inspected_id == 0, "Selecting friendly units did not clear the inspected enemy.")
	scene.inspected_id = inspected
	scene._selection_changed()
	_expect(scene.inspected_id == 0 and not scene._markers[inspected].visible,
		"A keyboard selection must also clear the inspected enemy.")

	var ground := camera.unproject_position(fixture.world_center(Vector2i(1, 1)))
	_mouse_gesture(ground, ground)
	_expect(scene.selected_ids.is_empty(), "Clicking empty ground did not clear selection.")


func _check_move_input(scene: BOOTSTRAP) -> void:
	var camera := scene.camera
	var fixture := scene.fixture
	var start := fixture.workers[1]
	var ground := Vector2i(10, 15)
	var center := Vector3(0, 0.45, 0)
	var worker := camera.unproject_position(fixture.world_center(start) + center)
	_mouse_gesture(worker, worker)
	_expect(scene.selected_ids == PackedInt32Array([3]), "Expected the middle worker.")
	_button(MOUSE_BUTTON_RIGHT, camera.unproject_position(fixture.world_center(ground)))
	_expect(scene.hint.text.contains("Move order accepted"), "The HUD did not report the move order.")
	_expect(_heard(scene, "Worker/select/0") and _heard(scene, "Worker/move/0"),
		"Selecting and moving a worker did not request its original voices.")
	for tick in 200:
		scene._process(0.1)
		if scene.movement.unit_is_idle(3):
			break
	var marker: MeshInstance3D = scene._markers[3]
	var end := fixture.world_center(ground)
	_expect(scene.movement.cell_of(3) == ground and scene.movement.cell_of(2) == fixture.workers[0],
		"Right-click did not move only the selected worker to the projected destination.")
	_expect(marker.visible and marker.global_position.is_equal_approx(end + Vector3(0, 0.04, 0)),
		"The visible selection ring did not settle on the destination.")
	var empty := camera.unproject_position(fixture.world_center(Vector2i(1, 1)))
	_mouse_gesture(empty, empty)
	var moved := camera.unproject_position(end + center)
	_mouse_gesture(moved, moved)
	_expect(scene.selected_ids == PackedInt32Array([3]), "Picking no longer follows the moving mesh.")
	_button(MOUSE_BUTTON_RIGHT, camera.unproject_position(fixture.world_center(fixture.obstacle.position)))
	_expect(scene.hint.text.contains("0/1"), "A blocked destination did not produce visible feedback.")


func _check_gather_input(scene: BOOTSTRAP) -> void:
	var camera := scene.camera
	var fixture := scene.fixture
	_expect(scene.economy.stockpile(0) == Vector4i(200, 200, 250, 100)
		and scene.economy.stockpile(1) == Vector4i(200, 200, 250, 100)
		and _shows_stock(scene, Vector4i(200, 200, 250, 100)),
		"Expected the specified starting stockpiles and player HUD counts.")
	_expect(_shows_population(scene, "3/5"),
		"The HUD must show the three starting workers against the HQ's five places as 3/5.")
	var patches: Array[Dictionary] = scene.economy.snapshot().patches
	_expect(patches.size() == 8 and patches.all(func(patch: Dictionary) -> bool:
		return patch.remaining == 120), "Expected eight patches with 120 units each.")
	var worker := camera.unproject_position(fixture.world_center(fixture.workers[0])
		+ Vector3(0, 0.45, 0))
	_mouse_gesture(worker, worker)
	var food := camera.unproject_position(fixture.world_center(fixture.patches[0])
		+ Vector3(0, 0.20, 0))
	_button(MOUSE_BUTTON_RIGHT, food)
	_expect(scene.hint.text.contains("Gather order accepted") and _heard(scene, "Worker/order/0"),
		"Right-clicking a visible patch did not gather with the worker's job voice.")
	var walk_budget := 80
	for tick in fixture.worker_capacity * fixture.gather_ticks_per_unit + walk_budget:
		scene._process(0.1)
		if scene.economy.stockpile(0).x > 200:
			break
	_expect(scene.economy.stockpile(0) == Vector4i(210, 200, 250, 100)
		and _shows_stock(scene, Vector4i(210, 200, 250, 100)),
		"Stockpile and HUD did not update after a complete delivery through scene input.")


func _check_production_input(scene: BOOTSTRAP) -> void:
	var camera := scene.camera
	var fixture := scene.fixture
	var changed: Array[int] = []
	scene.production.building_changed.connect(func(id: int) -> void: changed.append(id))
	var worker := camera.unproject_position(fixture.world_center(scene.movement.cell_of(3))
		+ Vector3(0, 0.45, 0))
	_mouse_gesture(worker, worker)
	await process_frame
	var food_buttons: Array = scene._build_buttons.filter(func(b: Button) -> bool: return b.text == "Food [D]")
	var placement: Button = food_buttons[0] if not food_buttons.is_empty() else scene._build_buttons[0]
	_expect(placement.is_visible_in_tree() and placement.text == "Food [D]" \
		and placement.accessibility_name == "Place Food Center [D]",
		"Selecting a worker should expose the Food Center placement button.")
	var button := placement.get_global_rect().get_center()
	_mouse_gesture(worker, button)
	_expect(not scene._dragging and scene._placement_kind.is_empty(),
		"A drag released over the command panel did not finish cleanly.")
	_mouse_gesture(worker, worker)
	await process_frame
	button = placement.get_global_rect().get_center()
	_mouse_gesture(button, button)
	var site := camera.unproject_position(fixture.world_center(Vector2i(7, 15)))
	_mouse_gesture(site, site)
	if changed.is_empty():
		_expect(false, "Clicking Place Food Center and clear ground did not create a site. HUD: " + scene.hint.text)
		return
	var id := changed[0]
	_expect(scene.economy.stockpile(0).y == 200 - scene._rules.buildings["Food Center"].cost.y
		and scene.production.building_state(id).footprint == Rect2i(7, 15, 2, 2),
		"Placement did not reserve the clicked cell and debit Carbon exactly once.")
	for tick in 20:
		scene._process(0.1)
	var build_ticks: int = scene._rules.buildings["Food Center"].build_ticks
	var progress: int = scene.production.building_state(id).progress
	_expect(progress > 0 and progress < build_ticks, "The builder did not begin construction.")
	_button(MOUSE_BUTTON_RIGHT, camera.unproject_position(fixture.world_center(Vector2i(11, 15))))
	for tick in 15:
		scene._process(0.1)
	_expect(scene.production.building_state(id).builders.is_empty()
		and scene.production.building_state(id).progress == progress,
		"The ground order did not interrupt the builder and pause progress.")
	var site_top := fixture.world_center(Vector2i(7, 15), Vector2i(2, 2)) + Vector3(0, 0.2, 0)
	scene._sounds.requested.clear()
	scene._sounds._last.clear()
	_button(MOUSE_BUTTON_RIGHT, camera.unproject_position(site_top))
	_expect(scene.production.building_state(id).builders == [3] and _heard(scene, "Worker/order/0"),
		"Right-clicking the site did not reassign the builder with its order voice.")
	for tick in build_ticks - progress + 20:
		scene._process(0.1)
	_expect(scene.production.building_state(id).complete, "The assigned worker did not finish the Food Center.")
	_expect(scene._sounds.requested.get("Alert/built/0", 0) == 1,
		"Finishing the Food Center did not request the construction-complete alert once: %s." % [scene._sounds.requested])
	var carbon_before := scene.economy.stockpile(0).y
	var pending_site := scene.skirmish.place(0, 3, "Food Center", Vector2i(9, 17))
	if pending_site > 0:
		var pending_center: Vector2 = camera.unproject_position(scene._by_id[pending_site].bounds.get_center())
		_mouse_gesture(pending_center, pending_center)
		await process_frame
		await _click_across_tick(scene, scene._cancel_site)
		_expect(scene.production.building_state(pending_site).is_empty()
			and scene.economy.stockpile(0).y == carbon_before,
			"Clicking Cancel site across a simulation tick did not remove the site and refund Carbon.")
	else:
		_expect(false, "Could not reserve a second site for the cancel button check.")
	var hq := camera.unproject_position(fixture.world_center(fixture.headquarters, Vector2i(2, 2))
		+ Vector3(0, 0.85, 0))
	_mouse_gesture(hq, hq)
	await process_frame
	_expect(scene._train.is_visible_in_tree() and scene._train.text == "Train Worker [T]",
		"Selecting HQ should expose the worker training button.")
	var spawned: Array[int] = []
	scene.production.unit_spawned.connect(func(unit: int, _side: int, _kind: String) -> void: spawned.append(unit))
	var food_before := scene.economy.stockpile(0).x
	var worker_rule: DATA.UnitRule = scene._rules.units["Worker"]
	_key(KEY_T)
	_key(KEY_T)
	await process_frame
	await _click_across_tick(scene, scene._cancel_last)
	_expect(scene.production.building_state(1).queue == [1] and scene.economy.stockpile(0).x == food_before - worker_rule.cost.x,
		"Clicking Cancel last across a simulation tick did not remove the waiting order and refund Food.")
	await process_frame
	button = scene._cancel_first.get_global_rect().get_center()
	_mouse_gesture(button, button)
	_expect(scene.production.building_state(1).queue.is_empty() and scene.economy.stockpile(0).x == food_before,
		"The cancel button did not remove the order and refund Food.")
	await process_frame
	await _click_across_tick(scene, scene._train)
	_expect(scene.production.building_state(1).queue == [0] and scene.economy.stockpile(0).x == food_before - worker_rule.cost.x,
		"Clicking Train Worker across a simulation tick did not queue production and spend Food.")
	for tick in worker_rule.train_ticks:
		scene._process(0.1)
	_expect(_heard(scene, "Worker/created/0"), "A trained worker did not request its created sound.")
	_expect(spawned.size() == 1 and scene._mobile_meshes.has(spawned[0])
		and scene.production.building_state(1).queue.is_empty(),
		"A queued worker did not spawn with a scene placeholder after its training time.")


func _check_attack_input(scene: BOOTSTRAP) -> void:
	var id := 100
	var cell := Vector2i(25, 20)
	var enemy_id := 8
	_expect(scene.movement.add_unit(id, cell, 3) and scene.combat.add_unit(id, 0, "Infantry"),
		"Could not seed the attacking infantry.")
	scene._unit_spawned(id, 0, "Infantry")
	_check_attack_alert(scene, id, enemy_id)
	_check_mixed_order_voice(scene, id, enemy_id)
	# Keep the fight above the original bottom panel, which takes clicks itself.
	_center_on(scene, scene.fixture.world_center(cell))
	var soldier := scene.camera.unproject_position(scene.fixture.world_center(cell) + Vector3(0, 0.6, 0))
	_mouse_gesture(soldier, soldier)
	var enemy := scene.camera.unproject_position(
		scene.fixture.world_center(scene.movement.cell_of(enemy_id)) + Vector3(0, 0.45, 0))
	_button(MOUSE_BUTTON_RIGHT, enemy)
	_expect(scene.selected_ids == PackedInt32Array([id]) and scene.combat.state(id).target == enemy_id
		and scene.hint.text.contains("Attack order accepted") and _heard(scene, "Infantry/order/0"),
		"Right-clicking the opponent did not order an attack. Selected %s; target %s; HUD: %s"
		% [scene.selected_ids, scene.combat.state(id).target, scene.hint.text])
	for tick in 200:
		scene._process(0.1)
		if scene.combat.state(enemy_id).is_empty():
			break
	_expect(not scene._mobile_meshes.has(enemy_id) and scene.combat.state(enemy_id).is_empty()
		and scene.combat.state(id).target == 0, "A defeated target or stale attack order remained in the scene.")
	_expect(_heard(scene, "Infantry/fire/0") and _heard(scene, "Worker/death/1"),
		"Combat did not request the weapon and death sounds.")
	var headquarters := scene.skirmish.headquarters[1]
	_center_on(scene, scene._by_id[headquarters].bounds.get_center())
	_button(MOUSE_BUTTON_RIGHT, scene.camera.unproject_position(scene._by_id[headquarters].bounds.get_center()))
	_expect(scene.combat.state(id).target == headquarters, "The scene did not target the opposing HQ.")
	# Original Troopers deal one damage to the 2,500 HP HQ; shorten the siege to its final blows.
	scene.combat._actors[headquarters].hp = 2
	for tick in 280:
		scene._process(0.1)
		if scene.skirmish.result != SKIRMISH.Result.ACTIVE:
			break
	_expect(scene.skirmish.result == SKIRMISH.Result.WIN and scene.hint.text.contains("Match result: Victory")
		and not scene.actions.visible, "The terminal result did not close the action panel and show Victory.")
	_expect(_heard(scene, "HQ/death/1"), "Destroying the opposing HQ did not request its explosion.")


func _check_attack_alert(scene: BOOTSTRAP, own: int, enemy: int) -> void:
	scene._sounds.requested.clear()
	scene._attack_alert_tick = -BOOTSTRAP.ATTACK_ALERT_TICKS
	scene._show_hit(own, enemy, 1)
	_expect(not _heard(scene, "Alert/attacked/0"), "Hitting the opponent raised an under-attack alert.")
	scene._show_hit(enemy, own, 1)
	scene._sounds._last.clear()
	scene._show_hit(enemy, own, 1)
	_expect(scene._sounds.requested.get("Alert/attacked/0", 0) == 1,
		"Repeated hits within the cooldown must raise one under-attack alert: %s." % [scene._sounds.requested])
	scene.skirmish.elapsed += BOOTSTRAP.ATTACK_ALERT_TICKS
	scene._sounds._last.clear()
	scene._show_hit(enemy, own, 1)
	_expect(scene._sounds.requested.get("Alert/attacked/0", 0) == 2, "The under-attack alert did not re-arm after the cooldown.")
	scene.skirmish.elapsed -= BOOTSTRAP.ATTACK_ALERT_TICKS
	scene._attack_alert_tick = -BOOTSTRAP.ATTACK_ALERT_TICKS
	scene._sounds.requested.clear()
	scene._sounds._last.clear()


func _check_mixed_order_voice(scene: BOOTSTRAP, soldier: int, enemy_id: int) -> void:
	var worker := -1
	for candidate in scene._mobile_meshes:
		if scene.economy.worker_side(candidate) == 0:
			worker = candidate
			break
	var mixed := PackedInt32Array([worker, soldier])
	scene.selected_ids = mixed
	scene._sounds.requested.clear()
	scene._sounds._last.clear()
	scene._order_at(scene.camera.unproject_position(
		scene.fixture.world_center(scene.movement.cell_of(enemy_id)) + Vector3(0, 0.45, 0)))
	_expect(scene.hint.text.contains("Attack order accepted for 2") and _heard(scene, "Worker/order/0")
		and not _heard(scene, "Infantry/order/0"),
		"A mixed attack order did not voice only the first unit that accepted it: %s." % [scene._sounds.requested])
	mixed.reverse()
	scene.selected_ids = mixed
	scene._sounds.requested.clear()
	scene._sounds._last.clear()
	scene._order_at(scene.camera.unproject_position(scene.fixture.world_center(scene.fixture.patches[1])
		+ Vector3(0, 0.20, 0)))
	_expect(scene.hint.text.contains("Gather order accepted for 1") and _heard(scene, "Worker/order/0")
		and not _heard(scene, "Infantry/order/0") and scene.combat.state(soldier).target == enemy_id
		and scene.combat.state(worker).target == 0,
		"A mixed gather order did not voice the worker or kept the wrong attack targets: %s."
		% [scene._sounds.requested])
	scene._sounds.requested.clear()
	scene._sounds._last.clear()


func _heard(scene: BOOTSTRAP, request: String) -> bool:
	return scene._sounds.requested.has(request)


func _capture(filename: String) -> void:
	if _capture_directory.is_empty():
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_expect(not frame.is_empty() and frame.save_png(_capture_directory.path_join(filename)) == OK,
		"Could not capture the rendered viewport.")


func _mouse_gesture(from: Vector2, to: Vector2) -> void:
	_left_button(from, true)
	_left_button(to, false)


func _click_across_tick(scene: BOOTSTRAP, button: Button) -> void:
	var at := button.get_global_rect().get_center()
	_left_button(at, true)
	scene._process(scene._tick_seconds)
	await process_frame
	_left_button(at, false)


func _left_button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	root.push_input(event, true)


func _button(button: MouseButton, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = at
	root.push_input(event, true)


func _wheel(button: MouseButton, factor: float, at := Vector2.ZERO) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = button
	event.pressed = true
	event.factor = factor
	root.push_input(event, true)
	# Wheels report a press and a release; an unmatched press keeps GUI mouse focus on the control.
	var release := event.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)


func _key(code: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.shift_pressed = shift
	event.pressed = true
	root.push_input(event, true)
	event = InputEventKey.new()
	event.keycode = code
	event.shift_pressed = shift
	root.push_input(event, true)


## The player's stockpile as the HUD shows it: in the original panel when interface content is
## imported, otherwise in the prototype readout.
func _shows_stock(scene: BOOTSTRAP, stock: Vector4i) -> bool:
	if scene._panel.is_active():
		var slots := PackedStringArray()
		for index: int in scene.ORIGINAL_PANEL.SLOT_RESOURCES:
			slots.append(str(stock[index]))
		return scene._panel.inventory_text().slice(0, 4) == slots
	return scene.hint.text.contains("Food: %d  Carbon: %d  Ore: %d  Nova: %d" % [stock.x, stock.y, stock.z, stock.w])


func _shows_population(scene: BOOTSTRAP, text: String) -> bool:
	if scene._panel.is_active():
		return scene._panel.inventory_text()[-1] == text
	return scene.hint.text.contains("Population: " + text)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("Controls test: " + message)
