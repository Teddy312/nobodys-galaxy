## What the real nebulae look like from where you are: nothing from very far, a faint
## patch from a long way off, and a great soft cloud round you close up. Where each one
## is comes from Landmarks.
class_name Nebulae
extends RefCounted

enum {CLOUD, RING, SHELL}

const MOST := 6             ## the sky paints this many at once
const SPECK := 0.006        ## radians: smaller than this is not to be seen
const PINK := Color(0.95, 0.30, 0.48)    ## glowing hydrogen
const BLUE := Color(0.30, 0.55, 0.95)    ## starlight off dust
const TEAL := Color(0.20, 0.80, 0.70)    ## glowing oxygen
const AMBER := Color(0.95, 0.60, 0.25)
const VIOLET := Color(0.55, 0.35, 0.90)

## name: radius in light years (the small ones drawn a little larger than life), the two
## colours, and the shape
const LOOKS := {
	"ORION NEBULA": [14.0, PINK, BLUE, CLOUD], "HORSEHEAD NEBULA": [10.0, PINK, AMBER, CLOUD],
	"HELIX NEBULA": [6.0, AMBER, TEAL, RING], "RING NEBULA": [6.0, AMBER, TEAL, RING],
	"DUMBBELL NEBULA": [6.0, TEAL, PINK, RING], "CAT'S EYE NEBULA": [6.0, TEAL, VIOLET, RING],
	"NORTH AMERICA NEBULA": [45.0, PINK, AMBER, CLOUD], "LAGOON NEBULA": [55.0, PINK, VIOLET, CLOUD],
	"TRIFID NEBULA": [20.0, PINK, BLUE, CLOUD], "ROSETTE NEBULA": [65.0, PINK, VIOLET, RING],
	"OMEGA NEBULA": [20.0, PINK, AMBER, CLOUD], "EAGLE NEBULA": [35.0, TEAL, AMBER, CLOUD],
	"CRAB NEBULA": [8.0, AMBER, BLUE, SHELL], "HEART NEBULA": [100.0, PINK, AMBER, CLOUD],
	"CARINA NEBULA": [150.0, AMBER, PINK, CLOUD], "CALIFORNIA NEBULA": [50.0, PINK, VIOLET, CLOUD],
	"VEIL NEBULA": [50.0, TEAL, PINK, SHELL], "CAT'S PAW NEBULA": [40.0, PINK, AMBER, CLOUD],
	"SOUL NEBULA": [100.0, PINK, VIOLET, CLOUD], "RCW 49": [60.0, AMBER, BLUE, CLOUD],
	"W51 NEBULA": [100.0, VIOLET, PINK, CLOUD], "NGC 3603": [40.0, BLUE, PINK, CLOUD],
	"SAGITTARIUS B2": [75.0, AMBER, VIOLET, CLOUD], "W49 NEBULA": [80.0, VIOLET, AMBER, CLOUD],
}


## The nebulae to paint from `at` (as Atlas.at() measures), the plainest first. Each has
## the way to it, `far` (distance over radius), how strong, and its look.
static func seen(at: Vector3) -> Array:
	var out: Array = []
	for name: String in LOOKS:
		var look: Array = LOOKS[name]
		var way := Landmarks.at(name) - at
		var ly := way.length()
		var far: float = ly / look[0]
		var wide := asin(1.0 / far) if far > 1.0 else lerpf(3.0, PI / 2.0, far)
		if wide < SPECK:
			continue
		# Faint while small, fuller as it fills more of the sky; dust dims the far ones.
		var strength := 0.62 * clampf(0.28 + wide * 1.4, 0.0, 1.0) / (1.0 + ly / 15000.0)
		out.append({"name": name, "way": way / ly if ly > 0.001 else Vector3.FORWARD, "far": far,
			"wide": wide, "strength": strength, "one": look[1], "two": look[2], "shape": look[3]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.strength * a.wide > b.strength * b.wide)
	return out.slice(0, MOST)
