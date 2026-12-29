## Where things are on the cockpit picture (art/cockpit.png), in its own 360x780 pixels.
## The numbers come from the 3D model the picture was rendered from.
class_name Cockpit
extends RefCounted

const ART := Vector2(360, 780)
const VIEW_ROWS := 718.0   ## the windows end above this row
const AIM := Vector2(180, 412)

## The three monitors: left edge, width, height, and the middle row at each side
## (the outer two are turned towards the pilot, so their picture runs on a slant).
const LEFT := {"x": 33.0, "w": 77.0, "h": 88.0, "left": 625.5, "right": 613.5}
const CENTRE := {"x": 139.0, "w": 82.0, "h": 120.0, "left": 623.0, "right": 623.0}
const RIGHT := {"x": 250.0, "w": 77.0, "h": 88.0, "left": 613.5, "right": 625.5}

const ARM_CAP := [Vector2(269, 667), Vector2(317, 667), Vector2(328, 692), Vector2(275, 692)]
const DRIFT_CAP := [Vector2(278, 706), Vector2(334, 706), Vector2(352, 746), Vector2(287, 745)]
const ARM_HIT := Rect2(258, 654, 90, 42)
const DRIFT_HIT := Rect2(262, 698, 98, 58)
const FIRE_AT := Vector2(318, 534)
const FIRE_RADIUS := 35.0
const MISSILE_AT := Vector2(258, 546)
const MISSILE_RADIUS := 21.0

## Asks the station to let you in; shown when one is near.
const DOCK_HIT := Rect2(206, 460, 80, 22)

const THROTTLE_LOW := Vector2(49, 761)
const THROTTLE_HIGH := Vector2(76, 673)
const THROTTLE_HIT := Rect2(0, 654, 98, 126)
const THROTTLE_READOUT := Rect2(134, 713, 93, 19)

## A left thumb anywhere left of this, off every control, steers.
const STEER_EDGE := 228.0


static func slant(screen: Dictionary) -> float:
	return (screen.right - screen.left) / screen.w


## Screen coordinates (0,0 top left of the glass) to art coordinates.
static func on_screen(screen: Dictionary) -> Transform2D:
	return Transform2D(Vector2(1, slant(screen)), Vector2(0, 1), Vector2(screen.x, screen.left - screen.h / 2.0))


static func in_screen(screen: Dictionary, at: Vector2) -> Vector2:
	return on_screen(screen).affine_inverse() * at
