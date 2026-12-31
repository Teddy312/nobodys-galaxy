## The kinds of star the Milky Way has, each at its real size: which one a star is,
## whether it has a partner, and what each looks like. The same in every game. No scene
## code here.
class_name StarKinds
extends RefCounted

const SUN_RADIUS := 6.957e8

## Radius and mass in suns, how far out water stays wet (AU: about the square root of
## how brightly it shines), the colour it has on the map and in its light, and how the
## sky shader draws it: which drawing, two surface colours and the glow, how many cells
## across, how rough, how spotted, how much glare and how high its flames.
const KINDS := {
	"O": {"name": "BLUE O STAR", "radius": 10.0, "mass": 30.0, "mild": 300.0, "colour": "#9bb0ff",
		"look": [0, "#cfdcff", "#6f8cf0", "#6e8cff", 60.0, 0.22, 0.0, 1.35, 0.0]},
	"B": {"name": "BLUE-WHITE STAR", "radius": 4.0, "mass": 6.0, "mild": 20.0, "colour": "#aabfff",
		"look": [0, "#e6eeff", "#93acf2", "#8fabff", 55.0, 0.22, 0.0, 1.1, 0.0]},
	"A": {"name": "WHITE STAR", "radius": 1.8, "mass": 2.1, "mild": 3.9, "colour": "#e8eeff",
		"look": [0, "#ffffff", "#c3d0f2", "#c4d2ff", 50.0, 0.2, 0.0, 0.95, 0.0]},
	"F": {"name": "YELLOW-WHITE STAR", "radius": 1.3, "mass": 1.3, "mild": 1.7, "colour": "#fff6de",
		"look": [0, "#fffdf2", "#e8d6a8", "#fff2cc", 42.0, 0.42, 0.15, 0.8, 0.4]},
	"G": {"name": "YELLOW STAR", "radius": 1.0, "mass": 1.0, "mild": 1.0, "colour": "#ffe3a0",
		"look": [0, "#fff0b8", "#eeaa3c", "#ffd066", 32.0, 0.62, 0.45, 0.7, 0.8]},
	"K": {"name": "ORANGE STAR", "radius": 0.75, "mass": 0.7, "mild": 0.55, "colour": "#ffac58",
		"look": [0, "#ffc878", "#d8661c", "#ff9a3c", 26.0, 0.68, 0.65, 0.6, 0.7]},
	"M": {"name": "RED DWARF", "radius": 0.3, "mass": 0.3, "mild": 0.11, "colour": "#ff7a4c",
		"look": [0, "#ff9a58", "#a82a12", "#ff4a22", 18.0, 0.8, 0.9, 0.65, 1.0]},
	"RED_GIANT": {"name": "RED GIANT", "radius": 25.0, "mass": 1.2, "mild": 13.0, "colour": "#ff7828",
		"look": [1, "#ffa550", "#a82a0c", "#ff5a20", 9.0, 0.85, 0.0, 0.8, 0.0]},
	"RED_SUPERGIANT": {"name": "RED SUPERGIANT", "radius": 760.0, "mass": 16.0, "mild": 320.0, "colour": "#d6421a",
		"look": [2, "#ffb060", "#7a1606", "#e8481a", 3.6, 1.15, 0.0, 0.8, 0.0]},
	"BLUE_SUPERGIANT": {"name": "BLUE SUPERGIANT", "radius": 75.0, "mass": 21.0, "mild": 320.0, "colour": "#82a5ff",
		"look": [3, "#e4eeff", "#5f86ee", "#5f86ff", 7.0, 0.45, 0.0, 1.0, 0.0]},
	"WHITE_DWARF": {"name": "WHITE DWARF", "radius": 0.0126, "mass": 0.6, "mild": 0.05, "colour": "#dce8ff",
		"look": [4, "#dce8ff", "#9fb8ff", "#a8c4ff", 1.0, 0.0, 0.0, 1.0, 0.0]},
	"PULSAR": {"name": "PULSAR", "radius": 0.0000144, "mass": 1.4, "mild": 0.36, "colour": "#6ebeff",
		"look": [5, "#ffffff", "#9fc8ff", "#5a9cff", 1.0, 0.0, 0.0, 1.0, 0.0]},
	"BROWN_DWARF": {"name": "BROWN DWARF", "radius": 0.1, "mass": 0.04, "mild": 0.02, "colour": "#aa386e",
		"look": [6, "#a63a5c", "#3a1030", "#a02858", 1.0, 0.0, 0.0, 0.0, 0.0]},
	"WOLF_RAYET": {"name": "WOLF-RAYET STAR", "radius": 5.0, "mass": 15.0, "mild": 450.0, "colour": "#e1ebff",
		"look": [7, "#eaf2ff", "#7f9cff", "#7fa0ff", 6.0, 0.4, 0.0, 1.0, 0.0]},
	"CARBON": {"name": "CARBON STAR", "radius": 350.0, "mass": 2.0, "mild": 80.0, "colour": "#b41018",
		"look": [8, "#ff4a2a", "#4a0408", "#c01010", 10.0, 0.9, 0.0, 0.7, 0.0]},
	"YOUNG": {"name": "YOUNG STAR", "radius": 2.0, "mass": 1.0, "mild": 2.2, "colour": "#ffa046",
		"look": [9, "#ffd088", "#d85a18", "#ff9840", 16.0, 0.75, 0.8, 0.8, 0.0]},
}
## The shader's drawing for a close pair: a swollen star feeding a small hot partner.
const CLOSE_LOOK := [10, "#ffb45c", "#b8400e", "#ff8030", 12.0, 0.75, 0.0, 1.0, 0.0]

