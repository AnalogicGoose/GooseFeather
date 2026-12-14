class_name GoosePaletteTint
extends RefCounted

const MAX_ACTIVE_INDICES := 32
const SHADER_PATH_2D := "res://addons/goose_feather/shaders/palette_indexed_tint.gdshader"
const SHADER_PATH_3D := "res://addons/goose_feather/shaders/palette_indexed_tint_3d.gdshader"
const PALETTE_EXTRACTOR = preload("res://addons/goose_feather/core/palette_extractor.gd")
const PALETTE_GENERATOR = preload("res://addons/goose_feather/core/palette_generator.gd")

# Cache generated runtime palette textures keyed by texture path or instance id
static var _runtime_palette_cache: Dictionary = {}


## Applies a runtime tint to the specified palette color indices on a 2D or 3D node.
## If palette_texture is omitted (null), it resolves or generates one from the target's texture.
static func set_tint(
	target: Node,
	indexes_to_change: Array,
	tint: Color,
	strength: float = 0.85,
	tolerance: float = 0.01,
	palette_texture: Texture2D = null
) -> void:
	if not is_instance_valid(target):
		return

	var source_texture := resolve_texture(target)
	var resolved_palette := palette_texture
	if resolved_palette == null and source_texture != null:
		resolved_palette = _resolve_palette_from_texture(source_texture)

	if resolved_palette == null:
		push_warning("Goose Feather: Could not resolve or generate palette_texture for target.")
		return

	var is_3d := target is GeometryInstance3D
	var material := _ensure_tint_material(target, is_3d)
	if material == null:
		return

	var image := resolved_palette.get_image()
	var palette_size := image.get_width() if image != null and not image.is_empty() else 1

	var valid_indices: PackedInt32Array = []
	for raw_index in indexes_to_change:
		var idx := int(raw_index)
		if idx >= 0 and idx < palette_size and valid_indices.size() < MAX_ACTIVE_INDICES:
			valid_indices.append(idx)

	var padded_indices: Array[int] = []
	padded_indices.resize(MAX_ACTIVE_INDICES)
	for i in range(MAX_ACTIVE_INDICES):
		padded_indices[i] = valid_indices[i] if i < valid_indices.size() else -1

	if is_3d and source_texture != null:
		var shader_source := (
			(source_texture as AtlasTexture).atlas
			if source_texture is AtlasTexture and target is AnimatedSprite3D
			else source_texture
		)
		material.set_shader_parameter("source_tex", shader_source)

	material.set_shader_parameter("palette_tex", resolved_palette)
	material.set_shader_parameter("palette_size", palette_size)
	material.set_shader_parameter("color_tolerance", tolerance)
	material.set_shader_parameter("active_count", valid_indices.size())
	material.set_shader_parameter("active_indices", padded_indices)
	material.set_shader_parameter("tint_color", tint)
	material.set_shader_parameter("tint_strength", clampf(strength, 0.0, 1.0))
	material.set_shader_parameter("highlight_mode", false)


## Resolves the primary Texture2D from a built-in 2D/3D node or a custom user node.
static func resolve_texture(target: Node) -> Texture2D:
	if not is_instance_valid(target):
		return null

	if target is Sprite2D:
		return (target as Sprite2D).texture
	if target is Sprite3D:
		return (target as Sprite3D).texture
	if target is AnimatedSprite2D:
		var anim := target as AnimatedSprite2D
		if anim.sprite_frames != null and anim.sprite_frames.has_animation(anim.animation):
			return anim.sprite_frames.get_frame_texture(anim.animation, anim.frame)
	if target is AnimatedSprite3D:
		var anim3d := target as AnimatedSprite3D
		if anim3d.sprite_frames != null and anim3d.sprite_frames.has_animation(anim3d.animation):
			return anim3d.sprite_frames.get_frame_texture(anim3d.animation, anim3d.frame)
	if target is TextureRect:
		return (target as TextureRect).texture
	if target is TextureButton:
		var tb := target as TextureButton
		if tb.texture_normal != null:
			return tb.texture_normal
		if tb.texture_hover != null:
			return tb.texture_hover
		return tb.texture_pressed
	if target is TouchScreenButton:
		return (target as TouchScreenButton).texture_normal
	if target is NinePatchRect:
		return (target as NinePatchRect).texture
	if target is Polygon2D:
		return (target as Polygon2D).texture
	if target is Line2D:
		return (target as Line2D).texture
	if target is PointLight2D:
		return (target as PointLight2D).texture

	if target is GeometryInstance3D:
		var geom := target as GeometryInstance3D
		var mat_override := geom.material_override as ShaderMaterial
		if mat_override != null and mat_override.shader != null and mat_override.shader.resource_path == SHADER_PATH_3D:
			var shader_tex := mat_override.get_shader_parameter("source_tex") as Texture2D
			if shader_tex != null:
				return shader_tex
		var std_override := geom.material_override as BaseMaterial3D
		if std_override != null and std_override.albedo_texture != null:
			return std_override.albedo_texture
		if target is MeshInstance3D:
			var mesh_inst := target as MeshInstance3D
			var active_mat := mesh_inst.get_active_material(0) as BaseMaterial3D
			if active_mat != null and active_mat.albedo_texture != null:
				return active_mat.albedo_texture

	for prop_name in ["texture", "texture_normal", "albedo_texture"]:
		if prop_name in target:
			var custom_tex := target.get(prop_name) as Texture2D
			if custom_tex != null:
				return custom_tex

	return null


