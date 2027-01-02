## Where things are on the cockpit picture (art/cockpit.png), in its own 360x780 pixels.
## The numbers come from the 3D model the picture was rendered from. The factions' own
## cockpits have some of them elsewhere (CockpitLayouts): use() puts those in place.
class_name Cockpit
extends RefCounted

const ART := Vector2(360, 780)
const VIEW_ROWS := 600.0   ## the windows end above this row
const SILL := 500.0        ## the bottom of the front window
const AIM := Vector2(180, 330)

## The instruments: left edge, width, height, and the middle row at each side.
## The pages and the power columns are on the left, the radar is the round one in
## the middle, and the course, the dock and the target are on the right.
static var LEFT := {}
static var RADAR := {}
static var RIGHT := {}

static var ARM_CAP := []
static var DRIFT_CAP := []
static var ARM_AT := Vector2.ZERO      ## the middle of the word on each
static var DRIFT_AT := Vector2.ZERO
const ARM_HIT := Rect2(250, 678, 104, 50)
const DRIFT_HIT := Rect2(250, 730, 104, 50)
const FIRE_AT := Vector2(318, 530)
const FIRE_RADIUS := 35.0
const MISSILE_AT := Vector2(258, 546)
const MISSILE_RADIUS := 21.0

## Asks the station to let you in; shown when one is near.
const DOCK_HIT := Rect2(206, 378, 80, 22)
## Starts and stops super cruise. The autopilot button uses the docking button's place.
const CRUISE_HIT := Rect2(74, 378, 80, 22)
const JUMP_HIT := Rect2(206, 378, 80, 22)
## In super cruise the autopilot has that place, so the drive's button sits under the two.
const CRUISE_JUMP_HIT := Rect2(140, 404, 80, 22)

## Picks out the rich rocks, among rocks worth mining.
const SCAN_HIT := Rect2(140, 404, 80, 22)

## Charts a system nobody has settled.
const SYSTEM_SCAN_HIT := Rect2(128, 404, 104, 22)

static var THROTTLE_LOW := Vector2.ZERO
static var THROTTLE_HIGH := Vector2.ZERO
static var THROTTLE_HIT := Rect2()
static var THROTTLE_READOUT := Rect2()

## A left thumb anywhere left of this, off every control, steers.
const STEER_EDGE := 228.0

## The first cockpit's own, for what differs from one to the next.
const FIRST := {
	"LEFT": {"x": 18.0, "w": 92.0, "h": 88.0, "left": 622.0, "right": 622.0},
	"RADAR": {"x": 136.0, "w": 88.0, "h": 88.0, "left": 618.0, "right": 618.0},
	"RIGHT": {"x": 250.0, "w": 92.0, "h": 88.0, "left": 622.0, "right": 622.0},
	"ARM_CAP": [Vector2(262, 691), Vector2(340, 691), Vector2(340, 721), Vector2(262, 721)],
	"DRIFT_CAP": [Vector2(262, 734), Vector2(340, 734), Vector2(340, 768), Vector2(262, 768)],
	"ARM_AT": Vector2(301, 706), "DRIFT_AT": Vector2(301, 751),
	"THROTTLE_LOW": Vector2(57, 766), "THROTTLE_HIGH": Vector2(57, 698),
	"THROTTLE_READOUT": Rect2(124, 683, 112, 19),
}
const SLOT := Rect2(16, 676, 88, 104)   ## where a thumb finds the throttle

static var dressed := false       ## a faction's own cockpit, with its own handle, rings and lights
static var layout := FIRST        ## the one in use; the dressed have more in theirs
static var lever: Texture2D       ## the throttle handle of a dressed one


static func _static_init() -> void:
	use("")


## Puts everything where it is in the cockpit called `name`, after its picture.
static func use(name: String) -> void:
	dressed = CockpitLayouts.ALL.has(name)
	layout = CockpitLayouts.ALL[name] if dressed else FIRST
	LEFT = layout.LEFT
	RADAR = layout.RADAR
	RIGHT = layout.RIGHT
	ARM_CAP = layout.ARM_CAP
	DRIFT_CAP = layout.DRIFT_CAP
	ARM_AT = layout.ARM_AT
	DRIFT_AT = layout.DRIFT_AT
	THROTTLE_LOW = layout.THROTTLE_LOW
	THROTTLE_HIGH = layout.THROTTLE_HIGH
	THROTTLE_READOUT = layout.THROTTLE_READOUT
	# A page that hangs lower keeps its bottom edge: the throttle starts under it.
	THROTTLE_HIT = SLOT
	THROTTLE_HIT.position.y = maxf(SLOT.position.y, maxf(LEFT.left, LEFT.right) + LEFT.h / 2.0 + 4.0)
	THROTTLE_HIT.end.y = SLOT.end.y
	lever = load("res://art/cockpits/levers/%s.png" % name) if dressed else null


## How far the front window goes from the crosshair that way, in a dressed cockpit.
static func sight(way: Vector2) -> float:
	var edge: Array = layout.SIGHT
	var turn := fposmod(way.angle() / TAU, 1.0) * edge.size()
	return lerpf(edge[int(turn) % edge.size()], edge[(int(turn) + 1) % edge.size()], fmod(turn, 1.0))


static func slant(screen: Dictionary) -> float:
	return (screen.right - screen.left) / screen.w


## Screen coordinates (0,0 top left of the glass) to art coordinates.
static func on_screen(screen: Dictionary) -> Transform2D:
	return Transform2D(Vector2(1, slant(screen)), Vector2(0, 1), Vector2(screen.x, screen.left - screen.h / 2.0))


static func in_screen(screen: Dictionary, at: Vector2) -> Vector2:
	return on_screen(screen).affine_inverse() * at
