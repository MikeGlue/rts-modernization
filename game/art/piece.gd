extends Node3D

const FABRICATION := preload("res://art/fabrication.gd")
const ASSET_SOURCE := preload("res://art/asset_source.gd")

enum Kind { WORKER, HQ }
enum Pose { IDLE, MOVE, GATHER, CARRY, ACTIVE, ATTACK, DYING, BUILD }

## One original terrain tile is 97 px wide and spans one cell diagonal (sqrt 2 world units).
const PIXEL_SIZE := 1.41421356 / 97.0
## Frame rate for content without its own frame duration.
const FRAMES_PER_SECOND := 10.0
## Sprite animation runs faster at higher game speeds, like the simulation clock.
static var time_scale := 1.0
## Lifts sprites toward the camera so the ground does not clip their feet and shadow.
const CAMERA_LIFT := 0.75
const DEFAULT_VIEW := Vector3(-0.61548, 0.785398, 0.0)
const POSE_NAMES := {Pose.IDLE: "idle", Pose.MOVE: "move", Pose.GATHER: "gather",
	Pose.CARRY: "carry", Pose.ACTIVE: "active", Pose.ATTACK: "attack", Pose.DYING: "dying",
	Pose.BUILD: "build"}
const POSE_FALLBACK := {Pose.CARRY: Pose.MOVE, Pose.ACTIVE: Pose.IDLE, Pose.ATTACK: Pose.IDLE,
	Pose.BUILD: Pose.IDLE}

@export var kind: Kind
## The imported sprite to show; empty uses the kind's sprite ("worker" or "hq").
@export var sprite_name := ""
var side := 0
var pose := Pose.IDLE
## Construction progress 0..1 for "progress" playback (construction stages).
var progress := 0.0
## Which look a "variant" sprite shows, such as one of a resource pile's appearances.
var variant := 0

@onready var _body: MeshInstance3D = get_node_or_null("Body")
@onready var _detail: MeshInstance3D = get_node_or_null("Detail")
@onready var _rest := _detail.position if _detail else Vector3.ZERO

var _phase := 0.0
var _empty_body: ArrayMesh
var _loaded_body: ArrayMesh
var _sprite: Sprite3D
var _sprite_poses := {}
var _heading := Vector2(0, 1)
var _clock := 0.0
var _shown_name := ""
## A one-shot pose (attack or dying) shown over `pose` until `_override_end` on the clock.
var _override := -1
var _override_end := 0.0


func _ready() -> void:
	if sprite_name.is_empty():
		sprite_name = "worker" if kind == Kind.WORKER else "hq"
	_sprite_poses = ASSET_SOURCE.sprite(sprite_name)
	if not _sprite_poses.is_empty():
		_build_sprite()
		return
	if _body == null or _detail == null:
		return
	_empty_body = FABRICATION.piece(kind, side, false)
	_body.mesh = _empty_body
	_detail.mesh = FABRICATION.piece(kind, side, true)
	if kind == Kind.WORKER:
		_loaded_body = FABRICATION.piece(kind, side, false, true)


func uses_original_art() -> bool:
	return _sprite != null


## Turns the piece; ignored while an attack or death plays, so the strike keeps facing its target.
func facing(direction: Vector2) -> void:
	if direction.is_zero_approx() or _override >= 0:
		return
	if _sprite:
		_heading = direction
	else:
		rotation.y = atan2(direction.x, direction.y)


## Plays the attack animation once, then returns to `pose`.
func strike() -> void:
	if _sprite == null or _override == Pose.DYING or not _sprite_poses.has("attack"):
		return
	_override = Pose.ATTACK
	_clock = 0.0
	_override_end = _length(_side_entry(_sprite_poses.attack))


## Plays the dying animation once and holds its last frame. Returns its length in seconds of
## game time, or 0.0 when there is no dying animation.
func die() -> float:
	if _sprite == null or not _sprite_poses.has("dying"):
		return 0.0
	_override = Pose.DYING
	_clock = 0.0
	_override_end = INF
	return _length(_side_entry(_sprite_poses.dying))


func _build_sprite() -> void:
	if _body:
		_body.visible = false
	if _detail:
		_detail.visible = false
	_sprite = Sprite3D.new()
	_sprite.name = "Sprite"
	_sprite.pixel_size = PIXEL_SIZE
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.shaded = false
	_sprite.double_sided = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# Blended sprites are sorted by depth, by default measured from their bounding box. A tall
	# sprite's box reaches up toward the camera, so it hid units in front of its base; sorting
	# by the origin (the feet) keeps the painter's order.
	_sprite.sorting_use_aabb_center = false
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var view := camera.global_basis if camera else Basis.from_euler(DEFAULT_VIEW)
	_sprite.position = view.z * CAMERA_LIFT
	add_child(_sprite)
	_update_sprite()


