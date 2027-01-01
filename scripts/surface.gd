## The lie of the land on a world: which worlds have ground, how high it stands and
## what colour of sky hangs over it. No scene code, so it can be tested alone.
##
## The colours of the ground are painted by the same shader that paints a world from
## space (worlds.gdshaderinc), so the height here reads the same noise picture: the
## sea you saw from orbit is the sea you fly over.
class_name Surface
extends RefCounted

const SEA_KINDS := [Worlds.OCEAN, Worlds.EARTHLIKE, Worlds.EYE]
## Too small to fly over as ground.
const SMALLEST := 2.0e5

var kind := Worlds.EARTHLIKE
var radius := 6.0e6
var sun_way := Vector3.UP     ## to the sun in the world's own ground, for the eye worlds
var rot := Basis.IDENTITY     ## what sets it apart: see Worlds
var style := Vector4.ZERO
var towns: Array = []         ## what stands on it: {name, dir, frame, height, radius, node, boxes}
var _soil: PackedByteArray
var _side := 256
var _map: Image
var _peaks := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _lumps := FastNoiseLite.new()


## Whether there is ground to fly over: giants have none, and a lump is too small.
static func solid(world: Dictionary) -> bool:
	if world.get("radius", 0.0) < SMALLEST or world.get("kind", "") == "star":
		return false
	return not world.get("look", Worlds.CRATERED) in [Worlds.GAS, Worlds.ICE_GIANT, Worlds.RINGED,
		Worlds.LUMP, 104, 105, 106]


## `soil` is the sky shader's own noise picture, `map` the painted map of one of Sol's.
func setup(world: Dictionary, soil: Image, map: Image = null) -> void:
	kind = world.get("look", Worlds.CRATERED)
	radius = world.radius
	rot = world.get("rot", Basis.IDENTITY)
	style = world.get("style", Vector4.ZERO)
	var picture := soil.duplicate() as Image
	picture.clear_mipmaps()
	picture.convert(Image.FORMAT_L8)
	_side = picture.get_width()
	_soil = picture.get_data()
	_map = map
	var number := hash("%s %s" % [world.get("name", ""), world.get("label", "")])
	_peaks.seed = number
	_peaks.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_peaks.fractal_octaves = 3
	_peaks.frequency = 1.0
	_hills.seed = number + 1
	_hills.fractal_octaves = 4
	_hills.frequency = 1.0
	_lumps.seed = number + 2
	_lumps.fractal_octaves = 2
	_lumps.frequency = 1.0


func _tex(u: float, v: float) -> float:
	var x := fposmod(u, 1.0) * _side - 0.5
	var y := fposmod(v, 1.0) * _side - 0.5
	var ix := floori(x)
	var iy := floori(y)
	var fx := x - ix
	var fy := y - iy
	var x0 := posmod(ix, _side)
	var x1 := posmod(ix + 1, _side)
	var y0 := posmod(iy, _side) * _side
	var y1 := posmod(iy + 1, _side) * _side
	return lerpf(lerpf(_soil[y0 + x0], _soil[y0 + x1], fx), lerpf(_soil[y1 + x0], _soil[y1 + x1], fx), fy) / 255.0


## paint() of the shader.
func paint(n: Vector3, scale: float) -> float:
	var w := n * n
	return _tex(n.y * scale, n.z * scale) * w.x + _tex(n.z * scale + 0.37, n.x * scale + 0.37) * w.y \
		+ _tex(n.x * scale + 0.71, n.y * scale + 0.71) * w.z


## land() of the shader.
func land(n: Vector3) -> float:
	var h := paint(n, 0.27) * 0.62 + paint(n, 0.9) * 0.23 + paint(n, 3.7) * 0.10 + paint(n, 17.0) * 0.05
	return clampf((h - 0.5) * 1.35 + 0.5, 0.0, 1.0)


## How far above the shore the ground is, in the shader's own terms: below zero is
## sea. Worlds without seas are all land.
func shore(n: Vector3) -> float:
	var m := rot * n
	match kind:
		Worlds.EARTHLIKE:
			return land(m) + (paint(m, 2.0) - 0.5) * 0.18 - 0.015 - style.x - 0.507
		Worlds.OCEAN:
			return land(m) + (paint(m, 5.0) - 0.5) * 0.3 - style.x - 0.667
		Worlds.EYE:
			var wob := paint(m, 1.1) - 0.5
			return 0.58 - (n.dot(sun_way) + (land(m) - 0.5) * 0.55 + wob * 0.35)
		101:
			if _map == null:
				return 1.0
			var c := _mapped(n)
			return -1.0 if c.b > c.r * 1.25 and c.b > c.g * 1.05 else 0.05
	return 1.0


