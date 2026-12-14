@tool
class_name GoosePaletteInspectorPlugin
extends EditorInspectorPlugin
## Adds a compact Goose Feather control header in the Inspector for any 2D or 3D
## scene node that exposes a Texture2D or active tint shader.

## Emitted when the user requests to open [param target_node] in the Goose Feather dock.
signal open_node_requested(target_node: Node)
## Emitted when the user requests to clear the Goose Feather shader from [param target_node].
signal clear_node_tint_requested(target_node: Node)


func _can_handle(object: Object) -> bool:
	var node := object as Node
	if node == null or not GoosePaletteTint.is_tintable_node(node):
		return false
	return GoosePaletteTint.resolve_texture(node) != null or GoosePaletteTint.has_tint_shader(node)


func _parse_begin(object: Object) -> void:
	var node := object as Node
	if node == null:
		return

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.16, 0.20, 0.9)
	style.border_color = Color(0.32, 0.56, 0.85, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)

	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Goose Feather"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color(0.55, 0.80, 1.0, 1.0))
	header.add_child(title)

	var tex := GoosePaletteTint.resolve_texture(node)
	if tex != null:
		var size_lbl := Label.new()
		size_lbl.text = "%dx%d" % [tex.get_width(), tex.get_height()]
		size_lbl.add_theme_font_size_override("font_size", 11)
		size_lbl.add_theme_color_override("font_color", Color(0.68, 0.72, 0.80, 1.0))
		header.add_child(size_lbl)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)

	var edit_btn := Button.new()
	edit_btn.text = "Edit Palette in Dock"
	edit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_btn.disabled = tex == null
	edit_btn.pressed.connect(func() -> void:
		if is_instance_valid(node):
			open_node_requested.emit(node)
	)
	actions.add_child(edit_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Clear Tint"
	clear_btn.disabled = not GoosePaletteTint.has_tint_shader(node)
	clear_btn.pressed.connect(func() -> void:
		if is_instance_valid(node):
			clear_node_tint_requested.emit(node)
	)
	actions.add_child(clear_btn)

	vbox.add_child(header)
	vbox.add_child(actions)
	panel.add_child(vbox)

	add_custom_control(panel)
