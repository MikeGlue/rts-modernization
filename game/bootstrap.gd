class_name RTSBootstrap
extends Node3D

const MAP_DATA := preload("res://map_data.gd")
const CONTROLS := preload("res://view_controls.gd")
const MOVEMENT := preload("res://movement.gd")
const ECONOMY := preload("res://economy.gd")
const DATA := preload("res://production_data.gd")
const PRODUCTION := preload("res://production.gd")
const COMBAT := preload("res://combat.gd")
const SKIRMISH := preload("res://skirmish.gd")
const PIECE := preload("res://art/piece.gd")
const ASSET_SOURCE := preload("res://art/asset_source.gd")
const TERRAIN_ART := preload("res://art/terrain_ground.tscn")
const TERRAIN_PRESENTATION := preload("res://art/terrain_ground.gd")
const FIELD_HUD := preload("res://field_hud.gd")
const MATCH_STORE := preload("res://match_store.gd")
const HQ_ART := preload("res://art/building_hq.tscn")
const WORKER_ART := preload("res://art/unit_worker.tscn")
const PULSE_SCENE := preload("res://art/fx_pulse.tscn")
const PULSE := preload("res://art/fx_pulse.gd")
const SOUND_BOARD := preload("res://audio/sound_board.gd")
const ORIGINAL_PANEL := preload("res://hud/original_panel.gd")
const FRIENDLY := Color(0.32, 0.64, 0.69)
const OPPONENT := Color(0.73, 0.44, 0.34)
const SELECTED := Color(1.0, 0.89, 0.53)
const PATCH_COLORS := [Color(0.60, 0.64, 0.34), Color(0.50, 0.39, 0.24), Color(0.58, 0.65, 0.61),
	Color(0.52, 0.46, 0.78)]
const CAMERA_OFFSET := Vector3(20, 20, 20)
const PAN_SPEED := 15.0
const DRAG_DISTANCE := 5.0
const TICK_SECONDS := 0.1
## The original's speeds; rule times are seconds at Slow. Normal and Fast multipliers are assumed.
const SPEEDS := ["Slow", "Normal", "Fast"]
const SPEED_SCALES := [1.0, 1.5, 2.0]
const GROUND := Plane(Vector3.UP, 0.0)
const RESULT_LABELS := ["", "Victory", "Defeat", "Draw"]
## Minimum simulation ticks between under-attack alerts (decision; the original interval is unverified).
const ATTACK_ALERT_TICKS := 200
## Seconds a finished death animation (a body, or a building's rubble) stays before it is
## removed. Assumption: the original keeps corpses and rubble longer; not yet measured.
const REMAINS_SECONDS := 5.0

@onready var camera: Camera3D = $Camera3D
@onready var overlay: FIELD_HUD = $HUD/Overlay
@onready var hint := overlay.brief
@onready var actions := overlay.actions
@onready var action_status := overlay.status

var fixture: MAP_DATA.Fixture
var movement: MOVEMENT
var economy: ECONOMY
var production: PRODUCTION
var combat: COMBAT
var skirmish: SKIRMISH
var selected_ids := PackedInt32Array()
## An opposing unit, building or resource patch shown in the panel; it is never commanded.
var inspected_id := 0
var focus := Vector2.ZERO
var zoom := 1.0
var _targets: Array[CONTROLS.Target] = []
var _by_id: Dictionary[int, CONTROLS.Target] = {}
var _patch_ids: Dictionary[int, int] = {}
var _markers: Dictionary[int, MeshInstance3D] = {}
var _mobile_meshes: Dictionary[int, MeshInstance3D] = {}
var _building_meshes: Dictionary[int, MeshInstance3D] = {}
var _pieces: Dictionary[int, PIECE] = {}
var _previous_positions: Dictionary[int, Vector2] = {}
var _current_positions: Dictionary[int, Vector2] = {}
var _tick_time := 0.0
var _speed := 1
var _tick_seconds := TICK_SECONDS / 1.5
var _command_note := ""
var _placement_kind := ""
var _rules := DATA.new()
var _build_buttons: Array[Button] = []
var _train: Button
var _cancel_site: Button
var _cancel_first: Button
var _cancel_last: Button
var _research: Button
var _selection_jump: Button
var _home_jump: Button
var _speed_button: Button
var _grid: MeshInstance3D
var _sounds: SOUND_BOARD
## The original bottom panel; inactive (hidden) without imported interface content.
var _panel: ORIGINAL_PANEL
## Piece kind and side per unit or building, for choosing its original sounds.
var _kinds: Dictionary[int, Array] = {}
var _removed_kind: Array = []
var _attack_alert_tick := -ATTACK_ALERT_TICKS
var _live := false
var _shortcuts: Dictionary[Key, Button] = {}
var _keyboard_aim := false
var _restored_match: SKIRMISH
var _slot_path := "user://skirmish.json"
var _settings_path := "user://settings.cfg"
var _data_key := ""
var _obstacle: AABB
var _panning_area: Rect2
var _dragging := false
var _drag_start := Vector2.ZERO
var _drag_end := Vector2.ZERO


