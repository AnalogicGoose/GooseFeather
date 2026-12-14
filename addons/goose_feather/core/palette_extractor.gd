@tool
class_name GoosePaletteExtractor
extends RefCounted
## Extracts unique fully opaque colors from a Texture2D or SpriteFrames.
## Reads the uncompressed source PNG from disk when available to avoid VRAM compression artifacts.


## Returns unique fully opaque colors from [param texture] in discovery order.
static func extract_colors(texture: Texture2D) -> Array[Color]:
	var colors: Array[Color] = []
	var seen: Dictionary = {}

	if texture == null:
		push_error("Goose Feather: No texture provided.")
		return colors

	var image := _get_uncompressed_image(texture)
	if image == null or image.is_empty():
		push_error("Goose Feather: Could not retrieve texture image.")
		return colors

	var width := image.get_width()
	var height := image.get_height()

	for y in range(height):
		for x in range(width):
			var color := image.get_pixel(x, y)
			if not is_equal_approx(color.a, 1.0):
				continue

			var key := color.to_rgba32()
			if seen.has(key):
				continue

			seen[key] = true
			colors.append(color)

	return colors


## Extracts unique fully opaque colors across all frames of [param frames].
## If [param animation] is empty, all animations in [param frames] are scanned.
static func extract_colors_from_sprite_frames(
	frames: SpriteFrames,
	animation: StringName = &""
) -> Array[Color]:
	var colors: Array[Color] = []
	var seen: Dictionary = {}

	if frames == null:
		return colors

	var anim_names: PackedStringArray = (
		PackedStringArray([animation])
		if not animation.is_empty() and frames.has_animation(animation)
		else frames.get_animation_names()
	)

	for anim_name in anim_names:
		var frame_count := frames.get_frame_count(anim_name)
		for f in range(frame_count):
			var frame_tex := frames.get_frame_texture(anim_name, f)
			if frame_tex == null:
				continue
			for color in extract_colors(frame_tex):
				var key := color.to_rgba32()
				if not seen.has(key):
					seen[key] = true
					colors.append(color)

	return colors


## Loads the raw uncompressed source image when possible, falling back to texture.get_image().
static func _get_uncompressed_image(texture: Texture2D) -> Image:
	if texture is AtlasTexture:
		var atlas := texture as AtlasTexture
		if atlas.atlas != null:
			var full_img := _get_uncompressed_image(atlas.atlas)
			if full_img != null and not full_img.is_empty():
				var reg := Rect2i(atlas.region)
				if reg.has_area():
					return full_img.get_region(reg)
				return full_img

	var res_path := texture.resource_path
	if not res_path.is_empty() and not res_path.begins_with("res://.godot"):
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var disk_img := Image.new()
			if disk_img.load(abs_path) == OK and not disk_img.is_empty():
				return disk_img

	var img := texture.get_image()
	if img != null and not img.is_empty() and img.is_compressed():
		img.decompress()
	return img
