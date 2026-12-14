@tool
class_name GoosePaletteDock
extends MarginContainer
## Editor dock UI for extracting palettes, interactively picking pixel indices,
## painting multi-color/layered mod palettes, saving N x 1 PNG assets by folder,
## and live-syncing 2D/3D scene nodes.

const SHADER_PATH := "res://addons/goose_feather/shaders/palette_indexed_tint.gdshader"
const MAX_ACTIVE_INDICES := 32

const CHECKER_SHADER_CODE := """shader_type canvas_item;
uniform vec4 color_a : source_color = vec4(0.14, 0.15, 0.18, 1.0);
uniform vec4 color_b : source_color = vec4(0.19, 0.20, 0.24, 1.0);
uniform float cell_size = 10.0;
void fragment() {
	vec2 cell = floor(FRAGCOORD.xy / cell_size);
	float checker = mod(cell.x + cell.y, 2.0);
	COLOR = mix(color_a, color_b, checker);
}
"""

@onready var _color_count_badge: Label = $MainScroll/RootVBox/HeaderBar/ColorCountBadge
@onready var _source_card: PanelContainer = $MainScroll/RootVBox/SourceCard
@onready var _selected_node_label: Label = $MainScroll/RootVBox/SourceCard/SourceVBox/SceneNodeRow/SelectedNodeLabel
@onready var _from_node_button: Button = $MainScroll/RootVBox/SourceCard/SourceVBox/SceneNodeRow/FromNodeButton
@onready var _live_sync_toggle: CheckBox = $MainScroll/RootVBox/SourceCard/SourceVBox/SceneNodeRow/LiveSyncToggle
@onready var _texture_picker: EditorResourcePicker = $MainScroll/RootVBox/SourceCard/SourceVBox/TexturePicker
@onready var _folder_path_label: Label = $MainScroll/RootVBox/SourceCard/SourceVBox/FolderPathLabel
@onready var _variant_name_edit: LineEdit = $MainScroll/RootVBox/SourceCard/SourceVBox/VariantRow/VariantNameEdit
@onready var _extract_save_button: Button = $MainScroll/RootVBox/SourceCard/SourceVBox/VariantRow/ExtractSaveButton
@onready var _folder_palettes_option: OptionButton = $MainScroll/RootVBox/SourceCard/SourceVBox/FolderPalettesRow/FolderPalettesOption
@onready var _load_palette_button: Button = $MainScroll/RootVBox/SourceCard/SourceVBox/FolderPalettesRow/LoadPaletteButton
@onready var _merge_layer_button: Button = $MainScroll/RootVBox/SourceCard/SourceVBox/FolderPalettesRow/MergeLayerButton

@onready var _palette_card: PanelContainer = $MainScroll/RootVBox/PaletteCard
@onready var _select_all_button: Button = $MainScroll/RootVBox/PaletteCard/PaletteVBox/PaletteHeaderRow/SelectAllButton
@onready var _clear_selection_button: Button = $MainScroll/RootVBox/PaletteCard/PaletteVBox/PaletteHeaderRow/ClearSelectionButton
@onready var _clear_layer_button: Button = $MainScroll/RootVBox/PaletteCard/PaletteVBox/PaletteHeaderRow/ClearLayerButton
@onready var _selected_label: Label = $MainScroll/RootVBox/PaletteCard/PaletteVBox/SelectedLabel
@onready var _palette_flow: HFlowContainer = $MainScroll/RootVBox/PaletteCard/PaletteVBox/PaletteScroll/PaletteFlow

@onready var _preview_card: PanelContainer = $MainScroll/RootVBox/PreviewCard
@onready var _highlight_toggle: CheckBox = $MainScroll/RootVBox/PreviewCard/PreviewVBox/PreviewHeaderRow/HighlightToggle
@onready var _index_preview_panel: PanelContainer = $MainScroll/RootVBox/PreviewCard/PreviewVBox/PreviewsRow/IndexPreviewBox/IndexPreviewPanel
@onready var _index_checker_bg: ColorRect = $MainScroll/RootVBox/PreviewCard/PreviewVBox/PreviewsRow/IndexPreviewBox/IndexPreviewPanel/IndexCheckerBg
@onready var _index_preview_rect: TextureRect = $MainScroll/RootVBox/PreviewCard/PreviewVBox/PreviewsRow/IndexPreviewBox/IndexPreviewPanel/IndexPreviewRect
@onready var _tint_preview_panel: PanelContainer = $MainScroll/RootVBox/PreviewCard/PreviewVBox/PreviewsRow/TintPreviewBox/TintPreviewPanel
@onready var _tint_checker_bg: ColorRect = $MainScroll/RootVBox/PreviewCard/PreviewVBox/PreviewsRow/TintPreviewBox/TintPreviewPanel/TintCheckerBg
@onready var _tint_preview_rect: TextureRect = $MainScroll/RootVBox/PreviewCard/PreviewVBox/PreviewsRow/TintPreviewBox/TintPreviewPanel/TintPreviewRect

