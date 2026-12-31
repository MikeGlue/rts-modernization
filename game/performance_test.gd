extends SceneTree

const BOOTSTRAP := preload("res://bootstrap.gd")
const MAP_DATA := preload("res://map_data.gd")
const RULES := preload("res://production_data.gd")
const SKIRMISH := preload("res://skirmish.gd")
const MIB := 1048576.0
# Routing stress uses a fixed pace so the 600-tick budget does not depend on balance values.
const STRESS_TICKS_PER_CELL := 3.0
const TICK_TARGET_MS := 20.0
const PLAN_TARGET_MS := 400.0
const FRAME_TARGET_MS := 16.7
const STATIC_TARGET_MIB := 128.0

class ProfiledMovement extends "res://movement.gd":
	var search_us := 0
	var search_calls := 0

	func _search(start: Vector2i, id: int, end: Vector2i) -> Dictionary[Vector2i, Vector2i]:
		var before := Time.get_ticks_usec()
		var paths := super(start, id, end)
		search_us += Time.get_ticks_usec() - before
		search_calls += 1
		return paths

var _failures := 0
var _profile_only := false
var _rules := RULES.new()
var _fixture := MAP_DATA.load_fixture("res://map.cfg")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if _fixture == null or not _rules.load_rules("res://rules.cfg") \
			or (not args.is_empty() and args != PackedStringArray(["--render"]) \
				and args != PackedStringArray(["--profile-only"])):
		push_error("Use no arguments for the headless benchmarks, --profile-only to record a baseline, or --render with Windows display.")
		quit(1)
		return
	print("Godot %s / %s / %s / %d logical processors" %
		[Engine.get_version_info().string, OS.get_name(), OS.get_processor_name(), OS.get_processor_count()])
	if args == PackedStringArray(["--render"]):
		if DisplayServer.get_name() == "headless":
			push_error("Rendered performance requires a display.")
			quit(1)
			return
		await _render_benchmark()
	else:
		_profile_only = args == PackedStringArray(["--profile-only"])
		for trial in 3:
			_movement_benchmark(Vector2i(32, 32), 16, true)
			_movement_benchmark(Vector2i(48, 48), 80, false)
		_match_benchmark()
	if _failures == 0:
		print("Performance and stability checks passed." if not _profile_only else "Unoptimized baseline recorded.")
	quit(0 if _failures == 0 else 1)


func _movement_benchmark(size: Vector2i, count: int, gate: bool) -> void:
	var middle := size.x >> 1
	var blockers: Array[Rect2i] = []
	if gate:
		blockers.assign([Rect2i(middle, 0, 1, 15), Rect2i(middle, 16, 1, 16)])
	else:
		blockers.append(Rect2i(middle - 2, 15, 4, 18))
	var movement := ProfiledMovement.new(size, blockers)
	var left := PackedInt32Array()
	var right := PackedInt32Array()
	var left_count := count if gate else (count >> 1)
	var speed := STRESS_TICKS_PER_CELL
	for index in left_count:
		var from := Vector2i(1 + (index % 8) * 2, (11 if gate else 3) + (index >> 3) * 2)
		var id := index + 1
		if not movement.add_unit(id, from, speed):
			_expect(false, "Could not seed moving infantry.")
			return
		left.append(id)
		if not gate:
			if not movement.add_unit(id + left_count, size - Vector2i.ONE - from, speed):
				_expect(false, "Could not seed opposing infantry.")
				return
			right.append(id + left_count)
	var setup := Time.get_ticks_usec()
	var accepted := movement.order_move(left, Vector2i(size.x - 7, 15 if gate else 8)).size()
	if not gate:
		accepted += movement.order_move(right, Vector2i(6, size.y - 9)).size()
	var plan := Time.get_ticks_usec() - setup
	var initial_search := movement.search_us
	var initial_calls := movement.search_calls
	var tick_samples := PackedFloat64Array()
	var collision_free := true
	var peak_memory := Performance.get_monitor(Performance.MEMORY_STATIC)
	var trace := 0
	for step in 600:
		var before := Time.get_ticks_usec()
		movement.tick()
		tick_samples.append((Time.get_ticks_usec() - before) / 1000.0)
		peak_memory = maxf(peak_memory, Performance.get_monitor(Performance.MEMORY_STATIC))
		var positions := _sample_positions(movement, count)
		collision_free = positions.size() == count and collision_free
		trace = hash([trace, positions])
		if movement.is_idle():
			break
	var crossed := 0
	for id in range(1, count + 1):
		if (movement.cell_of(id).x > middle) == (id <= left_count):
			crossed += 1
	print("%s %dx%d / %d infantry: accepted=%d crossed=%d idle=%s collision_free=%s "
		% ["single gate" if gate else "separate lanes", size.x, size.y, count, accepted, crossed, movement.is_idle(), collision_free]
		+ "plan=%.3f ms (search %.3f ms / %d), tick %s, replan search %.3f ms / %d, static peak %.2f MiB, trace=%d"
		% [plan / 1000.0, initial_search / 1000.0, initial_calls, _stats(tick_samples),
			(movement.search_us - initial_search) / 1000.0, movement.search_calls - initial_calls, peak_memory / MIB, trace])
	_expect(accepted == count and crossed == count and movement.is_idle() and collision_free,
		"Route stress did not complete without collisions.")
	_target(plan / 1000.0 <= PLAN_TARGET_MS and _p95(tick_samples) <= TICK_TARGET_MS,
		"Route planning or movement ticks exceeded the provisional budget.")


