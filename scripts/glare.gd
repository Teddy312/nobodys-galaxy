## The dazzle of looking into the sun: a wide bloom, a streak and a few spots on
## the glass, laid over the view and under the cockpit.
class_name Glare
extends Control

var space: Space
var view: SubViewport
var screen: Control
var _halo: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_halo = Glow._halo_texture()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var camera := space.camera
	# A black hole throws no flare.
	# Nor does a star that never caught light.
	if space.docking.system.hole or space.docking.system.places.get("sun", {}).get("star_kind", "") == "BROWN_DWARF":
		return
	var sun := space.docking.system.local("sun") - space.eye
	var dir := sun.normalized()
	var facing := -camera.global_basis.z.dot(space.into * dir)
	if facing < 0.55 or _hidden(dir):
		return
	var at := screen.position + camera.unproject_position(camera.global_position + space.into * dir * 100.0 * maxf(camera.near, 1.0)) * (screen.size / Vector2(view.size))
	var strength := smoothstep(0.55, 0.98, facing)
	var tint: Color = space._sun.light_color
	var wide := screen.size.x
	_spot(at, Vector2.ONE * wide * 1.5, Color(tint, 0.20 * strength))
	_spot(at, Vector2.ONE * wide * 0.5, Color(tint, 0.55 * strength))
	_spot(at, Vector2(wide * 1.9, wide * 0.035), Color(tint, 0.55 * strength))
	_spot(at, Vector2(wide * 0.03, wide * 0.7), Color(tint, 0.30 * strength))
	var through := screen.position + screen.size / 2.0 - at
	for spot: Array in [[0.55, 0.07, Color(0.4, 0.7, 1.0)], [1.25, 0.14, Color(0.5, 1.0, 0.7)], [1.6, 0.05, Color(1.0, 0.6, 0.4)], [2.1, 0.22, Color(0.6, 0.5, 1.0)]]:
		_spot(at + through * spot[0], Vector2.ONE * wide * spot[1], Color(spot[2], 0.11 * strength))


func _spot(at: Vector2, size_: Vector2, color: Color) -> void:
	draw_texture_rect(_halo, Rect2(at - size_ / 2.0, size_), false, color)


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