func _ready() -> void:
	fixture = MAP_DATA.load_fixture("res://map.cfg")
	if fixture == null or not _rules.load_rules("res://rules.cfg"):
		get_tree().quit(1)
		return
	_data_key = MATCH_STORE.data_key()
	skirmish = _restored_match if _restored_match != null else SKIRMISH.new(fixture, _rules)
	_restored_match = null
	if not skirmish.ready:
		get_tree().quit(1)
		return
	movement = skirmish.movement
	economy = skirmish.economy
	production = skirmish.production
	combat = skirmish.combat
	_panning_area = Rect2(-Vector2(fixture.size) * 0.5, Vector2(fixture.size))
	_add_grid()
	_sounds = SOUND_BOARD.new()
	add_child(_sounds)
	var wall := fixture.obstacle
	var wall_size := Vector3(wall.size.x, 1.4, wall.size.y)
	_obstacle = AABB(fixture.world_center(wall.position), wall_size)
	_obstacle.position -= Vector3(0.5, 0, 0.5)
	var terrain := TERRAIN_ART.instantiate() as TERRAIN_PRESENTATION
	terrain.configure(fixture.size, fixture.obstacle)
	add_child(terrain)
	_setup_actions()
	_setup_panel()
	var settings := MATCH_STORE.read_text_size(_settings_path, FIELD_HUD.TEXT_MIN, FIELD_HUD.TEXT_MAX)
	overlay.set_text_size(settings.points)
	if settings.status != OK:
		_command_note = "HUD settings could not be read; using default text size."
	var grid := MATCH_STORE.read_grid(_settings_path)
	_grid.visible = grid.visible
	if grid.status != OK and settings.status == OK:
		_command_note = "Grid setting could not be read; grid lines hidden."
	var sound := MATCH_STORE.read_sound(_settings_path)
	_sounds.enabled = sound.enabled
	if sound.status != OK and _command_note.is_empty():
		_command_note = "Sound setting could not be read; sound on."
	var speed := MATCH_STORE.read_speed(_settings_path, SPEEDS.size())
	_apply_speed(speed.level)
	if speed.status != OK and _command_note.is_empty():
		_command_note = "Speed setting could not be read; Normal speed."
	for start in skirmish.starts:
		if start.kind == "Patch":
			var height: float = 0.35 + start.resource * 0.16
			var box := _add_box(fixture.world_center(start.cell),
				Vector3(0.8, height, 0.8), PATCH_COLORS[start.resource])
			_register_target(start.id, box, false, false)
			_add_marker(start.id, box, height, 0.6)
			_patch_ids[start.id] = start.resource
			var art := _attach_art(start.id, "patch_" + ECONOMY.RESOURCES[start.resource].to_lower(), box, height, 0)
			if art:
				art.variant = start.id
	for building: Dictionary in production.snapshot().buildings:
		_building_changed(building.id)
	for side in 2:
		for kind: String in DATA.UNITS:
			for id in combat.units_of(side, kind):
				_unit_spawned(id, side, kind)
	_home_jump.disabled = not _by_id.has(skirmish.headquarters[0])
	production.building_changed.connect(_building_changed)
	production.building_removed.connect(_building_removed)
	production.unit_spawned.connect(_unit_spawned)
	combat.hit.connect(_show_hit)
	production.building_completed.connect(func(_id: int, side: int) -> void: _alert("built", side))
	production.research_completed.connect(func(_id: int, side: int) -> void: _alert("researched", side))
	combat.defeated.connect(_combat_remove)
	economy.delivered.connect(_show_delivery)
	skirmish.ended.connect(_match_ended)
	overlay.draw.connect(_draw_drag_box)
	get_window().focus_exited.connect(_cancel_drag)
	_update_camera()
	_update_hint()
	_live = true


func _process(delta: float) -> void:
	if movement == null:
		return
	_advance_skirmish(delta)
	if _dragging or not get_window().has_focus():
		return
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if get_viewport().gui_get_focus_owner() != null:
		direction = Vector2.ZERO
	if direction == Vector2.ZERO:
		direction = CONTROLS.edge_direction(get_viewport().get_mouse_position(),
			get_viewport().get_visible_rect())
	else:
		_keyboard_reticle(true)
	if direction != Vector2.ZERO:
		focus = CONTROLS.pan_focus(focus, direction, PAN_SPEED * delta / zoom, _panning_area)
		_update_camera()


func _input(event: InputEvent) -> void:
	if not _dragging:
		return
	if event is InputEventMouseMotion:
		_drag_end = event.position
		overlay.queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_finish_selection(event.position)
		_cancel_drag()
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if production == null:
		return
	if event is InputEventKey:
		if event.pressed and not event.echo and not event.ctrl_pressed and not event.alt_pressed \
				and not event.meta_pressed and _handle_key(event.keycode):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse:
		_keyboard_reticle(false)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_release_focus()
				if not _placement_kind.is_empty():
					_place_at(event.position)
					return
				_dragging = true
				_drag_start = event.position
				_drag_end = event.position
		elif event.pressed and not _dragging:
			var factor: float = event.factor if event.factor > 0.0 else 1.0
			if event.button_index == MOUSE_BUTTON_RIGHT:
				if not _placement_kind.is_empty():
					_placement_kind = ""
					_show_command("Placement canceled.")
				else:
					_order_at(event.position)
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
				zoom = CONTROLS.zoom_step(zoom, factor)
				_update_camera()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				zoom = CONTROLS.zoom_step(zoom, -factor)
				_update_camera()


