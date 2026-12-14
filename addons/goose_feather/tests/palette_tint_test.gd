@tool
extends Node2D
## Comprehensive 2D & 3D test suite comparing Original vs. Tinted nodes
## across built-in Godot textured nodes, AnimatedSprites, and custom user nodes.

## Fallback texture when a row does not define a specific showcase sprite.
@export var sprite_texture: Texture2D = preload("res://assets/sprites/weapons/wpn_staff_blue.png"):
	set(value):
		sprite_texture = value
		_apply_preview()

## Optional explicit palette texture override for the fallback sprite.
@export var palette_texture: Texture2D:
	set(value):
		palette_texture = value
		_apply_preview()

## Palette indices to tint on the default sprite rows.
@export var indexes_to_tint: Array[int] = [1, 2]:
	set(value):
		indexes_to_tint = value
		_apply_preview()

## Tint color applied to static 2D/3D rows.
@export var tint_color: Color = Color(1.0, 0.25, 0.25, 1.0):
	set(value):
		tint_color = value
		_apply_preview()

## Blend strength for all tinted preview nodes.
@export_range(0.0, 1.0, 0.01) var tint_strength: float = 0.85:
	set(value):
		tint_strength = value
		_apply_preview()

## Sprite sheet used by AnimatedSprite2D and AnimatedSprite3D.
@export var animated_sheet: Texture2D = preload("res://assets/sprites/props/campfire_16x16.png"):
	set(value):
		animated_sheet = value
		_apply_preview()

## Number of horizontal frames in animated_sheet.
@export var animated_frame_count: int = 4:
	set(value):
		animated_frame_count = maxi(1, value)
		_apply_preview()

## Playback FPS for animated campfire rows.
@export var animated_fps: float = 8.0:
	set(value):
		animated_fps = maxf(0.1, value)
		_apply_preview()

## Flame color indices in campfire_16x16.png (0: red, 1: orange, 2: yellow).
@export var animated_indexes_to_tint: Array[int] = [0, 1, 2]:
	set(value):
		animated_indexes_to_tint = value
		_apply_preview()

## Magic flame tint color applied to AnimatedSprite2D and AnimatedSprite3D.
@export var animated_tint_color: Color = Color(0.15, 0.75, 1.0, 1.0):
	set(value):
		animated_tint_color = value
		_apply_preview()


const ROW_SHOWCASE := {
	"Row_Sprite2D": {
		"tex": preload("res://assets/sprites/weapons/wpn_staff_blue.png"),
		"indices": [1, 2],
		"color": Color(1.0, 0.25, 0.25, 1.0),
	},
	"Row_TextureRect": {
		"tex": preload("res://assets/sprites/items/item_potion_red.png"),
		"indices": [1, 2, 3],
		"color": Color(0.20, 0.90, 0.40, 1.0),
	},
	"Row_TextureButton": {
		"tex": preload("res://assets/sprites/armor_shields/gear_shild_iron.png"),
		"indices": [1, 2],
		"color": Color(0.95, 0.78, 0.22, 1.0),
	},
	"Row_NinePatchRect": {
		"tex": preload("res://assets/sprites/weapons/wpn_sword_copper.png"),
		"indices": [1, 2],
		"color": Color(0.55, 0.35, 0.95, 1.0),
	},
	"Row_Polygon2D": {
		"tex": preload("res://assets/sprites/items/item_vial_blue.png"),
		"indices": [1, 2],
		"color": Color(0.95, 0.35, 0.80, 1.0),
	},
	"Row_Line2D": {
		"tex": preload("res://assets/sprites/weapons/wpn_dagger.png"),
		"indices": [1, 2],
		"color": Color(0.20, 0.85, 0.90, 1.0),
	},
	"Row_Custom2D": {
		"tex": preload("res://assets/sprites/enemies/enemy_ghost.png"),
		"indices": [0, 1, 2],
		"color": Color(0.75, 0.30, 1.0, 1.0),
	},
	"Row_Sprite3D": {
		"tex": preload("res://assets/sprites/weapons/wpn_axe_double_bit.png"),
		"indices": [1, 2],
		"color": Color(1.0, 0.45, 0.15, 1.0),
	},
	"Row_MeshInstance3D": {
		"tex": preload("res://assets/sprites/enemies/enemy_lich.png"),
		"indices": [1, 2, 3],
		"color": Color(0.25, 0.95, 0.65, 1.0),
	},
	"Row_Custom3D": {
		"tex": preload("res://assets/sprites/items/item_potion_blue.png"),
		"indices": [1, 2],
		"color": Color(1.0, 0.25, 0.55, 1.0),
	},
}