@onready var _tint_card: PanelContainer = $MainScroll/RootVBox/TintCard
@onready var _tint_color_picker: ColorPickerButton = $MainScroll/RootVBox/TintCard/TintVBox/TintHeaderRow/TintColorPicker
@onready var _tint_strength_slider: HSlider = $MainScroll/RootVBox/TintCard/TintVBox/TintStrengthRow/TintStrengthSlider
@onready var _strength_value_label: Label = $MainScroll/RootVBox/TintCard/TintVBox/TintStrengthRow/StrengthValueLabel
@onready var _snippet_edit: TextEdit = $MainScroll/RootVBox/TintCard/TintVBox/SnippetEdit
@onready var _copy_code_button: Button = $MainScroll/RootVBox/TintCard/TintVBox/CodeActionsRow/CopyCodeButton
@onready var _status_label: Label = $MainScroll/RootVBox/StatusLabel

var _palette_data: GoosePaletteData = GoosePaletteData.new()
var _selected_indices: Array[int] = []
var _working_mod_colors: Array[Color] = []
var _swatch_buttons: Array[Button] = []
var _swatch_mod_dots: Array[Panel] = []
var _active_mod_palette_path: String = ""

var _index_preview_material: ShaderMaterial
var _tint_preview_material: ShaderMaterial
var _swatch_normal_style: StyleBoxFlat
var _swatch_hover_style: StyleBoxFlat
var _swatch_selected_style: StyleBoxFlat
var _active_target_node: Node
var _is_syncing_ui: bool = false


func _ready() -> void:
	_setup_styles()
	_setup_materials()
	_connect_signals()
	_update_strength_label()
	_refresh_folder_palettes(null)
	_update_selection_ui()
	_on_editor_selection_changed()
	_set_status("Select a Texture2D or 2D/3D node to extract its palette.")


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		var selection := EditorInterface.get_selection()
		if selection != null and selection.selection_changed.is_connected(_on_editor_selection_changed):
			selection.selection_changed.disconnect(_on_editor_selection_changed)


func _setup_styles() -> void:
	var card_bg := Color(0.14, 0.15, 0.18, 0.85)
	var card_border := Color(0.26, 0.28, 0.34, 0.8)
	var preview_border := Color(0.28, 0.31, 0.38, 1.0)
	var accent := Color(0.36, 0.68, 0.98, 1.0)

	if Engine.is_editor_hint():
		card_bg = get_theme_color("dark_color_2", "Editor")
		card_border = get_theme_color("dark_color_3", "Editor")
		accent = get_theme_color("accent_color", "Editor")

	var card_style := StyleBoxFlat.new()
	card_style.bg_color = card_bg
	card_style.border_color = card_border
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(6)
	card_style.set_content_margin_all(10)

	for card in [_source_card, _palette_card, _preview_card, _tint_card]:
		card.add_theme_stylebox_override("panel", card_style)

	var preview_style := StyleBoxFlat.new()
	preview_style.bg_color = Color(0.10, 0.11, 0.13, 1.0)
	preview_style.border_color = preview_border
	preview_style.set_border_width_all(1)
	preview_style.set_corner_radius_all(4)
	_index_preview_panel.add_theme_stylebox_override("panel", preview_style)
	_tint_preview_panel.add_theme_stylebox_override("panel", preview_style)

	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color(accent.r, accent.g, accent.b, 0.18)
	badge_style.border_color = Color(accent.r, accent.g, accent.b, 0.45)
	badge_style.set_border_width_all(1)
	badge_style.set_corner_radius_all(10)
	badge_style.content_margin_left = 8
	badge_style.content_margin_right = 8
	badge_style.content_margin_top = 2
	badge_style.content_margin_bottom = 2
	_color_count_badge.add_theme_stylebox_override("normal", badge_style)
	_color_count_badge.add_theme_color_override("font_color", accent.lightened(0.25))

	_swatch_normal_style = StyleBoxFlat.new()
	_swatch_normal_style.bg_color = Color(0.18, 0.19, 0.23, 1.0)
	_swatch_normal_style.border_color = Color(0.28, 0.30, 0.36, 1.0)
	_swatch_normal_style.set_border_width_all(1)
	_swatch_normal_style.set_corner_radius_all(5)
	_swatch_normal_style.content_margin_left = 6
	_swatch_normal_style.content_margin_right = 6
	_swatch_normal_style.content_margin_top = 4
	_swatch_normal_style.content_margin_bottom = 4

	_swatch_hover_style = _swatch_normal_style.duplicate()
	_swatch_hover_style.bg_color = Color(0.23, 0.25, 0.30, 1.0)
	_swatch_hover_style.border_color = Color(0.45, 0.50, 0.60, 1.0)

	_swatch_selected_style = _swatch_normal_style.duplicate()
	_swatch_selected_style.bg_color = Color(accent.r, accent.g, accent.b, 0.22)
	_swatch_selected_style.border_color = accent
	_swatch_selected_style.set_border_width_all(2)


