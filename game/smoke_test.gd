extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if path.is_empty():
		_fail("Missing main scene in project settings.")
		return

	create_timer(10.0).timeout.connect(func() -> void: _fail("Main scene did not become ready."))
	var result := change_scene_to_file(path)
	if result != OK:
		_fail("Could not open %s: %s" % [path, error_string(result)])
		return
	await scene_changed

	var board := current_scene.get_node_or_null("TerrainArt/Ground") as MeshInstance3D
	if board == null or board.mesh == null or board.get_aabb().size.slide(Vector3.UP) != Vector3(32, 0, 32):
		_fail("Expected the bootstrap board to be sized by the 32 x 32 map data.")
		return

	var camera := root.get_camera_3d()
	if camera == null or camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		_fail("Expected an active orthographic camera.")
		return

	print("Bootstrap smoke test passed.")
	quit(0)


func _fail(message: String) -> void:
	push_error("Bootstrap smoke test: " + message)
	quit(1)
