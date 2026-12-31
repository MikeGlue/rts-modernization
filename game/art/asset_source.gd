extends RefCounted
## Reads original sprites, terrain and sounds imported by tools/import_content.py into game/content/.
## Missing or malformed content returns an empty result so callers keep their placeholders.

const MANIFEST_VERSION := 2
## loop: repeat; once: play then hold the last frame; progress: frame chosen by construction
## progress; variant: frame chosen by the piece's look variant.
const PLAYBACKS := ["loop", "once", "progress", "variant"]

static var root := "res://content"
## Sharpened copies of the sheets live under root/hd/ at the same relative path and an exact
## integer multiple of the original size (tools/upscale_content.gd). They are used unless the
## game is started with the user argument --original-art.
static var use_hd := not OS.get_cmdline_user_args().has("--original-art")
static var _cache := {}


static func sprite(sprite_name: String) -> Dictionary:
	var key := root.path_join(sprite_name)
	if not _cache.has(key):
		_cache[key] = _load(sprite_name)
	return _cache[key]


## A terrain role is one unpadded sheet of pattern x pattern diamond tiles.
static func terrain(role: String) -> Dictionary:
	var key := root.path_join("terrain:" + role)
	if not _cache.has(key):
		_cache[key] = _load_terrain(role)
	return _cache[key]


## Returns {event: [side items]}, each item {"stream": AudioStreamWAV, "weight": int}. Items that
## are missing, outside the content folder, not PCM WAV or never chosen are left out.
static func sound(piece: String) -> Dictionary:
	var key := root.path_join("sound:" + piece)
	if not _cache.has(key):
		_cache[key] = _load_sound(piece)
	return _cache[key]


## Returns {"resolution": Vector2i, "panel": Texture2D, "rects": {name: Rect2i},
## "buttons": {"texture": Texture2D, "cell": Vector2i, "frames": int}} for the original
## in-match panel at one screen resolution, or {} when it is missing or malformed.
static func interface() -> Dictionary:
	var key := root.path_join("interface:")
	if not _cache.has(key):
		_cache[key] = _load_interface()
	return _cache[key]


static func clear() -> void:
	_cache.clear()


static func _manifest() -> Dictionary:
	var manifest_path := root.path_join("manifest.json")
	if not FileAccess.file_exists(manifest_path):
		return {}
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not manifest is Dictionary or manifest.get("version") != float(MANIFEST_VERSION):
		push_warning("Ignoring content manifest with an unsupported layout: %s" % manifest_path)
		return {}
	return manifest


static func _load(sprite_name: String) -> Dictionary:
	var sprites: Variant = _manifest().get("sprites", {})
	var poses: Variant = sprites.get(sprite_name) if sprites is Dictionary else null
	if not poses is Dictionary or poses.is_empty():
		return {}
	var result := {}
	for pose_name: String in poses:
		var pose := _load_pose(poses[pose_name])
		if pose.is_empty():
			push_warning("Ignoring malformed content for %s/%s." % [sprite_name, pose_name])
			return {}
		result[pose_name] = pose
	return result


## A pose is one entry per side; each side has its own sheet and frame grid because the
## original faction sprite sets differ in size and frame count.
static func _load_pose(entry: Variant) -> Dictionary:
	if not entry is Dictionary or not entry.get("sides") is Array or entry.sides.is_empty():
		return {}
	var sides: Array[Dictionary] = []
	for side: Variant in entry.sides:
		var loaded := _load_side(side)
		if loaded.is_empty():
			return {}
		sides.append(loaded)
	return {"sides": sides}


