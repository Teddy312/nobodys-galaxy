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
static func build(city: bool, faction: int, number: int) -> Dictionary:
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

	# A tower of lit floors.
	var tower := func(at: Vector3, wide: float, tall: float) -> void:
		var shade := wall.darkened(rng.randf() * 0.18)
		block.call(at, Vector3(wide, tall, wide), shade)
		var floors := int(tall / 14.0)
		for k in floors:
			if rng.randf() < 0.8:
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
				var far := Vector2(i, k).length() / 5.0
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
		# A camp: sheds, silos, a drill rig and its spoil.
		for i in 5:
			var a := TAU * (i + 0.5) / 7.0 + PI * 0.5
			var at := Vector3(cos(a), 0, sin(a)) * rng.randf_range(105, 150)
			var size := Vector3(rng.randf_range(34, 58), rng.randf_range(12, 20), rng.randf_range(22, 32))
			block.call(at, size, wall.darkened(rng.randf() * 0.2))
			solid.box(at + Vector3(0, size.y + 2.0, 0), Vector3(size.x * 1.05, 4, size.z * 0.6), roof)
			lit.box(at + Vector3(0, size.y * 0.5, 0), Vector3(size.x * 0.7, 2.2, size.z + 0.8), glow)
		for i in 3:
			block.call(Vector3(-150 + i * 30.0, 0, -110), Vector3(20, 44, 20), trim)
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

	var node := Node3D.new()
	solid.add_to(node, MeshKit.material(_plates()))
	lit.add_to(node, MeshKit.material())
	return {"node": node, "boxes": boxes}