func _setup_materials() -> void:
	var shader: Shader = load(SHADER_PATH) as Shader if ResourceLoader.exists(SHADER_PATH) else null

	_index_preview_material = ShaderMaterial.new()
	_index_preview_material.shader = shader
	_index_preview_rect.material = _index_preview_material

	_tint_preview_material = ShaderMaterial.new()
	_tint_preview_material.shader = shader
	_tint_preview_rect.material = _tint_preview_material

	var checker_shader := Shader.new()
	checker_shader.code = CHECKER_SHADER_CODE
	var checker_mat := ShaderMaterial.new()
	checker_mat.shader = checker_shader
	_index_checker_bg.material = checker_mat
	_tint_checker_bg.material = checker_mat


func _connect_signals() -> void:
	_from_node_button.pressed.connect(_on_from_node_pressed)
	_live_sync_toggle.toggled.connect(_on_live_sync_toggled)
	_texture_picker.resource_changed.connect(_on_texture_changed)
	_extract_save_button.pressed.connect(_on_extract_and_save_pressed)
	_load_palette_button.pressed.connect(_on_load_palette_pressed)
	_merge_layer_button.pressed.connect(_on_merge_layer_pressed)
	_select_all_button.pressed.connect(_on_select_all_pressed)
	_clear_selection_button.pressed.connect(_on_clear_selection_pressed)
	_clear_layer_button.pressed.connect(_on_clear_layer_pressed)
	_tint_color_picker.color_changed.connect(_on_tint_changed)
	_tint_strength_slider.value_changed.connect(_on_strength_changed)
	_highlight_toggle.toggled.connect(_on_highlight_toggled)
	_index_preview_rect.gui_input.connect(_on_preview_gui_input)
	_copy_code_button.pressed.connect(_on_copy_code_pressed)
	if Engine.is_editor_hint():
		var selection := EditorInterface.get_selection()
		if selection != null and not selection.selection_changed.is_connected(_on_editor_selection_changed):
			selection.selection_changed.connect(_on_editor_selection_changed)


func _on_texture_changed(resource: Resource) -> void:
	var texture := resource as Texture2D
	_selected_indices.clear()
	_working_mod_colors.clear()
	_active_mod_palette_path = ""

	if texture == null:
		_palette_data.clear()
		_rebuild_palette_swatches()
		_index_preview_rect.texture = null
		_tint_preview_rect.texture = null
		_refresh_folder_palettes(null)
		_update_selection_ui()
		_set_status("Texture cleared.")
		return

	_extract_from_texture(texture)


func _extract_from_texture(texture: Texture2D) -> void:
	var colors: Array[Color] = GoosePaletteExtractor.extract_colors(texture)
	_apply_extracted_colors(texture, colors)


func _apply_extracted_colors(texture: Texture2D, colors: Array[Color]) -> void:
	if colors.is_empty():
		_palette_data.clear()
		_working_mod_colors.clear()
		_rebuild_palette_swatches()
		_index_preview_rect.texture = texture
		_tint_preview_rect.texture = texture
		_refresh_folder_palettes(texture)
		_update_selection_ui()
		_set_status("No opaque colors found in texture.", true)
		return

	var generated_tex: ImageTexture = GoosePaletteGenerator.generate_texture(colors)
	_palette_data.set_palette(texture, colors, generated_tex)
	_working_mod_colors.resize(colors.size())
	for i in range(colors.size()):
		_working_mod_colors[i] = Color(0, 0, 0, 0)

	_selected_indices = _selected_indices.filter(func(idx: int) -> bool:
		return _palette_data.has_index(idx)
	)

	_rebuild_palette_swatches()
	_index_preview_rect.texture = texture
	_tint_preview_rect.texture = texture
	_refresh_folder_palettes(texture)
	_sync_previews()
	_update_selection_ui()
	_set_status("Extracted %d unique opaque colors." % colors.size())


