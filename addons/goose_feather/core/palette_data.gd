@tool
class_name GoosePaletteData
extends Resource


## Original texture from which the palette was extracted.
@export var source_texture: Texture2D
## Ordered collection of unique palette colors.
@export var colors: Array[Color] = []
## Generated N x 1 palette texture.
@export var palette_texture: Texture2D


## Initializes the palette data.
func set_palette(
	source: Texture2D,
	extracted_colors: Array[Color],
	generated_texture: Texture2D = null
) -> void:
	source_texture = source
	colors = extracted_colors.duplicate()
	palette_texture = generated_texture

## Returns the number of colors in the palette.
func get_color_count() -> int:
	return colors.size()

## Returns whether an index exists.
func has_index(index: int) -> bool:
	return index >= 0 and index < colors.size()

## Returns the color associated with an index.
func get_color(index: int) -> Color:
	if not has_index(index):
		push_warning(
			"Goose Feather: Invalid palette index: %d" % index
		)
		return Color.TRANSPARENT
	
	return colors[index]

## Returns the generated palette texture.
func get_palette_texture() -> Texture2D:
	return palette_texture

## Clears the palette data.
func clear() -> void:
	source_texture = null
	colors.clear()
	palette_texture = null