## Real places of kinds the catalogue lacks: name, light years from Sol, galactic
## longitude and latitude, kind. Order gives the id: only ever add at the end.
const EXTRA := [
	["CRAB PULSAR", 6500.0, 184.56, -5.78, "PULSAR"],
	["VELA PULSAR", 960.0, 263.55, -2.79, "PULSAR"],
	["GAMMA VELORUM", 1100.0, 262.8, -7.69, "WOLF_RAYET"],
	["T TAURI", 470.0, 176.23, -20.89, "YOUNG"],
	["LUHMAN 16", 6.5, 285.2, 5.3, "BROWN_DWARF"],
]
const EXTRA_ID := (1 << 46) + 100000   ## MilkyWay.REAL, well past the catalogue

## Real partners: kind, how far apart in AU, name.
const PARTNERS := {
	"Alpha Centauri": ["M", 8700.0, "PROXIMA CENTAURI"], "Sirius": ["WHITE_DWARF", 20.0, "SIRIUS B"],
	"Procyon": ["WHITE_DWARF", 15.0, "PROCYON B"], "Keid": ["WHITE_DWARF", 400.0, "KEID B"],
	"Antares": ["B", 530.0, "ANTARES B"], "Rigel": ["B", 2200.0, "RIGEL B"],
	"Regulus": ["K", 4200.0, "REGULUS B"], "Polaris": ["F", 2400.0, "POLARIS B"],
	"Capella": ["M", 10000.0, "CAPELLA H"], "Castor": ["M", 1000.0, "CASTOR C"],
}
const CLOSE_PAIRS := ["Algol", "Spica"]

## Made-up stars: what each class of Atlas.SUNS turns out to be, and how often. What is
## left over is the plain star named first.
const SPLIT := [
	["M", {"BROWN_DWARF": 0.14, "WHITE_DWARF": 0.08, "PULSAR": 0.0004, "CARBON": 0.0003, "RED_SUPERGIANT": 0.00003}],
	["K", {"RED_GIANT": 0.06, "YOUNG": 0.006}],
	["G", {"YOUNG": 0.004}],
	["F", {"A": 0.18}],
	["B", {"BLUE_SUPERGIANT": 0.012, "O": 0.008, "WOLF_RAYET": 0.003}],
]
## How many of each have a partner far off. Stars not listed take after the Sun.
const PAIRED := {"M": 0.26, "A": 0.5, "B": 0.6, "O": 0.7, "BLUE_SUPERGIANT": 0.6, "RED_GIANT": 0.3,
	"WHITE_DWARF": 0.25, "BROWN_DWARF": 0.2, "PULSAR": 0.0, "YOUNG": 0.4}
const CLOSE_SHARE := 0.006
const NEVER_CLOSE := ["PULSAR", "BROWN_DWARF", "WHITE_DWARF", "RED_SUPERGIANT", "CARBON", "YOUNG", "WOLF_RAYET"]


static func extra_at(i: int) -> Vector3:
	var r: Array = EXTRA[i]
	var l := deg_to_rad(r[2])
	var b := deg_to_rad(r[3])
	return Vector3(cos(b) * cos(l), sin(b), cos(b) * sin(l)) * float(r[1])


static func radius(kind: String) -> float:
	return float(KINDS[kind].radius) * SUN_RADIUS


static func colour(kind: String) -> Color:
	return Color(KINDS[kind].colour)


## A real star of the catalogue or the simulation: `sun` is its class in Atlas.SUNS.
static func real(name: String, sun: int) -> Dictionary:
	var kind: String = StarSpectra.KINDS.get(name, ["M", "K", "G", "A", "B"][sun])
	for row: Array in EXTRA:
		if row[0] == name:
			kind = row[4]
	var out := {"kind": kind, "close": CLOSE_PAIRS.has(name), "partner": {}}
	if PARTNERS.has(name):
		var p: Array = PARTNERS[name]
		out.partner = {"kind": p[0], "au": p[1], "name": p[2]}
	return out


## A star nobody has catalogued, of class `sun`. The dice go by its number alone.
static func made(id: int, sun: int, name: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("kind %d" % id)
	var kind: String = SPLIT[sun][0]
	var roll := rng.randf()
	for other: String in SPLIT[sun][1]:
		var share: float = SPLIT[sun][1][other]
		if roll < share:
			kind = other
			break
		roll -= share
	var close := rng.randf() < CLOSE_SHARE and not NEVER_CLOSE.has(kind)
	var out := {"kind": kind, "close": close, "partner": {}}
	if rng.randf() < float(PAIRED.get(kind, 0.44)):
		# Partners lie anywhere from a few times the planets' reach to a fifth of a light
		# year off, most of them nearer the middle of that.
		var nearest: float = float(KINDS[kind].mild) * 12.0
		var au := clampf(pow(10.0, rng.randfn(1.7, 1.3)), nearest, maxf(15000.0, nearest))
		var mate := "M" if rng.randf() < 0.7 else ("K" if rng.randf() < 0.6 else "WHITE_DWARF")
		out.partner = {"kind": mate, "au": au, "name": "%s B" % name}
	return out