## Returns true if the node is tintable (2D CanvasItem or 3D GeometryInstance3D).
static func is_tintable_node(target: Node) -> bool:
	return target is CanvasItem or target is GeometryInstance3D


## Returns the existing Goose Feather ShaderMaterial on a 2D or 3D node, or null.
static func get_tint_material(target: Node) -> ShaderMaterial:
	if target is CanvasItem:
		var mat := (target as CanvasItem).material as ShaderMaterial
		if mat != null and mat.shader != null and mat.shader.resource_path == SHADER_PATH_2D:
			return mat
	elif target is GeometryInstance3D:
		var mat3d := (target as GeometryInstance3D).material_override as ShaderMaterial
		if mat3d != null and mat3d.shader != null and mat3d.shader.resource_path == SHADER_PATH_3D:
			return mat3d
	return null


## Returns true if the node currently has a Goose Feather tint ShaderMaterial assigned.
static func has_tint_shader(target: Node) -> bool:
	return get_tint_material(target) != null


## Removes the Goose Feather tint ShaderMaterial from a 2D or 3D node.
static func clear_tint(target: Node) -> void:
	if target is CanvasItem:
		(target as CanvasItem).material = null
	elif target is GeometryInstance3D:
		(target as GeometryInstance3D).material_override = null


static func _ensure_tint_material(target: Node, is_3d: bool) -> ShaderMaterial:
	var shader_path := SHADER_PATH_3D if is_3d else SHADER_PATH_2D
	var existing: ShaderMaterial = (
		(target as GeometryInstance3D).material_override as ShaderMaterial
		if is_3d
		else (target as CanvasItem).material as ShaderMaterial
	)

	if existing == null or existing.shader == null or existing.shader.resource_path != shader_path:
		if not ResourceLoader.exists(shader_path):
			push_warning("Goose Feather: Tint shader not found at %s" % shader_path)
			return null
		var mat := ShaderMaterial.new()
		mat.shader = load(shader_path) as Shader
		mat.resource_local_to_scene = true
		if is_3d:
			(target as GeometryInstance3D).material_override = mat
		else:
			(target as CanvasItem).material = mat
		return mat

	if not existing.resource_local_to_scene:
		existing = existing.duplicate() as ShaderMaterial
		existing.resource_local_to_scene = true
		if is_3d:
			(target as GeometryInstance3D).material_override = existing
		else:
			(target as CanvasItem).material = existing

	return existing


static func _resolve_palette_from_texture(source_texture: Texture2D) -> Texture2D:
	if source_texture == null:
		return null

	var cache_key: Variant = (
		source_texture.resource_path
		if not source_texture.resource_path.is_empty()
		else source_texture.get_instance_id()
	)
	if _runtime_palette_cache.has(cache_key):
		return _runtime_palette_cache[cache_key] as Texture2D

	var colors: Array[Color] = PALETTE_EXTRACTOR.extract_colors(source_texture)
	if colors.is_empty():
		return null

	var generated: ImageTexture = PALETTE_GENERATOR.generate_texture(colors)
	if generated != null:
		_runtime_palette_cache[cache_key] = generated

	return generated