func _refresh_folder_palettes(texture: Texture2D) -> void:
	_folder_palettes_option.clear()
	if texture == null:
		_folder_path_label.text = "Folder: (none)"
		_folder_palettes_option.add_item("(no palettes)", 0)
		_load_palette_button.disabled = true
		_merge_layer_button.disabled = true
		return

	var folder := GoosePaletteGenerator.get_palette_folder(texture)
	_folder_path_label.text = "Folder: %s/" % folder

	var mods := GoosePaletteGenerator.list_mod_palettes(texture)
	if mods.is_empty():
		_folder_palettes_option.add_item("(no saved mod palettes)", 0)
		_load_palette_button.disabled = true
		_merge_layer_button.disabled = true
		return

	var select_idx := 0
	for i in range(mods.size()):
		var p := mods[i]
		_folder_palettes_option.add_item(p.get_file(), i)
		_folder_palettes_option.set_item_metadata(i, p)
		if p == _active_mod_palette_path:
			select_idx = i
	_folder_palettes_option.select(select_idx)
	_load_palette_button.disabled = false
	_merge_layer_button.disabled = false


func _rebuild_palette_swatches() -> void:
	_swatch_buttons.clear()
	_swatch_mod_dots.clear()
	for child in _palette_flow.get_children():
		_palette_flow.remove_child(child)
		child.queue_free()

	var count := _palette_data.get_color_count()
	_color_count_badge.text = "%d %s" % [count, "color" if count == 1 else "colors"]

	for i in range(count):
		var col := _palette_data.get_color(i)
		var btn := Button.new()
		btn.toggle_mode = true
		btn.button_pressed = _selected_indices.has(i)
		btn.custom_minimum_size = Vector2(58, 28)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.focus_mode = Control.FOCUS_NONE
		btn.tooltip_text = "Index %d\n#%s\nRGB(%d, %d, %d)" % [
			i,
			col.to_html(false).to_upper(),
			col.r8,
			col.g8,
			col.b8
		]
		btn.add_theme_stylebox_override("normal", _swatch_normal_style)
		btn.add_theme_stylebox_override("hover", _swatch_hover_style)
		btn.add_theme_stylebox_override("pressed", _swatch_selected_style)
		btn.add_theme_stylebox_override("hover_pressed", _swatch_selected_style)

		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 4)

		var chip := Panel.new()
		chip.custom_minimum_size = Vector2(14, 14)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var chip_style := StyleBoxFlat.new()
		chip_style.bg_color = col
		chip_style.border_color = Color(0.05, 0.05, 0.07, 0.85)
		chip_style.set_border_width_all(1)
		chip_style.set_corner_radius_all(3)
		chip.add_theme_stylebox_override("panel", chip_style)

		var idx_label := Label.new()
		idx_label.text = str(i)
		idx_label.add_theme_font_size_override("font_size", 11)
		idx_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var mod_dot := Panel.new()
		mod_dot.custom_minimum_size = Vector2(6, 6)
		mod_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mod_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mod_dot.visible = false
		var dot_style := StyleBoxFlat.new()
		dot_style.bg_color = Color.WHITE
		dot_style.set_corner_radius_all(3)
		mod_dot.add_theme_stylebox_override("panel", dot_style)

		row.add_child(chip)
		row.add_child(idx_label)
		row.add_child(mod_dot)
		btn.add_child(row)

		btn.toggled.connect(func(pressed: bool) -> void:
			_set_index_selected(i, pressed)
		)

		_swatch_buttons.append(btn)
		_swatch_mod_dots.append(mod_dot)
		_palette_flow.add_child(btn)

	_refresh_swatch_dots()


func _refresh_swatch_dots() -> void:
	for i in range(mini(_swatch_mod_dots.size(), _working_mod_colors.size())):
		var mod_c := _working_mod_colors[i]
		var dot := _swatch_mod_dots[i]
		if mod_c.a > 0.01:
			dot.visible = true
			var dot_style := dot.get_theme_stylebox("panel") as StyleBoxFlat
			if dot_style != null:
				dot_style.bg_color = mod_c
		else:
			dot.visible = false


func _set_index_selected(index: int, selected: bool) -> void:
	if not _palette_data.has_index(index):
		return

	var actually_selected := selected
	if selected:
		if not _selected_indices.has(index):
			if _selected_indices.size() < MAX_ACTIVE_INDICES:
				_selected_indices.append(index)
				_selected_indices.sort()
			else:
				actually_selected = false
				_set_status("Maximum of %d selected indices reached." % MAX_ACTIVE_INDICES, true)
	else:
		_selected_indices.erase(index)

	if index < _swatch_buttons.size():
		_swatch_buttons[index].set_pressed_no_signal(actually_selected)

	_sync_previews()
	_update_selection_ui()