func _ready() -> void:
	_apply_preview()


func _apply_preview() -> void:
	if not is_node_ready() or sprite_texture == null:
		return

	var frames := _build_sprite_frames()
	var anim_palette: Texture2D = null
	if animated_sheet != null:
		var anim_colors := GoosePaletteExtractor.extract_colors(animated_sheet)
		if not anim_colors.is_empty():
			anim_palette = GoosePaletteGenerator.generate_texture(anim_colors)

	for root_container: Node in [$Test2D, $Test3D]:
		if root_container == null:
			continue
		for row: Node in root_container.get_children():
			var orig: Node = row.get_node_or_null("Original")
			var tinted: Node = row.get_node_or_null("Tinted")
			if orig == null and tinted == null:
				continue

			var cfg: Dictionary = ROW_SHOWCASE.get(row.name, {})
			var row_tex: Texture2D = cfg.get("tex", sprite_texture)
			var row_indices: Array = cfg.get("indices", indexes_to_tint)
			var row_color: Color = cfg.get("color", tint_color)

			var quad_mesh := QuadMesh.new()
			quad_mesh.size = Vector2(1.0, 1.0)
			var std_mat := StandardMaterial3D.new()
			std_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			std_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			std_mat.alpha_scissor_threshold = 0.01
			std_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			std_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			std_mat.albedo_texture = row_tex

			var tex_size := row_tex.get_size()
			var uv_rect := PackedVector2Array([
				Vector2(0, 0),
				Vector2(tex_size.x, 0),
				Vector2(tex_size.x, tex_size.y),
				Vector2(0, tex_size.y)
			])

			if orig != null:
				_assign_texture(orig, row_tex, frames, quad_mesh, std_mat, uv_rect)

			if tinted != null:
				_assign_texture(tinted, row_tex, frames, quad_mesh, std_mat, uv_rect)
				if tinted is AnimatedSprite2D or tinted is AnimatedSprite3D:
					GoosePaletteTint.set_tint(
						tinted,
						animated_indexes_to_tint,
						animated_tint_color,
						tint_strength,
						0.045,
						anim_palette
					)
				else:
					GoosePaletteTint.set_tint(
						tinted,
						row_indices,
						row_color,
						tint_strength,
						0.045,
						palette_texture if row_tex == sprite_texture else null
					)


func _build_sprite_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.set_animation_speed(&"default", animated_fps)
	frames.set_animation_loop(&"default", true)

	if animated_sheet == null:
		if sprite_texture != null:
			frames.add_frame(&"default", sprite_texture)
		return frames

	var sheet_size := animated_sheet.get_size()
	var frame_w := sheet_size.x / float(maxi(1, animated_frame_count))
	var frame_h := sheet_size.y
	for i in range(maxi(1, animated_frame_count)):
		var atlas := AtlasTexture.new()
		atlas.atlas = animated_sheet
		atlas.region = Rect2(i * frame_w, 0.0, frame_w, frame_h)
		frames.add_frame(&"default", atlas)
	return frames


func _assign_texture(
	node: Node,
	tex: Texture2D,
	frames: SpriteFrames,
	quad_mesh: QuadMesh,
	std_mat: StandardMaterial3D,
	uv_rect: PackedVector2Array
) -> void:
	if node is Sprite2D:
		(node as Sprite2D).texture = tex
	elif node is Sprite3D:
		(node as Sprite3D).texture = tex
	elif node is AnimatedSprite2D:
		var anim2d := node as AnimatedSprite2D
		anim2d.sprite_frames = frames
		anim2d.animation = &"default"
		anim2d.play(&"default")
	elif node is AnimatedSprite3D:
		var anim3d := node as AnimatedSprite3D
		anim3d.sprite_frames = frames
		anim3d.animation = &"default"
		anim3d.play(&"default")
	elif node is TextureRect:
		(node as TextureRect).texture = tex
	elif node is TextureButton:
		(node as TextureButton).texture_normal = tex
	elif node is NinePatchRect:
		(node as NinePatchRect).texture = tex
	elif node is Polygon2D:
		var poly := node as Polygon2D
		poly.texture = tex
		poly.uv = uv_rect
	elif node is Line2D:
		(node as Line2D).texture = tex
	elif node is CustomTexturedNode2D:
		(node as CustomTexturedNode2D).texture = tex
	elif node is CustomTexturedNode3D:
		(node as CustomTexturedNode3D).texture = tex
	elif node is MeshInstance3D:
		var mesh_inst := node as MeshInstance3D
		mesh_inst.mesh = quad_mesh
		mesh_inst.set_surface_override_material(0, std_mat)