func _match_benchmark() -> void:
	var initial := Performance.get_monitor(Performance.MEMORY_STATIC)
	var peak := initial
	var steps := PackedFloat64Array()
	var reference_elapsed := -1
	for trial in 12:
		var arena := SKIRMISH.new(_fixture, _rules)
		_expect(arena.gather(0, PackedInt32Array([2]), arena.patches[0][1]) == 1, "Could not prepare benchmark skirmish.")
		while arena.result == SKIRMISH.Result.ACTIVE:
			var before := Time.get_ticks_usec()
			arena.advance()
			steps.append((Time.get_ticks_usec() - before) / 1000.0)
			peak = maxf(peak, Performance.get_monitor(Performance.MEMORY_STATIC))
		if reference_elapsed < 0:
			reference_elapsed = arena.elapsed
		_expect(arena.result == SKIRMISH.Result.LOSS and arena.elapsed == reference_elapsed
			and arena.elapsed < SKIRMISH.TICK_LIMIT,
			"The full-match stability runs diverged from each other or did not finish before the tick limit.")
	var end := Performance.get_monitor(Performance.MEMORY_STATIC)
	print("12 complete 32x32 skirmishes (end tick %d): tick %s, static start/peak/end %.2f / %.2f / %.2f MiB"
		% [reference_elapsed, _stats(steps), initial / MIB, peak / MIB, end / MIB])
	_target(_p95(steps) <= TICK_TARGET_MS and peak / MIB <= STATIC_TARGET_MIB and end - initial < 8 * MIB,
		"Repeated skirmishes exceeded the provisional tick or static memory budget.")


func _render_benchmark() -> void:
	root.size = Vector2i(1152, 648)
	if change_scene_to_file("res://bootstrap.tscn") != OK:
		_expect(false, "Could not start the Windows renderer fixture.")
		return
	await scene_changed
	var scene := current_scene as BOOTSTRAP
	scene.set_process(false)
	scene.skirmish.opponent_enabled = false
	scene.overlay.set_text_size(16)
	var left := PackedInt32Array()
	var right := PackedInt32Array()
	for index in 20:
		var from := Vector2i(1 + index % 4 * 2, 2 + (index >> 2))
		var id := 100 + index
		var mirror: Vector2i = scene.fixture.size - Vector2i.ONE - from
		for side in 2:
			var unit := id + side * 20
			if not scene.movement.add_unit(unit, from if side == 0 else mirror, 3) \
					or not scene.combat.add_unit(unit, side, "Infantry"):
				_expect(false, "Could not seed the live render workload.")
				return
			scene._unit_spawned(unit, side, "Infantry")
		left.append(id)
		right.append(id + 20)
	_expect(scene.skirmish.move(0, left, Vector2i(10, 10)) == 20
		and scene.skirmish.move(1, right, Vector2i(21, 21)) == 20, "Could not route both rendering groups.")
	for id in left:
		scene._markers[id].show()
	scene.selected_ids = left
	scene._update_actions()
	scene._update_hint()
	for frame in 90:
		await RenderingServer.frame_post_draw
	var samples := PackedFloat64Array()
	var peak := Performance.get_monitor(Performance.MEMORY_STATIC)
	var start := Time.get_ticks_usec()
	var last := start
	while Time.get_ticks_usec() - start < 3000000:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var delta := (now - last) / 1000000.0
		samples.append(delta * 1000.0)
		peak = maxf(peak, Performance.get_monitor(Performance.MEMORY_STATIC))
		scene._advance_skirmish(delta)
		last = now
	var viewport := root.get_viewport_rid()
	print("Render %s / %s / %s / %s: 32x32, 46 mobile actors, two HQs, six patches, 20 rings, "
		% [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(),
			RenderingServer.get_current_rendering_driver_name(), root.size]
		+ "%d ticks, frame %s, static peak %.2f MiB, draws %d, primitives %d" %
		[scene.skirmish.elapsed, _stats(samples), peak / MIB,
			RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
				RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_render_info(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
				RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
	_expect(scene.skirmish.elapsed >= 29 and scene._mobile_meshes.size() == 46 and samples.size() >= 60,
		"The live render workload did not run at the required population and tick window.")
	_target(_p95(samples) <= FRAME_TARGET_MS and peak / MIB <= STATIC_TARGET_MIB,
		"The rendered fixture exceeded its provisional frame or static memory budget.")


func _sample_positions(movement: ProfiledMovement, count: int) -> PackedVector2Array:
	var cells := {}
	var positions := {}
	var sample := PackedVector2Array()
	for id in range(1, count + 1):
		var cell := movement.cell_of(id)
		var world := movement.position_of(id)
		if cells.has(cell) or positions.has(world):
			return PackedVector2Array()
		cells[cell] = true
		positions[world] = true
		sample.append(world)
	return sample


func _p95(samples: PackedFloat64Array) -> float:
	var sorted := samples.duplicate()
	sorted.sort()
	return sorted[ceili(sorted.size() * 0.95) - 1]


func _stats(samples: PackedFloat64Array) -> String:
	var sum := 0.0
	var worst := 0.0
	for sample in samples:
		sum += sample
		worst = maxf(worst, sample)
	return "n=%d mean=%.3f p95=%.3f max=%.3f ms" % [samples.size(), sum / samples.size(), _p95(samples), worst]


func _target(condition: bool, message: String) -> void:
	if not condition and _profile_only:
		print("Baseline target miss: " + message)
	elif not condition:
		_expect(false, message)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
