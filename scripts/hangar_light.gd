## How light falls inside a hangar, worked out once for every corner of its walls
## and decks and kept in their colours, so it costs a phone nothing to draw.
## Lamps make pools, corners and the spaces under things stay dim, daylight
## spills in at the door and the light strips tint what is near them.
class_name HangarLight
extends RefCounted

const LAMP := Color(1.0, 0.86, 0.64)
const SKY := Color(0.55, 0.70, 1.0)
const AMBER := Color(1.0, 0.62, 0.22)
const BLUE := Color(0.30, 0.62, 1.0)

## The floodlamps under a station's roof.
const LAMPS_X := [-91.0, 0.0, 91.0]
const LAMPS_Z := [160.0, 300.0, 440.0, 580.0]
const GALLERIES := [30.0, 62.0, 96.0, 128.0]   ## above the deck

const SHADOW := """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.0);
	ALPHA = 0.72 * smoothstep(1.0, 0.25, d);
}
"""

## Painted walls whose lit windows (marked solid in the picture) shine by
## themselves while the wall round them takes the hangar's light.
const WINDOWS := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D walls : source_color, filter_nearest_mipmap, repeat_enable;
void fragment() {
	vec4 paint = texture(walls, UV);
	ALBEDO = paint.rgb * mix(COLOR.rgb, vec3(1.0), paint.a);
}
"""

static var _known := {}        ## light already worked out, as both sides and the drum's strips repeat
static var _shadow: ShaderMaterial
static var _quad: PlaneMesh
static var _windows: Shader


## A soft shadow lying flat under something.
static func shadow() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shadow_mesh()
	mi.material_override = shadow_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func shadow_mesh() -> PlaneMesh:
	if _quad == null:
		_quad = PlaneMesh.new()
		_quad.size = Vector2.ONE
	return _quad


static func shadow_material() -> ShaderMaterial:
	if _shadow == null:
		var shader := Shader.new()
		shader.code = SHADOW
		_shadow = ShaderMaterial.new()
		_shadow.shader = shader
	return _shadow


static func windows(picture: Texture2D) -> ShaderMaterial:
	if _windows == null:
		_windows = Shader.new()
		_windows.code = WINDOWS
	var m := ShaderMaterial.new()
	m.shader = _windows
	m.set_shader_parameter("walls", picture)
	return m


## One lamp's share: it shines mostly the way it points and dies off with distance.
static func _lamp(p: Vector3, n: Vector3, at: Vector3, down: Vector3, reach: float, spill: float) -> float:
	var way := at - p
	var far := way.length()
	way /= maxf(far, 0.001)
	var beam := spill + (1.0 - spill) * smoothstep(0.76, 0.98, way.dot(-down))
	return maxf(n.dot(way), 0.0) * beam / (1.0 + pow(far / reach, 2.0))


static func _times(c: Color, by: float) -> Color:
	return Color(c.r * by, c.g * by, c.b * by)


## Dimness in the angle between a face and another surface "far" away.
static func _corner(far: float) -> float:
	return 1.0 - 0.5 * exp(-maxf(far, 0.0) / 16.0)


## What a station's hangar does to the colour at p, on a face looking along n.
## "start" is how deep the hall begins; before it is the way in.
static func station(p: Vector3, n: Vector3, start: float) -> Color:
	# Left and right are alike.
	if p.x < 0.0:
		p.x = -p.x
		n.x = -n.x
	var key := [p.snappedf(0.5), n.snappedf(0.1), start]
	var light: Variant = _known.get(key)
	if light == null:
		light = _station(p, n, start)
		_known[key] = light
	return light


static func _station(p: Vector3, n: Vector3, start: float) -> Color:
	var half := Port.HALL_HALF
	if p.z < start - 0.1:
		var outside := exp(-maxf(p.z, 0.0) / 45.0)
		var hall := exp(-maxf(start - p.z, 0.0) / 35.0)
		return Color(0.14, 0.16, 0.22) + _times(SKY, 0.75 * outside) + _times(LAMP, 0.4 * hall)
	# What reaches everywhere: a little, and less to what faces down.
	var light := _times(Color(0.15, 0.17, 0.25), 1.0 + 0.35 * n.y)
	var lamps := 0.0
	for x: float in LAMPS_X:
		for z: float in LAMPS_Z:
			if absf(z - p.z) < 260.0:
				lamps += _lamp(p, n, Vector3(x, Port.CEILING - 6.0, z), Vector3.DOWN, 150.0, 0.04)
	light += _times(LAMP, 1.35 * lamps)
	# Light thrown back up off the deck.
	light += _times(LAMP, 0.10 * maxf(-n.y, 0.0))
	light += _times(SKY, 0.9 * _lamp(p, n, Vector3(0, 0, start - 20.0), Vector3.FORWARD, 110.0, 0.35))
	# The strips along the galleries.
	var side := half - absf(p.x)
	if side < 60.0:
		for deck: float in GALLERIES:
			var far := Vector2(side - 6.0, p.y - (Port.FLOOR + deck - 1.0)).length()
			light += _times(AMBER if deck < 50.0 else BLUE, 0.5 / (1.0 + pow(far / 11.0, 2.0)))
	var shade := 1.0
	if absf(n.y) < 0.7:
		shade *= _corner(p.y - Port.FLOOR) * _corner(Port.CEILING - p.y)
	if absf(n.x) < 0.7:
		shade *= _corner(side)
	if absf(n.z) < 0.7:
		shade *= _corner(Port.HALL_END - p.z) * _corner(p.z - start)
	# The deck under the stacked cargo.
	if n.y > 0.7 and p.y < Port.FLOOR + 2.0 and absf(side - 18.0) < 9.0:
		shade *= 0.55
	return _times(light, shade)


## The same for a hub's drum, in the drum's own measure, so the light turns with it.
static func drum(p: Vector3, n: Vector3) -> Color:
	var drum := Port.Drum
	var k := roundi((atan2(p.y, p.x) + PI / 2.0) / (TAU / drum.FACES))
	var a := -PI / 2.0 + TAU * k / drum.FACES
	var out := Vector3(cos(a), sin(a), 0)
	var height: float = drum.RADIUS - p.dot(out)
	var side := Vector3(-out.y, out.x, 0)
	var across := p.dot(side)
	# Every other strip is alike: work in the strip's own measure.
	var own := Vector3(across, height, p.z)
	var facing := Vector3(n.dot(side), -n.dot(out), n.z)
	var odd := posmod(k, 2)
	var key := [own.snappedf(0.5), facing.snappedf(0.1), odd]
	var known: Variant = _known.get(key)
	if known == null:
		known = _strip(own, facing, odd)
		_known[key] = known
	return known


## The light on the floor strip that lies along the bottom: x across, y up.
static func _strip(own: Vector3, n: Vector3, odd: int) -> Color:
	var drum := Port.Drum
	var p := Vector3(own.x, own.y - drum.RADIUS, own.z)
	var height := own.y
	var across := own.x
	var out := Vector3.DOWN
	var light := Color(0.15, 0.17, 0.25)
	# A floodlamp over each pad, and what carries across from the strips beside.
	var lamps := 0.0
	for turn in [-1, 0, 1]:
		var b: float = -PI / 2.0 + TAU * turn / drum.FACES
		var way := Vector3(cos(b), sin(b), 0)
		for z: float in drum.PAD_Z:
			if absf(z - p.z) < 220.0:
				lamps += _lamp(p, n, way * (drum.RADIUS - 75.0) + Vector3(0, 0, z), way, 110.0, 0.12)
	light += _times(LAMP, 1.7 * lamps)
	# The light lines down both seams of the floor.
	var edge: float = drum.RADIUS * tan(PI / drum.FACES)
	var seam := Vector2(edge - 12.0 - absf(across), height - 2.0).length()
	if p.z < drum.BACK - 10.0:
		light += _times(AMBER if odd == 0 else BLUE, 0.6 / (1.0 + pow(seam / 16.0, 2.0)))
	# Daylight through the round opening at the front.
	light += _times(SKY, 1.0 * _lamp(p, n, Vector3(0, 0, drum.FRONT - 30.0), Vector3.FORWARD, 380.0, 0.5))
	var shade := 1.0
	if height < 2.0:
		# Where the sheds and the end walls meet the floor.
		for z: float in drum.PAD_Z:
			if absf(p.z - z) < 70.0 and absf(absf(across) - 70.0) < 18.0:
				shade *= 0.55
	if n.dot(out) > -0.7:
		shade *= _corner(height)
	if absf(n.z) < 0.7:
		shade *= _corner(p.z - drum.FRONT) * _corner(drum.BACK - p.z)
	return _times(light, shade)
