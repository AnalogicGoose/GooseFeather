@tool
extends EditorPlugin
## Main EditorPlugin entry point for Goose Feather.
## Registers the Palette Dock and the Inspector integration for 2D/3D textured nodes.

const PLUGIN_NAME := "Goose Feather"
const DOCK_SCENE_PATH := "res://addons/goose_feather/editor/palette_dock.tscn"
const TEST_TEXTURE_PATH := "res://assets/sprites/weapons/wpn_staff_blue.png"
const PALETTE_OUTPUT_PATH := "res://assets/palettes/weapons/wpn_staff_blue_palette.png"

const PALETTE_EXTRACTOR = preload("res://addons/goose_feather/core/palette_extractor.gd")
const PALETTE_DATA = preload("res://addons/goose_feather/core/palette_data.gd")
const PALETTE_GENERATOR = preload("res://addons/goose_feather/core/palette_generator.gd")
const INSPECTOR_PLUGIN_SCRIPT = preload("res://addons/goose_feather/editor/palette_inspector_plugin.gd")

var _dock: Control
var _inspector_plugin: EditorInspectorPlugin


func _enter_tree() -> void:
	print("%s: Plugin enabled." % PLUGIN_NAME)
	_setup_dock()
	_setup_inspector_plugin()

func _exit_tree() -> void:
	_teardown_inspector_plugin()
	_teardown_dock()
	print("%s: Plugin disabled." % PLUGIN_NAME)

func _setup_dock() -> void:
	if _dock != null:
		return
	
	if not ResourceLoader.exists(DOCK_SCENE_PATH):
		push_error("%s: Dock scene not found at %s" % [PLUGIN_NAME, DOCK_SCENE_PATH])
		return
	
	var packed_scene := load(DOCK_SCENE_PATH) as PackedScene
	if packed_scene == null:
		push_error("%s: Failed to load dock scene." % PLUGIN_NAME)
		return
	
	_dock = packed_scene.instantiate() as Control
	if _dock == null:
		push_error("%s: Dock root must inherit from Control." % PLUGIN_NAME)
		return
	
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)

func _teardown_dock() -> void:
	if _dock == null:
		return
	
	remove_control_from_docks(_dock)
	_dock.queue_free()
	_dock = null


func _setup_inspector_plugin() -> void:
	if _inspector_plugin != null:
		return
	_inspector_plugin = INSPECTOR_PLUGIN_SCRIPT.new()
	_inspector_plugin.open_node_requested.connect(_on_inspector_open_node)
	_inspector_plugin.clear_node_tint_requested.connect(_on_inspector_clear_tint)
	add_inspector_plugin(_inspector_plugin)


func _teardown_inspector_plugin() -> void:
	if _inspector_plugin == null:
		return
	remove_inspector_plugin(_inspector_plugin)
	_inspector_plugin = null


func _on_inspector_open_node(target_node: Node) -> void:
	if _dock == null or not is_instance_valid(target_node):
		return
	if _dock.has_method("load_from_node"):
		_dock.call("load_from_node", target_node)
	_focus_dock_tab()


func _focus_dock_tab() -> void:
	var child: Control = _dock
	var parent: Node = _dock.get_parent()
	while parent != null:
		if parent is TabContainer:
			var tabs := parent as TabContainer
			var tab_idx := tabs.get_tab_idx_from_control(child)
			if tab_idx >= 0:
				tabs.current_tab = tab_idx
			break
		if parent is Control:
			child = parent as Control
		parent = parent.get_parent()


func _on_inspector_clear_tint(target_node: Node) -> void:
	if not is_instance_valid(target_node):
		return
	GoosePaletteTint.clear_tint(target_node)
	target_node.notify_property_list_changed()
	EditorInterface.mark_scene_as_unsaved()
	EditorInterface.inspect_object(target_node)

## Tests the complete palette generation pipeline without mounting the dock.
func _test_palette_pipeline() -> void:
	if not ResourceLoader.exists(TEST_TEXTURE_PATH):
		push_warning("%s: Test texture not found: %s" % [PLUGIN_NAME, TEST_TEXTURE_PATH])
		return
	
	var texture := load(TEST_TEXTURE_PATH) as Texture2D
	if texture == null:
		push_error("%s: Failed to load test texture." % PLUGIN_NAME)
		return
	
	var colors: Array[Color] = PALETTE_EXTRACTOR.extract_colors(texture)
	if colors.is_empty():
		push_error("%s: No opaque colors were extracted." % PLUGIN_NAME)
		return
	
	var palette = PALETTE_DATA.new()
	palette.set_palette(texture, colors)
	
	var generated_texture: ImageTexture = PALETTE_GENERATOR.generate_texture(palette.colors)
	if generated_texture == null:
		push_error("%s: Palette generation failed." % PLUGIN_NAME)
		return
	
	palette.palette_texture = generated_texture
	
	var save_result: Error = PALETTE_GENERATOR.save_palette(palette.colors, PALETTE_OUTPUT_PATH)
	if save_result != OK:
		push_error("%s: Palette saving failed: %s" % [PLUGIN_NAME, error_string(save_result)])
		return
	
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	
	print("%s: Test palette saved to %s" % [PLUGIN_NAME, PALETTE_OUTPUT_PATH])
