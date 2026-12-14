@tool
class_name GoosePaletteGenerator
extends RefCounted
## Generates and manages N x 1 palette PNG assets organized per texture folder.

const PALETTES_ROOT := "res://assets/palettes"
const BASE_PALETTE_FILENAME := "palette_base.png"


## Unwraps an AtlasTexture to its underlying atlas Texture2D when applicable.
static func unwrap_source_texture(texture: Texture2D) -> Texture2D:
	if texture is AtlasTexture:
		var atlas := texture as AtlasTexture
		if atlas.atlas != null:
			return unwrap_source_texture(atlas.atlas)
	return texture


## Computes the canonical palette folder for [param texture]:
## res://assets/palettes/<subpath>/<texture_basename>/
static func get_palette_folder(texture: Texture2D) -> String:
	var base_tex := unwrap_source_texture(texture)
	if base_tex == null or base_tex.resource_path.is_empty():
		return "%s/custom" % PALETTES_ROOT

	var rel := base_tex.resource_path
	for prefix in ["res://assets/sprites/", "res://assets/", "res://"]:
		if rel.begins_with(prefix):
			rel = rel.substr(prefix.length())
			break

	var dir_part := rel.get_base_dir()
	var base_name := rel.get_file().get_basename()
	if base_name.is_empty():
		base_name = "sprite"

	if dir_part.is_empty() or dir_part == ".":
		return "%s/%s" % [PALETTES_ROOT, base_name]
	return "%s/%s/%s" % [PALETTES_ROOT, dir_part, base_name]


## Returns the path to palette_base.png inside [param texture]'s palette folder.
static func get_base_palette_path(texture: Texture2D) -> String:
	return "%s/%s" % [get_palette_folder(texture), BASE_PALETTE_FILENAME]


## Lists all mod palette PNG paths inside [param texture]'s palette folder (excluding palette_base.png).
static func list_mod_palettes(texture: Texture2D) -> Array[String]:
	var result: Array[String] = []
	var folder := get_palette_folder(texture)
	var abs_folder := ProjectSettings.globalize_path(folder)
	if not DirAccess.dir_exists_absolute(abs_folder):
		return result

	var dir := DirAccess.open(abs_folder)
	if dir == null:
		return result

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while not file_name.is_empty():
		if not dir.current_is_dir() and file_name.to_lower().ends_with(".png"):
			if file_name != BASE_PALETTE_FILENAME:
				result.append("%s/%s" % [folder, file_name])
		file_name = dir.get_next()
	dir.list_dir_end()
	result.sort()
	return result


## Returns true if [param palette_path] resides in [param texture]'s own palette folder.
static func is_palette_valid_for_texture(palette_path: String, texture: Texture2D) -> bool:
	if palette_path.is_empty() or texture == null:
		return false
	return palette_path.get_base_dir() == get_palette_folder(texture)


## Generates an N x 1 ImageTexture from an ordered color array.
static func generate_texture(colors: Array[Color]) -> ImageTexture:
	if colors.is_empty():
		push_error("Goose Feather: Cannot generate an empty palette.")
		return null

	var image := Image.create(colors.size(), 1, false, Image.FORMAT_RGBA8)
	for index in range(colors.size()):
		image.set_pixel(index, 0, colors[index])

	return ImageTexture.create_from_image(image)


## Saves a palette as an N x 1 PNG image.
static func save_palette(colors: Array[Color], output_path: String) -> Error:
	if colors.is_empty():
		push_error("Goose Feather: Cannot save an empty palette.")
		return ERR_INVALID_PARAMETER

	if not output_path.to_lower().ends_with(".png"):
		push_error("Goose Feather: Output path must end in .png.")
		return ERR_INVALID_PARAMETER

	var image := Image.create(colors.size(), 1, false, Image.FORMAT_RGBA8)
	for index in range(colors.size()):
		image.set_pixel(index, 0, colors[index])

	var absolute_directory := ProjectSettings.globalize_path(output_path.get_base_dir())
	var directory_error := DirAccess.make_dir_recursive_absolute(absolute_directory)
	if directory_error != OK:
		push_error("Goose Feather: Could not create output directory: %s" % absolute_directory)
		return directory_error

	var save_error := image.save_png(output_path)
	if save_error != OK:
		push_error("Goose Feather: Failed to save palette: %s" % output_path)

	return save_error


## Merges multiple N x 1 mod palette textures in order (later opaque pixels override earlier ones).
static func merge_mod_palettes(palettes: Array[Texture2D]) -> ImageTexture:
	if palettes.is_empty():
		return null

	var merged_colors: Array[Color] = []
	for pal in palettes:
		if pal == null:
			continue
		var img := pal.get_image()
		if img == null or img.is_empty():
			continue
		if img.is_compressed():
			img.decompress()
		if merged_colors.is_empty():
			merged_colors.resize(img.get_width())
			for i in range(merged_colors.size()):
				merged_colors[i] = Color(0, 0, 0, 0)
		var limit := mini(merged_colors.size(), img.get_width())
		for i in range(limit):
			var c := img.get_pixel(i, 0)
			if c.a > 0.01:
				merged_colors[i] = c

	if merged_colors.is_empty():
		return null
	return generate_texture(merged_colors)
