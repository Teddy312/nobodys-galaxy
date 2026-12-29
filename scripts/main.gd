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
var hangar := StationMenu.new()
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
	space.docking = docking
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
	hangar.docking = docking
	hangar.launch_pressed.connect(launch)
	layer.add_child(hangar)

	get_viewport().size_changed.connect(_layout)
	_layout()
	# A new game starts parked in the hangar.
	dock()


func _volumes() -> void:
	sound.effects_volume = tuning.values["sound"] / 10.0
	sound.music_volume = tuning.values["music"] / 10.0


## Parked on a pad: the station menu opens, and the hangar carries on outside.
func dock() -> void:
	docking.park(flight)
	_parked()


func _parked() -> void:
	_station_takes_over()
	docked = true
	hangar.open()
	_look(0.0)


## The pad lets go; the ship is yours again once it has lifted clear.
func launch() -> void:
	if docking.phase != Docking.Phase.PARKED:
		return
	docked = false
	sound.play("launch")
	docking.release(flight)
	hangar.close()
	combat.say("PAD RELEASED")


## Guns away and hands off: the station does not allow either.
func _station_takes_over() -> void:
	controls.release_all()
	controls.tuning_open = false
	controls.set_armed(false)
	combat.leave()
	controls.damage.clear()
	controls.flash = 0.0


func _look(delta: float) -> void:
	space.station.update(delta)
	space.advance(flight, flight.position, delta)
	controls.queue_redraw()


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


func _physics_process(delta: float) -> void:
	controls.tick(delta)
	_volumes()
	controls.active = docking.phase == Docking.Phase.FREE
	if docking.phase != Docking.Phase.FREE:
		_station_step(delta)
		return
	# Two pips in the engines is the handling you set in TUNE.
	flight.boost = 0.7 + 0.15 * controls.power[2]
	var before := flight.position
	flight.step(delta)
	var bump := docking.step(delta, flight)
	match bump:
		"taken":
			_station_takes_over()
			sound.play("cleared")
			combat.say("STATION HAS CONTROL")
		"exited":
			combat.say("CLEAR OF %s" % Docking.NAME)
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
	space.station.update(delta)
	var ring := space.next_ring
	if space.advance(flight, before, delta):
		if controls.flash <= 0.0:
			Input.vibrate_handheld(60)
			sound.play("bump")
			controls.damage.shake(5.0)
		controls.flash = 1.0
	if docking.inside:
		# No fighting indoors, and pirates do not follow you in.
		if combat.fighting() or combat.countdown >= 0.0 or controls.armed:
			controls.set_armed(false)
			combat.leave()
		combat.fade_message(delta)
	elif not controls.tuning_open:
		# The fight waits while the tuning panel is open.
		combat.step(delta, flight, controls.firing, controls.power, space.obstacles())
		combat_view.advance(combat, delta, flight.position)
		_feel()
	if space.next_ring != ring:
		sound.play("ring")
	sound.mood = "hangar" if docking.inside else ("fight" if combat.fighting() else "flight")
	sound.engine(not controls.tuning_open, flight.velocity.length() / flight.top_speed, flight.throttle, flight.drifting)
	controls.damage.tick(delta, combat, sound)
	space.camera.transform.basis *= controls.damage.camera_shake()
	controls.flash = maxf(controls.flash - delta * 2.5, 0.0)
	controls.queue_redraw()


## Landing, parked and lifting off: the station is in charge.
func _station_step(delta: float) -> void:
	match docking.step(delta, flight):
		"docked":
			sound.play("dock")
			Input.vibrate_handheld(150)
			_parked()
		"released":
			sound.play("cleared")
			combat.say("FLY OUT WHEN READY")
	sound.mood = "hangar"
	var moving := docking.phase != Docking.Phase.PARKED
	sound.engine(moving, 0.25, 0.3, false)
	combat.fade_message(delta)
	combat_view.advance(combat, delta, flight.position)
	if docking.phase == Docking.Phase.PARKED:
		hangar.tick(delta)
	_look(delta)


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
