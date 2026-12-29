## The station menu, shown over the console while parked. You stay in the cockpit,
## and the hangar carries on outside the window.
class_name StationMenu
extends Control

signal launch_pressed

## In the cockpit picture's own 360x780 pixels.
const PANEL := Rect2(14, 456, 332, 262)
const TALK := Rect2(20, 482, 320, 66)
const BUTTONS := ["MECHANIC", "DOCK CHIEF", "MARKET", "JOB BOARD", "BAR", "YOUR SHIP"]
const LAUNCH_HIT := Rect2(90, 668, 180, 42)

const MECHANIC := "RUE, MECHANIC"
const CHIEF := "OKORO, DOCK CHIEF"
const CHIEF_LINES := [
	["PIRATES HAVE BEEN WORKING THE", "ROCKS. THEY COME WHEN THEY SEE", "A SHIP ARM ITS GUNS."],
	["THE RINGS? OLD RACE COURSE.", "PILOTS STILL FLY IT FOR PRIDE."],
	["REQUEST DOCK BEFORE YOU COME", "IN, AND COME IN SLOW. I JUST", "PAINTED THAT DOOR."],
]

var combat: Combat
var sound: Sound
var docking: Docking
var speaker := ""
var lines: Array = []
var _chief_line := 0
var _time := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func button_rect(i: int) -> Rect2:
	@warning_ignore("integer_division")
	return Rect2(20 + (i % 2) * 164, 556 + (i / 2) * 36, 156, 30)


func open() -> void:
	visible = true
	_time = 0.0
	if combat.hull < 100.0 or combat.ammo < Combat.MISSILES:
		_say(MECHANIC, ["YOU BROUGHT HER BACK WITH", "HOLES. TAP MECHANIC AND I'LL", "PATCH HER UP."])
	else:
		_say(CHIEF, ["WELCOME TO KESTREL STATION.", "YOU'RE ON PAD %02d. LAUNCH" % (docking.pad + 1), "WHEN YOU'RE READY."])
	queue_redraw()


func close() -> void:
	visible = false


func tick(delta: float) -> void:
	_time += delta
	modulate.a = clampf(_time / 0.3, 0.0, 1.0)
	queue_redraw()


func art_scale() -> float:
	return size.x / Cockpit.ART.x


func art_origin() -> Vector2:
	return Vector2(0, size.y - Cockpit.ART.y * art_scale())


func to_canvas(art: Vector2) -> Vector2:
	return art_origin() + art * art_scale()


func _say(who: String, what: Array) -> void:
	speaker = who
	lines = what


func press(at: Vector2) -> void:
	var art := (at - art_origin()) / art_scale()
	if LAUNCH_HIT.grow(6).has_point(art):
		Input.vibrate_handheld(60)
		launch_pressed.emit()
		return
	for i in BUTTONS.size():
		if button_rect(i).grow(2).has_point(art):
			_choose(BUTTONS[i])
	queue_redraw()


func _choose(what: String) -> void:
	match what:
		"MECHANIC":
			if combat.hull < 100.0 or combat.shield < 100.0 or combat.ammo < Combat.MISSILES:
				combat.repair()
				sound.play("repair")
				_say(MECHANIC, ["HULL PATCHED, SHIELDS UP,", "MISSILES RACKED. NO CHARGE,", "THIS TIME."])
				Input.vibrate_handheld(120)
			else:
				sound.play("click")
				_say(MECHANIC, ["NOTHING TO FIX. SHE'S IN", "BETTER SHAPE THAN I AM."])
		"DOCK CHIEF":
			sound.play("click")
			_say(CHIEF, CHIEF_LINES[_chief_line % CHIEF_LINES.size()])
			_chief_line += 1
		"YOUR SHIP":
			sound.play("click")
			_say("YOUR SHIP", ["HULL %d%%   SHIELD %d%%" % [ceili(combat.hull), ceili(combat.shield)],
				"MISSILES %d/%d" % [combat.ammo, Combat.MISSILES]])
		_:
			sound.play("click")
			_say(what, ["NOT OPEN IN THIS TEST.", "TRADING AND JOBS COME", "IN THE NEXT BUILD."])


func _input(event: InputEvent) -> void:
	if not visible or _time < 0.4:
		return
	if event is InputEventScreenTouch and event.pressed:
		press(make_input_local(event).position)


func _draw() -> void:
	if combat == null:
		return
	var s := art_scale()
	draw_set_transform(art_origin(), 0.0, Vector2(s, s))
	Pixel.plate(self, PANEL, Color(Holo.INK, 0.94), Holo.BLUE, Holo.DIM)
	Pixel.text(self, PANEL.position + Vector2(8, 9), Docking.NAME, 1, Holo.LIGHT)
	var where := "PAD %02d" % (docking.pad + 1)
	Pixel.text(self, Vector2(PANEL.end.x - 8 - Pixel.width(where, 1), PANEL.position.y + 9), where, 1, Holo.ORANGE)

	Pixel.plate(self, TALK, Holo.GLASS, Holo.DIM, Holo.INK)
	Pixel.text(self, TALK.position + Vector2(8, 7), speaker, 1, Holo.ORANGE)
	for i in lines.size():
		Pixel.text(self, TALK.position + Vector2(8, 22 + i * 14), lines[i], 1, Holo.CREAM)

	for i in BUTTONS.size():
		var r := button_rect(i)
		var later: bool = BUTTONS[i] in ["MARKET", "JOB BOARD", "BAR"]
		Pixel.plate(self, r, Holo.GLASS, Holo.DIM if later else Holo.BLUE, Holo.INK)
		Pixel.centred(self, r.get_center(), BUTTONS[i], 1, Holo.BLUE if later else Holo.LIGHT)

	Pixel.plate(self, LAUNCH_HIT, Color("#b8551a"), Color("#ffb340"), Color("#5a2408"))
	Pixel.centred(self, LAUNCH_HIT.get_center(), "LAUNCH", 3, Holo.CREAM)

	# A frame counter, to judge how this test runs on the phone.
	var fps := "%d FPS  %d SHIPS MOVING" % [Engine.get_frames_per_second(), docking.traffic.moving()]
	var top := Vector2(180, maxf(-art_origin().y / s, 0.0) + 56)
	Pixel.plate(self, Rect2(top - Vector2(84, 9), Vector2(168, 18)), Color(Holo.GLASS, 0.75), Holo.DIM, Holo.INK)
	Pixel.centred(self, top, fps, 1, Holo.GREEN)
