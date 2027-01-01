## A sun that shines: looking into it, its whole face blazes, long rays stream off it,
## and its light falls on the cockpit. Laid over the view and under the cockpit.
class_name Glare
extends ColorRect

var space: Space
var view: SubViewport
var screen: Control
var light: SunLight
var _material := ShaderMaterial.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = preload("res://scripts/sun_blaze.gdshader")
	material = _material


func _process(_delta: float) -> void:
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
	# The edge of the face, found the same way as its middle.
	var across := dir.cross(Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT).normalized()
	var edge := _on_glass(space.into * dir.rotated(across, angle))
	var at := screen.position + spot * scale_
	var tint: Color = space._sun.light_color
	position = Vector2.ZERO
	size = get_viewport_rect().size
	visible = true
	_material.set_shader_parameter("at", at)
	_material.set_shader_parameter("disc", spot.distance_to(edge) * scale_.y)
	_material.set_shader_parameter("size", size)
	_material.set_shader_parameter("tint", tint)
	_material.set_shader_parameter("strength", strength)
	light.shine(at, tint, strength)


func _out() -> void:
	visible = false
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
