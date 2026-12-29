extends Node

## The 3D view is drawn small and scaled up, for chunky late-90s pixels.
const RETRO_WIDTH := 360   ## the same pixel size as the cockpit picture

var flight := Flight.new()
var tuning := Tuning.new()
var space := Space.new()
var combat := Combat.new()
var combat_view := CombatView.new()
var controls := Controls.new()
var docking := Docking.new()
var hangar := Hangar.new()
var sound := Sound.new()
var docked := false

var _view := SubViewport.new()
var _screen := TextureRect.new()


func _ready() -> void:
	add_child(sound)
	tuning.apply(flight)
	_volumes()
	controls.sound = sound
	hangar.sound = sound
	_view.add_child(space)
	space.add_child(combat_view)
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
	controls.combat = combat
	controls.docking = docking
	layer.add_child(controls)
	hangar.combat = combat
	hangar.launch_pressed.connect(launch)
	layer.add_child(hangar)

	get_viewport().size_changed.connect(_layout)
	_layout()
	# A new game starts in the hangar.
	dock()


func _volumes() -> void:
	sound.effects_volume = tuning.values["sound"] / 10.0
	sound.music_volume = tuning.values["music"] / 10.0


func dock() -> void:
	controls.release_all()
	controls.set_armed(false)
	combat.leave()
	controls.flash = 0.0
	controls.damage.clear()
	sound.engine(false, 0.0, 0.0, false)
	sound.mood = "hangar"
	docked = true
	controls.active = false
	controls.visible = false
	_screen.visible = false
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hangar.open()


func launch() -> void:
	docked = false
	sound.play("launch")
	sound.mood = "flight"
	docking.launch(flight)
	controls.active = true
	controls.visible = true
	controls.tuning_open = false
	_screen.visible = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	hangar.close()
	space.turn_station(docking)
	space.advance(flight, flight.position, 0.0)
	combat.say("CLEAR OF %s" % Docking.NAME)


func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	controls.size = size
	hangar.size = size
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
		hangar.top_inset = inset


func _physics_process(delta: float) -> void:
	if docked:
		hangar.tick(delta)
		return
	controls.tick(delta)
	_volumes()
	# Two pips in the engines is the handling you set in TUNE.
	flight.boost = 0.7 + 0.15 * controls.power[2]
	var before := flight.position
	if docking.gliding < 0.0:
		flight.step(delta)
	var bump := docking.step(delta, flight)
	space.turn_station(docking)
	match bump:
		"docked":
			sound.play("dock")
			dock()
			return
		"bumped", "shut", "fast":
			if controls.flash <= 0.0:
				Input.vibrate_handheld(60)
				sound.play("bump")
				if bump != "bumped":
					sound.play("deny")
				if bump == "shut":
					combat.say("REQUEST DOCK FIRST")
				elif bump == "fast":
					combat.say("TOO FAST TO DOCK")
			controls.flash = maxf(controls.flash, 0.6)
	# The view dims as the bay swallows the ship.
	_screen.modulate = Color.WHITE.darkened(clampf(docking.gliding / Docking.GLIDE_TIME * 1.6 - 0.6, 0.0, 1.0))
	controls.modulate = _screen.modulate
	var ring := space.next_ring
	if space.advance(flight, before, delta):
		if controls.flash <= 0.0:
			Input.vibrate_handheld(60)
			sound.play("bump")
			controls.damage.shake(5.0)
		controls.flash = 1.0
	# The fight waits while the tuning panel is open.
	if not controls.tuning_open and docking.gliding < 0.0:
		combat.step(delta, flight, controls.firing, controls.power, space.obstacles())
		combat_view.advance(combat, delta, flight.position)
		_feel()
	if space.next_ring != ring:
		sound.play("ring")
	sound.mood = "fight" if combat.fighting() else "flight"
	sound.engine(not controls.tuning_open, flight.velocity.length() / flight.top_speed, flight.throttle, flight.drifting)
	controls.damage.tick(delta, combat, sound)
	space.camera.transform.basis *= controls.damage.camera_shake()
	controls.flash = maxf(controls.flash - delta * 2.5, 0.0)
	controls.queue_redraw()


## The phone, the speakers and the cockpit react to what happened in the fight.
func _feel() -> void:
	for event in combat.events:
		# Things further off sound quieter.
		var near := clampf(1.0 - event[1].distance_to(flight.position) / 700.0, 0.15, 1.0)
		match event[0]:
			"shot":
				sound.play("gun", 1.0, randf_range(0.94, 1.06))
				controls.damage.muzzle = 1.0
			"pirate_shot":
				sound.play("enemy_gun", near * near, randf_range(0.9, 1.1))
			"missile":
				sound.play("missile")
				controls.damage.shake(2.0)
			"spark":
				sound.play("spark", near, randf_range(0.85, 1.15))
			"blast":
				sound.play("blast", near)
			"boom":
				sound.play("boom", maxf(near, 0.4))
				controls.damage.shake(7.0 * near * near)
				Input.vibrate_handheld(80)
			"wave":
				sound.play("warning")
			"hit":
				var through: bool = event[2]
				controls.damage.hit(event[1], through)
				sound.play("hull_hit" if through else "shield_hit", 1.0, randf_range(0.92, 1.08))
				if through:
					controls.flash = maxf(controls.flash, 0.55)
				Input.vibrate_handheld(45 if through else 25)
			"shield_down":
				sound.play("shield_down")
			"lost":
				sound.play("lost")
				controls.damage.lose()
				controls.flash = 1.5
				Input.vibrate_handheld(400)
				flight.velocity = Vector3.ZERO
	combat.events.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		controls.release_all()
