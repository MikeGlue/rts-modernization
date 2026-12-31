extends Node3D

const ASSET_SOURCE := preload("res://art/asset_source.gd")
const FABRICATION := preload("res://art/fabrication.gd")


## Original terrain replaces the placeholder ground when imported; the rocks stay on top so the
## blocked rectangle still reads as impassable.
func configure(size: Vector2i, obstacle: Rect2i) -> void:
	var ground := ASSET_SOURCE.terrain("ground")
	if ground.is_empty():
		$Ground.mesh = FABRICATION.ground(size)
	else:
		var blocked := ASSET_SOURCE.terrain("blocked")
		$Ground.mesh = FABRICATION.tiled_ground(size, obstacle, ground, ground if blocked.is_empty() else blocked)
	$Obstacles.mesh = FABRICATION.rock(obstacle, size)
