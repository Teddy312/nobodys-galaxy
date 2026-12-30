## Where things are on the cockpit picture (art/cockpit.png), in its own 360x780 pixels.
## The numbers come from the 3D model the picture was rendered from.
class_name Cockpit
extends RefCounted

const ART := Vector2(360, 780)
const VIEW_ROWS := 612.0   ## the windows end above this row
const AIM := Vector2(180, 306)

## The three monitors: left edge, width, height, and the middle row at each side
## (the outer two are turned towards the pilot, so their picture runs on a slant).
const LEFT := {"x": 33.0, "w": 77.0, "h": 88.0, "left": 519.5, "right": 507.5}
const CENTRE := {"x": 139.0, "w": 82.0, "h": 120.0, "left": 517.0, "right": 517.0}
const RIGHT := {"x": 250.0, "w": 77.0, "h": 88.0, "left": 507.5, "right": 519.5}

const ARM_CAP := [Vector2(269, 561), Vector2(317, 561), Vector2(328, 586), Vector2(275, 586)]
const DRIFT_CAP := [Vector2(278, 600), Vector2(334, 600), Vector2(352, 640), Vector2(287, 639)]
const ARM_HIT := Rect2(258, 548, 90, 42)
const DRIFT_HIT := Rect2(262, 592, 98, 58)
const FIRE_AT := Vector2(318, 697)
const FIRE_RADIUS := 35.0
const MISSILE_AT := Vector2(256, 690)
const MISSILE_RADIUS := 21.0

## Asks the station to let you in; shown when one is near.
const DOCK_HIT := Rect2(206, 354, 80, 22)
## Starts and stops super cruise. The autopilot button uses the docking button's place.
const CRUISE_HIT := Rect2(74, 354, 80, 22)
const JUMP_HIT := Rect2(206, 354, 80, 22)

const THROTTLE_LOW := Vector2(49, 655)
const THROTTLE_HIGH := Vector2(76, 567)
const THROTTLE_HIT := Rect2(0, 548, 98, 132)
const THROTTLE_READOUT := Rect2(134, 607, 93, 19)

## A left thumb anywhere left of this, off every control, steers.
const STEER_EDGE := 228.0


static func slant(screen: Dictionary) -> float:
	return (screen.right - screen.left) / screen.w


## Screen coordinates (0,0 top left of the glass) to art coordinates.
static func on_screen(screen: Dictionary) -> Transform2D:
	return Transform2D(Vector2(1, slant(screen)), Vector2(0, 1), Vector2(screen.x, screen.left - screen.h / 2.0))


static func in_screen(screen: Dictionary, at: Vector2) -> Vector2:
	return on_screen(screen).affine_inverse() * at
