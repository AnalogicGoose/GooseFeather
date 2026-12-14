@tool
class_name GoosePaletteDock
extends MarginContainer
## Editor dock UI for extracting palettes, interactively picking pixel indices,
## previewing runtime tints, saving N x 1 PNG palettes, and live-syncing scene nodes.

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
@onready var _output_path_edit: LineEdit = $MainScroll/RootVBox/SourceCard/SourceVBox/OutputRow/OutputPathEdit
@onready var _browse_button: Button = $MainScroll/RootVBox/SourceCard/SourceVBox/OutputRow/BrowseButton
@onready var _extract_button: Button = $MainScroll/RootVBox/SourceCard/SourceVBox/PaletteActionsRow/ExtractButton
@onready var _save_button: Button = $MainScroll/RootVBox/SourceCard/SourceVBox/PaletteActionsRow/SaveButton

@onready var _palette_card: PanelContainer = $MainScroll/RootVBox/PaletteCard
@onready var _select_all_button: Button = $MainScroll/RootVBox/PaletteCard/PaletteVBox/PaletteHeaderRow/SelectAllButton
@onready var _clear_selection_button: Button = $MainScroll/RootVBox/PaletteCard/PaletteVBox/PaletteHeaderRow/ClearSelectionButton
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
var _swatch_buttons: Array[Button] = []
var _last_auto_output_path: String = ""

var _index_preview_material: ShaderMaterial
var _tint_preview_material: ShaderMaterial
var _swatch_normal_style: StyleBoxFlat
var _swatch_hover_style: StyleBoxFlat
var _swatch_selected_style: StyleBoxFlat
var _file_dialog: EditorFileDialog
var _active_target_node: Node


func _ready() -> void:
	_setup_styles()
	_setup_materials()
	_connect_signals()
	_update_strength_label()
	_update_selection_ui()
	_on_editor_selection_changed()
	_set_status("Select a Texture2D or 2D node to extract its palette.")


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
	_browse_button.pressed.connect(_on_browse_pressed)
	_extract_button.pressed.connect(_on_extract_pressed)
	_save_button.pressed.connect(_on_save_pressed)
	_select_all_button.pressed.connect(_on_select_all_pressed)
	_clear_selection_button.pressed.connect(_on_clear_selection_pressed)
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

	if texture == null:
		_palette_data.clear()
		_rebuild_palette_swatches()
		_index_preview_rect.texture = null
		_tint_preview_rect.texture = null
		_update_selection_ui()
		_set_status("Texture cleared.")
		return

	var current_path := _output_path_edit.text.strip_edges()
	if current_path.is_empty() or current_path == _last_auto_output_path:
		var base_name := texture.resource_path.get_file().get_basename()
		if base_name.is_empty():
			base_name = "sprite"
		_last_auto_output_path = "res://assets/palettes/%s_palette.png" % base_name
		_output_path_edit.text = _last_auto_output_path

	_extract_from_texture(texture)


func _on_browse_pressed() -> void:
	if not Engine.is_editor_hint():
		return

	if _file_dialog == null:
		_file_dialog = EditorFileDialog.new()
		_file_dialog.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE
		_file_dialog.access = EditorFileDialog.ACCESS_RESOURCES
		_file_dialog.title = "Save Palette PNG"
		_file_dialog.filters = PackedStringArray(["*.png ; PNG Image"])
		_file_dialog.file_selected.connect(func(path: String) -> void:
			_output_path_edit.text = path
		)
		add_child(_file_dialog)

	var current_path := _output_path_edit.text.strip_edges()
	if not current_path.is_empty():
		_file_dialog.current_path = current_path
	_file_dialog.popup_centered_ratio(0.55)


func _on_extract_pressed() -> void:
	var texture := _texture_picker.edited_resource as Texture2D
	if texture == null:
		_set_status("Select a Texture2D first.", true)
		push_warning("Goose Feather: Select a Texture2D first.")
		return
	_extract_from_texture(texture)


func _extract_from_texture(texture: Texture2D) -> void:
	var colors: Array[Color] = GoosePaletteExtractor.extract_colors(texture)
	if colors.is_empty():
		_palette_data.clear()
		_rebuild_palette_swatches()
		_index_preview_rect.texture = texture
		_tint_preview_rect.texture = texture
		_update_selection_ui()
		_set_status("No opaque colors found in texture.", true)
		return

	var generated_tex: ImageTexture = GoosePaletteGenerator.generate_texture(colors)

	_palette_data.set_palette(texture, colors, generated_tex)
	_selected_indices = _selected_indices.filter(func(idx: int) -> bool:
		return _palette_data.has_index(idx)
	)

	_rebuild_palette_swatches()
	_index_preview_rect.texture = texture
	_tint_preview_rect.texture = texture
	_sync_previews()
	_update_selection_ui()
	_set_status("Extracted %d unique opaque colors." % colors.size())


func _rebuild_palette_swatches() -> void:
	_swatch_buttons.clear()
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
		btn.custom_minimum_size = Vector2(54, 28)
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
		row.add_theme_constant_override("separation", 5)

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

		row.add_child(chip)
		row.add_child(idx_label)
		btn.add_child(row)

		btn.toggled.connect(func(pressed: bool) -> void:
			_set_index_selected(i, pressed)
		)

		_swatch_buttons.append(btn)
		_palette_flow.add_child(btn)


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


func _on_preview_gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return

	var texture := _palette_data.source_texture
	if texture == null or _palette_data.colors.is_empty():
		return

	var image := texture.get_image()
	if image == null or image.is_empty():
		return
	if image.is_compressed():
		image.decompress()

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