func _handle_key(key: Key) -> bool:
	var center := get_viewport().get_visible_rect().get_center()
	match key:
		KEY_ESCAPE:
			if not _placement_kind.is_empty():
				_placement_kind = ""
				_show_command("Placement canceled.")
			elif overlay.help.visible:
				overlay.help.hide()
			_release_focus()
			_cancel_drag()
		KEY_F1: _toggle_help()
		KEY_G: _toggle_grid()
		KEY_N: _toggle_sound()
		KEY_V: _cycle_speed()
		KEY_TAB:
			if get_viewport().gui_get_focus_owner() != null:
				return false
			for child: Button in overlay.navigation.get_children():
				if not child.disabled:
					child.grab_focus()
					break
		KEY_HOME: _jump_home()
		KEY_M: _center_map()
		KEY_F: _jump_selection()
		KEY_W: _next_worker()
		KEY_C:
			_release_focus()
			_drag_start = center
			_finish_selection(center)
			_keyboard_reticle(true)
		KEY_SPACE:
			if not _placement_kind.is_empty():
				_place_at(center)
			else:
				_order_at(center)
			_keyboard_reticle(true)
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT:
			zoom = CONTROLS.zoom_step(zoom, -1.0 if key in [KEY_MINUS, KEY_KP_SUBTRACT] else 1.0)
			_update_camera()
			_keyboard_reticle(true)
		_:
			var button: Button = _shortcuts.get(key)
			if button == null or not button.is_visible_in_tree() or button.disabled:
				return false
			button.pressed.emit()
	return true


func _keyboard_reticle(enable: bool) -> void:
	if enable != _keyboard_aim:
		_keyboard_aim = enable
		overlay.queue_redraw()


func _release_focus() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()


func _order_at(at: Vector2) -> void:
	if skirmish.result != SKIRMISH.Result.ACTIVE:
		return
	var ids := PackedInt32Array()
	for id in selected_ids:
		if _mobile_meshes.has(id):
			ids.append(id)
	if ids.is_empty():
		_show_command("Select a friendly unit to issue an order.")
		return
	var origin := camera.project_ray_origin(at)
	var direction := camera.project_ray_normal(at)
	var target := CONTROLS.hit_target(origin, direction, _targets, _obstacle)
	if target != null and target.friendly and not target.mobile:
		var building := production.building_state(target.id)
		if not building.is_empty() and not building.complete:
			var assigned := _assign_builders(target.id, _selected_workers())
			if assigned > 0:
				_show_command("Construction assigned to %d worker(s)." % assigned)
			else:
				_report(PRODUCTION.Result.INVALID, "")
			return
	if target != null and _patch_ids.has(target.id):
		var gathered := skirmish.gather(0, ids, target.id)
		if gathered > 0:
			_play(_first(ids, func(id: int) -> bool: return economy.worker_side(id) == 0), "order")
		_show_command("Gather order accepted for %d worker(s)." % gathered if gathered > 0
			else "No gather order: select a worker and a nonempty patch.")
		return
	if target != null and not target.friendly:
		var attacked := skirmish.attack(0, ids, target.id)
		if attacked > 0:
			_play(_first(ids, func(id: int) -> bool: return combat.state(id).get("target", 0) == target.id), "order")
		_show_command("Attack order accepted for %d unit(s)." % attacked if attacked > 0
			else "Select friendly units to attack.")
		return
	var hit: Variant = GROUND.intersects_ray(origin, direction)
	if not hit is Vector3:
		_show_command("No ground destination in that direction.")
		return
	var map_point := Vector2(hit.x, hit.z) + Vector2(fixture.size) * 0.5
	var destination := Vector2i(map_point.floor())
	var accepted := skirmish.move(0, ids, destination)
	if accepted != ids.size():
		_show_command("Move accepted for %d/%d units. Other orders unchanged." % [accepted, ids.size()])
	else:
		_show_command("Move order accepted for %d unit(s)." % accepted)
	if accepted > 0:
		_play(ids[0], "move")
		_pulse(fixture.world_center(destination), Color("8ed1c0"), 1.30, 0.38)


func _place_at(at: Vector2) -> void:
	var hit: Variant = GROUND.intersects_ray(camera.project_ray_origin(at), camera.project_ray_normal(at))
	if not hit is Vector3:
		_show_command("No ground for placement in that direction.")
		return
	var point := Vector2(hit.x, hit.z) + Vector2(fixture.size) * 0.5
	var workers := _selected_workers()
	var worker: int = workers[0] if not workers.is_empty() else 0
	var result := skirmish.place(0, worker, _placement_kind, Vector2i(point.floor()))
	if result > 0:
		_placement_kind = ""
		_play(worker, "order")
		workers.remove_at(0)
		_assign_builders(result, workers, false)
	_report(result, "Site reserved. Selected workers will build when adjacent.")


func _advance_skirmish(delta: float) -> void:
	_tick_time += delta
	var stock_before := economy.stockpile(0)
	var advanced := false
	while _tick_time >= _tick_seconds:
		skirmish.advance()
		advanced = true
		for id in _mobile_meshes:
			_previous_positions[id] = _current_positions[id]
			_current_positions[id] = movement.position_of(id)
		_tick_time -= _tick_seconds
	if economy.stockpile(0) != stock_before:
		_update_hint()
	if advanced and actions.visible:
		_update_actions()

	var alpha := _tick_time / _tick_seconds
	var offset := (Vector2.ONE - Vector2(fixture.size)) * 0.5
	for id in _mobile_meshes:
		var point := _previous_positions[id].lerp(_current_positions[id], alpha) + offset
		var mesh: MeshInstance3D = _mobile_meshes[id]
		mesh.position = Vector3(point.x, mesh.position.y, point.y)
		_by_id[id].bounds = _box_bounds(mesh)
		if _pieces.has(id):
			var motion: Vector2 = _current_positions[id] - _previous_positions[id]
			var art: PIECE = _pieces[id]
			art.facing(motion)
			if economy.task_of(id) == ECONOMY.Task.GATHERING:
				art.pose = PIECE.Pose.GATHER
			elif economy.has_cargo(id):
				art.pose = PIECE.Pose.CARRY
			else:
				art.pose = PIECE.Pose.MOVE if not motion.is_zero_approx() else PIECE.Pose.IDLE
	# Construction work does not report every tick, so sites poll their progress.
	for id in _building_meshes:
		if _pieces.has(id) and _pieces[id].pose == PIECE.Pose.BUILD:
			_pieces[id].progress = _site_progress(production.building_state(id))


