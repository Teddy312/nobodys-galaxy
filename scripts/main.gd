extends Node

## The 3D view is drawn small and scaled up, for chunky late-90s pixels.
const RETRO_WIDTH := 360   ## the same pixel size as the cockpit picture

var flight := Flight.new()
var tuning := Tuning.new()
var space := Space.new()
var controls := Controls.new()

var _view := SubViewport.new()
var _screen := TextureRect.new()


func _ready() -> void:
	tuning.apply(flight)
	_view.add_child(space)
	add_child(_view)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	var layer := CanvasLayer.new()
	add_child(layer)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(back)
	_screen.texture = _view.get_texture()
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_screen)

	controls.flight = flight
	controls.tuning = tuning
	controls.space = space
	layer.add_child(controls)

	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	controls.size = size
	var view := controls.view_rect()
	_screen.position = view.position
	_screen.size = view.size
	_view.size = Vector2i(RETRO_WIDTH, roundi(RETRO_WIDTH * view.size.y / view.size.x))
	# Keep the readouts below a camera notch.
	var screen := DisplayServer.screen_get_size()
	var safe := DisplayServer.get_display_safe_area()
	var inset: float = safe.position.y * size.y / screen.y if OS.has_feature("mobile") and screen.y > 0 else 0.0
	if not is_equal_approx(inset, controls.top_inset):
		controls.top_inset = inset


func _physics_process(delta: float) -> void:
	var before := flight.position
	flight.step(delta)
	if space.advance(flight, before, delta):
		if controls.flash <= 0.0:
			Input.vibrate_handheld(60)
		controls.flash = 1.0
	controls.flash = maxf(controls.flash - delta * 2.5, 0.0)
	controls.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		controls.release_all()
