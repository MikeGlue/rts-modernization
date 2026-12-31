extends RefCounted

const MIN_ZOOM := 0.75

class Target:
	var id: int
	var friendly: bool
	var mobile: bool
	var bounds: AABB


static func edge_direction(mouse: Vector2, viewport: Rect2) -> Vector2:
	if not viewport.has_point(mouse):
		return Vector2.ZERO
	var margin := viewport.size.min(Vector2(36.0, 36.0)) * 0.5
	var low := viewport.position + margin
	var high := viewport.end - margin
	return Vector2(
		float(mouse.x >= high.x) - float(mouse.x < low.x),
		float(mouse.y >= high.y) - float(mouse.y < low.y)
	)


static func pan_focus(focus: Vector2, input: Vector2, distance: float, limit: Rect2) -> Vector2:
	var shifted := focus + input.limit_length().rotated(-PI / 4.0) * distance
	return shifted.clamp(limit.position, limit.end)


static func zoom_step(zoom: float, steps: float) -> float:
	return clampf(zoom * pow(1.15, steps), MIN_ZOOM, 2.0)


static func pick(origin: Vector3, direction: Vector3, targets: Array[Target], obstacle: AABB) -> int:
	var target := hit_target(origin, direction, targets, obstacle)
	return target.id if target != null and target.friendly else 0


static func hit_target(origin: Vector3, direction: Vector3, targets: Array[Target], obstacle: AABB) -> Target:
	var wall: Variant = obstacle.intersects_ray(origin, direction)
	var closest := origin.distance_squared_to(wall) if wall is Vector3 else INF
	var selected: Target
	for target in targets:
		var hit: Variant = target.bounds.intersects_ray(origin, direction)
		if hit is Vector3 and origin.distance_squared_to(hit) < closest:
			closest = origin.distance_squared_to(hit)
			selected = target
	return selected


static func box_select(
		area: Rect2, projected: Dictionary[int, Vector2], targets: Array[Target]
) -> PackedInt32Array:
	var selected := PackedInt32Array()
	for target in targets:
		if target.friendly and target.mobile and projected.has(target.id):
			if area.has_point(projected[target.id]):
				selected.append(target.id)
	return selected
