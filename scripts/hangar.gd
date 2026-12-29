## The hangar, shown while docked: a pixel art room with people and things to tap.
class_name Hangar
extends Control

signal launch_pressed

## Where things are on art/hangar.png, in its own 360x780 pixels.
const SIGN := Rect2(117, 142, 126, 26)
const MECHANIC_HIT := Rect2(14, 376, 100, 156)
const CHIEF_HIT := Rect2(252, 372, 96, 164)
const SHIP_HIT := Rect2(84, 322, 164, 100)
const LAUNCH_HIT := Rect2(90, 694, 180, 54)
const TALK := Rect2(12, 566, 336, 112)

const MECHANIC := "RUE, MECHANIC"
const CHIEF := "OKORO, DOCK CHIEF"
const CHIEF_LINES := [
	["PIRATES HAVE BEEN WORKING THE", "ROCKS. THEY COME WHEN THEY SEE", "A SHIP ARM ITS GUNS."],
	["THE RINGS? OLD RACE COURSE.", "PILOTS STILL FLY IT FOR PRIDE."],
	["REQUEST DOCK BEFORE YOU COME", "IN, AND COME IN SLOW. I JUST", "PAINTED THAT DOOR."],
	["JOBS BOARD IS NOT UP YET.", "COME BACK ANOTHER DAY."],
]

var combat: Combat
var sound: Sound
var top_inset := 0.0
var speaker := ""
var lines: Array = []
var _chief_line := 0
var _time := 0.0
var _art: Texture2D = preload("res://art/hangar.png")


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open() -> void:
	visible = true
	_time = 0.0
	if combat.hull < 100.0 or combat.ammo < Combat.MISSILES:
		_say(MECHANIC, ["YOU BROUGHT HER BACK WITH", "HOLES. TAP ME AND I'LL", "PATCH HER UP."])
	else:
		_say(CHIEF, ["WELCOME TO KESTREL STATION.", "TAP AROUND, THEN LAUNCH WHEN", "YOU'RE READY."])
	queue_redraw()


func close() -> void:
	visible = false


func tick(delta: float) -> void:
	_time += delta
	# Fades in from black.
	modulate = Color.WHITE.darkened(clampf(1.0 - _time / 0.5, 0.0, 1.0))
	queue_redraw()


func art_scale() -> float:
	return size.x / Cockpit.ART.x


## Bottom aligned like the cockpit, so LAUNCH sits under the thumb on every phone.
func art_origin() -> Vector2:
	return Vector2(0, size.y - Cockpit.ART.y * art_scale())


func to_canvas(art: Vector2) -> Vector2:
	return art_origin() + art * art_scale()


func _say(who: String, what: Array) -> void:
	speaker = who
	lines = what


func press(at: Vector2) -> void:
	var art := (at - art_origin()) / art_scale()
	if LAUNCH_HIT.grow(8).has_point(art):
		Input.vibrate_handheld(60)
		launch_pressed.emit()
	elif MECHANIC_HIT.has_point(art):
		if combat.hull < 100.0 or combat.shield < 100.0 or combat.ammo < Combat.MISSILES:
			combat.repair()
			sound.play("repair")
			_say(MECHANIC, ["HULL PATCHED, SHIELDS UP,", "MISSILES RACKED. NO CHARGE,", "THIS TIME."])
			Input.vibrate_handheld(120)
		else:
			sound.play("click")
			_say(MECHANIC, ["NOTHING TO FIX. SHE'S IN", "BETTER SHAPE THAN I AM."])
	elif CHIEF_HIT.has_point(art):
		sound.play("click")
		_say(CHIEF, CHIEF_LINES[_chief_line % CHIEF_LINES.size()])
		_chief_line += 1
	elif SHIP_HIT.has_point(art):
		sound.play("click")
		_say("YOUR SHIP", ["HULL %d%%   SHIELD %d%%" % [ceili(combat.hull), ceili(combat.shield)],
			"MISSILES %d/%d" % [combat.ammo, Combat.MISSILES]])
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or _time < 0.4:
		return
	if event is InputEventScreenTouch and event.pressed:
		press(make_input_local(event).position)


func _draw() -> void:
	if combat == null:
		return
	var s := art_scale()
	draw_rect(Rect2(Vector2.ZERO, size), Holo.INK)
	draw_set_transform(art_origin(), 0.0, Vector2(s, s))
	draw_texture(_art, Vector2.ZERO)
	Pixel.centred(self, SIGN.get_center() - Vector2(0, 5), "MERIDIAN", 1, Holo.LIGHT)
	Pixel.centred(self, SIGN.get_center() + Vector2(0, 5), "COMBINE", 1, Holo.ORANGE)

	var top := clampf((top_inset - art_origin().y) / s, 0.0, 200.0)
	Pixel.plate(self, Rect2(92, top + 8, 176, 30), Color(Holo.GLASS, 0.9), Holo.BLUE, Holo.DIM)
	Pixel.centred(self, Vector2(180, top + 18), Docking.NAME, 1, Holo.LIGHT)
	Pixel.centred(self, Vector2(180, top + 29), "HANGAR", 1, Holo.ORANGE)

	# A bobbing marker over everything that answers a tap.
	var bob := roundf(sin(_time * 4.0) * 2.0)
	for mark in [[Vector2(65, 372), Holo.GREEN], [Vector2(289, 368), Holo.CYAN], [Vector2(172, 318), Holo.ORANGE]]:
		var at: Vector2 = mark[0] + Vector2(0, bob)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-6, -8), at + Vector2(6, -8), at + Vector2(0, 0)]), mark[1])

	Pixel.plate(self, TALK, Color(Holo.GLASS, 0.93), Holo.BLUE, Holo.DIM)
	Pixel.text(self, TALK.position + Vector2(10, 10), speaker, 1, Holo.ORANGE)
	draw_rect(Rect2(TALK.position + Vector2(10, 22), Vector2(TALK.size.x - 20, 1)), Holo.DIM)
	for i in lines.size():
		Pixel.text(self, TALK.position + Vector2(10, 34 + i * 18), lines[i], 1, Holo.CREAM)

	Pixel.plate(self, LAUNCH_HIT.grow(3), Holo.INK, Holo.DIM, Holo.INK)
	Pixel.plate(self, LAUNCH_HIT, Color("#b8551a"), Color("#ffb340"), Color("#5a2408"))
	Pixel.centred(self, LAUNCH_HIT.get_center(), "LAUNCH", 3, Holo.CREAM)
