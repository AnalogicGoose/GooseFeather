@tool
class_name GoosePaletteExtractor
extends RefCounted

## Extracts unique fully opaque colors from a Texture2D.
##
## Colors are returned in their original discovery order.

## Returns unique fully opaque colors from [param texture] in discovery order.
static func extract_colors(texture: Texture2D) -> Array[Color]:
	var colors: Array[Color] = []
	var seen: Dictionary = {}
	
	if texture == null:
		push_error("Goose Feather: No texture provided.")
		return colors
	
	var image: Image = texture.get_image()
	
	if image == null or image.is_empty():
		push_error("Goose Feather: Could not retrieve texture image.")
		return colors
	
	if image.is_compressed():
		image.decompress()
	
	var width := image.get_width()
	var height := image.get_height()
	
	for y in range(height):
		for x in range(width):
			var color := image.get_pixel(x, y)
			
			# Only fully opaque pixels are included.
			if not is_equal_approx(color.a, 1.0):
				continue
			
			# Use RGBA8 as the canonical color representation.
			var key := color.to_rgba32()
			
			if seen.has(key):
				continue
			
			seen[key] = true
			colors.append(color)
	
	return colors
