@tool
class_name GoosePaletteGenerator
extends RefCounted


## Generates an N x 1 ImageTexture from an ordered color array.
static func generate_texture(colors: Array[Color]) -> ImageTexture:
	if colors.is_empty():
		push_error("Goose Feather: Cannot generate an empty palette.")
		return null
	
	var image := Image.create(
		colors.size(),
		1,
		false,
		Image.FORMAT_RGBA8
	)
	
	for index in range(colors.size()):
		image.set_pixel(index, 0, colors[index])
	
	return ImageTexture.create_from_image(image)


## Saves a palette as an N x 1 PNG image.
static func save_palette(
	colors: Array[Color],
	output_path: String
) -> Error:
	if colors.is_empty():
		push_error("Goose Feather: Cannot save an empty palette.")
		return ERR_INVALID_PARAMETER
	
	if not output_path.to_lower().ends_with(".png"):
		push_error("Goose Feather: Output path must end in .png.")
		return ERR_INVALID_PARAMETER
	
	var image := Image.create(
		colors.size(),
		1,
		false,
		Image.FORMAT_RGBA8
	)
	
	for index in range(colors.size()):
		image.set_pixel(index, 0, colors[index])
	
	var absolute_directory := ProjectSettings.globalize_path(
		output_path.get_base_dir()
	)
	
	var directory_error := DirAccess.make_dir_recursive_absolute(
		absolute_directory
	)
	
	if directory_error != OK:
		push_error(
			"Goose Feather: Could not create output directory: %s"
			% absolute_directory
		)
		return directory_error
	
	var save_error := image.save_png(output_path)
	
	if save_error != OK:
		push_error(
			"Goose Feather: Failed to save palette: %s"
			% output_path
		)
	
	return save_error
