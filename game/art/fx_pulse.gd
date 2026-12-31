extends MeshInstance3D


func play(tint: Color, radius: float, duration: float) -> void:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = tint
	material_override = paint
	scale = Vector3(0.18, 1.0, 0.18)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "scale", Vector3(radius, 1.0, radius), duration)
	tween.tween_property(paint, "albedo_color", Color(tint, 0.0), duration)
	tween.chain().tween_callback(queue_free)
