## The colours of the cockpit's screens, lamps and holograms.
class_name Holo
extends RefCounted

static var BLUE := Color("#4084ff")
static var LIGHT := Color("#aae1ff")
static var ORANGE := Color("#ff8a28")
const GREEN := Color("#6eeb5a")
const CYAN := Color("#60d6ff")
const CREAM := Color("#ffe9bd")
const RED := Color("#ff484c")
static var DIM := Color("#2a4a80")
static var GLASS := Color("#070d1e")
const INK := Color("#05060c")
const HULL := Color("#0d1019")
static var SCOPE := GREEN        ## the radar's rings and sweep

## A faction's cockpit has its screens in its own colours, in the order of
## Designs.FACTIONS: the main colour, then the pale one.
const TINTS := [["#ffb84c", "#ffe8b4"], ["#54ceff", "#def4ff"], ["#70e870", "#ffd682"],
	["#ff4650", "#ffbab4"], ["#c48cff", "#96ffbe"]]


## Colours the screens for a faction's cockpit; -1 is the first cockpit's own.
## Only while the cockpit's own things are drawn: put it back to -1 afterwards.
static func tint(faction: int) -> void:
	if faction < 0:
		BLUE = Color("#4084ff")
		LIGHT = Color("#aae1ff")
		ORANGE = Color("#ff8a28")
		DIM = Color("#2a4a80")
		GLASS = Color("#070d1e")
		SCOPE = GREEN
		return
	var a := Color(TINTS[faction][0])
	BLUE = a.darkened(0.15)
	LIGHT = Color(TINTS[faction][1])
	ORANGE = a
	DIM = a.darkened(0.6)
	GLASS = Color("#05060a").lerp(a, 0.07)
	SCOPE = a