func _on_select_all_pressed() -> void:
	var count := mini(_palette_data.get_color_count(), MAX_ACTIVE_INDICES)
	_selected_indices.clear()
	for i in range(count):
		_selected_indices.append(i)
	for i in range(_swatch_buttons.size()):
		_swatch_buttons[i].set_pressed_no_signal(i < count)
	_sync_previews()
	_update_selection_ui()


func _on_clear_selection_pressed() -> void:
	_selected_indices.clear()
	for btn in _swatch_buttons:
		btn.set_pressed_no_signal(false)
	_sync_previews()
	_update_selection_ui()


func _on_clear_layer_pressed() -> void:
	for i in range(_working_mod_colors.size()):
		_working_mod_colors[i] = Color(0, 0, 0, 0)
	_active_mod_palette_path = ""
	_refresh_swatch_dots()
	_sync_previews()
	_update_selection_ui()
	_set_status("Cleared multi-color layer.")


func _on_preview_gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return

	var texture := _palette_data.source_texture
	if texture == null or _palette_data.colors.is_empty():
		return

	var image := GoosePaletteExtractor._get_uncompressed_image(texture)
	if image == null or image.is_empty():
		return

	var rect_size := _index_preview_rect.size
	var tex_size := Vector2(image.get_width(), image.get_height())
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return

	var scale_factor := minf(rect_size.x / tex_size.x, rect_size.y / tex_size.y)
	var drawn_size := tex_size * scale_factor
	var offset := (rect_size - drawn_size) * 0.5
	var local_pos := (mb.position - offset) / scale_factor

	var px := int(floor(local_pos.x))
	var py := int(floor(local_pos.y))
	if px < 0 or py < 0 or px >= image.get_width() or py >= image.get_height():
		return

	var clicked_color := image.get_pixel(px, py)
	if not is_equal_approx(clicked_color.a, 1.0):
		return

	var best_idx := 0
	var best_dist := INF
	var clicked_rgb := Vector3(clicked_color.r, clicked_color.g, clicked_color.b)
	for i in range(_palette_data.colors.size()):
		var pal_col := _palette_data.colors[i]
		var pal_rgb := Vector3(pal_col.r, pal_col.g, pal_col.b)
		var dist := clicked_rgb.distance_to(pal_rgb)
		if dist < best_dist:
			best_dist = dist
			best_idx = i

	_set_index_selected(best_idx, not _selected_indices.has(best_idx))


func _on_tint_changed(color: Color) -> void:
	for idx in _selected_indices:
		if idx >= 0 and idx < _working_mod_colors.size():
			_working_mod_colors[idx] = color
	_active_mod_palette_path = ""
	_refresh_swatch_dots()
	_sync_previews()
	_update_selection_ui()


func _on_strength_changed(_value: float) -> void:
	_update_strength_label()
	_sync_previews()
	_update_selection_ui()


func _update_strength_label() -> void:
	_strength_value_label.text = "%d%%" % roundi(float(_tint_strength_slider.value) * 100.0)


func _on_highlight_toggled(_pressed: bool) -> void:
	_sync_previews()


func _has_working_mod_colors() -> bool:
	for c in _working_mod_colors:
		if c.a > 0.01:
			return true
	return false


func _build_effective_mod_colors() -> Array[Color]:
	var result: Array[Color] = []
	result.resize(_palette_data.get_color_count())
	var has_layers := _has_working_mod_colors()
	var fallback_col := _tint_color_picker.color

	for i in range(result.size()):
		if has_layers and i < _working_mod_colors.size() and _working_mod_colors[i].a > 0.01:
			result[i] = _working_mod_colors[i]
		elif not has_layers and _selected_indices.has(i):
			result[i] = fallback_col
		else:
			result[i] = Color(0, 0, 0, 0)
	return result