func _update_camera() -> void:
	camera.position = Vector3(focus.x, 0.0, focus.y) + CAMERA_OFFSET
	camera.size = 32.0 / zoom


func _finish_selection(at: Vector2) -> void:
	inspected_id = 0
	if _drag_start.distance_to(at) < DRAG_DISTANCE:
		var hit := CONTROLS.hit_target(camera.project_ray_origin(at),
			camera.project_ray_normal(at), _targets, _obstacle)
		selected_ids = PackedInt32Array([hit.id]) if hit != null and hit.friendly else PackedInt32Array()
		if hit != null and (_patch_ids.has(hit.id) or combat.side_of(hit.id) > 0):
			inspected_id = hit.id
	else:
		var projected: Dictionary[int, Vector2] = {}
		for target in _targets:
			var center := target.bounds.get_center()
			if not camera.is_position_behind(center):
				projected[target.id] = camera.unproject_position(center)
		selected_ids = CONTROLS.box_select(Rect2(_drag_start, at - _drag_start).abs(),
			projected, _targets)
	_selection_changed()


func _selection_changed() -> void:
	if not selected_ids.is_empty():
		inspected_id = 0
	for id in _markers:
		_markers[id].visible = selected_ids.has(id) or id == inspected_id
	_update_actions()
	_show_command("")
	for id in selected_ids:
		if _kinds.has(id) and _kinds[id][1] == 0:
			_play(id, "select")
			break


func _show_command(note: String) -> void:
	_command_note = note
	_update_hint()


func _update_hint() -> void:
	var label := "No selection" if selected_ids.is_empty() else "Selected: %d" % selected_ids.size()
	if not _command_note.is_empty():
		label += " / " + _command_note
	var stock := economy.stockpile(0)
	var amounts := PackedStringArray()
	if not _panel.is_active():
		for index in ECONOMY.RESOURCES.size():
			amounts.append("%s: %d" % [ECONOMY.RESOURCES[index], stock[index]])
		amounts.append("Population: %d/%d" % [production.population(0), production.population_cap(0)])
	hint.text = ("  ".join(amounts) + "\n" if not amounts.is_empty() else "") + label
	if skirmish.result != SKIRMISH.Result.ACTIVE:
		hint.text = "Match result: %s\n" % RESULT_LABELS[skirmish.result] + hint.text
	_update_inventory()


## Shows side 0's stockpile and population (living plus started units) against its housing cap.
func _update_inventory() -> void:
	_panel.show_inventory(economy.stockpile(0), production.population(0), production.population_cap(0))


func _match_ended(_result: SKIRMISH.Result) -> void:
	_placement_kind = ""
	_update_actions()
	_release_focus()
	_show_command("Orders are closed.")


func _cancel_drag() -> void:
	_dragging = false
	overlay.queue_redraw()


func _draw_drag_box() -> void:
	if _keyboard_aim:
		var center := get_viewport().get_visible_rect().get_center()
		for axis in [Vector2.RIGHT, Vector2.DOWN]:
			for sign_value in [-1, 1]:
				var direction: Vector2 = axis * sign_value
				overlay.draw_line(center + direction * 4, center + direction * 11, Color.BLACK, 4)
				overlay.draw_line(center + direction * 4, center + direction * 11, SELECTED, 2)
	if _dragging and _drag_start.distance_to(_drag_end) >= DRAG_DISTANCE:
		var area := Rect2(_drag_start, _drag_end - _drag_start).abs()
		overlay.draw_rect(area, Color(SELECTED, 0.12))
		overlay.draw_rect(area, SELECTED, false, 1.0)


func _track_mobile(id: int, box: MeshInstance3D) -> void:
	_mobile_meshes[id] = box
	var point := movement.position_of(id)
	_current_positions[id] = point
	_previous_positions[id] = point


func _building_changed(id: int) -> void:
	var state := production.building_state(id)
	var box: MeshInstance3D = _building_meshes.get(id)
	var site: Rect2i = state.footprint
	var height := 1.7 if state.complete else 0.35
	if box == null:
		var size := Vector3(site.size.x - 0.2, height, site.size.y - 0.2)
		box = _add_box(fixture.world_center(site.position, site.size), size, FRIENDLY if state.side == 0 else OPPONENT)
		_building_meshes[id] = box
		_register_target(id, box, state.side == 0, false)
		_kinds[id] = [state.kind, state.side]
		_attach_art(id, state.kind, box, height, state.side)
		_add_marker(id, box, height, 1.43)
	else:
		var shape := box.mesh as BoxMesh
		if not is_equal_approx(shape.size.y, height):
			shape.size.y = height
			box.position.y = height * 0.5
			if _markers.has(id):
				_markers[id].position.y = 0.04 - height * 0.5
			if _pieces.has(id):
				_pieces[id].position.y = -height * 0.5
			_by_id[id].bounds = _box_bounds(box)
	if _pieces.has(id):
		if not state.complete:
			_pieces[id].pose = PIECE.Pose.BUILD
			_pieces[id].progress = _site_progress(state)
		else:
			_pieces[id].pose = PIECE.Pose.IDLE if state.queue.is_empty() else PIECE.Pose.ACTIVE
	_update_actions()


static func _site_progress(state: Dictionary) -> float:
	return clampf(float(state.work) / maxi(1, state.build_ticks * PRODUCTION.WORK_PER_TICK), 0.0, 1.0)


func _building_removed(id: int) -> void:
	# A destroyed building is removed just before combat reports it defeated.
	_removed_kind = [id] + _kinds.get(id, [])
	_kinds.erase(id)
	_leave_remains(id)
	_building_meshes[id].queue_free()
	_building_meshes.erase(id)
	_remove_target(id)


