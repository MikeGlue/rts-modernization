extends SceneTree

const BOOTSTRAP := preload("res://bootstrap.gd")
const PIECE := preload("res://art/piece.gd")
const ASSET_SOURCE := preload("res://art/asset_source.gd")
const PULSE := preload("res://art/fx_pulse.gd")
const FRAME_SAMPLES := 240

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and (args.size() != 2 or args[0] != "--render"
			or DisplayServer.get_name() == "headless" or not args[1].is_absolute_path()
			or not DirAccess.dir_exists_absolute(args[1])):
		push_error("Use no arguments for headless checks, or --render <existing absolute output folder> with a display.")
		quit(1)
		return
	root.size = Vector2i(1152, 648)
	ASSET_SOURCE.root = "res://__no_content__"
	ASSET_SOURCE.clear()
	create_timer(25.0).timeout.connect(func() -> void:
		push_error("Presentation test timed out.")
		quit(1))
	if change_scene_to_file("res://bootstrap.tscn") != OK:
		push_error("Could not load the representative set.")
		quit(1)
		return
	await scene_changed
	var scene := current_scene as BOOTSTRAP
	scene.set_process(false)
	scene.overlay.set_text_size(16)
	scene.skirmish.opponent_enabled = false
	_check_terrain(scene)
	for id in [1, 2, 5, 6]:
		_check_model(scene._pieces[id])
	if not args.is_empty() and _failures == 0:
		await _measure_rendering(scene, args[1])
	await process_frame
	_check_states(scene)
	await _check_cues(scene, "" if args.is_empty() else args[1])
	if _failures == 0:
		print("Representative asset geometry, states and effects checks passed.")
	quit(0 if _failures == 0 else 1)


func _check_terrain(scene: BOOTSTRAP) -> void:
	var ground: MeshInstance3D = scene.get_node("TerrainArt/Ground")
	var rock: MeshInstance3D = scene.get_node("TerrainArt/Obstacles")
	var map := scene.fixture
	var open_tris := _triangles(ground.mesh)
	var rock_tris := _triangles(rock.mesh)
	_expect(open_tris == 2 * map.size.x * map.size.y, "Expected two fully batched ground triangles per cell.")
	var blocked := map.obstacle.get_area()
	_expect(rock_tris > 0 and rock_tris + 2 * blocked <= 80 * blocked,
		"Rock and underlying ground exceed the blocked cell triangle budget.")
	var center := map.world_center(map.obstacle.position, map.obstacle.size)
	var bounds := rock.get_aabb()
	_expect(bounds.position.y >= 0.0 and bounds.end.y <= 1.4
		and bounds.get_center().slide(Vector3.UP).is_equal_approx(center)
		and bounds.size.slide(Vector3.UP).is_equal_approx(Vector3(map.obstacle.size.x, 0, map.obstacle.size.y)),
		"Rock geometry left its original blocking footprint.")
	var material := ground.mesh.surface_get_material(0) as StandardMaterial3D
	_expect(material == rock.mesh.surface_get_material(0), "Terrain did not reuse one opaque material.")
	print("Terrain: %d ground triangles, %d rock triangles over %d blocked cells." % [open_tris, rock_tris, blocked])


func _check_model(piece: PIECE) -> void:
	var worker := piece.kind == PIECE.Kind.WORKER
	var max_triangles := 550 if worker else 1800
	var half_width := 0.425 if worker else 1.0
	var height := 1.05 if worker else 1.9
	_expect(is_zero_approx(piece.global_position.y), "The model pivot is not at floor height.")
	var body: MeshInstance3D = piece.get_node("Body")
	var detail: MeshInstance3D = piece.get_node("Detail")
	var original := body.mesh
	var original_tris := _triangles(original)
	var triangles := original_tris + _triangles(detail.mesh)
	if worker:
		piece.pose = PIECE.Pose.CARRY
		piece._process(0.10)
		triangles = _triangles(body.mesh) + _triangles(detail.mesh)
		_expect(body.mesh != original and _triangles(body.mesh) > original_tris,
			"Carrying did not add geometry to the tray.")
	_expect(triangles <= max_triangles, "The model exceeds its triangle budget.")
	for part: MeshInstance3D in [body, detail]:
		var bounds := part.transform * part.get_aabb()
		_expect(bounds.position.x >= -half_width and bounds.end.x <= half_width
			and bounds.position.z >= -half_width and bounds.end.z <= half_width
			and bounds.position.y >= -0.001 and bounds.end.y <= height, "Model exceeds the authored hull.")
		var material := part.mesh.surface_get_material(0) as StandardMaterial3D
		_expect(material != null and material.vertex_color_use_as_albedo
			and material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
			and material.albedo_texture == null, "Asset did not use an opaque, texture-free vertex palette.")
	piece.pose = PIECE.Pose.IDLE
	piece._process(0.0)
	print("%s side %d: %d / %d triangles (idle / max), 2 opaque surfaces." %
		["Worker" if worker else "HQ", piece.side, original_tris + _triangles(detail.mesh), triangles])


