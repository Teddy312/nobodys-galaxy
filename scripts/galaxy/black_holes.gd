## The black holes: real ones where they really are, each a place you can jump to. The
## quiet ones are a hole in the stars; the others are feeding, inside a glowing disc.
## What their pull, their data and their slingshot are worth is here too.
class_name BlackHoles
extends RefCounted

const ID := 1 << 47             ## their ids among the stars start here
## name, light years from Sol, galactic longitude and latitude, whether it glows, and how
## many times the usual size. Order gives the id: only ever add at the end.
const ROWS := [
	["GAIA BH1", 1560.0, 22.6, 18.0, false, 1.0],
	["GAIA BH3", 1926.0, 50.9, -3.4, false, 1.3],
	["GAIA BH2", 3800.0, 310.4, 2.8, false, 1.0],
	["A0620-00", 3500.0, 210.0, -6.5, true, 1.0],
	["XTE J1118+480", 5600.0, 157.7, 62.3, true, 1.0],
	["CYGNUS X-1", 7200.0, 71.3, 3.1, true, 1.3],
	["V404 CYGNI", 7800.0, 73.1, -2.1, true, 1.1],
	["GRO J1655-40", 10000.0, 345.0, 2.5, true, 1.0],
	["GRS 1915+105", 28000.0, 45.4, -0.2, true, 1.3],
	["SAGITTARIUS A*", 26600.0, 0.0, 0.0, true, 4.0],
]

## The horizon's radius in metres, drawn far larger than life so there is room to fly.
const HORIZON := 1.0e8
## Everything below is in horizon radii from the middle.
const ARRIVE := 30.0            ## a jump ends here, clear of the pull
const PULL := 25.0              ## inside this it drags the ship in
const PULL_SPEED := 12.0        ## radii a second, over the distance squared
const SCAN := 18.0              ## close enough to read it
const SLING := 15.0             ## a jump started inside this is thrown further
const LOCK := 12.0              ## cruise comes no closer
const TIDES := 8.0              ## the hull starts to tear
const LOST := 2.0               ## nothing comes back from here
const TEAR := 25.0              ## damage a second at half the way from TIDES to nothing

const SCAN_TIME := 8.0
const SLING_LY := 300.0         ## how far a slingshot carries, along the course
const WRECKS := [12.6, 13.6, 14.8]  ## where the wrecks hang


static func is_hole(id: int) -> bool:
	return id >= ID


static func row(id: int) -> Array:
	return ROWS[id - ID]


static func id_of(name: String) -> int:
	for i in ROWS.size():
		if ROWS[i][0] == name:
			return ID + i
	return -1


## Where it is, in light years from Sol, as Atlas.at() measures.
static func at(i: int) -> Vector3:
	var r: Array = ROWS[i]
	var l := deg_to_rad(r[2])
	var b := deg_to_rad(r[3])
	return Vector3(cos(b) * cos(l), sin(b), cos(b) * sin(l)) * float(r[1])


static func glows(id: int) -> bool:
	return row(id)[4]


static func radius(id: int) -> float:
	return HORIZON * float(row(id)[5])


## What the readings from one fetch: more the further from home it lies.
static func worth(name: String) -> int:
	var id := id_of(name)
	if id < 0:
		return 0
	return mini(1500 + roundi(float(row(id)[1]) * 0.3 / 10.0) * 10, 10000)
