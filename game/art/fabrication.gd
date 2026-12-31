extends RefCounted

const STEEL := Color("39454a")
const PORCELAIN := Color("d4c7a6")
const GLASS := Color("293841")
const BRASS := Color("c4944f")
const TEAM := [Color("56cec0"), Color("ef9460")]
const GROUND := [Color("586951"), Color("5e6d54"), Color("65705a"), Color("69634f")]

static var _paint: StandardMaterial3D
static var _pieces: Dictionary[Vector2i, ArrayMesh] = {}


static func piece(kind: int, side: int, detail: bool, loaded: bool = false) -> ArrayMesh:
	var key := Vector2i(kind * 2 + int(detail), side + 2 * int(loaded))
	if _pieces.has(key):
		return _pieces[key]
	var tool := _surface()
	if kind == 0:
		if detail:
			_box(tool, Vector3(0.08, 0.30, 0.08), Vector3(0, 0.15, 0), STEEL)
			_box(tool, Vector3(0.18, 0.09, 0.15), Vector3(0, 0.30, 0.035), PORCELAIN)
			_box(tool, Vector3(0.10, 0.04, 0.025), Vector3(0, 0.308, 0.12), TEAM[side])
		else:
			_box(tool, Vector3(0.46, 0.16, 0.56), Vector3(0, 0.22, 0), PORCELAIN)
			_box(tool, Vector3(0.49, 0.055, 0.62), Vector3(0, 0.13, 0), STEEL)
			_box(tool, Vector3(0.24, 0.18, 0.20), Vector3(-0.085, 0.38, 0.13), STEEL)
			_box(tool, Vector3(0.22, 0.10, 0.028), Vector3(-0.085, 0.414, 0.24), GLASS)
			_box(tool, Vector3(0.22, 0.035, 0.21), Vector3(0, 0.32, -0.14), BRASS)
			if loaded:
				_box(tool, Vector3(0.17, 0.10, 0.18), Vector3(-0.02, 0.3875, -0.14), Color("e1ad5f"))
			for x in [-0.243, 0.243]:
				for z in [-0.18, 0.18]:
					_cylinder(tool, 0.12, 0.105, 0.085, Vector3(x, 0.12, z), STEEL,
						Basis(Vector3(0, 0, 1), PI * 0.5))
			_badge(tool, side, Vector3(0, 0.254, 0.285), 0.34)
			_badge(tool, side, Vector3(-0.085, 0.478, 0.14), 0.30, true)
	else:
		if detail:
			_cylinder(tool, 0.058, 0.095, 0.16, Vector3(0, 0.08, 0), STEEL)
			_cylinder(tool, 0.10, 0.10, 0.065, Vector3(0, 0.18, 0), TEAM[side])
			_box(tool, Vector3(0.16, 0.055, 0.095), Vector3(0, 0.222, 0), BRASS)
		else:
			_box(tool, Vector3(1.76, 0.18, 1.76), Vector3(0, 0.09, 0), STEEL)
			_box(tool, Vector3(1.34, 0.63, 1.38), Vector3(-0.12, 0.48, 0.045), PORCELAIN)
			_box(tool, Vector3(1.48, 0.14, 1.53), Vector3(-0.12, 0.87, 0.045), STEEL)
			_box(tool, Vector3(0.37, 0.81, 0.67), Vector3(0.64, 0.57, -0.40), PORCELAIN)
			_box(tool, Vector3(0.20, 0.58, 0.26), Vector3(0.51, 1.10, -0.40), STEEL)
			_box(tool, Vector3(0.87, 0.07, 0.21), Vector3(0.18, 1.13, -0.40), BRASS)
			_box(tool, Vector3(0.95, 0.26, 0.045), Vector3(-0.12, 0.46, 0.755), GLASS)
			_box(tool, Vector3(0.98, 0.09, 0.28), Vector3(-0.12, 0.63, 0.74), STEEL)
			_badge(tool, side, Vector3(-0.14, 0.953, 0.28), 0.86, true)
	var mesh := _finish(tool)
	_pieces[key] = mesh
	return mesh


static func ground(size: Vector2i) -> ArrayMesh:
	var tool := _surface()
	var half := Vector2(size) * 0.5
	for y in size.y:
		for x in size.x:
			var shade := posmod(x * 13 + y * 31 + x * y * 5, 23)
			var tint: Color = GROUND[floori(shade / 7.0)]
			var p := Vector3(x - half.x, 0, y - half.y)
			for delta in [Vector3.ZERO, Vector3.RIGHT, Vector3(1, 0, 1),
					Vector3.ZERO, Vector3(1, 0, 1), Vector3.BACK]:
				_vertex(tool, p + delta, Vector3.UP, tint)
	return _finish(tool)