func _check_states(scene: BOOTSTRAP) -> void:
	var hq: PIECE = scene._pieces[1]
	var worker: PIECE = scene._pieces[2]
	var beacon: MeshInstance3D = hq.get_node("Detail")
	var idle_angle := beacon.rotation.y
	hq._process(0.1)
	var idle_speed := wrapf(beacon.rotation.y - idle_angle, -PI, PI)
	_expect(scene.skirmish.train(0, 1) == 0 and hq.pose == PIECE.Pose.ACTIVE, "HQ queue did not trigger the beacon.")
	var active_angle := beacon.rotation.y
	hq._process(0.1)
	_expect(idle_speed > 0.0 and wrapf(beacon.rotation.y - active_angle, -PI, PI) > idle_speed,
		"Beacon did not change animation pace.")
	_expect(scene.skirmish.gather(0, PackedInt32Array([2]), 9) == 1, "Could not start the worker's gather loop.")
	var poses := {}
	var start := scene.economy.stockpile(0).x
	for tick in 160:
		scene._advance_skirmish(0.1)
		poses[worker.pose] = true
		if scene.economy.stockpile(0).x > start:
			break
	_expect(poses.has(PIECE.Pose.MOVE) and poses.has(PIECE.Pose.GATHER) and poses.has(PIECE.Pose.CARRY),
		"Movement, gathering and hauling did not drive the worker's poses.")
	_expect(scene.economy.stockpile(0).x > start and not _pulses(scene).is_empty(),
		"Worker delivery did not produce visible feedback.")


func _check_cues(scene: BOOTSTRAP, output: String) -> void:
	var before := _pulses(scene).size()
	scene._drag_start = scene.camera.unproject_position(scene._by_id[3].bounds.get_center())
	scene._finish_selection(scene._drag_start)
	scene._order_at(scene.camera.unproject_position(scene.fixture.world_center(Vector2i(9, 15))))
	_expect(_pulses(scene).size() == before + 1 and scene.hint.text.contains("Move order accepted"),
		"An accepted ground order did not create its cue.")
	scene.combat.hit.emit(2, 5, 1)
	var pulses := _pulses(scene)
	_expect(pulses.size() == before + 2, "The hit signal did not create an impact cue.")
	if pulses.is_empty():
		return
	var impact: PULSE = pulses.back()
	var start := impact.scale.x
	await create_timer(0.10).timeout
	var valid := is_instance_valid(impact)
	var scale_x := impact.scale.x if valid else 0.0
	var alpha := (impact.material_override as StandardMaterial3D).albedo_color.a if valid else 0.0
	_expect(valid and scale_x > start and alpha < 1.0,
		"Impact cue did not expand and fade: live=%s scale=%.2f alpha=%.2f." % [valid, scale_x, alpha])
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		_capture(output, "effects.png")
	await create_timer(0.55).timeout
	_expect(_pulses(scene).is_empty(), "Transient cues remained after their lifetime.")


func _measure_rendering(scene: BOOTSTRAP, output: String) -> void:
	var viewport := root.get_viewport_rid()
	print("Rendered at %s on %s using %s / %s; 32x32, six workers, two HQs, six patches." %
		[root.size, RenderingServer.get_video_adapter_name(),
			RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name()])
	scene._drag_start = scene.camera.unproject_position(scene._by_id[3].bounds.get_center())
	scene._finish_selection(scene._drag_start)
	for zoom_factor in [0.75, 2.0]:
		scene.zoom = zoom_factor
		scene._update_camera()
		for i in 60:
			await RenderingServer.frame_post_draw
		var intervals := PackedFloat64Array()
		var now := Time.get_ticks_usec()
		for i in FRAME_SAMPLES:
			await RenderingServer.frame_post_draw
			var next := Time.get_ticks_usec()
			intervals.append((next - now) / 1000.0)
			now = next
		intervals.sort()
		var total := 0.0
		for interval in intervals:
			total += interval
		var visible := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
		print("Zoom %.2fx: n=%d mean=%.3f ms p95=%.3f ms max=%.3f ms draws=%d primitives=%d" % [
			zoom_factor, FRAME_SAMPLES, total / FRAME_SAMPLES, intervals[ceili(FRAME_SAMPLES * 0.95) - 1],
			intervals[FRAME_SAMPLES - 1], RenderingServer.viewport_get_render_info(viewport, visible,
				RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_render_info(viewport, visible,
				RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
		_capture(output, "zoom-%.2f.png" % zoom_factor)
	scene._drag_start = scene.camera.unproject_position(Vector3(0, 0, -10))
	scene._finish_selection(scene._drag_start)
	scene.zoom = 1.0
	scene._update_camera()


func _capture(output: String, filename: String) -> void:
	var frame := root.get_texture().get_image()
	_expect(not frame.is_empty() and frame.save_png(output.path_join(filename)) == OK,
		"Could not capture the rendered skirmish viewport.")


func _pulses(scene: BOOTSTRAP) -> Array[Node]:
	return scene.get_children().filter(func(node: Node) -> bool: return node is PULSE)


func _triangles(mesh: Mesh) -> int:
	_expect(mesh.get_surface_count() == 1, "Expected each mesh to occupy one batched surface.")
	var arrays := mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	return int(indices.size() / 3.0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
