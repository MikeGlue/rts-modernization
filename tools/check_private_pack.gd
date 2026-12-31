extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_list_files("res://")
	for config: String in ["map.cfg", "rules.cfg"]:
		var digest := FileAccess.get_sha256("res://" + config)
		if digest.is_empty():
			_fail("The pack cannot read " + config)
			return
		print("PACK_CONFIG ", config, " ", digest)
	var main: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if main != "res://bootstrap.tscn" or change_scene_to_file(main) != OK:
		_fail("The pack cannot load its configured main scene.")
		return
	await scene_changed
	var scene := current_scene as RTSBootstrap
	if scene == null or scene.skirmish == null or not scene.camera.current:
		_fail("The packed skirmish and camera did not start.")
		return

	var captures := OS.get_cmdline_user_args()
	if not captures.is_empty() and DisplayServer.get_name() == "headless":
		_fail("Viewport captures require a rendered run.")
		return
	if not captures.is_empty() and not await _capture(captures[0].path_join("opening.png")):
		return
	for frame in range(4800):
		if scene.skirmish.result != scene.SKIRMISH.Result.ACTIVE:
			break
		await process_frame
	var result := scene.skirmish.result
	var tick := scene.skirmish.elapsed
	if result != scene.SKIRMISH.Result.LOSS or tick != 423 or not scene.hint.text.begins_with("Match result: Defeat"):
		_fail("Expected the idle skirmish to end in Defeat at tick 423; got result %d at tick %d." % [result, tick])
		return
	if not captures.is_empty() and not await _capture(captures[0].path_join("result.png")):
		return
	print("Packed idle skirmish: Defeat at tick %d; result HUD shown." % tick)
	quit()


func _list_files(path: String) -> void:
	for file: String in DirAccess.get_files_at(path):
		var packed_path := path.path_join(file)
		print("PACK_FILE ", packed_path, " ", FileAccess.get_sha256(packed_path))
	for directory: String in DirAccess.get_directories_at(path):
		_list_files(path.path_join(directory))


func _capture(path: String) -> bool:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.save_png(path) != OK:
		_fail("Could not save rendered pack viewport: " + path)
		return false
	return true


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
