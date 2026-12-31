## Places in the Milky Way worth finding on the map that are not star systems: nebulae,
## clusters, the spiral arms and the middle. Real ones, where they really are.
class_name Landmarks
extends RefCounted

## name, kind, light years from Sol, galactic longitude and latitude
const ROWS := [
	["ORION NEBULA", "NEBULA", 1344.0, 209.0, -19.4], ["HORSEHEAD NEBULA", "NEBULA", 1375.0, 206.9, -16.6],
	["HELIX NEBULA", "NEBULA", 650.0, 36.2, -57.1], ["RING NEBULA", "NEBULA", 2300.0, 63.2, 14.0],
	["NORTH AMERICA NEBULA", "NEBULA", 2600.0, 85.6, -0.7], ["CAT'S EYE NEBULA", "NEBULA", 3300.0, 96.5, 29.9],
	["LAGOON NEBULA", "NEBULA", 4100.0, 6.0, -1.2], ["TRIFID NEBULA", "NEBULA", 4100.0, 7.0, -0.3],
	["ROSETTE NEBULA", "NEBULA", 5000.0, 206.3, -2.1], ["OMEGA NEBULA", "NEBULA", 5500.0, 15.1, -0.7],
	["EAGLE NEBULA", "NEBULA", 5700.0, 17.0, 0.8], ["CRAB NEBULA", "NEBULA", 6500.0, 184.6, -5.8],
	["HEART NEBULA", "NEBULA", 7500.0, 134.7, 0.9], ["CARINA NEBULA", "NEBULA", 8500.0, 287.6, -0.6],
	["CALIFORNIA NEBULA", "NEBULA", 1000.0, 160.6, -12.1], ["DUMBBELL NEBULA", "NEBULA", 1360.0, 60.8, -3.7],
	["VEIL NEBULA", "NEBULA", 2400.0, 74.0, -8.6], ["CAT'S PAW NEBULA", "NEBULA", 5500.0, 351.2, 0.7],
	["SOUL NEBULA", "NEBULA", 6500.0, 137.9, 0.9], ["RCW 49", "NEBULA", 14000.0, 284.3, -0.3],
	["W51 NEBULA", "NEBULA", 17000.0, 49.5, -0.4], ["NGC 3603", "NEBULA", 20000.0, 291.6, -0.5],
	["SAGITTARIUS B2", "NEBULA", 26400.0, 0.7, 0.0], ["W49 NEBULA", "NEBULA", 36000.0, 43.2, 0.0],
	["HYADES", "CLUSTER", 153.0, 180.1, -22.3], ["PLEIADES", "CLUSTER", 444.0, 166.6, -23.5],
	["ORION ARM", "SPIRAL ARM", 0.0, 0.0, 0.0], ["SAGITTARIUS ARM", "SPIRAL ARM", 5200.0, 0.0, 0.0],
	["SCUTUM ARM", "SPIRAL ARM", 10500.0, 0.0, 0.0], ["NORMA ARM", "SPIRAL ARM", 14500.0, 0.0, 0.0],
	["PERSEUS ARM", "SPIRAL ARM", 6500.0, 180.0, 0.0], ["OUTER ARM", "SPIRAL ARM", 14000.0, 180.0, 0.0],
	["THE CENTRE", "BLACK HOLE", 26600.0, 0.0, 0.0],
	["GAIA BH1", "BLACK HOLE", 1560.0, 22.6, 18.0], ["GAIA BH3", "BLACK HOLE", 1926.0, 50.9, -3.4],
	["GAIA BH2", "BLACK HOLE", 3800.0, 310.4, 2.8], ["A0620-00", "BLACK HOLE", 3500.0, 210.0, -6.5],
	["XTE J1118+480", "BLACK HOLE", 5600.0, 157.7, 62.3], ["CYGNUS X-1", "BLACK HOLE", 7200.0, 71.3, 3.1],
	["V404 CYGNI", "BLACK HOLE", 7800.0, 73.1, -2.1], ["GRO J1655-40", "BLACK HOLE", 10000.0, 345.0, 2.5],
	["GRS 1915+105", "BLACK HOLE", 28000.0, 45.4, -0.2],
]
const COLOURS := {"NEBULA": Color("#ff82be"), "CLUSTER": Color("#96c8ff"), "SPIRAL ARM": Color("#5a96ff"),
	"BLACK HOLE": Color("#ffd68c")}


static func row(name: String) -> Array:
	for r: Array in ROWS:
		if r[0] == name:
			return r
	return []


## Where it is, as Atlas.at() measures.
static func at(name: String) -> Vector3:
	var r := row(name)
	if r.is_empty():
		return Vector3.ZERO
	var l := deg_to_rad(r[3])
	var b := deg_to_rad(r[4])
	return Vector3(cos(b) * cos(l), sin(b), cos(b) * sin(l)) * float(r[2])


static func kind(name: String) -> String:
	var r := row(name)
	return "" if r.is_empty() else r[1]