func _mapped(n: Vector3) -> Color:
	var u := atan2(n.x, n.z) / TAU + 0.5
	var v := acos(clampf(n.y, -1.0, 1.0)) / PI
	return _map.get_pixel(clampi(int(u * _map.get_width()), 0, _map.get_width() - 1),
		clampi(int(v * _map.get_height()), 0, _map.get_height() - 1))


## Mountains, hills and bumps: how tall, in metres, for this kind of world.
func _relief() -> Vector3:
	match kind:
		Worlds.BARREN: return Vector3(1400, 220, 18)
		Worlds.DESERT, 102: return Vector3(900, 170, 14)
		Worlds.OCEAN: return Vector3(500, 120, 12)
		Worlds.EARTHLIKE, 101: return Vector3(1800, 240, 20)
		Worlds.ICE: return Vector3(700, 100, 8)
		Worlds.LAVA: return Vector3(900, 160, 16)
		Worlds.ICE_MOON: return Vector3(400, 80, 10)
		Worlds.VOLCANIC: return Vector3(1200, 170, 14)
		Worlds.SHATTERED: return Vector3(2200, 320, 26)
		Worlds.EYE: return Vector3(900, 150, 12)
		Worlds.TOXIC, Worlds.NIGHTGLOW, 103, 107: return Vector3(700, 150, 12)
	return Vector3(500, 130, 10)


func _cratered() -> bool:
	return kind == Worlds.CRATERED or kind == 100 or kind == Worlds.BARREN


## Bowls with raised rims, scattered through cubes of space `cell` across.
func _craters(p: Vector3, cell: float) -> float:
	var g := p / cell
	var base := Vector3i((g - Vector3(0.5, 0.5, 0.5)).floor())
	var out := 0.0
	for i in 8:
		var k := base + Vector3i(i & 1, (i >> 1) & 1, i >> 2)
		var roll := hash(k)
		if roll % 5 == 0:
			continue
		var mid := Vector3(k) + Vector3(0.3 + (roll >> 3) % 100 * 0.004, 0.3 + (roll >> 10) % 100 * 0.004,
			0.3 + (roll >> 17) % 100 * 0.004)
		var r := 0.16 + ((roll >> 24) % 100) * 0.0034
		var d := g.distance_to(mid) / r
		if d < 1.6:
			var rim := (d - 1.0) * 4.5
			out += (exp(-rim * rim) * 0.09 - (1.0 - d * d if d < 1.0 else 0.0) * 0.2) * r * cell
	return out


## Metres above the world's round, towards `n` in its own ground. Seas are flat at 0.
## Round a town the land is pressed level.
func height(n: Vector3) -> float:
	var rise := 0.0
	for town: Dictionary in towns:
		if town.has("shape"):
			rise += shaped(town, n)
	for town: Dictionary in towns:
		if town.has("shape"):
			continue
		var off: float = n.distance_to(town.dir) * radius
		var reach: float = town.radius
		if off < reach * 2.5:
			if off <= reach * 1.15:
				return town.height
			return lerpf(town.height, _natural(n) + rise, smoothstep(reach * 1.15, reach * 2.5, off))
	return _natural(n) + rise


## What a great landmark adds to the land or cuts out of it.
func shaped(mark: Dictionary, n: Vector3) -> float:
	var off := n.distance_to(mark.dir) * radius
	if mark.shape == "VOLCANO":
		if off > 4200.0:
			return 0.0
		var cone := 2600.0 * pow(1.0 - off / 4200.0, 1.6)
		if off < 800.0:
			# The crater, cut down into the top.
			cone = minf(cone, 2600.0 * pow(1.0 - 800.0 / 4200.0, 1.6) - 420.0 * (1.0 - pow(off / 800.0, 2.0)))
		return cone
	if off > 9000.0:
		return 0.0
	var frame: Basis = mark.frame
	var along := (n - (mark.dir as Vector3)).dot(frame.x) * radius
	var across := (n - (mark.dir as Vector3)).dot(frame.z) * radius + sin(along / 900.0) * 220.0
	return -950.0 * (1.0 - smoothstep(380.0, 560.0, absf(across))) * (1.0 - smoothstep(5000.0, 8000.0, absf(along)))