func _unit_spawned(id: int, side: int, kind: String) -> void:
	var size := Vector3(0.65, 0.9, 0.65)
	if kind == "Infantry":
		size.y = 1.2
	elif kind == "Vehicle":
		size = Vector3(0.8, 0.6, 0.8)
	var box := _add_box(fixture.world_center(movement.cell_of(id)), size, FRIENDLY if side == 0 else OPPONENT)
	_register_target(id, box, side == 0, true)
	_track_mobile(id, box)
	_kinds[id] = [kind, side]
	if _live and side == 0:
		_play(id, "created")
		_update_inventory()
	_attach_art(id, kind, box, size.y, side)
	_add_marker(id, box, size.y, 0.55)


func _combat_remove(id: int, building: bool) -> void:
	if building:
		if _removed_kind.size() == 3 and _removed_kind[0] == id:
			_sounds.play(_removed_kind[1], "death", _removed_kind[2])
		_removed_kind = []
		return
	_play(id, "death")
	_kinds.erase(id)
	_leave_remains(id)
	_mobile_meshes[id].queue_free()
	_mobile_meshes.erase(id)
	_current_positions.erase(id)
	_previous_positions.erase(id)
	_remove_target(id)


func _remove_target(id: int) -> void:
	_targets.erase(_by_id[id])
	_by_id.erase(id)
	_markers.erase(id)
	_pieces.erase(id)
	var index := selected_ids.find(id)
	if index >= 0:
		selected_ids.remove_at(index)
	if inspected_id == id:
		inspected_id = 0
	_update_actions()
	_home_jump.disabled = not _by_id.has(skirmish.headquarters[0])
	_update_hint()


## Shows a piece's original sprite in place of its box, or the fabricated HQ and worker models
## without imported content. Other pieces without a sprite keep their box. `kind` is a unit or
## building kind such as "Food Center", or a sprite name such as "patch_ore".
func _attach_art(id: int, kind: String, box: MeshInstance3D, height: float, side: int) -> PIECE:
	var sprite_name := kind.to_lower().replace(" ", "_")
	var art: PIECE
	if kind == "HQ" or kind == "Worker":
		art = (HQ_ART if kind == "HQ" else WORKER_ART).instantiate() as PIECE
	elif not ASSET_SOURCE.sprite(sprite_name).is_empty():
		art = PIECE.new()
		art.sprite_name = sprite_name
	else:
		return null
	art.side = side
	art.position.y = -height * 0.5
	box.layers = 0
	box.add_child(art)
	_pieces[id] = art
	return art


## Keeps a removed piece's sprite in the world to play its dying animation, then frees it.
func _leave_remains(id: int) -> void:
	var art: PIECE = _pieces.get(id)
	if art == null or not art.uses_original_art():
		return
	var at := art.global_transform
	art.get_parent().remove_child(art)
	add_child(art)
	art.global_transform = at
	var seconds := art.die()
	if seconds <= 0.0:
		art.queue_free()
		return
	get_tree().create_timer(seconds / PIECE.time_scale + REMAINS_SECONDS).timeout.connect(art.queue_free)


func _show_delivery(_side: int, worker: int, resource: int, _amount: int) -> void:
	_pulse(fixture.world_center(movement.cell_of(worker)), PATCH_COLORS[resource].lightened(0.28), 1.5, 0.50)


func _pulse(at: Vector3, color: Color, radius: float, duration: float) -> void:
	var effect := PULSE_SCENE.instantiate() as PULSE
	effect.position = at + Vector3(0, 0.065, 0)
	add_child(effect)
	effect.play(color, radius, duration)


func _show_hit(attacker: int, target: int, _damage: int) -> void:
	if _kinds.get(target, [null, -1])[1] == 0 and _kinds.get(attacker, [null, 0])[1] != 0 \
			and (skirmish.elapsed < _attack_alert_tick or skirmish.elapsed - _attack_alert_tick >= ATTACK_ALERT_TICKS):
		_attack_alert_tick = skirmish.elapsed
		_alert("attacked", 0)
	if not _by_id.has(attacker) or not _by_id.has(target):
		return
	_play(attacker, "fire")
	var bounds: AABB = _by_id[target].bounds
	var impact := bounds.get_center()
	if _pieces.has(attacker):
		var from := _by_id[attacker].bounds.get_center()
		_pieces[attacker].facing(Vector2(impact.x - from.x, impact.z - from.z))
		_pieces[attacker].strike()
	_pulse(Vector3(impact.x, bounds.end.y, impact.z), Color("ffd584"), maxf(0.90, bounds.size.x), 0.20)
	var effect := ImmediateMesh.new()
	effect.surface_begin(Mesh.PRIMITIVE_LINES, _unlit(Color(1.0, 0.71, 0.29)))
	effect.surface_add_vertex(_by_id[attacker].bounds.get_center())
	effect.surface_add_vertex(impact)
	effect.surface_end()
	var instance := MeshInstance3D.new()
	instance.mesh = effect
	add_child(instance)
	get_tree().create_timer(0.12).timeout.connect(instance.queue_free)


func _register_target(id: int, box: MeshInstance3D, friendly: bool, mobile: bool) -> void:
	var target := CONTROLS.Target.new()
	target.id = id
	target.bounds = _box_bounds(box)
	target.friendly = friendly
	target.mobile = mobile
	_targets.append(target)
	_by_id[id] = target


