@tool
extends Control
## Practical runtime & editor use cases for Goose Feather:
## 1) RPG Equipment / Inventory GUI menu with live elemental theme switching.
## 2) Animated sprite & enemy variant tinting from single base textures.

const CAMPFIRE_SHEET := preload("res://assets/sprites/props/campfire_16x16.png")

@onready var _slot_staff: TextureRect = $Center/MainVBox/GuiCard/GuiVBox/SlotsRow/StaffSlot/Icon
@onready var _slot_sword: TextureRect = $Center/MainVBox/GuiCard/GuiVBox/SlotsRow/SwordSlot/Icon
@onready var _slot_shield: TextureRect = $Center/MainVBox/GuiCard/GuiVBox/SlotsRow/ShieldSlot/Icon
@onready var _slot_potion: TextureRect = $Center/MainVBox/GuiCard/GuiVBox/SlotsRow/PotionSlot/Icon

@onready var _btn_reset: Button = $Center/MainVBox/GuiCard/GuiVBox/ThemeButtons/ResetBtn
@onready var _btn_fire: Button = $Center/MainVBox/GuiCard/GuiVBox/ThemeButtons/FireBtn
@onready var _btn_ice: Button = $Center/MainVBox/GuiCard/GuiVBox/ThemeButtons/IceBtn
@onready var _btn_poison: Button = $Center/MainVBox/GuiCard/GuiVBox/ThemeButtons/PoisonBtn
@onready var _btn_arcane: Button = $Center/MainVBox/GuiCard/GuiVBox/ThemeButtons/ArcaneBtn

@onready var _fire_normal: AnimatedSprite2D = $Center/MainVBox/AnimCard/AnimVBox/FiresRow/FireNormal/Sprite
@onready var _fire_blue: AnimatedSprite2D = $Center/MainVBox/AnimCard/AnimVBox/FiresRow/FireBlue/Sprite
@onready var _fire_green: AnimatedSprite2D = $Center/MainVBox/AnimCard/AnimVBox/FiresRow/FireGreen/Sprite
@onready var _fire_purple: AnimatedSprite2D = $Center/MainVBox/AnimCard/AnimVBox/FiresRow/FirePurple/Sprite

@onready var _enemy_normal: TextureRect = $Center/MainVBox/AnimCard/AnimVBox/EnemiesRow/EnemyNormal/Icon
@onready var _enemy_fire: TextureRect = $Center/MainVBox/AnimCard/AnimVBox/EnemiesRow/EnemyFire/Icon
@onready var _enemy_ice: TextureRect = $Center/MainVBox/AnimCard/AnimVBox/EnemiesRow/EnemyIce/Icon


func _ready() -> void:
	_setup_animations()
	_setup_enemies()
	_connect_buttons()
	apply_gui_theme(Color(0.15, 0.75, 1.0, 1.0), 0.90)


func _connect_buttons() -> void:
	_btn_reset.pressed.connect(func() -> void:
		for icon in [_slot_staff, _slot_sword, _slot_shield, _slot_potion]:
			GoosePaletteTint.clear_tint(icon)
	)
	_btn_fire.pressed.connect(func() -> void:
		apply_gui_theme(Color(1.0, 0.30, 0.12, 1.0), 0.90)
	)
	_btn_ice.pressed.connect(func() -> void:
		apply_gui_theme(Color(0.20, 0.80, 1.0, 1.0), 0.90)
	)
	_btn_poison.pressed.connect(func() -> void:
		apply_gui_theme(Color(0.25, 0.92, 0.35, 1.0), 0.90)
	)
	_btn_arcane.pressed.connect(func() -> void:
		apply_gui_theme(Color(0.75, 0.30, 1.0, 1.0), 0.90)
	)


## Applies an elemental tint across the RPG inventory icons, targeting only gem/blade/liquid indices.
func apply_gui_theme(tint: Color, strength: float) -> void:
	GoosePaletteTint.set_tint(_slot_staff, [1, 2], tint, strength)
	GoosePaletteTint.set_tint(_slot_sword, [1, 2], tint, strength)
	GoosePaletteTint.set_tint(_slot_shield, [1, 2], tint, strength)
	GoosePaletteTint.set_tint(_slot_potion, [1, 2, 3], tint, strength)


func _setup_animations() -> void:
	var frames := SpriteFrames.new()
	frames.set_animation_speed(&"default", 8.0)
	frames.set_animation_loop(&"default", true)

	var frame_w := CAMPFIRE_SHEET.get_width() / 4.0
	var frame_h := float(CAMPFIRE_SHEET.get_height())
	for i in range(4):
		var atlas := AtlasTexture.new()
		atlas.atlas = CAMPFIRE_SHEET
		atlas.region = Rect2(i * frame_w, 0.0, frame_w, frame_h)
		frames.add_frame(&"default", atlas)

	var anim_colors := GoosePaletteExtractor.extract_colors(CAMPFIRE_SHEET)
	var anim_palette := GoosePaletteGenerator.generate_texture(anim_colors)

	for fire in [_fire_normal, _fire_blue, _fire_green, _fire_purple]:
		fire.sprite_frames = frames
		fire.play(&"default")

	GoosePaletteTint.set_tint(_fire_blue, [0, 1, 2], Color(0.15, 0.78, 1.0, 1.0), 0.92, 0.045, anim_palette)
	GoosePaletteTint.set_tint(_fire_green, [0, 1, 2], Color(0.25, 0.95, 0.38, 1.0), 0.92, 0.045, anim_palette)
	GoosePaletteTint.set_tint(_fire_purple, [0, 1, 2], Color(0.78, 0.30, 1.0, 1.0), 0.92, 0.045, anim_palette)


func _setup_enemies() -> void:
	GoosePaletteTint.set_tint(_enemy_fire, [1, 2, 3], Color(1.0, 0.35, 0.15, 1.0), 0.88)
	GoosePaletteTint.set_tint(_enemy_ice, [1, 2, 3], Color(0.25, 0.85, 1.0, 1.0), 0.88)
