extends SceneTree

const ASSET_SOURCE := preload("res://art/asset_source.gd")
const SOUND_BOARD := preload("res://audio/sound_board.gd")
const PIECE := preload("res://art/piece.gd")
const WORKER := preload("res://art/unit_worker.tscn")
const FABRICATION := preload("res://art/fabrication.gd")
const ORIGINAL_PANEL := preload("res://hud/original_panel.gd")
## A synthetic interface: a 40x30 screen whose 40x10 panel sits at the bottom, and ten 5x2 buttons.
const SCREEN := Vector2i(40, 30)
const BUTTON_CELL := Vector2i(5, 2)
const TERRAIN := preload("res://art/terrain_ground.tscn")
const TILE := Vector2i(5, 3)
const PATTERN := 2
const TERRAIN_SHEETS := ["ground", "blocked", "bad_terrain"]
const CELL := Vector2i(10, 20)
const ANCHOR := Vector2i(3, 18)
const PER_DIRECTION := 2
## Side two uses a different grid, as the original faction sprite sets do.
const SIDE_TWO_PER_DIRECTION := 3
const DIRECTIONS := 5
# World headings for screen directions under the default isometric camera.
const SOUTH := Vector2(1, 1)
const WEST := Vector2(-1, 1)
const EAST := Vector2(1, -1)
const NORTH := Vector2(-1, -1)
## A one-facing sheet of WRAPPED frames in WRAP_COLUMNS columns (two rows, one cell unused).
const WRAPPED := 5
const WRAP_COLUMNS := 3