func _on_tint_changed(_color: Color) -> void:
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

	_index_preview_material.set_shader_parameter("palette_tex", pal_tex)
	_index_preview_material.set_shader_parameter("palette_size", _palette_data.get_color_count())
	_index_preview_material.set_shader_parameter("active_count", _selected_indices.size())
	_index_preview_material.set_shader_parameter("active_indices", padded)
	_index_preview_material.set_shader_parameter("highlight_mode", _highlight_toggle.button_pressed)
	_index_preview_material.set_shader_parameter("tint_color", tint)
	_index_preview_material.set_shader_parameter("tint_strength", 0.0)

	_tint_preview_material.set_shader_parameter("palette_tex", pal_tex)
	_tint_preview_material.set_shader_parameter("palette_size", _palette_data.get_color_count())
	_tint_preview_material.set_shader_parameter("active_count", _selected_indices.size())
	_tint_preview_material.set_shader_parameter("active_indices", padded)
	_tint_preview_material.set_shader_parameter("highlight_mode", false)
	_tint_preview_material.set_shader_parameter("tint_color", tint)
	_tint_preview_material.set_shader_parameter("tint_strength", strength)

	if _live_sync_toggle.button_pressed and is_instance_valid(_active_target_node):
		_apply_tint_to_node(_active_target_node, true)


func _on_editor_selection_changed() -> void:
	if not Engine.is_editor_hint():
		return

	var selection := EditorInterface.get_selection().get_selected_nodes()
	_active_target_node = null

	for node in selection:
		if GoosePaletteTint.is_tintable_node(node) and GoosePaletteTint.resolve_texture(node) != null:
			_active_target_node = node
			break

	if _active_target_node != null:
		_selected_node_label.text = "Node: %s (%s)" % [_active_target_node.name, _active_target_node.get_class()]
		_from_node_button.disabled = false
	else:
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
		_set_status("Live sync enabled for '%s'." % _active_target_node.name)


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

	_active_target_node = node
	_selected_node_label.text = "Node: %s (%s)" % [node.name, node.get_class()]
	_from_node_button.disabled = false

	_texture_picker.edited_resource = tex
	_on_texture_changed(tex)

	var mat := GoosePaletteTint.get_tint_material(node)
	if mat != null:
		var raw_tint = mat.get_shader_parameter("tint_color")
		if raw_tint is Color:
			_tint_color_picker.color = raw_tint
		var raw_strength = mat.get_shader_parameter("tint_strength")
		if raw_strength is float or raw_strength is int:
			_tint_strength_slider.value = float(raw_strength)
			_update_strength_label()

		var active_count := int(mat.get_shader_parameter("active_count"))
		var raw_indices = mat.get_shader_parameter("active_indices")
		_selected_indices.clear()
		if raw_indices is Array or raw_indices is PackedInt32Array:
			for i in range(mini(active_count, raw_indices.size())):
				var idx := int(raw_indices[i])
				if _palette_data.has_index(idx) and not _selected_indices.has(idx):
					_selected_indices.append(idx)
			_selected_indices.sort()

		for i in range(_swatch_buttons.size()):
			_swatch_buttons[i].set_pressed_no_signal(_selected_indices.has(i))

		_sync_previews()
		_update_selection_ui()

	_set_status("Loaded '%s' (%s)." % [node.name, tex.resource_path.get_file()])


func _apply_tint_to_node(target_node: Node, mark_unsaved: bool = true) -> void:
	if not is_instance_valid(target_node) or _palette_data.colors.is_empty():
		return

	var pal_tex: Texture2D = null
	var pal_path := _output_path_edit.text.strip_edges()
	if not pal_path.is_empty() and ResourceLoader.exists(pal_path):
		pal_tex = load(pal_path) as Texture2D
	if pal_tex == null:
		pal_tex = _palette_data.get_palette_texture()

	GoosePaletteTint.set_tint(
		target_node,
		_selected_indices,
		_tint_color_picker.color,
		float(_tint_strength_slider.value),
		0.01,
		pal_tex
	)

	if mark_unsaved and Engine.is_editor_hint():
		EditorInterface.mark_scene_as_unsaved()


func _build_set_tint_call() -> String:
	var c := _tint_color_picker.color
	var strength := snappedf(float(_tint_strength_slider.value), 0.01)
	var pal_path := _output_path_edit.text.strip_edges()
	var color_expr := "Color(%.3f, %.3f, %.3f, %.3f)" % [c.r, c.g, c.b, c.a]

	if pal_path.is_empty():
		return "GoosePaletteTint.set_tint(sprite, %s, %s, %.2f)" % [
			str(_selected_indices),
			color_expr,
			strength
		]

	return "GoosePaletteTint.set_tint(sprite, %s, %s, %.2f, 0.01, preload(\"%s\"))" % [
		str(_selected_indices),
		color_expr,
		strength,
		pal_path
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
	_set_status("Copied set_tint() snippet to clipboard.")
	print("Goose Feather: Copied set_tint() snippet to clipboard.")


func _on_save_pressed() -> void:
	if _palette_data.colors.is_empty():
		_set_status("Extract a palette before saving.", true)
		push_warning("Goose Feather: Extract a palette before saving.")
		return

	var output_path := _output_path_edit.text.strip_edges()
	if output_path.is_empty():
		_set_status("Output path cannot be empty.", true)
		push_error("Goose Feather: Output path cannot be empty.")
		return

	var err := GoosePaletteGenerator.save_palette(_palette_data.colors, output_path)
	if err != OK:
		_set_status("Failed to save palette: %s" % error_string(err), true)
		return

	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()

	_update_selection_ui()
	_set_status("Saved palette to %s" % output_path)
	print("Goose Feather: Palette saved to %s" % output_path)