static func _load_side(entry: Variant) -> Dictionary:
	if not entry is Dictionary:
		return {}
	var cell := _vector(entry.get("cell"))
	var anchor := _vector(entry.get("anchor"))
	var directions := int(entry.get("directions", 0))
	var per_direction := int(entry.get("frames_per_direction", 0))
	var sheet: Variant = entry.get("sheet")
	if cell.x <= 0 or cell.y <= 0 or anchor.x < 0 or anchor.y < 0 or anchor.x > cell.x or anchor.y > cell.y \
			or directions <= 0 or per_direction <= 0 or not sheet is String:
		return {}
	if sheet.is_absolute_path() or ".." in sheet.split("/"):
		return {}
	var columns := int(entry.get("columns", per_direction))
	var duration: Variant = entry.get("frame_duration", 0.0)
	var playback: Variant = entry.get("playback", "loop")
	if columns <= 0 or columns > directions * per_direction or not (duration is float or duration is int) \
			or duration < 0.0 or not playback in PLAYBACKS:
		return {}
	var path := root.path_join(sheet)
	if not FileAccess.file_exists(path):
		return {}
	var image := Image.load_from_file(path)
	var total := directions * per_direction
	if image == null or image.get_size() != Vector2i(cell.x * columns, cell.y * ceili(float(total) / columns)):
		return {}
	var shown := _texture(sheet, image)
	return {"texture": shown.texture, "scale": shown.scale, "cell": cell, "anchor": anchor,
		"directions": directions, "frames_per_direction": per_direction, "columns": columns,
		"frame_duration": float(duration), "playback": playback}


static func _load_terrain(role: String) -> Dictionary:
	var roles: Variant = _manifest().get("terrain", {})
	var entry: Variant = roles.get(role) if roles is Dictionary else null
	if entry == null:
		return {}
	var tile := _vector(entry.get("tile")) if entry is Dictionary else Vector2i(-1, -1)
	var pattern := int(entry.get("pattern", 0)) if entry is Dictionary else 0
	var sheet: Variant = entry.get("sheet") if entry is Dictionary else null
	var image := _image(sheet)
	if tile.y <= 0 or tile.y % 2 == 0 or tile.x != 2 * tile.y - 1 or pattern <= 0 \
			or image == null or image.get_size() != tile * pattern:
		push_warning("Ignoring malformed terrain content for %s." % role)
		return {}
	var shown := _texture(sheet, image)
	return {"texture": shown.texture, "scale": shown.scale, "tile": tile, "pattern": pattern}


static func _load_interface() -> Dictionary:
	var entry: Variant = _manifest().get("interface")
	if entry == null:
		return {}
	var result := _interface_entry(entry)
	if result.is_empty():
		push_warning("Ignoring malformed interface content.")
	return result


static func _interface_entry(entry: Variant) -> Dictionary:
	if not entry is Dictionary or not entry.get("panel") is Dictionary or not entry.get("buttons") is Dictionary \
			or not entry.get("rects") is Dictionary:
		return {}
	var resolution := _vector(entry.get("resolution"))
	var panel_size := _vector(entry.panel.get("size"))
	var panel := _image(entry.panel.get("sheet"))
	if resolution.x <= 0 or resolution.y <= 0 or panel_size.x != resolution.x or panel_size.y <= 0 \
			or panel_size.y > resolution.y or panel == null or panel.get_size() != panel_size:
		return {}
	var cell := _vector(entry.buttons.get("cell"))
	var frames: Variant = entry.buttons.get("frames")
	var buttons := _image(entry.buttons.get("sheet"))
	if cell.x <= 0 or cell.y <= 0 or not (frames is float or frames is int) or int(frames) <= 0 \
			or buttons == null or buttons.get_size() != Vector2i(cell.x * int(frames), cell.y):
		return {}
	var rects: Dictionary[String, Rect2i] = {}
	for name: Variant in entry.rects:
		var value: Variant = entry.rects[name]
		if not value is Array or value.size() != 4:
			return {}
		var position := _vector(value.slice(0, 2))
		var size := _vector(value.slice(2, 4))
		if position.x < 0 or position.y < 0 or size.x <= 0 or size.y <= 0 \
				or not Rect2i(Vector2i.ZERO, resolution).encloses(Rect2i(position, size)):
			return {}
		rects[name] = Rect2i(position, size)
	var panel_shown := _texture(entry.panel.sheet, panel)
	var buttons_shown := _texture(entry.buttons.sheet, buttons)
	return {"resolution": resolution, "panel": panel_shown.texture, "scale": panel_shown.scale, "rects": rects,
		"buttons": {"texture": buttons_shown.texture, "scale": buttons_shown.scale, "cell": cell,
		"frames": int(frames)}}