func _sync_previews() -> void:
	var pal_tex := _palette_data.get_palette_texture()
	if _palette_data.colors.is_empty() or pal_tex == null:
		return

	var padded: Array[int] = []
	padded.resize(MAX_ACTIVE_INDICES)
	for i in range(MAX_ACTIVE_INDICES):
		padded[i] = _selected_indices[i] if i < _selected_indices.size() else -1

	var tint := _tint_color_picker.color
	var strength := float(_tint_strength_slider.value)
	var use_layers := _has_working_mod_colors()
	var mod_tex: Texture2D = null
	if use_layers:
		mod_tex = GoosePaletteGenerator.generate_texture(_build_effective_mod_colors())

	var tol := GoosePaletteTint.get_recommended_tolerance(_active_target_node) if is_instance_valid(_active_target_node) else 0.045

	_index_preview_material.set_shader_parameter("use_mod_palette", false)
	_index_preview_material.set_shader_parameter("palette_tex", pal_tex)
	_index_preview_material.set_shader_parameter("palette_size", _palette_data.get_color_count())
	_index_preview_material.set_shader_parameter("color_tolerance", tol)
	_index_preview_material.set_shader_parameter("active_count", _selected_indices.size())
	_index_preview_material.set_shader_parameter("active_indices", padded)
	_index_preview_material.set_shader_parameter("highlight_mode", _highlight_toggle.button_pressed)
	_index_preview_material.set_shader_parameter("tint_color", tint)
	_index_preview_material.set_shader_parameter("tint_strength", 0.0)

	_tint_preview_material.set_shader_parameter("use_mod_palette", use_layers)
	_tint_preview_material.set_shader_parameter("palette_tex", pal_tex)
	_tint_preview_material.set_shader_parameter("mod_palette_tex", mod_tex)
	_tint_preview_material.set_shader_parameter("palette_size", _palette_data.get_color_count())
	_tint_preview_material.set_shader_parameter("color_tolerance", tol)
	_tint_preview_material.set_shader_parameter("active_count", _selected_indices.size())
	_tint_preview_material.set_shader_parameter("active_indices", padded)
	_tint_preview_material.set_shader_parameter("highlight_mode", false)
	_tint_preview_material.set_shader_parameter("tint_color", tint)
	_tint_preview_material.set_shader_parameter("tint_strength", strength)

	if not _is_syncing_ui and _live_sync_toggle.button_pressed and is_instance_valid(_active_target_node):
		_apply_tint_to_node(_active_target_node, true)


func _on_editor_selection_changed() -> void:
	if not Engine.is_editor_hint():
		return

	var selection := EditorInterface.get_selection().get_selected_nodes()
	var found_node: Node = null

	for node in selection:
		if GoosePaletteTint.is_tintable_node(node) and GoosePaletteTint.resolve_texture(node) != null:
			found_node = node
			break

	if found_node != null:
		if found_node != _active_target_node:
			load_from_node(found_node)
	else:
		_active_target_node = null
		_selected_node_label.text = "Node: (select a 2D/3D textured node)"
		_from_node_button.disabled = true


func _on_from_node_pressed() -> void:
	if is_instance_valid(_active_target_node):
		load_from_node(_active_target_node)
	else:
		_set_status("Select a 2D/3D node with a Texture2D in the scene tree.", true)


func _on_live_sync_toggled(pressed: bool) -> void:
	if pressed and is_instance_valid(_active_target_node):
		_apply_tint_to_node(_active_target_node, true)
		_set_status("Auto-sync enabled for '%s'." % _active_target_node.name)


## Loads [param texture] into the dock and extracts its palette.
func load_from_texture(texture: Texture2D) -> void:
	if texture == null:
		return
	_texture_picker.edited_resource = texture
	_on_texture_changed(texture)


