## A sun that shines: looking into it, its whole face blazes, long rays stream off it,
## and its light falls on the cockpit. Laid over the view and under the cockpit.
class_name Glare
extends TextureRect

## The shader draws in blocks this wide, so it is worked out once a block and blown up:
## the same picture for a sixteenth of the work.
const BLOCK := 4.0

var space: Space
var view: SubViewport
var screen: Control
var light: SunLight
var _material := ShaderMaterial.new()
var _small := SubViewport.new()
var _sheet := ColorRect.new()
var covered: Callable          ## whether a map hides it all


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = preload("res://scripts/sun_blaze.gdshader")
	_sheet.material = _material
	_small.disable_3d = true
	_small.transparent_bg = true
	_small.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_small.add_child(_sheet)
	add_child(_small)
	texture = _small.get_texture()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add
	visible = false


func _process(_delta: float) -> void:
	if covered.is_valid() and covered.call():
		_out()
		return
	var camera := space.camera
	var system := space.docking.system
	var kind: String = system.places.get("sun", {}).get("star_kind", "")
	# A black hole throws no light, nor does a star that never caught it, and a pulsar
	# lights the ship with its beam instead.
	if system.hole or kind == "BROWN_DWARF" or kind == "PULSAR":
		_out()
		return
	var sun := system.local("sun") - space.eye
	var dir := sun.normalized()
	var ahead := -camera.global_basis.z
	var angle := asin(minf(system.radius("sun") / sun.length(), 0.999))
	# How far the nose is off the nearest part of it: a face that fills the window is
	# still blazing when its middle has gone by.
	var off := maxf(ahead.angle_to(space.into * dir) - angle, 0.0)
	var strength := smoothstep(0.55, 0.98, cos(off))
	# Behind the ship there is nowhere on the glass to put it.
	if strength <= 0.0 or ahead.dot(space.into * dir) < 0.2 or _hidden(dir):
		_out()
		return
	strength *= smoothstep(0.2, 0.55, ahead.dot(space.into * dir))
	var scale_ := screen.size / Vector2(view.size)
	var spot := _on_glass(space.into * dir)
	var at := screen.position + spot * scale_
	var eye := camera.global_basis
	var middle := _on_glass(-eye.z)
	var focal := (_on_glass((eye.x - eye.z).normalized()).x - middle.x) * scale_.x
	var tint: Color = space._sun.light_color
	position = Vector2.ZERO
	var blocks := Vector2i((get_viewport_rect().size / BLOCK).ceil())
	size = Vector2(blocks) * BLOCK
	if _small.size != blocks:
		_small.size = blocks
		_sheet.size = Vector2(blocks)
	_small.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	visible = true
	_material.set_shader_parameter("at", at)
	_material.set_shader_parameter("middle", screen.position + middle * scale_)
	_material.set_shader_parameter("focal", focal)
	_material.set_shader_parameter("way", eye.inverse() * (space.into * dir))
	_material.set_shader_parameter("wide_angle", angle)
	_material.set_shader_parameter("size", size)
	_material.set_shader_parameter("tint", tint)
	_material.set_shader_parameter("strength", strength)
	light.shine(at, tint, strength)


func _out() -> void:
	visible = false
	_small.render_target_update_mode = SubViewport.UPDATE_DISABLED
	light.shine(Vector2.ZERO, Color.BLACK, 0.0)


func _on_glass(way: Vector3) -> Vector2:
	var camera := space.camera
	return camera.unproject_position(camera.global_position + way * 100.0 * maxf(camera.near, 1.0))


## Behind a world, behind the station, or out of sight from inside one.
func _hidden(dir: Vector3) -> bool:
	var docking := space.docking
	if docking.shape().within(space.eye - docking.mouth()):
		return true
	var system := docking.system
	for body: String in system.bodies():
		if body == "sun":
			continue
		var to := system.local(body) - space.eye
		var along := to.dot(dir)
		if along > 0.0 and (to - dir * along).length() < system.radius(body):
			return true
	if space.station.visible:
		var hull: Node3D = space.bulk[0]
		var to := hull.position - space.eye
		var along := to.dot(dir)
		if along > 0.0 and (to - dir * along).length() < hull.scale.x:
			return true
	return false