func _add_marker(id: int, box: MeshInstance3D, height: float, radius: float) -> void:
	var ring := TorusMesh.new()
	ring.outer_radius = radius
	ring.inner_radius = radius - 0.1
	ring.rings = 24
	ring.ring_segments = 8
	ring.material = _unlit(SELECTED)
	var marker := MeshInstance3D.new()
	marker.mesh = ring
	marker.position = Vector3(0, 0.04 - height * 0.5, 0)
	marker.visible = false
	box.add_child(marker)
	_markers[id] = marker


func _setup_actions() -> void:
	overlay.add_button(overlay.session_buttons, "Save", "Save this skirmish to the local slot, replacing the previous save.",
		_save_match)
	overlay.add_button(overlay.session_buttons, "Load", "Replace the current skirmish with a valid local save.",
		_load_match)
	_speed_button = overlay.add_button(overlay.session_buttons, "Speed", "Change the game speed: Slow, Normal or Fast.",
		_cycle_speed)
	_home_jump = overlay.add_button(overlay.navigation, "HQ [Home]", "Select and center your headquarters.", _jump_home)
	_selection_jump = overlay.add_button(overlay.navigation, "Selection [F]", "Center the camera on selected units or building.", _jump_selection)
	_selection_jump.disabled = true
	overlay.add_button(overlay.navigation, "Map [M]", "Zoom out and center on the whole map.", _center_map)
	overlay.add_button(overlay.navigation, "A-", "Decrease HUD text size.", func() -> void:
		_change_text_size(-2))
	overlay.add_button(overlay.navigation, "A+", "Increase HUD text size.", func() -> void:
		_change_text_size(2))
	overlay.add_button(overlay.navigation, "Grid [G]", "Show or hide the map grid lines.", _toggle_grid)
	overlay.add_button(overlay.navigation, "Sound [N]", "Turn the original game sounds on or off.", _toggle_sound)
	overlay.add_button(overlay.navigation, "Controls [F1]", "Show mouse and keyboard commands.", _toggle_help)
	# Shelter [H] is provisional; the original hotkey is not yet verified.
	var keys := {"Shelter": KEY_H, "Food Center": KEY_D, "Carbon Center": KEY_E, "Ore Center": KEY_O,
		"Nova Center": KEY_X, "Barracks": KEY_B, "Workshop": KEY_K}
	for kind: String in DATA.BUILDINGS:
		if kind != "HQ":
			var rule: DATA.BuildingRule = _rules.buildings[kind]
			# Short visible labels keep the 2-column grid inside 800x480 at 150% text.
			var button := _action(kind.trim_suffix(" Center"), _begin_placement.bind(kind),
				"Place a %s site. Cost: %s." % [kind, _cost_text(rule.cost)], keys[kind], overlay.buildings)
			button.accessibility_name = "Place %s [%s]" % [kind, OS.get_keycode_string(keys[kind])]
			_build_buttons.append(button)
	_train = _action("Train", _queue_selected, "Queue the next unit.", KEY_T)
	_cancel_site = _action("Cancel site", func() -> void:
		_report(skirmish.cancel_site(0, _selected_building()), "Site canceled and cost refunded."),
		"Remove this unfinished building and refund its cost.")
	_cancel_first = _action("Cancel first unit", func() -> void: _cancel_queue_index(0),
		"Remove the active training order and refund the cost.")
	_cancel_last = _action("Cancel last unit", func() -> void:
		var building := production.building_state(_selected_building())
		if not building.is_empty():
			_cancel_queue_index(building.queue.size() - 1),
		"Remove the last waiting order and refund the cost.")
	_research = _action("Research infantry damage", func() -> void:
		_report(skirmish.research(0, _selected_building()), "Infantry research started."),
		"Requires a finished Workshop. Cost: %s." % _cost_text(_rules.upgrade_cost), KEY_R)


func _setup_panel() -> void:
	_panel = ORIGINAL_PANEL.new()
	_panel.name = "OriginalPanel"
	overlay.add_child(_panel)
	# First child, so the prototype boxes and the controls guide draw over it.
	overlay.move_child(_panel, 0)
	if not _panel.configure(ASSET_SOURCE.interface()):
		return
	_panel.height_changed.connect(overlay.reserve_bottom)
	overlay.reserve_bottom(_panel.panel_height())
	var navigation := overlay.get_node("Navigation") as Control
	# Stand-in until the original game menu exists: the Menu button shows the prototype buttons.
	_panel.menu_pressed.connect(func() -> void: navigation.visible = not navigation.visible)
	_panel.adopt_object_label(action_status)


func _action(label: String, callback: Callable, tooltip: String, key: Key = KEY_NONE,
		parent: Container = null) -> Button:
	if key != KEY_NONE:
		label += " [%s]" % OS.get_keycode_string(key)
	var button := overlay.add_button(parent if parent else actions, label, tooltip, callback)
	if key != KEY_NONE:
		_shortcuts[key] = button
	return button


func _cost_text(cost: Vector4i) -> String:
	var parts := PackedStringArray()
	for index in ECONOMY.RESOURCES.size():
		if cost[index] > 0:
			parts.append("%d %s" % [cost[index], ECONOMY.RESOURCES[index]])
	return ", ".join(parts) if not parts.is_empty() else "none"


func _toggle_help() -> void:
	overlay.help.visible = not overlay.help.visible


func _toggle_grid() -> void:
	_grid.visible = not _grid.visible
	var note := "Grid lines shown." if _grid.visible else "Grid lines hidden."
	var issue := MATCH_STORE.save_grid(_settings_path, _grid.visible)
	_show_command(note if issue.is_empty() else note + " Changed for this session only. " + issue)


