## A city or a mining camp on the ground, built as one mesh each for walls and for
## lit windows. It stands round a clear landing pad in the middle. Every building is
## also handed back as a box, so a ship cannot fly through it.
##
## Built flat, with +Y up and the pad at the middle.
class_name Town
extends RefCounted

const CITY_RADIUS := 750.0
const CAMP_RADIUS := 220.0
const PAD := 45.0          ## half the width of the pad

## wall, trim, roof and window colours of each culture
const STYLE := {
	Faction.Culture.MANDATE: ["#d8cfb8", "#b08a3e", "#97283a", "#ffc766"],
	Faction.Culture.COMBINE: ["#8a93a6", "#4a5a7a", "#d9742a", "#8fe0ff"],
	Faction.Culture.CLANS: ["#8a5a44", "#4e4240", "#c28a30", "#ffb050"],
	Faction.Culture.CHOIR: ["#e4e2ee", "#8a78b0", "#5a4a86", "#d8c8ff"],
	Faction.Culture.ACCORD: ["#9aaa7a", "#7a5a3a", "#3f7a4a", "#f0ffb0"],
}


static var _texture: Texture2D


## Panels a few metres across, in the game's pixel finish.
static func _plates() -> Texture2D:
	if _texture == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 12
		var image := Image.create(16, 16, false, Image.FORMAT_RGB8)
		for y in 16:
			for x in 16:
				var v := rng.randf_range(0.86, 1.0) * (0.78 if y % 8 == 0 or x % 8 == 0 else 1.0)
				image.set_pixel(x, y, Color(v, v, v))
		image.generate_mipmaps()
		_texture = ImageTexture.create_from_image(image)
	return _texture


static func radius_of(city: bool) -> float:
	return CITY_RADIUS if city else CAMP_RADIUS