## Loads the texture and any existing Goose Feather shader settings from [param node].
func load_from_node(node: Node) -> void:
	if not is_instance_valid(node):
		return

	var tex := GoosePaletteTint.resolve_texture(node)
	if tex == null:
		_set_status("Node '%s' has no Texture2D." % node.name, true)
		return

	_is_syncing_ui = true
	_active_target_node = node
	_selected_node_label.text = "Node: %s (%s)" % [node.name, node.get_class()]
	_from_node_button.disabled = false

	_texture_picker.edited_resource = tex
	_selected_indices.clear()
	_active_mod_palette_path = ""

	var colors: Array[Color] = []
	if node is AnimatedSprite2D:
		var anim2d := node as AnimatedSprite2D
		colors = GoosePaletteExtractor.extract_colors_from_sprite_frames(anim2d.sprite_frames, anim2d.animation)
	elif node is AnimatedSprite3D:
		var anim3d := node as AnimatedSprite3D
		colors = GoosePaletteExtractor.extract_colors_from_sprite_frames(anim3d.sprite_frames, anim3d.animation)
	else:
		colors = GoosePaletteExtractor.extract_colors(tex)

	_apply_extracted_colors(tex, colors)

	var mat := GoosePaletteTint.get_tint_material(node)
	if mat != null:
		var raw_strength = mat.get_shader_parameter("tint_strength")
		if raw_strength is float or raw_strength is int:
			_tint_strength_slider.value = float(raw_strength)
			_update_strength_label()

		var use_mod := bool(mat.get_shader_parameter("use_mod_palette"))
		if use_mod:
			var mod_tex := mat.get_shader_parameter("mod_palette_tex") as Texture2D
			if mod_tex != null:
				_active_mod_palette_path = mod_tex.resource_path
				if not _active_mod_palette_path.is_empty():
					_variant_name_edit.text = _active_mod_palette_path.get_file().get_basename()
				_load_mod_colors_into_working(mod_tex)
		else:
			var raw_tint = mat.get_shader_parameter("tint_color")
			if raw_tint is Color:
				_tint_color_picker.color = raw_tint

			var active_count := int(mat.get_shader_parameter("active_count"))
			var raw_indices = mat.get_shader_parameter("active_indices")
			if raw_indices is Array or raw_indices is PackedInt32Array:
				for i in range(mini(active_count, raw_indices.size())):
					var idx := int(raw_indices[i])
					if _palette_data.has_index(idx) and not _selected_indices.has(idx):
						_selected_indices.append(idx)
				_selected_indices.sort()

			for i in range(_swatch_buttons.size()):
				_swatch_buttons[i].set_pressed_no_signal(_selected_indices.has(i))

	_refresh_folder_palettes(tex)
	_sync_previews()
	_update_selection_ui()
	_is_syncing_ui = false

	_set_status("Inspecting '%s' (%d colors)." % [node.name, _palette_data.get_color_count()])


func _load_mod_colors_into_working(mod_tex: Texture2D, merge_mode: bool = false) -> void:
	if mod_tex == null:
		return
	var img := GoosePaletteExtractor._get_uncompressed_image(mod_tex)
	if img == null or img.is_empty():
		return

	var limit := mini(_working_mod_colors.size(), img.get_width())
	for i in range(limit):
		var c := img.get_pixel(i, 0)
		if c.a > 0.01:
			_working_mod_colors[i] = c
			if not _selected_indices.has(i) and _selected_indices.size() < MAX_ACTIVE_INDICES:
				_selected_indices.append(i)
		elif not merge_mode:
			_working_mod_colors[i] = Color(0, 0, 0, 0)
	_selected_indices.sort()
	for i in range(_swatch_buttons.size()):
		_swatch_buttons[i].set_pressed_no_signal(_selected_indices.has(i))
	_refresh_swatch_dots()


func _apply_tint_to_node(target_node: Node, mark_unsaved: bool = true) -> void:
	if not is_instance_valid(target_node) or _palette_data.colors.is_empty():
		return

	var strength := float(_tint_strength_slider.value)
	if not _active_mod_palette_path.is_empty() and ResourceLoader.exists(_active_mod_palette_path):
		var mod_tex := load(_active_mod_palette_path) as Texture2D
		var base_path := GoosePaletteGenerator.get_base_palette_path(_palette_data.source_texture)
		var base_tex := load(base_path) as Texture2D if ResourceLoader.exists(base_path) else _palette_data.get_palette_texture()
		if mod_tex != null:
			GoosePaletteTint.apply_palette(target_node, mod_tex, base_tex, strength)
			if mark_unsaved and Engine.is_editor_hint():
				EditorInterface.mark_scene_as_unsaved()
			return

	if _has_working_mod_colors():
		var mod_img_tex := GoosePaletteGenerator.generate_texture(_build_effective_mod_colors())
		GoosePaletteTint.apply_palette(target_node, mod_img_tex, _palette_data.get_palette_texture(), strength)
	else:
		GoosePaletteTint.set_tint(
			target_node,
			_selected_indices,
			_tint_color_picker.color,
			strength,
			-1.0,
			_palette_data.get_palette_texture()
		)

	if mark_unsaved and Engine.is_editor_hint():
		EditorInterface.mark_scene_as_unsaved()


func _build_set_tint_call() -> String:
	var strength := snappedf(float(_tint_strength_slider.value), 0.01)
	if not _active_mod_palette_path.is_empty():
		return "GoosePaletteTint.apply_palette(sprite, preload(\"%s\"), null, %.2f)" % [
			_active_mod_palette_path,
			strength
		]

	var c := _tint_color_picker.color
	var color_expr := "Color(%.3f, %.3f, %.3f, %.3f)" % [c.r, c.g, c.b, c.a]
	var tex := _palette_data.source_texture
	var base_path := GoosePaletteGenerator.get_base_palette_path(tex) if tex != null else ""
	if base_path.is_empty() or not ResourceLoader.exists(base_path):
		return "GoosePaletteTint.set_tint(sprite, %s, %s, %.2f)" % [
			str(_selected_indices),
			color_expr,
			strength
		]

	return "GoosePaletteTint.set_tint(sprite, %s, %s, %.2f, 0.01, preload(\"%s\"))" % [
		str(_selected_indices),
		color_expr,
		strength,
		base_path
	]


