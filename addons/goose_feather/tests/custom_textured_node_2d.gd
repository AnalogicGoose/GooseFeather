@tool
class_name CustomTexturedNode2D
extends Node2D

@export var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()

@export var draw_size: Vector2 = Vector2(64, 64):
	set(value):
		draw_size = value
		queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func _draw() -> void:
	if texture != null:
		draw_texture_rect(texture, Rect2(Vector2.ZERO, draw_size), false)