var _failures := 0
var _folder := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_folder = OS.get_temp_dir().path_join("rts-content-test-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_folder.path_join("sprites"))
	DirAccess.make_dir_recursive_absolute(_folder.path_join("terrain"))
	DirAccess.make_dir_recursive_absolute(_folder.path_join("sound"))
	_check_absent()
	_write_fixture()
	_check_malformed()
	_check_present()
	_check_playback()
	_check_terrain_mapping()
	_check_terrain()
	_check_sounds()
	_check_interface()
	await _check_sound_board()
	_cleanup()
	if _failures == 0:
		print("Content seam fallback, loading, facing, pose, terrain and sound checks passed.")
	quit(0 if _failures == 0 else 1)


func _check_absent() -> void:
	ASSET_SOURCE.root = _folder.path_join("missing")
	ASSET_SOURCE.clear()
	_expect(ASSET_SOURCE.sprite("worker").is_empty(), "Absent content returned sprites.")
	var piece := WORKER.instantiate() as PIECE
	root.add_child(piece)
	_expect(not piece.uses_original_art() and piece.get_node("Body").visible
		and piece.get_node_or_null("Sprite") == null, "Absent content did not keep the placeholder.")
	piece.free()
	_expect(ASSET_SOURCE.terrain("ground").is_empty(), "Absent content returned terrain.")
	_expect(ASSET_SOURCE.sound("Worker").is_empty(), "Absent content returned sounds.")
	_expect(ASSET_SOURCE.interface().is_empty(), "Absent content returned an interface.")
	var panel := ORIGINAL_PANEL.new()
	root.add_child(panel)
	_expect(not panel.configure(ASSET_SOURCE.interface()) and not panel.visible and not panel.is_active(),
		"Absent interface content did not leave the original panel hidden.")
	panel.free()
	var terrain := _terrain(Vector2i(4, 3), Rect2i(1, 1, 2, 1))
	var ground := terrain.get_node("Ground") as MeshInstance3D
	_expect(ground.mesh.get_surface_count() == 1 and ground.mesh.surface_get_material(0).vertex_color_use_as_albedo,
		"Absent terrain did not keep the placeholder ground.")
	terrain.free()


func _terrain(size: Vector2i, obstacle: Rect2i) -> Node3D:
	var terrain := TERRAIN.instantiate()
	root.add_child(terrain)
	terrain.configure(size, obstacle)
	return terrain


func _write_fixture() -> void:
	for name in ["idle_p1", "idle_p2", "move_p1", "move_p2", "bad"]:
		var per_direction := SIDE_TWO_PER_DIRECTION if name.ends_with("p2") else PER_DIRECTION
		var size := Vector2i(CELL.x * per_direction, CELL.y * DIRECTIONS) + (Vector2i.ONE if name == "bad" else Vector2i.ZERO)
		var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		image.fill(Color(0.2, 0.3, 0.9) if name.ends_with("p1") else Color(0.9, 0.2, 0.2))
		_expect(image.save_png(_folder.path_join("sprites/%s.png" % name)) == OK, "Could not write the fixture.")
	var wrapped := Image.create(CELL.x * WRAP_COLUMNS, CELL.y * 2, false, Image.FORMAT_RGBA8)
	_expect(wrapped.save_png(_folder.path_join("sprites/wrapped.png")) == OK, "Could not write the fixture.")
	var stage := func(playback: String, duration: float = 0.0, columns: Variant = WRAP_COLUMNS) -> Dictionary:
		return {"sides": [{"sheet": "sprites/wrapped.png", "cell": [CELL.x, CELL.y], "anchor": [ANCHOR.x, ANCHOR.y],
			"directions": 1, "frames_per_direction": WRAPPED, "columns": columns, "frame_duration": duration,
			"playback": playback}]}
	var side := func(sheet: String) -> Dictionary:
		return {"sheet": sheet, "cell": [CELL.x, CELL.y], "anchor": [ANCHOR.x, ANCHOR.y], "directions": DIRECTIONS,
			"frames_per_direction": SIDE_TWO_PER_DIRECTION if sheet.ends_with("p2.png") else PER_DIRECTION}
	var pose := func(sheets: Array) -> Dictionary:
		return {"sides": sheets.map(side)}
	for name: String in TERRAIN_SHEETS:
		var size := TILE * PATTERN + (Vector2i(0, 1) if name == "bad_terrain" else Vector2i.ZERO)
		var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		image.fill(Color(0.1, 0.6, 0.1) if name == "ground" else Color(0.4, 0.35, 0.3))
		_expect(image.save_png(_folder.path_join("terrain/%s.png" % name)) == OK, "Could not write the terrain.")
	var terrain := func(sheet: String, tile: Vector2i = TILE) -> Dictionary:
		return {"sheet": sheet, "tile": [tile.x, tile.y], "pattern": PATTERN}
	_write_wav("sound/a.wav", 8, 22050)
	_write_wav("sound/b.wav", 16, 11025, 2 * 11025)
	var whole := FileAccess.get_file_as_bytes(_folder.path_join("sound/a.wav"))
	var short := FileAccess.open(_folder.path_join("sound/short.wav"), FileAccess.WRITE)
	short.store_buffer(whole.slice(0, whole.size() - 2))
	short.close()
	var junk := FileAccess.open(_folder.path_join("sound/junk.wav"), FileAccess.WRITE)
	junk.store_string("RIFF not a wave")
	junk.close()
	var item := func(file: String, probability: int) -> Dictionary:
		return {"file": file, "probability": probability}
	DirAccess.make_dir_recursive_absolute(_folder.path_join("interface"))
	var panel_art := Image.create(SCREEN.x, 10, false, Image.FORMAT_RGBA8)
	panel_art.fill(Color(0.5, 0.5, 0.5))
	_expect(panel_art.save_png(_folder.path_join("interface/panel.png")) == OK, "Could not write the panel.")
	var button_art := Image.create(BUTTON_CELL.x * 10, BUTTON_CELL.y, false, Image.FORMAT_RGBA8)
	for frame in 10:
		button_art.fill_rect(Rect2i(Vector2i(BUTTON_CELL.x * frame, 0), BUTTON_CELL), Color8(frame * 20, 0, 0))
	_expect(button_art.save_png(_folder.path_join("interface/buttons.png")) == OK, "Could not write the buttons.")
	var rects := {"Age Panel": [14, 21, 10, 2]}
	for index in ORIGINAL_PANEL.BUTTONS.size():
		rects[ORIGINAL_PANEL.BUTTONS[index].rect] = [34, 22 + index, BUTTON_CELL.x, 1]
	var interface := {"resolution": [SCREEN.x, SCREEN.y], "rects": rects,
		"panel": {"sheet": "interface/panel.png", "size": [SCREEN.x, 10]},
		"buttons": {"sheet": "interface/buttons.png", "cell": [BUTTON_CELL.x, BUTTON_CELL.y], "frames": 10}}
	var sounds := {
		"Worker": {"select": {"sides": [[item.call("sound/a.wav", 30), item.call("sound/b.wav", 70)],
			[item.call("sound/b.wav", 100)]]},
			"move": {"sides": [[item.call("sound/a.wav", 100)], []]},
			"fire": {"sides": [[item.call("sound/a.wav", 100)], []]},
			"order": {"sides": [[item.call("sound/junk.wav", 100), item.call("sound/short.wav", 100), item.call("../a.wav", 100),
				item.call("sound/missing.wav", 100), item.call("sound/a.wav", 0)]]},
			"death": "not an event"},
		"Bad": "not a piece"}
	var manifest := {"version": 2, "sounds": sounds, "interface": interface, "terrain": {
		"ground": terrain.call("terrain/ground.png"), "blocked": terrain.call("terrain/blocked.png"),
		"wrong_size": terrain.call("terrain/bad_terrain.png"), "escape": terrain.call("../ground.png"),
		"not_diamond": terrain.call("terrain/ground.png", Vector2i(5, 2))}, "sprites": {
		"worker": {"idle": pose.call(["sprites/idle_p1.png", "sprites/idle_p2.png"]),
			"move": pose.call(["sprites/move_p1.png", "sprites/move_p2.png"])},
		"site": {"idle": stage.call("variant"), "build": stage.call("progress"),
			"attack": stage.call("once", 0.1), "dying": stage.call("once", 0.5)},
		"bad_columns": {"idle": stage.call("loop", 0.0, 0)},
		"bad_playback": {"idle": stage.call("sometimes")},
		"bad_duration": {"idle": stage.call("loop", -1.0)},
		"wrong_size": {"idle": pose.call(["sprites/bad.png"])},
		"escape": {"idle": pose.call(["../outside.png"])},
		"old_layout": {"idle": {"sheets": ["sprites/idle_p1.png"], "cell": [CELL.x, CELL.y],
			"anchor": [ANCHOR.x, ANCHOR.y], "directions": DIRECTIONS, "frames_per_direction": PER_DIRECTION}}}}
	var file := FileAccess.open(_folder.path_join("manifest.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(manifest))
	file.close()
	ASSET_SOURCE.root = _folder
	ASSET_SOURCE.clear()


func _check_malformed() -> void:
	_expect(ASSET_SOURCE.sprite("wrong_size").is_empty(), "A sheet with the wrong size was accepted.")
	_expect(ASSET_SOURCE.sprite("escape").is_empty(), "A sheet outside the content folder was accepted.")
	_expect(ASSET_SOURCE.sprite("hq").is_empty(), "An unlisted sprite returned content.")
	_expect(ASSET_SOURCE.sprite("old_layout").is_empty(), "A version 1 pose layout was accepted.")
	for name in ["bad_columns", "bad_playback", "bad_duration"]:
		_expect(ASSET_SOURCE.sprite(name).is_empty(), "Malformed sprite %s was accepted." % name)
	for role in ["wrong_size", "escape", "not_diamond", "water"]:
		_expect(ASSET_SOURCE.terrain(role).is_empty(), "Malformed or unlisted terrain %s was accepted." % role)


func _check_present() -> void:
	var poses := ASSET_SOURCE.sprite("worker")
	_expect(poses.keys().size() == 2 and ASSET_SOURCE.sprite("worker") == poses, "Worker content did not load once.")
	if poses.is_empty():
		return
	var piece := WORKER.instantiate() as PIECE
	piece.side = 1
	root.add_child(piece)
	var sprite := piece.get_node_or_null("Sprite") as Sprite3D
	_expect(piece.uses_original_art() and sprite != null and not piece.get_node("Body").visible
		and not piece.get_node("Detail").visible, "Present content did not replace the placeholder.")
	if sprite == null:
		return
	_expect(sprite.texture == poses.idle.sides[1].texture and sprite.hframes == SIDE_TWO_PER_DIRECTION
		and sprite.vframes == DIRECTIONS, "Side two did not use its idle sheet and frame grid.")
	_expect(sprite.get_item_rect() == Rect2(-ANCHOR.x, ANCHOR.y - CELL.y, CELL.x, CELL.y),
		"The sprite anchor is not at the piece origin: %s." % sprite.get_item_rect())

	var expected := {SOUTH: [0, false], WEST: [2, false], EAST: [2, true], NORTH: [4, false]}
	for heading: Vector2 in expected:
		piece.facing(heading)
		piece._process(0.0)
		var want: Array = expected[heading]
		_expect(int(sprite.frame / SIDE_TWO_PER_DIRECTION) == want[0] and sprite.flip_h == want[1],
			"Heading %s chose row %d flip %s." % [heading, sprite.frame / SIDE_TWO_PER_DIRECTION, sprite.flip_h])
	piece.facing(EAST)
	piece._process(0.0)
	_expect(sprite.get_item_rect().position.x == -(CELL.x - ANCHOR.x), "Mirroring moved the anchor.")
	piece.facing(Vector2.ZERO)
	piece._process(0.0)
	_expect(sprite.flip_h, "A zero heading changed the facing.")

	piece.facing(SOUTH)
	piece._clock = 0.0
	piece._process(0.0)
	var first := sprite.frame
	piece._process(1.5 / PIECE.FRAMES_PER_SECOND)
	_expect(sprite.frame == first + 1, "The pose did not animate.")
	piece.pose = PIECE.Pose.MOVE
	piece._process(0.0)
	_expect(sprite.texture == poses.move.sides[1].texture, "Moving did not use the move sheet.")
	piece.pose = PIECE.Pose.CARRY
	piece._process(0.0)
	_expect(sprite.texture == poses.move.sides[1].texture, "Carrying did not fall back to the move sheet.")
	piece.pose = PIECE.Pose.GATHER
	piece._process(0.0)
	_expect(sprite.texture == poses.idle.sides[1].texture, "A missing pose did not fall back to idle.")
	piece.free()


## Construction stages, resource variants, one-shot attacks and held deaths on a wrapped,
## single-facing sheet.
func _check_playback() -> void:
	var poses := ASSET_SOURCE.sprite("site")
	_expect(poses.size() == 4, "The playback fixture did not load.")
	if poses.size() != 4:
		return
	var piece := PIECE.new()
	piece.sprite_name = "site"
	piece.variant = 7
	root.add_child(piece)
	var sprite := piece.get_node_or_null("Sprite") as Sprite3D
	if sprite == null:
		_expect(false, "The playback fixture did not show a sprite.")
		piece.free()
		return
	_expect(sprite.hframes == WRAP_COLUMNS and sprite.vframes == 2, "A wrapped sheet used the wrong grid.")
	for heading: Vector2 in [SOUTH, EAST, NORTH]:
		piece.facing(heading)
		piece._process(1.0)
		_expect(sprite.frame == 7 % WRAPPED and not sprite.flip_h, "A variant changed with time or facing.")
	piece.pose = PIECE.Pose.BUILD
	for stage: Array in [[0.0, 0], [0.5, 2], [0.99, 4], [1.0, 4]]:
		piece.progress = stage[0]
		piece._process(0.3)
		_expect(sprite.frame == stage[1], "Progress %s showed stage %d." % [stage[0], sprite.frame])
	piece.pose = PIECE.Pose.IDLE
	piece.facing(SOUTH)
	piece.strike()
	piece.facing(NORTH)
	_expect(piece._heading == SOUTH, "Movement turned a unit away from its target mid-attack.")
	piece._process(0.25)
	_expect(sprite.texture == poses.attack.sides[0].texture and sprite.frame == 2, "The attack did not play.")
	piece._process(0.3)
	_expect(sprite.frame == 7 % WRAPPED, "The attack did not return to the pose after one play.")
	var seconds := piece.die()
	_expect(is_equal_approx(seconds, 0.5 * WRAPPED), "Dying reported %s seconds." % seconds)
	piece.strike()
	piece._process(10.0)
	_expect(sprite.frame == WRAPPED - 1, "Dying did not hold its last frame.")
	piece.free()


## Observed in the original GRASS1 and ROCK1 patterns: frame f's down-right neighbour is f + 10
## and its down-left neighbour f - 1, wrapping within the 10 x 10 pattern (M34-TER-001).
func _check_terrain_mapping() -> void:
	_expect(FABRICATION.terrain_frame(Vector2i.ZERO, 10) == 0 and FABRICATION.terrain_frame(Vector2i(1, 0), 10) == 10
		and FABRICATION.terrain_frame(Vector2i(0, 1), 10) == 9 and FABRICATION.terrain_frame(Vector2i(10, -10), 10) == 0
		and FABRICATION.terrain_frame(Vector2i(3, 7), 10) == 33, "Terrain cells chose the wrong pattern frames.")
	var tile := Vector2i(97, 49)
	var sheet := Vector2(970, 490)
	var corners := {Vector2i.ZERO: Vector2(48.5, 0.5), Vector2i(1, 0): Vector2(96.5, 24.5),
		Vector2i.ONE: Vector2(48.5, 48.5), Vector2i(0, 1): Vector2(0.5, 24.5)}
	for corner: Vector2i in corners:
		var origin := Vector2(3 * 97, 2 * 49)
		_expect(FABRICATION.terrain_uv(23, corner, tile, 10).is_equal_approx((origin + corners[corner]) / sheet),
			"Corner %s missed frame 23's diamond." % corner)


func _check_terrain() -> void:
	var ground := ASSET_SOURCE.terrain("ground")
	var blocked := ASSET_SOURCE.terrain("blocked")
	_expect(not ground.is_empty() and ground.tile == TILE and ground.pattern == PATTERN
		and ASSET_SOURCE.terrain("ground") == ground and not blocked.is_empty(), "Terrain content did not load once.")
	if ground.is_empty() or blocked.is_empty():
		return
	var terrain := _terrain(Vector2i(4, 3), Rect2i(1, 1, 2, 1))
	var mesh := (terrain.get_node("Ground") as MeshInstance3D).mesh
	_expect(mesh.get_surface_count() == 2, "Terrain did not split open and blocked cells.")
	if mesh.get_surface_count() == 2:
		var open: Array = mesh.surface_get_arrays(0)
		var rock: Array = mesh.surface_get_arrays(1)
		_expect(open[Mesh.ARRAY_VERTEX].size() == 6 * 10 and rock[Mesh.ARRAY_VERTEX].size() == 6 * 2,
			"Terrain cells were not two triangles each.")
		_expect(mesh.surface_get_material(0).albedo_texture == ground.texture
			and mesh.surface_get_material(1).albedo_texture == blocked.texture, "Terrain used the wrong sheets.")
		_expect(open[Mesh.ARRAY_VERTEX][0] == Vector3(-2, 0, -1.5)
			and open[Mesh.ARRAY_TEX_UV][0].is_equal_approx(Vector2(2.5, 0.5) / Vector2(10, 6))
			and open[Mesh.ARRAY_VERTEX][6] == Vector3(-1, 0, -1.5)
			and open[Mesh.ARRAY_TEX_UV][6].is_equal_approx(Vector2(2.5, 3.5) / Vector2(10, 6)),
			"Open cells did not map their corners onto their pattern frames.")
	terrain.free()
	var only := ASSET_SOURCE.terrain("ground")
	terrain = _terrain(Vector2i(2, 2), Rect2i())
	mesh = (terrain.get_node("Ground") as MeshInstance3D).mesh
	_expect(mesh.get_surface_count() == 1 and mesh.surface_get_material(0).albedo_texture == only.texture,
		"A map without blocked cells built an empty surface.")
	terrain.free()


## Writes a silent mono PCM WAV, by default of 4 samples.
func _check_interface() -> void:
	var content := ASSET_SOURCE.interface()
	_expect(content.get("resolution") == SCREEN and content.panel.get_size() == Vector2(SCREEN.x, 10)
		and content.rects["Age Panel"] == Rect2i(14, 21, 10, 2) and content.buttons.cell == BUTTON_CELL
		and content.buttons.frames == 10 and ASSET_SOURCE.interface() == content,
		"The interface did not load once with its panel, rectangles and buttons: %s" % [content])
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_folder.path_join("manifest.json")))
	var broken := {
		"wrong panel size": func(entry: Dictionary) -> void: entry.panel.size = [SCREEN.x, 11],
		"panel narrower than the screen": func(entry: Dictionary) -> void: entry.resolution = [SCREEN.x + 1, SCREEN.y],
		"escaping sheet": func(entry: Dictionary) -> void: entry.buttons.sheet = "../interface/buttons.png",
		"wrong frame count": func(entry: Dictionary) -> void: entry.buttons.frames = 9,
		"negative rectangle": func(entry: Dictionary) -> void: entry.rects["Age Panel"] = [-1, 0, 2, 2],
		"empty rectangle": func(entry: Dictionary) -> void: entry.rects["Age Panel"] = [1, 0, 0, 2],
		"short rectangle": func(entry: Dictionary) -> void: entry.rects["Age Panel"] = [1, 0, 2],
		"rectangle past the screen": func(entry: Dictionary) -> void: entry.rects["Age Panel"] = [SCREEN.x - 1, 0, 2, 2],
		"missing rects": func(entry: Dictionary) -> void: entry.erase("rects")}
	for name: String in broken:
		var entry: Dictionary = manifest.interface.duplicate(true)
		broken[name].call(entry)
		_expect(ASSET_SOURCE._interface_entry(entry).is_empty(), "Malformed interface (%s) was accepted." % name)

	var wide := ORIGINAL_PANEL.fit(Vector2(1920, 1080), Vector2i(1024, 768))
	_expect(is_equal_approx(wide.scale, 1080.0 / 768) and wide.origin.is_equal_approx(Vector2((1920 - 1440) * 0.5, 0)),
		"A wide window did not centre the original screen at full height: %s" % [wide])
	var tall := ORIGINAL_PANEL.fit(Vector2(1024, 1000), Vector2i(1024, 768))
	_expect(is_equal_approx(tall.scale, 1.0) and tall.origin.is_equal_approx(Vector2(0, 232)),
		"A tall window did not anchor the original screen to the bottom: %s" % [tall])

	var stray: Dictionary = manifest.interface.duplicate(true)
	stray.rects["Menu Button"] = [0, 0, 5, 2]
	var outside := ORIGINAL_PANEL.new()
	root.add_child(outside)
	_expect(not outside.configure(ASSET_SOURCE._interface_entry(stray)) and not outside.visible,
		"The panel accepted a button rectangle outside the panel art.")
	outside.free()

	var panel := ORIGINAL_PANEL.new()
	root.add_child(panel)
	var pressed := [0]
	panel.menu_pressed.connect(func() -> void: pressed[0] += 1)
	_expect(panel.configure(content) and panel.visible, "The original panel did not accept valid content.")
	panel.size = Vector2(SCREEN * 2) + Vector2(20, 0)
	_expect(panel.panel_rect() == Rect2(10, 40, 80, 20) and is_equal_approx(panel.panel_height(), 20.0),
		"The panel was not scaled and centred at the bottom: %s" % panel.panel_rect())
	var menu := panel.button("Menu")
	_expect(menu.get_rect() == Rect2(78, 44, 10, 2) and not menu.disabled
		and (menu.texture_normal as AtlasTexture).region == Rect2(0, 0, 5, 2)
		and (menu.texture_pressed as AtlasTexture).region == Rect2(5, 0, 5, 2),
		"The Menu button was not placed on its rectangle with frames 0 and 1.")
	_expect((panel.button("Tech Tree").texture_normal as AtlasTexture).region == Rect2(20, 0, 5, 2)
		and panel.button("Chat").disabled, "Unavailable buttons must be disabled with their own frames.")
	menu.pressed.emit()
	_expect(pressed[0] == 1, "The Menu button did not report a press.")
	panel.show_inventory(Vector4i(1, 2, 3, 4), 7, 10)
	_expect(panel.inventory_text() == PackedStringArray(["2", "1", "4", "3", "7/10"]),
		"The inventory was not shown in the Carbon, Food, Nova, Ore and population slots: %s" % panel.inventory_text())
	var status := Label.new()
	var holder := Control.new()
	holder.add_child(status)
	root.add_child(holder)
	panel.adopt_object_label(status)
	_expect(status.get_parent() == panel and status.position.x == 10 + ORIGINAL_PANEL.OBJECT_TEXT.position.x * 2,
		"The status label was not moved into the Object Panel screen.")
	holder.free()
	panel.free()
	for name in ["panel", "buttons"]:
		DirAccess.remove_absolute(_folder.path_join("interface/%s.png" % name))
	DirAccess.remove_absolute(_folder.path_join("interface"))


func _write_wav(file_name: String, bits: int, rate: int, samples := 4) -> void:
	var data := PackedByteArray()
	data.resize(samples * bits / 8)
	var block := bits / 8
	var wav := PackedByteArray()
	wav.append_array("RIFF".to_ascii_buffer())
	wav.resize(8)
	wav.encode_u32(4, 36 + data.size())
	wav.append_array("WAVEfmt ".to_ascii_buffer())
	var fmt := PackedByteArray()
	fmt.resize(20)
	fmt.encode_u32(0, 16)
	fmt.encode_u16(4, 1)
	fmt.encode_u16(6, 1)
	fmt.encode_u32(8, rate)
	fmt.encode_u32(12, rate * block)
	fmt.encode_u16(16, block)
	fmt.encode_u16(18, bits)
	wav.append_array(fmt)
	wav.append_array("data".to_ascii_buffer())
	var size := PackedByteArray()
	size.resize(4)
	size.encode_u32(0, data.size())
	wav.append_array(size)
	wav.append_array(data)
	var file := FileAccess.open(_folder.path_join(file_name), FileAccess.WRITE)
	file.store_buffer(wav)
	file.close()


func _check_sounds() -> void:
	var worker := ASSET_SOURCE.sound("Worker")
	_expect(worker.size() == 3 and worker.has("select") and worker.has("move") and ASSET_SOURCE.sound("Worker") == worker,
		"Sounds did not load once or kept malformed events: %s." % [worker.keys()])
	if not worker.has("select") or not worker.has("move"):
		return
	var select: Array = worker.select
	_expect(select.size() == 2 and select[0].size() == 2 and select[1].size() == 1, "Select lost its side items.")
	if select.size() == 2 and select[0].size() == 2 and select[1].size() == 1:
		var first: AudioStreamWAV = select[0][0].stream
		var second: AudioStreamWAV = select[0][1].stream
		_expect(first.mix_rate == 22050 and first.format == AudioStreamWAV.FORMAT_8_BITS
			and second.mix_rate == 11025 and second.format == AudioStreamWAV.FORMAT_16_BITS
			and select[0][0].weight == 30 and select[0][1].weight == 70, "WAV items did not decode with weights.")
		_expect(select[1][0].stream == second, "The same file was decoded twice.")
	_expect(worker.move.size() == 2 and worker.move[1].is_empty(), "A side without sounds was not kept empty.")
	_expect(ASSET_SOURCE.sound("Bad").is_empty() and ASSET_SOURCE.sound("Depot").is_empty(),
		"A malformed or unlisted piece returned sounds.")


func _check_sound_board() -> void:
	var board := SOUND_BOARD.new()
	root.add_child(board)
	_expect(board.play("Worker", "select", 0) and board.requested.has("Worker/select/0"),
		"The board did not play a listed sound.")
	_expect(not board.play("Worker", "select", 0) and board.requested["Worker/select/0"] == 1,
		"A repeated request was not throttled.")
	_expect(board.play("Worker", "select", 1), "Throttling leaked across sides.")
	_expect(not board.play("Worker", "move", 1) and board.requested.has("Worker/move/1"),
		"A side without sounds played or was not recorded.")
	_expect(not board.play("Depot", "select", 0), "An unlisted piece played.")
	# A unit's acknowledgement replaces the previous one instead of layering, and a burst of
	# combat sounds cannot cut it off (Gate 36 report: selection "sounds weird").
	var rebel_select: AudioStream = ASSET_SOURCE.sound("Worker").select[1][0].stream
	var holding := func() -> int:
		return board._players.filter(func(player: AudioStreamPlayer) -> bool:
			return player.stream == rebel_select and player.playing).size()
	board.stop_all()
	for repeat in 3:
		board._last.clear()
		board.play("Worker", "select", 1)
	_expect(holding.call() == 1, "Repeated selections layered %d copies of the voice." % holding.call())
	var fired := 0
	for burst in 3 * SOUND_BOARD.VOICES:
		board._last.clear()
		fired += int(board.play("Worker", "fire", 0))
	_expect(fired == 3 * SOUND_BOARD.VOICES, "Combat sounds were refused.")
	_expect(holding.call() == 1, "A burst of combat sounds cut off the selection voice.")
	var counts := [0, 0]
	for index in 400:
		var pick: Dictionary = board.choose(ASSET_SOURCE.sound("Worker").select[0])
		counts[0 if pick.weight == 30 else 1] += 1
	_expect(counts[0] > 70 and counts[0] < 170, "Weighted choice ignored the original probabilities: %s." % [counts])
	_expect(board._players.any(func(player: AudioStreamPlayer) -> bool: return player.playing),
		"No player was playing after accepted requests.")
	board.enabled = false
	_expect(not board._players.any(func(player: AudioStreamPlayer) -> bool: return player.playing),
		"Turning sound off left a sound playing.")
	_expect(not board.play("Worker", "order", 0) and not board.requested.has("Worker/order/0"),
		"A muted board played or recorded a sound.")
	board.stop_all()
	await create_timer(0.3).timeout
	board.free()


func _cleanup() -> void:
	for name in ["a", "b", "junk", "short"]:
		DirAccess.remove_absolute(_folder.path_join("sound/%s.wav" % name))
	DirAccess.remove_absolute(_folder.path_join("sound"))
	for name in ["idle_p1", "idle_p2", "move_p1", "move_p2", "bad"]:
		DirAccess.remove_absolute(_folder.path_join("sprites/%s.png" % name))
	for name: String in TERRAIN_SHEETS:
		DirAccess.remove_absolute(_folder.path_join("terrain/%s.png" % name))
	DirAccess.remove_absolute(_folder.path_join("terrain"))
	DirAccess.remove_absolute(_folder.path_join("sprites"))
	DirAccess.remove_absolute(_folder.path_join("manifest.json"))
	DirAccess.remove_absolute(_folder)
	ASSET_SOURCE.root = "res://content"
	ASSET_SOURCE.clear()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