## {"node": Node3D, "boxes": Array of [middle, half]}
## `now` is how the port stands: the works it has, which a camp takes its shape from and
## a city its size, and how badly it has been raided.
static func build(city: bool, faction: int, number: int, now := {}) -> Dictionary:
	var style: Array = STYLE.get(faction, STYLE[Faction.Culture.COMBINE]).map(func(c: String) -> Color: return Color(c))
	var wall: Color = style[0]
	var trim: Color = style[1]
	var roof: Color = style[2]
	var glow: Color = style[3]
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var solid := MeshKit.new(24.0)
	var lit := MeshKit.new()
	var boxes: Array = []
	var block := func(at: Vector3, size: Vector3, colour: Color) -> void:
		solid.box(at + Vector3(0, size.y / 2.0, 0), size, colour)
		boxes.append([at + Vector3(0, size.y / 2.0, 0), size / 2.0])

	# The pad: a slab with a border and lamps.
	solid.box(Vector3(0, 0.5, 0), Vector3(PAD * 2.4, 1.0, PAD * 2.4), Color("#55565e"))
	solid.box(Vector3(0, 1.1, 0), Vector3(PAD * 1.5, 0.4, PAD * 1.5), Color("#6e6f78"))
	for s: float in [-1.0, 1.0]:
		solid.box(Vector3(s * PAD, 1.3, 0), Vector3(3, 0.5, PAD * 2.0), roof)
		solid.box(Vector3(0, 1.3, s * PAD), Vector3(PAD * 2.0, 0.5, 3), roof)
		for t: float in [-1.0, 0.0, 1.0]:
			lit.box(Vector3(s * PAD * 1.15, 2.0, t * PAD), Vector3(3, 2, 3), glow)
			lit.box(Vector3(t * PAD, 2.0, s * PAD * 1.15), Vector3(3, 2, 3), glow)

	var works: Array = now.get("works", [])
	var damage: float = now.get("damage", 0.0)
	var grown: int = clampi(works.size() - 1, 0, 3)
	var job: int = works[0] if not works.is_empty() else 1
	# A tower of lit floors.
	var tower := func(at: Vector3, wide: float, tall: float) -> void:
		var shade := wall.darkened(rng.randf() * 0.18)
		block.call(at, Vector3(wide, tall, wide), shade)
		var floors := int(tall / 14.0)
		for k in floors:
			# Raided, most of its lights are out.
			if rng.randf() < 0.8 * (1.0 - damage * 0.8):
				lit.box(at + Vector3(0, 10.0 + k * 14.0, 0), Vector3(wide + 0.8, 2.6, wide * 0.7), glow.darkened(rng.randf() * 0.35))
				lit.box(at + Vector3(0, 10.0 + k * 14.0, 0), Vector3(wide * 0.7, 2.6, wide + 0.8), glow.darkened(rng.randf() * 0.35))
		solid.box(at + Vector3(0, tall + 2.0, 0), Vector3(wide * 1.1, 4.0, wide * 1.1), roof)
		if tall > 120.0:
			solid.box(at + Vector3(0, tall + 14.0, 0), Vector3(wide * 0.45, 22.0, wide * 0.45), trim)
			solid.box(at + Vector3(0, tall + 40.0, 0), Vector3(2, 32, 2), trim)
			lit.box(at + Vector3(0, tall + 57.0, 0), Vector3(4, 4, 4), Color("#ff5040"))

	var road := Color("#6a675f")
	if city:
		var gap := 130.0
		for i in range(-5, 6):
			for k in range(-5, 6):
				# A city that has grown reaches further out.
				var far := Vector2(i, k).length() / (4.3 + grown * 0.35)
				# The middle is the pad, and the avenue in from the south stays open.
				if far > 1.08 or (absi(i) <= 0 and absi(k) <= 0) or (i == 0 and k > 0):
					continue
				var at := Vector3(i * gap + rng.randf_range(-12, 12), 0, k * gap + rng.randf_range(-12, 12))
				if far < 0.75 and rng.randf() < 0.65:
					tower.call(at, rng.randf_range(30, 52), rng.randf_range(50, 110) + (1.0 - far) * rng.randf_range(20, 150))
				else:
					var size := Vector3(rng.randf_range(46, 80), rng.randf_range(16, 34), rng.randf_range(40, 70))
					block.call(at, size, wall.darkened(0.12 + rng.randf() * 0.15))
					solid.box(at + Vector3(0, size.y + 2.0, 0), Vector3(size.x * 0.8, 4, size.z * 0.8), roof.darkened(rng.randf() * 0.2))
					lit.box(at + Vector3(0, size.y * 0.55, 0), Vector3(size.x + 0.8, 2.4, size.z * 0.75), glow.darkened(0.15))
		for i in range(-5, 5):
			solid.box(Vector3((i + 0.5) * gap, 0.3, 0), Vector3(13, 0.6, CITY_RADIUS * 1.8), road)
			solid.box(Vector3(0, 0.4, (i + 0.5) * gap), Vector3(CITY_RADIUS * 1.8, 0.6, 13), road)
		solid.box(Vector3(0, 0.6, CITY_RADIUS * 0.75), Vector3(36, 0.8, CITY_RADIUS * 1.5), road.lightened(0.15))
		for i in range(2, 26):
			for s: float in [-22.0, 22.0]:
				lit.box(Vector3(s, 5.0, i * 45.0), Vector3(2.4, 2.4, 2.4), glow)
	else:
		# A camp: sheds round the pad, and beside them whatever it is there to do.
		for i in 5 + grown:
			var a := TAU * (i + 0.5) / 7.0 + PI * 0.5
			var at := Vector3(cos(a), 0, sin(a)) * rng.randf_range(105, 150)
			var size := Vector3(rng.randf_range(34, 58), rng.randf_range(12, 20), rng.randf_range(22, 32))
			if i >= 5:
				at = Vector3(cos(a), 0, sin(a)) * 185.0
			block.call(at, size, wall.darkened(rng.randf() * 0.2))
			solid.box(at + Vector3(0, size.y + 2.0, 0), Vector3(size.x * 1.05, 4, size.z * 0.6), roof)
			lit.box(at + Vector3(0, size.y * 0.5, 0), Vector3(size.x * 0.7, 2.2, size.z + 0.8), glow)
		match job:
			Industry.FOOD, Industry.MEDICINE, Industry.STIMS:
				# Green plots under lamps, and glasshouses.
				for i in 12:
					@warning_ignore("integer_division")
					var at := Vector3(150 + (i % 3) * 46.0, 0, -90 + (i / 3) * 50.0)
					solid.box(at + Vector3(0, 0.8, 0), Vector3(38, 1.6, 42), [Color("#4c8a3a"), Color("#8aa03c"), Color("#b09a48")][rng.randi() % 3])
					if i % 3 == 1:
						block.call(at + Vector3(0, 6, 0), Vector3(24, 12, 34), Color("#9fd0c8"))
						lit.box(at + Vector3(0, 12.6, 0), Vector3(5, 1, 34), Color("#e8ffb0"))
			Industry.GAS, Industry.FUEL:
				# Round tanks, the pipes between them and a flare burning off.
				for i in 5:
					var at := Vector3(150 + (i % 2) * 52.0, 0, -80 + i * 34.0)
					block.call(at + Vector3(0, 19, 0), Vector3(28, 38, 28), Color("#c8ccd4").darkened(rng.randf() * 0.2))
					solid.box(at + Vector3(0, 19, 0), Vector3(28, 38, 28), Color("#b8bcc6"), Basis(Vector3.UP, PI / 4.0))
					solid.box(at + Vector3(-24, 8, 0), Vector3(46, 4, 4), trim)
				block.call(Vector3(-150, 40, -90), Vector3(6, 80, 6), trim)
				lit.box(Vector3(-150, 86, -90), Vector3(9, 13, 9), Color("#ffa030"))
			Industry.CRYSTALS:
				# An open pit ringed by its own spoil, with the crystals glinting in it.
				for i in 14:
					var a := TAU * i / 14.0
					solid.box(Vector3(170, 4, 0) + Vector3(cos(a), 0, sin(a)) * 52.0, Vector3(22, 12, 14), Color("#5a5048"), Basis(Vector3.UP, -a))
				solid.box(Vector3(170, 0.8, 0), Vector3(78, 1.6, 78), Color("#241e26"))
				for i in 16:
					var s := rng.randf_range(5, 18)
					var at := Vector3(170 + rng.randf_range(-32, 32), s / 2.0, rng.randf_range(-32, 32))
					lit.box(at, Vector3(s * 0.28, s, s * 0.28), Color("#b78aff").lerp(Color("#7ff0ff"), rng.randf()),
						Basis(Vector3(rng.randfn(), 0, rng.randfn()).normalized(), 0.35))
			Industry.ORE:
				# Silos, a drill rig and its spoil.
				for i in 3:
					block.call(Vector3(-150 + i * 30.0, 22, -110), Vector3(20, 44, 20), trim)
					solid.box(Vector3(-150 + i * 30.0, 46, -110), Vector3(14, 5, 14), roof)
				var rig := Vector3(150, 0, -70)
				for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					solid.box(rig + Vector3(s.x * 9, 36, s.y * 9), Vector3(3, 78, 3), trim,
						Basis(Vector3(s.y, 0, -s.x).normalized(), -0.12))
				boxes.append([rig + Vector3(0, 38, 0), Vector3(14, 38, 14)])
				solid.box(rig + Vector3(0, 74, 0), Vector3(16, 8, 16), roof)
				lit.box(rig + Vector3(0, 82, 0), Vector3(5, 5, 5), Color("#ff5040"))
				for i in 7:
					var at := Vector3(150 + rng.randf_range(-55, 55), 0, 40 + rng.randf_range(-45, 55))
					var s := rng.randf_range(12, 30)
					solid.box(at + Vector3(0, s * 0.2, 0), Vector3(s, s * 0.6, s), Color("#5a5048"),
						Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.25))
			_:
				# A works: long halls under tall chimneys.
				for i in 3:
					var at := Vector3(165, 0, -75 + i * 62.0)
					block.call(at + Vector3(0, 13, 0), Vector3(70, 26, 40), wall.darkened(0.25))
					lit.box(at + Vector3(0, 10, 0), Vector3(54, 5, 40.8), Color("#ff9c40"))
					block.call(at + Vector3(44, 34, 0), Vector3(11, 68, 11), trim.darkened(0.2))
					for k in 3:
						solid.box(at + Vector3(46 + k * 9.0, 78 + k * 17.0, k * 4.0), Vector3.ONE * (11.0 + k * 6.0), Color("#8a8884"),
							Basis(Vector3(1, 1, 0).normalized(), rng.randf() * TAU))
	# What a raid leaves: burnt ground, rubble, and smoke still going up.
	if damage > 0.02:
		var reach := radius_of(city) * 0.75
		for i in ceili(damage * (14.0 if city else 6.0)):
			var at := Vector3(rng.randf_range(-reach, reach), 0, rng.randf_range(-reach, reach))
			if Vector2(at.x, at.z).length() < PAD * 2.0:
				continue
			solid.box(at + Vector3(0, 1.4, 0), Vector3(60, 2.8, 52), Color("#1c1716"), Basis(Vector3.UP, rng.randf() * TAU))
			for k in 5:
				solid.box(at + Vector3(rng.randf_range(-22, 22), 5, rng.randf_range(-22, 22)), Vector3.ONE * rng.randf_range(6, 16),
					Color("#3a302c"), Basis(Vector3(1, 0, 1).normalized(), rng.randf() * TAU))
			lit.box(at + Vector3(0, 4, 0), Vector3(9, 6, 9), Color("#ff6020"))
			for k in 4:
				solid.box(at + Vector3(k * 7.0, 30.0 + k * 34.0, k * 3.0), Vector3.ONE * (16.0 + k * 9.0), Color("#454140"),
					Basis(Vector3(1, 1, 0).normalized(), rng.randf() * TAU))

	var node := Node3D.new()
	solid.add_to(node, MeshKit.material(_plates()))
	lit.add_to(node, MeshKit.material())
	return {"node": node, "boxes": boxes}