func _pose_name() -> String:
	var wanted: int = _override if _override >= 0 else pose
	while not _sprite_poses.has(POSE_NAMES[wanted]) and POSE_FALLBACK.has(wanted):
		wanted = POSE_FALLBACK[wanted]
	if _sprite_poses.has(POSE_NAMES[wanted]):
		return POSE_NAMES[wanted]
	return "idle" if _sprite_poses.has("idle") else _sprite_poses.keys()[0]


func _side_entry(pose_entry: Dictionary) -> Dictionary:
	var sides: Array = pose_entry.sides
	return sides[mini(side, sides.size() - 1)]


static func _frame_time(entry: Dictionary) -> float:
	var seconds: float = entry.get("frame_duration", 0.0)
	return seconds if seconds > 0.0 else 1.0 / FRAMES_PER_SECOND


static func _length(entry: Dictionary) -> float:
	return _frame_time(entry) * int(entry.frames_per_direction)


## The frame within a facing for the entry's playback at clock `clock`.
func frame_step(entry: Dictionary, clock: float) -> int:
	var count := int(entry.frames_per_direction)
	match entry.get("playback", "loop"):
		"progress":
			return clampi(int(progress * count), 0, count - 1)
		"variant":
			return posmod(variant, count)
		"once":
			return mini(int(clock / _frame_time(entry)), count - 1)
	return int(clock / _frame_time(entry)) % count


## Picks a stored facing and mirror flag. Hypothesis (Gate 32): the five stored facings run
## south, south-west, west, north-west, north on screen, and east-side facings are mirrored.
func sprite_facing(view: Basis) -> Array:
	var world := Vector3(_heading.x, 0.0, _heading.y)
	var screen_up := Vector3(-view.z.x, 0.0, -view.z.z).normalized()
	var x := world.dot(view.x)
	var y := world.dot(screen_up) * absf(view.z.y)
	var angle := atan2(x, -y)
	var row := clampi(roundi(absf(angle) / (PI / 4.0)), 0, 4)
	return [row, row != 0 and row != 4 and x > 0.0]


func _update_sprite() -> void:
	if _override == Pose.ATTACK and _clock >= _override_end:
		_override = -1
	var shown := _pose_name()
	if shown != _shown_name:
		if _override < 0:
			_clock = 0.0
		_shown_name = shown
	var entry := _side_entry(_sprite_poses[shown])
	var texture: Texture2D = entry.texture
	if _sprite.texture != texture:
		var total := int(entry.directions) * int(entry.frames_per_direction)
		var columns := int(entry.get("columns", entry.frames_per_direction))
		_sprite.texture = texture
		_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS \
			if int(entry.get("scale", 1)) > 1 else BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_sprite.frame = 0
		_sprite.hframes = columns
		_sprite.vframes = ceili(float(total) / columns)
	var row := 0
	var flip := false
	if int(entry.directions) > 1:
		var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
		var choice := sprite_facing(camera.global_basis if camera else Basis.from_euler(DEFAULT_VIEW))
		row = mini(choice[0], int(entry.directions) - 1)
		flip = choice[1]
	_sprite.frame = row * int(entry.frames_per_direction) + frame_step(entry, _clock)
	_sprite.flip_h = flip
	var cell: Vector2i = entry.cell
	var anchor: Vector2i = entry.anchor
	var anchor_x := float(cell.x - anchor.x) if flip else float(anchor.x)
	_sprite.offset = Vector2(cell.x * 0.5 - anchor_x, anchor.y - cell.y * 0.5)


func _process(delta: float) -> void:
	if _sprite:
		_clock += delta * time_scale
		_update_sprite()
		return
	if _body == null or _detail == null:
		return
	var moving := pose == Pose.MOVE
	_phase = fposmod(_phase + delta * (9.0 if moving else 4.0), TAU)
	if kind == Kind.WORKER:
		var work := pose == Pose.GATHER
		var body := _loaded_body if pose == Pose.CARRY else _empty_body
		if _body.mesh != body:
			_body.mesh = body
		_detail.rotation.x = sin(_phase) * (0.32 if work else 0.055)
		_detail.position = _rest + Vector3.UP * (sin(_phase) * 0.012)
		_body.position.y = absf(sin(_phase)) * 0.025 if moving else 0.0
	else:
		var active := pose == Pose.ACTIVE
		_detail.rotation.y = fposmod(_detail.rotation.y + delta * (2.5 if active else 0.55), TAU)
		_detail.position = _rest + Vector3.UP * (sin(_phase) * 0.025 if active else 0.0)
