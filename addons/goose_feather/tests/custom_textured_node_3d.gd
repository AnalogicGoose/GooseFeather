@tool
class_name CustomTexturedNode3D
extends MeshInstance3D

@export var texture: Texture2D:
	set(value):
		texture = value
		_rebuild_mesh()


func _ready() -> void:
	_rebuild_mesh()


func _rebuild_mesh() -> void:
	if mesh == null:
		var quad := QuadMesh.new()
		quad.size = Vector2(1.0, 1.0)
		mesh = quad

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.01
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = texture
	set_surface_override_material(0, mat)
