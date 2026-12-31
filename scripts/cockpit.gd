## Where things are on the cockpit picture (art/cockpit.png), in its own 360x780 pixels.
## The numbers come from the 3D model the picture was rendered from.
class_name Cockpit
extends RefCounted

const ART := Vector2(360, 780)
const VIEW_ROWS := 600.0   ## the windows end above this row
const SILL := 500.0        ## the bottom of the front window
const AIM := Vector2(180, 330)

## The instruments: left edge, width, height, and the middle row at each side.
## The pages and the power columns are on the left, the radar is the round one in
## the middle, and the course, the dock and the target are on the right.
const LEFT := {"x": 18.0, "w": 92.0, "h": 88.0, "left": 622.0, "right": 622.0}
const RADAR := {"x": 136.0, "w": 88.0, "h": 88.0, "left": 618.0, "right": 618.0}
const RIGHT := {"x": 250.0, "w": 92.0, "h": 88.0, "left": 622.0, "right": 622.0}

const ARM_CAP := [Vector2(262, 691), Vector2(340, 691), Vector2(340, 721), Vector2(262, 721)]
const DRIFT_CAP := [Vector2(262, 734), Vector2(340, 734), Vector2(340, 768), Vector2(262, 768)]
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

const THROTTLE_LOW := Vector2(57, 766)
const THROTTLE_HIGH := Vector2(57, 698)
const THROTTLE_HIT := Rect2(16, 676, 88, 104)
const THROTTLE_READOUT := Rect2(124, 683, 112, 19)

## A left thumb anywhere left of this, off every control, steers.
const STEER_EDGE := 228.0


## The factions' own cockpits (tools/cockpit_art/hulls.py), with the instruments in the
## same places. Sizes in order; the capitals have a bridge.
const HULL_SIZES := ["small", "medium", "large", "bridge"]


## The picture for a faction's ship of this size, or the first cockpit for no faction.
static func picture(faction := -1, size := 0) -> Texture2D:
	if faction < 0:
		return load("res://art/cockpit.png")
	return load("res://art/cockpits/%s_%s.png" % [Designs.FACTIONS[faction], HULL_SIZES[size]])


static func slant(screen: Dictionary) -> float:
	return (screen.right - screen.left) / screen.w


## Screen coordinates (0,0 top left of the glass) to art coordinates.
static func on_screen(screen: Dictionary) -> Transform2D:
	return Transform2D(Vector2(1, slant(screen)), Vector2(0, 1), Vector2(screen.x, screen.left - screen.h / 2.0))


static func in_screen(screen: Dictionary, at: Vector2) -> Vector2:
	return on_screen(screen).affine_inverse() * at
