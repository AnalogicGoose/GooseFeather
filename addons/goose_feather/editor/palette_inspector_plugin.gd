@tool
class_name GoosePaletteInspectorPlugin
extends EditorInspectorPlugin
## Integrates Goose Feather directly with the Texture property in the Inspector
## for any 2D, 3D, or custom scene node that exposes a Texture2D.

## Emitted when the user requests to open [param target_node] in the Goose Feather dock.
signal open_node_requested(target_node: Node)
## Emitted when the user requests to clear the Goose Feather shader from [param target_node].
signal clear_node_tint_requested(target_node: Node)

const TEXTURE_PROPERTY_NAMES := ["texture", "texture_normal", "sprite_frames", "material_override", "albedo_texture"]
var _injected_for_object_id: int = 0


func _can_handle(object: Object) -> bool:
	var node := object as Node
	if node == null or not GoosePaletteTint.is_tintable_node(node):
		return false
	return GoosePaletteTint.resolve_texture(node) != null or GoosePaletteTint.has_tint_shader(node)


func _parse_begin(object: Object) -> void:
	_injected_for_object_id = 0
	var node := object as Node
	if node != null and not _has_known_texture_property(node):
		_injected_for_object_id = node.get_instance_id()
		add_custom_control(_build_node_panel(node))


func _parse_property(
	object: Object,
	_type: Variant.Type,
	name: String,
	_hint_type: PropertyHint,
	_hint_string: String,
	_usage_flags: int,
	_wide: bool
) -> bool:
	var node := object as Node
	if node == null or not (name in TEXTURE_PROPERTY_NAMES):
		return false

	if _injected_for_object_id == node.get_instance_id():
		return false

	_injected_for_object_id = node.get_instance_id()
	add_custom_control(_build_node_panel(node))
	return false


func _has_known_texture_property(node: Node) -> bool:
	for prop_name in TEXTURE_PROPERTY_NAMES:
		if prop_name in node:
			return true
	return false


func _build_node_panel(node: Node) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.16, 0.20, 0.92)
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

	var mat := GoosePaletteTint.get_tint_material(node)
	var is_tinted := false
	var use_mod := false
	var active_indices_list: Array[int] = []
	var tint_col := Color(0.36, 0.68, 0.98, 1.0)
	var tint_strength := 0.0
	var mod_pal_path := ""

	if mat != null:
		use_mod = bool(mat.get_shader_parameter("use_mod_palette"))
		var raw_strength = mat.get_shader_parameter("tint_strength")
		if raw_strength is float or raw_strength is int:
			tint_strength = float(raw_strength)
		if use_mod:
			var mod_tex := mat.get_shader_parameter("mod_palette_tex") as Texture2D
			if mod_tex != null:
				is_tinted = true
				mod_pal_path = mod_tex.resource_path
		else:
			var active_count := int(mat.get_shader_parameter("active_count"))
			if active_count > 0:
				is_tinted = true
				var raw_tint = mat.get_shader_parameter("tint_color")
				if raw_tint is Color:
					tint_col = raw_tint
				var raw_indices = mat.get_shader_parameter("active_indices")
				if raw_indices is Array or raw_indices is PackedInt32Array:
					for i in range(mini(active_count, raw_indices.size())):
						active_indices_list.append(int(raw_indices[i]))

	var status_badge := Label.new()
	status_badge.add_theme_font_size_override("font_size", 11)
	if is_tinted:
		status_badge.text = "TINTED"
		var badge_style := StyleBoxFlat.new()
		badge_style.bg_color = Color(tint_col.r, tint_col.g, tint_col.b, 0.25)
		badge_style.border_color = Color(tint_col.r, tint_col.g, tint_col.b, 0.85)
		badge_style.set_border_width_all(1)
		badge_style.set_corner_radius_all(8)
		badge_style.content_margin_left = 7
		badge_style.content_margin_right = 7
		badge_style.content_margin_top = 1
		badge_style.content_margin_bottom = 1
		status_badge.add_theme_stylebox_override("normal", badge_style)
		status_badge.add_theme_color_override("font_color", tint_col.lightened(0.45))
	else:
		status_badge.text = "Original"
		status_badge.add_theme_color_override("font_color", Color(0.58, 0.62, 0.70, 1.0))
	header.add_child(status_badge)

	var tex := GoosePaletteTint.resolve_texture(node)
	if tex != null:
		var size_lbl := Label.new()
		size_lbl.text = "%dx%d" % [tex.get_width(), tex.get_height()]
		size_lbl.add_theme_font_size_override("font_size", 11)
		size_lbl.add_theme_color_override("font_color", Color(0.68, 0.72, 0.80, 1.0))
		header.add_child(size_lbl)

	vbox.add_child(header)

	if is_tinted:
		var detail_row := HBoxContainer.new()
		detail_row.add_theme_constant_override("separation", 6)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(14, 14)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch.color = tint_col
		detail_row.add_child(swatch)

		var info_lbl := Label.new()
		if use_mod:
			var pal_name := mod_pal_path.get_file() if not mod_pal_path.is_empty() else "Layered Mod"
			info_lbl.text = "%s · %d%%" % [pal_name, roundi(tint_strength * 100.0)]
		else:
			info_lbl.text = "Indices %s · %d%%" % [str(active_indices_list), roundi(tint_strength * 100.0)]
		info_lbl.add_theme_font_size_override("font_size", 11)
		info_lbl.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92, 1.0))
		detail_row.add_child(info_lbl)
		vbox.add_child(detail_row)

	# Palette loader restricted to this texture's palette folder
	if tex != null:
		var mod_palettes := GoosePaletteGenerator.list_mod_palettes(tex)
		if not mod_palettes.is_empty():
			var pal_row := HBoxContainer.new()
			pal_row.add_theme_constant_override("separation", 6)

			var pal_option := OptionButton.new()
			pal_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pal_option.add_item("Load Palette...", 0)
			var selected_idx := 0
			for i in range(mod_palettes.size()):
				var p := mod_palettes[i]
				pal_option.add_item(p.get_file().get_basename(), i + 1)
				pal_option.set_item_metadata(i + 1, p)
				if p == mod_pal_path:
					selected_idx = i + 1
			pal_option.select(selected_idx)
			pal_option.item_selected.connect(func(idx: int) -> void:
				if idx <= 0 or not is_instance_valid(node):
					return
				var pal_path := str(pal_option.get_item_metadata(idx))
				if ResourceLoader.exists(pal_path):
					var mod_tex := load(pal_path) as Texture2D
					if mod_tex != null:
						GoosePaletteTint.apply_palette(node, mod_tex)
						EditorInterface.mark_scene_as_unsaved()
						EditorInterface.inspect_object(node)
			)
			pal_row.add_child(pal_option)
			vbox.add_child(pal_row)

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

	vbox.add_child(actions)
	panel.add_child(vbox)
	return panel