func _toggle_sound() -> void:
	_sounds.enabled = not _sounds.enabled
	var note := "Sound on." if _sounds.enabled else "Sound off."
	var issue := MATCH_STORE.save_sound(_settings_path, _sounds.enabled)
	_show_command(note if issue.is_empty() else note + " Changed for this session only. " + issue)


func _cycle_speed() -> void:
	_apply_speed((_speed + 1) % SPEEDS.size())
	var note := "%s speed." % SPEEDS[_speed]
	var issue := MATCH_STORE.save_speed(_settings_path, _speed)
	_show_command(note if issue.is_empty() else note + " Changed for this session only. " + issue)


## Speed changes only how often the deterministic simulation ticks, never its rules.
func _apply_speed(level: int) -> void:
	_speed = level
	_tick_seconds = TICK_SECONDS / SPEED_SCALES[level]
	_tick_time = minf(_tick_time, _tick_seconds)
	PIECE.time_scale = SPEED_SCALES[level]
	_speed_button.text = "%s [V]" % SPEEDS[level]


## Voices a group order with the first unit that accepted it, not merely the first selected.
func _first(ids: PackedInt32Array, accepted: Callable) -> int:
	for id in ids:
		if accepted.call(id):
			return id
	return 0


## Original interface alerts are heard only by the player (side 0).
func _alert(event: String, side: int) -> void:
	if _live and side == 0:
		_sounds.play("Alert", event, 0)


func _play(id: int, event: String) -> void:
	if _kinds.has(id):
		_sounds.play(_kinds[id][0], event, _kinds[id][1])


func _change_text_size(step: int) -> void:
	overlay.set_text_size(overlay.text_size + step)
	var issue := MATCH_STORE.save_text_size(_settings_path, overlay.text_size)
	if not issue.is_empty():
		_show_command("Text size changed for this session only. " + issue)


func _save_match() -> void:
	var issue := MATCH_STORE.save_match(_slot_path, skirmish, _data_key)
	_show_command("Skirmish saved locally." if issue.is_empty() else "Save failed: " + issue)


func _load_match() -> void:
	var previous_mode := process_mode
	process_mode = Node.PROCESS_MODE_DISABLED
	_show_command("Restoring skirmish...")
	var restored := await MATCH_STORE.load_match(_slot_path, fixture, _rules, _data_key, get_tree())
	process_mode = previous_mode
	if restored.match_state == null:
		_show_command("Load failed: " + restored.error)
		return
	var scene := load(scene_file_path) as PackedScene
	if scene == null:
		_show_command("Load failed: could not reopen the skirmish scene.")
		return
	var next := scene.instantiate() as RTSBootstrap
	next._restored_match = restored.match_state
	next._slot_path = _slot_path
	next._settings_path = _settings_path
	next._command_note = "Skirmish restored at tick %d." % restored.match_state.elapsed
	var status := get_tree().change_scene_to_node(next)
	if status != OK:
		next.free()
		_show_command("Load failed: %s." % error_string(status))


func _jump_home() -> void:
	var id: int = skirmish.headquarters[0]
	if _by_id.has(id):
		selected_ids = PackedInt32Array([id])
		_jump_selection()
		_selection_changed()


func _jump_selection() -> void:
	if selected_ids.is_empty():
		return
	var sum := Vector2.ZERO
	for id in selected_ids:
		var middle: Vector3 = _by_id[id].bounds.get_center()
		sum += Vector2(middle.x, middle.z)
	focus = sum / selected_ids.size()
	_update_camera()


func _center_map() -> void:
	focus = Vector2.ZERO
	zoom = CONTROLS.MIN_ZOOM
	_update_camera()


func _next_worker() -> void:
	var ids := PackedInt32Array()
	for id in _mobile_meshes:
		if economy.worker_side(id) == 0:
			ids.append(id)
	if ids.is_empty():
		_show_command("No friendly workers remain.")
		return
	ids.sort()
	var current := ids.find(selected_ids[0]) if not selected_ids.is_empty() else -1
	selected_ids = PackedInt32Array([ids[(current + 1) % ids.size()]])
	_jump_selection()
	_selection_changed()
	_keyboard_reticle(true)