static func _load_sound(piece: String) -> Dictionary:
	var pieces: Variant = _manifest().get("sounds", {})
	var events: Variant = pieces.get(piece) if pieces is Dictionary else null
	if not events is Dictionary:
		return {}
	var result := {}
	for event: String in events:
		var entry: Variant = events[event]
		if not entry is Dictionary or not entry.get("sides") is Array:
			push_warning("Ignoring malformed sound content for %s/%s." % [piece, event])
			continue
		var sides: Array = []
		var any := false
		for side: Variant in entry.sides:
			var items: Array[Dictionary] = []
			for item: Variant in side if side is Array else []:
				var loaded := _sound_item(item)
				if not loaded.is_empty():
					items.append(loaded)
			any = any or not items.is_empty()
			sides.append(items)
		if any:
			result[event] = sides
		else:
			push_warning("Ignoring sound content without playable files for %s/%s." % [piece, event])
	return result


static func _sound_item(item: Variant) -> Dictionary:
	if not item is Dictionary or not (item.get("probability") is float or item.get("probability") is int):
		return {}
	var weight := int(item.probability)
	var stream := _wav(item.get("file"))
	return {} if weight <= 0 or stream == null else {"stream": stream, "weight": weight}


static func _wav(file: Variant) -> AudioStreamWAV:
	if not file is String or file.is_absolute_path() or ".." in file.split("/"):
		return null
	var path := root.path_join(file)
	var key := "wav:" + path
	if not _cache.has(key):
		var data := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
		var valid := data.size() > 12 and data.slice(0, 4).get_string_from_ascii() == "RIFF" \
			and data.slice(8, 12).get_string_from_ascii() == "WAVE" and data.decode_u32(4) + 8 == data.size()
		_cache[key] = AudioStreamWAV.load_from_buffer(data) if valid else null
	return _cache[key]


## The texture for a validated original sheet: its sharpened copy when one exists at an exact
## integer multiple of the original size, reporting the original size so callers keep working in
## original pixels; otherwise the original. scale is the multiple (1 for the original).
static func _texture(sheet: String, original: Image) -> Dictionary:
	var hd := _image("hd/" + sheet) if use_hd else null
	if hd != null:
		@warning_ignore("integer_division")
		var scale := hd.get_width() / original.get_width()
		if scale >= 2 and hd.get_size() == original.get_size() * scale:
			hd.convert(Image.FORMAT_RGBA8)
			hd.generate_mipmaps()
			var texture := ImageTexture.create_from_image(hd)
			texture.set_size_override(original.get_size())
			return {"texture": texture, "scale": scale}
		push_warning("Ignoring sharpened sheet with a size that is not a multiple of the original: hd/%s" % sheet)
	return {"texture": ImageTexture.create_from_image(original), "scale": 1}


static func _image(sheet: Variant) -> Image:
	if not sheet is String or sheet.is_absolute_path() or ".." in sheet.split("/"):
		return null
	var path := root.path_join(sheet)
	if not FileAccess.file_exists(path):
		return null
	return Image.load_from_file(path)


static func _vector(value: Variant) -> Vector2i:
	if value is Array and value.size() == 2 and (value[0] is float or value[0] is int) \
			and (value[1] is float or value[1] is int):
		return Vector2i(int(value[0]), int(value[1]))
	return Vector2i(-1, -1)