## Cell (x, y) uses the frame that keeps a wrapping pattern seamless: the original frames step
## one pattern row per cell down-right (+x) and one column back per cell down-left (+y) (M34-TER-001).
static func terrain_frame(cell: Vector2i, pattern: int) -> int:
	return posmod(cell.x, pattern) * pattern + posmod(-cell.y, pattern)


## Texture coordinates of a cell corner (0 or 1 per axis) inside a frame's diamond, at pixel
## centres: corner (0, 0) is the diamond's top, (1, 0) right, (1, 1) bottom and (0, 1) left.
static func terrain_uv(frame: int, corner: Vector2i, tile: Vector2i, pattern: int) -> Vector2:
	var half := Vector2(tile) * 0.5
	var inner := half - Vector2(0.5, 0.5)
	var point := half + Vector2(corner.x - corner.y, corner.x + corner.y - 1) * inner
	@warning_ignore("integer_division")
	var origin := Vector2((frame % pattern) * tile.x, (frame / pattern) * tile.y)
	return (origin + point) / Vector2(tile * pattern)


## Two surfaces: open ground cells, then blocked cells, each textured by its own terrain sheet.
static func tiled_ground(size: Vector2i, obstacle: Rect2i, open: Dictionary, blocked: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var half := Vector2(size) * 0.5
	for surface in 2:
		var terrain := open if surface == 0 else blocked
		var tool := _surface()
		var cells := 0
		for y in size.y:
			for x in size.x:
				var cell := Vector2i(x, y)
				if obstacle.has_point(cell) != (surface == 1):
					continue
				cells += 1
				var frame := terrain_frame(cell, terrain.pattern)
				for corner: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i.ONE,
						Vector2i.ZERO, Vector2i.ONE, Vector2i(0, 1)]:
					tool.set_normal(Vector3.UP)
					tool.set_uv(terrain_uv(frame, corner, terrain.tile, terrain.pattern))
					tool.add_vertex(Vector3(x + corner.x - half.x, 0, y + corner.y - half.y))
		if cells == 0:
			continue
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_texture = terrain.texture
		# Sharpened sheets are 4x the original, so they need smooth, mipmapped sampling.
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS \
			if int(terrain.get("scale", 1)) > 1 else BaseMaterial3D.TEXTURE_FILTER_NEAREST
		tool.set_material(material)
		tool.commit(mesh)
	return mesh


static func rock(footprint: Rect2i, size: Vector2i) -> ArrayMesh:
	var tool := _surface()
	var half := Vector2(size) * 0.5
	for y in range(footprint.position.y, footprint.end.y):
		for x in range(footprint.position.x, footprint.end.x):
			var shade := posmod(x * 3 + y * 5, 7)
			var rise := 0.65 + shade * 0.078
			var center := Vector3(x + 0.5 - half.x, 0, y + 0.5 - half.y)
			_box(tool, Vector3(1, 0.24, 1), center + Vector3(0, 0.12, 0), Color("55564e"))
			var offset := Vector3((posmod(y * 3 + x, 5) - 2) * 0.022, 0.24 + rise * 0.5,
				(posmod(x * 3 + y, 5) - 2) * 0.022)
			_cylinder(tool, 0.23 + shade * 0.028, 0.45, rise, center + offset,
				Color("727364").lerp(Color("90917b"), posmod(x + y, 4) * 0.15),
				Basis(Vector3.UP, posmod(x * 5 + y, 4) * 0.25))
	return _finish(tool)


static func _badge(tool: SurfaceTool, side: int, at: Vector3, width: float, top: bool = false) -> void:
	var depth := 0.025 if not top else width * 0.37
	var height := 0.055 if not top else 0.025
	if side == 0:
		_box(tool, Vector3(width, height, depth), at, TEAM[side])
	else:
		for offset in [-0.28, 0.28]:
			_box(tool, Vector3(width * 0.26, height, depth * 1.24),
				at + Vector3(width * offset, 0, 0), TEAM[side])


static func _surface() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


static func _box(tool: SurfaceTool, dimensions: Vector3, at: Vector3, tint: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	_append(tool, mesh, at, tint, Basis.IDENTITY)


static func _cylinder(tool: SurfaceTool, top: float, bottom: float, height: float, at: Vector3,
		tint: Color, basis: Basis = Basis.IDENTITY) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 0
	_append(tool, mesh, at, tint, basis)


static func _append(tool: SurfaceTool, mesh: PrimitiveMesh, at: Vector3, tint: Color, basis: Basis) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for index in indices:
		_vertex(tool, at + basis * vertices[index], basis * normals[index], tint)


static func _vertex(tool: SurfaceTool, vertex: Vector3, normal: Vector3, tint: Color) -> void:
	tool.set_normal(normal)
	tool.set_color(tint)
	tool.add_vertex(vertex)


static func _finish(tool: SurfaceTool) -> ArrayMesh:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.88
	tool.set_material(_paint)
	tool.index()
	return tool.commit()
