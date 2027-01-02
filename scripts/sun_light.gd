## Sunlight on the cockpit: its picture drawn once more, adding light, moving with it.
class_name SunLight
extends Control

var controls: Controls
var _material := ShaderMaterial.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_material.shader = preload("res://scripts/sun_light.gdshader")
	material = _material
	visible = false


## `at` is where the sun is on the canvas; `strength` 0 puts the light out.
func shine(at: Vector2, tint: Color, strength: float) -> void:
	visible = strength > 0.0 and controls.active and not controls.tuning_open
	if not visible:
		return
	_material.set_shader_parameter("at", at)
	_material.set_shader_parameter("wide", controls.size.x)
	_material.set_shader_parameter("tint", tint)
	_material.set_shader_parameter("amount", strength)
	queue_redraw()


func _draw() -> void:
	controls.draw_picture(self)
	controls.draw_handle(self)