## How high a ship at `fixed`, in the world's own ground, may come down: the land, or
## the roof of a building it is over.
func floor_under(fixed: PackedFloat64Array) -> float:
	var n := Vector3(fixed[0], fixed[1], fixed[2]).normalized()
	var high := height(n)
	for town: Dictionary in towns:
		if n.distance_to(town.dir) * radius > town.radius * 1.5:
			continue
		# In the town's own flat measurements, worked out in full precision.
		var frame: Basis = town.frame
		var at := Vector3(fixed[0] * frame.x.x + fixed[1] * frame.x.y + fixed[2] * frame.x.z,
			fixed[0] * frame.y.x + fixed[1] * frame.y.y + fixed[2] * frame.y.z - (radius + town.height),
			fixed[0] * frame.z.x + fixed[1] * frame.z.y + fixed[2] * frame.z.z)
		for box: Array in town.boxes:
			var middle: Vector3 = box[0]
			var half: Vector3 = box[1]
			if absf(at.x - middle.x) < half.x + 3.0 and absf(at.z - middle.z) < half.z + 3.0:
				high = maxf(high, town.height + middle.y + half.y)
	return high


func _natural(n: Vector3) -> float:
	var sea := shore(n)
	if sea <= 0.0:
		return 0.0
	var p := n * radius
	# Some worlds are flatter and some far more rugged.
	var tall := _relief() * (1.0 + style.w * 2.5 + style.x * 4.0)
	var peak := maxf(_peaks.get_noise_3dv(p / 14000.0), 0.0)
	var range_here := smoothstep(-0.1, 0.35, _lumps.get_noise_3dv(p / 60000.0))
	var h := peak * peak * tall.x * 1.6 * range_here
	h += (_hills.get_noise_3dv(p / 2500.0) + 0.5) * tall.y
	h += _hills.get_noise_3dv(p / 320.0) * tall.z
	if kind == Worlds.DESERT or kind == 102:
		# Flat-topped steps.
		var raw := smoothstep(0.05, 0.45, _lumps.get_noise_3dv(p / 9000.0)) * 3.0
		h += (floorf(raw) + smoothstep(0.75, 1.0, raw - floorf(raw))) * 140.0
	if sea < 1.0:
		# Low by the shore, so the coast stays where the paint puts it.
		h = h * smoothstep(0.0, 0.06, sea) + sea * 900.0
	if _cratered():
		h += _craters(p, 16000.0) + _craters(p, 3500.0) + _craters(p, 800.0) * 1.3 + _craters(p, 220.0)
	return h


## Whether a town covers the spot.
func built_up(n: Vector3) -> bool:
	return towns.any(func(t: Dictionary) -> bool: return n.distance_to(t.dir) * radius < t.radius * 1.2)


## Whether trees stand here.
func wooded(n: Vector3) -> bool:
	if built_up(n):
		return false
	if kind != Worlds.EARTHLIKE:
		return false
	var sea := shore(n)
	if sea < 0.012 or sea > 0.1 or absf(n.y) > 0.7 - style.w:
		return false
	var m := rot * n
	var dry := smoothstep(0.48, 0.62, paint(Vector3(m.z, m.x, m.y), 0.5)) * (1.0 - smoothstep(0.5, 0.75, absf(n.y)))
	return dry < 0.4


## The sky from the ground: its colour low down, its colour overhead, and how much
## air there is, 0 for none.
func air() -> Dictionary:
	var out: Array = {
		Worlds.DESERT: ["#e8b488", "#8a5a7a", 0.8], Worlds.OCEAN: ["#b4d2e8", "#2a5ea8", 1.0],
		Worlds.EARTHLIKE: ["#b4d2e8", "#2a5ea8", 1.0], Worlds.ICE: ["#cfe2ee", "#24406e", 0.7],
		Worlds.LAVA: ["#c2582a", "#2a100e", 0.7], Worlds.TOXIC: ["#c9c86a", "#5c6a22", 1.0],
		Worlds.SHATTERED: ["#8a4a78", "#1a0c22", 0.5], Worlds.NIGHTGLOW: ["#2f8a86", "#081426", 0.8],
		Worlds.EYE: ["#aac4e8", "#24406e", 0.8], 101: ["#b4d2e8", "#2a5ea8", 1.0],
		102: ["#d9a582", "#6a5060", 0.45], 103: ["#e6c678", "#8a6a34", 1.0], 107: ["#dc9a4a", "#6a3e1c", 1.0],
	}.get(kind, ["#000000", "#000000", 0.0])
	var low := Color(out[0])
	var high := Color(out[1])
	low.h = fposmod(low.h + style.z * 0.35, 1.0)
	high.h = fposmod(high.h + style.z * 0.35, 1.0)
	return {"low": low, "high": high, "thick": out[2]}


## Whether clouds drift over it.
func cloudy() -> bool:
	return kind in [Worlds.OCEAN, Worlds.EARTHLIKE, Worlds.EYE, 101] \
		or style.y > 0.35 and kind in [Worlds.DESERT, Worlds.ICE]