func _update_selection_ui() -> void:
	_selected_label.text = "Selected: %s" % str(_selected_indices)
	_snippet_edit.text = _build_set_tint_call()


func _set_status(message: String, is_warning: bool = false) -> void:
	_status_label.text = message
	if is_warning:
		_status_label.add_theme_color_override("font_color", Color(0.96, 0.72, 0.30, 1.0))
	else:
		_status_label.add_theme_color_override("font_color", Color(0.68, 0.74, 0.82, 1.0))


func _on_copy_code_pressed() -> void:
	DisplayServer.clipboard_set(_build_set_tint_call())
	_set_status("Copied snippet to clipboard.")
	print("Goose Feather: Copied snippet to clipboard.")


func _on_load_palette_pressed() -> void:
	var idx := _folder_palettes_option.selected
	if idx < 0:
		return
	var pal_path := str(_folder_palettes_option.get_item_metadata(idx))
	if pal_path.is_empty() or not ResourceLoader.exists(pal_path):
		return

	var mod_tex := load(pal_path) as Texture2D
	if mod_tex == null:
		return

	_active_mod_palette_path = pal_path
	_variant_name_edit.text = pal_path.get_file().get_basename()
	_is_syncing_ui = true
	_load_mod_colors_into_working(mod_tex, false)
	_sync_previews()
	_update_selection_ui()
	_is_syncing_ui = false

	if is_instance_valid(_active_target_node):
		_apply_tint_to_node(_active_target_node, true)
		_set_status("Loaded '%s' by reference onto '%s'." % [pal_path.get_file(), _active_target_node.name])
	else:
		_set_status("Loaded '%s'." % pal_path.get_file())


func _on_merge_layer_pressed() -> void:
	var idx := _folder_palettes_option.selected
	if idx < 0:
		return
	var pal_path := str(_folder_palettes_option.get_item_metadata(idx))
	if pal_path.is_empty() or not ResourceLoader.exists(pal_path):
		return

	var mod_tex := load(pal_path) as Texture2D
	if mod_tex == null:
		return

	_active_mod_palette_path = ""
	_load_mod_colors_into_working(mod_tex, true)
	_sync_previews()
	_update_selection_ui()
	_set_status("Merged layer '%s' into working palette." % pal_path.get_file())


func _on_extract_and_save_pressed() -> void:
	var texture := _texture_picker.edited_resource as Texture2D
	if texture == null:
		_set_status("Select a Texture2D first.", true)
		push_warning("Goose Feather: Select a Texture2D first.")
		return

	if _palette_data.colors.is_empty():
		_extract_from_texture(texture)
	if _palette_data.colors.is_empty():
		return

	var folder := GoosePaletteGenerator.get_palette_folder(texture)
	var base_path := GoosePaletteGenerator.get_base_palette_path(texture)
	var variant_name := _variant_name_edit.text.strip_edges().to_snake_case()
	if variant_name.is_empty() or variant_name == "palette_base":
		variant_name = "mod_palette"
		_variant_name_edit.text = variant_name
	var mod_path := "%s/%s.png" % [folder, variant_name]

	var base_err := GoosePaletteGenerator.save_palette(_palette_data.colors, base_path)
	if base_err != OK:
		_set_status("Failed to save base palette.", true)
		return

	var mod_colors := _build_effective_mod_colors()
	var mod_err := GoosePaletteGenerator.save_palette(mod_colors, mod_path)
	if mod_err != OK:
		_set_status("Failed to save mod palette.", true)
		return

	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
		# Force-reload cached Texture2D resources so all nodes referencing this palette update immediately
		if ResourceLoader.exists(base_path):
			ResourceLoader.load(base_path, "", ResourceLoader.CACHE_MODE_REPLACE)
		if ResourceLoader.exists(mod_path):
			ResourceLoader.load(mod_path, "", ResourceLoader.CACHE_MODE_REPLACE)

	_active_mod_palette_path = mod_path
	_refresh_folder_palettes(texture)
	_update_selection_ui()

	if is_instance_valid(_active_target_node) and _live_sync_toggle.button_pressed:
		_apply_tint_to_node(_active_target_node, true)

	_set_status("Saved palette_base.png + %s.png in %s" % [variant_name, folder])
	print("Goose Feather: Saved '%s' and '%s'." % [base_path, mod_path])