func _update_actions() -> void:
	_selection_jump.disabled = selected_ids.is_empty()
	if skirmish.result != SKIRMISH.Result.ACTIVE:
		actions.hide()
		overlay.command_panel.hide()
		return
	var has_worker := _selected_worker() != 0
	var building := production.building_state(_selected_building())
	var actor := combat.state(selected_ids[0]) if selected_ids.size() == 1 else {}
	actions.visible = not selected_ids.is_empty() or inspected_id != 0
	overlay.command_panel.visible = actions.visible
	overlay.buildings.visible = has_worker
	var show_site: bool = not building.is_empty() and not building.complete
	var show_train: bool = not building.is_empty() and building.complete and not building.trains.is_empty()
	var count: int = building.queue.size() if show_train else 0
	var show_research: bool = show_train and building.kind == "Barracks"
	var status := ""
	if selected_ids.size() > 1:
		status = "%d friendly units\nRight-click or Space to command." % selected_ids.size()
	if not actor.is_empty():
		status = _describe("Friendly", combat.details(selected_ids[0]))
	if _patch_ids.has(inspected_id):
		status = "%s  /  %d remaining" % [ECONOMY.RESOURCES[_patch_ids[inspected_id]], economy.remaining(inspected_id)]
	elif inspected_id != 0:
		status = _describe("Enemy", combat.details(inspected_id))
		var site := production.building_state(inspected_id)
		if not site.is_empty() and not site.complete:
			status += "\nUnder construction"
	if has_worker and selected_ids.size() == 1:
		match economy.task_of(selected_ids[0]):
			ECONOMY.Task.TO_PATCH: status += "\nTraveling to resource"
			ECONOMY.Task.GATHERING: status += "\nGathering"
			ECONOMY.Task.TO_DROPOFF: status += "\nReturning with cargo"
			ECONOMY.Task.WAITING_FOR_DROPOFF: status += "\nWaiting for the HQ or a matching center"
			ECONOMY.Task.WAITING_FOR_PATCH: status += "\nWaiting for a resource"
	if show_site:
		status += "\nBuilding %d/%d ticks" % [building.progress, building.build_ticks]
		if building.builders.is_empty():
			status += "  /  Needs worker"
		elif building.builders.size() > 1:
			status += "  /  %d builders" % building.builders.size()
	elif show_train:
		status += "\nQueue %d/%d" % [count, _rules.queue_limit]
		if count > 0:
			var duration: int = _rules.units[building.trains].train_ticks
			status += "\nTraining: %d/%d ticks" % [building.queue[0], duration] \
				if building.queue[0] < duration else "\nReady: waiting for spawn space"
			if building.queue[0] == 0 and production.housed(0):
				status += "\nWaiting: build more Shelters"
		_train.text = "Train %s [T]" % building.trains
		_train.tooltip_text = "Queue one %s. Cost: %s." % [building.trains, _cost_text(_rules.units[building.trains].cost)]
		_train.accessibility_name = _train.text
		_train.accessibility_description = _train.tooltip_text
		_train.disabled = count >= _rules.queue_limit
		if show_research:
			_research.disabled = building.research >= 0 or production.upgraded(0)
			if production.upgraded(0):
				status += "\nInfantry damage upgraded"
			elif building.research >= 0:
				status += "\nResearch: %d/%d ticks" % [building.research, _rules.upgrade_ticks]
	action_status.text = status
	# Hiding a pressed button during a tick drops its pending mouse release.
	_train.visible = show_train
	_cancel_site.visible = show_site
	_cancel_first.visible = count > 0
	_cancel_last.visible = count > 1
	_research.visible = show_research
	if _panel.is_active():
		# The status text lives in the original panel, so the box holds commands only.
		overlay.command_panel.visible = actions.visible and (has_worker or show_site or show_train)


## One unit or building's panel text: name, hit points, then attack, armour and range.
func _describe(owner: String, actor: Dictionary) -> String:
	var text := "%s %s  /  HP %d/%d" % [owner, actor.kind, actor.hp, actor.max_hp]
	if actor.has("attack"):
		text += "\nAttack %d  /  Armor %d/%d  /  Range %d" % [actor.attack, actor.melee_armor,
			actor.pierce_armor, actor.range]
	else:
		text += "\nArmor %d/%d" % [actor.melee_armor, actor.pierce_armor]
	return text


func _selected_workers() -> PackedInt32Array:
	var workers := PackedInt32Array()
	for id in selected_ids:
		if economy.worker_side(id) == 0:
			workers.append(id)
	return workers


## Sends each worker to build the site; the first accepted worker speaks. Returns the count.
func _assign_builders(site: int, workers: PackedInt32Array, voice := true) -> int:
	var assigned := 0
	for worker in workers:
		if skirmish.resume(0, worker, site) == PRODUCTION.Result.OK:
			if assigned == 0 and voice:
				_play(worker, "order")
			assigned += 1
	return assigned


func _selected_worker() -> int:
	for id in selected_ids:
		if economy.worker_side(id) == 0:
			return id
	return 0


func _selected_building() -> int:
	if selected_ids.size() == 1 and _building_meshes.has(selected_ids[0]):
		return selected_ids[0]
	return 0


func _begin_placement(kind: String) -> void:
	_placement_kind = kind
	_release_focus()
	_show_command("Place %s: left-click or Space. Cancel: right-click or Esc." % kind)


func _queue_selected() -> void:
	_report(skirmish.train(0, _selected_building()), "Unit queued.")


func _cancel_queue_index(index: int) -> void:
	_report(skirmish.cancel_unit(0, _selected_building(), index), "Queued unit canceled and cost refunded.")


func _report(result: int, success: String) -> void:
	match result:
		PRODUCTION.Result.BLOCKED:
			_show_command("Site blocked or outside the map. Choose clear ground.")
		PRODUCTION.Result.FUNDS:
			_show_command("Not enough resources.")
		PRODUCTION.Result.FULL:
			_show_command("Production queue is full.")
		PRODUCTION.Result.PREREQUISITE:
			_show_command("Complete a Workshop to research infantry damage.")
		PRODUCTION.Result.INVALID:
			_show_command("Order unavailable for this selection.")
		_:
			_show_command(success)


func _add_box(floor_center: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	shape.material = material
	var box := MeshInstance3D.new()
	box.mesh = shape
	box.position = floor_center + Vector3(0, dimensions.y * 0.5, 0)
	add_child(box)
	return box


func _box_bounds(box: MeshInstance3D) -> AABB:
	var bounds := box.get_aabb()
	bounds.position += box.position
	return bounds


func _add_grid() -> void:
	var half := Vector2(fixture.size) * 0.5
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, _unlit(Color(0.27, 0.34, 0.31)))
	for x in range(fixture.size.x + 1):
		mesh.surface_add_vertex(Vector3(x - half.x, 0.012, -half.y))
		mesh.surface_add_vertex(Vector3(x - half.x, 0.012, half.y))
	for z in range(fixture.size.y + 1):
		mesh.surface_add_vertex(Vector3(-half.x, 0.012, z - half.y))
		mesh.surface_add_vertex(Vector3(half.x, 0.012, z - half.y))
	mesh.surface_end()
	_grid = MeshInstance3D.new()
	_grid.mesh = mesh
	_grid.visible = false
	add_child(_grid)


func _unlit(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material
