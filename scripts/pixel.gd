## 2D pixel art drawn in code: a small bitmap font, panels and the cockpit frame.
class_name Pixel
extends RefCounted

const UNIT := 4.0   ## one art pixel, in canvas units

## 5x7 glyphs, one number per row, the left column is the highest bit.
const GLYPHS := {
	"A": [14,17,17,31,17,17,17], "B": [30,17,17,30,17,17,30], "C": [14,17,16,16,16,17,14],
	"D": [30,17,17,17,17,17,30], "E": [31,16,16,30,16,16,31], "F": [31,16,16,30,16,16,16],
	"G": [14,17,16,23,17,17,15], "H": [17,17,17,31,17,17,17], "I": [14,4,4,4,4,4,14],
	"J": [7,2,2,2,2,18,12], "K": [17,18,20,24,20,18,17], "L": [16,16,16,16,16,16,31],
	"M": [17,27,21,21,17,17,17], "N": [17,25,21,19,17,17,17], "O": [14,17,17,17,17,17,14],
	"P": [30,17,17,30,16,16,16], "Q": [14,17,17,17,21,18,13], "R": [30,17,17,30,20,18,17],
	"S": [15,16,16,14,1,1,30], "T": [31,4,4,4,4,4,4], "U": [17,17,17,17,17,17,14],
	"V": [17,17,17,17,17,10,4], "W": [17,17,17,21,21,21,10], "X": [17,17,10,4,10,17,17],
	"Y": [17,17,10,4,4,4,4], "Z": [31,1,2,4,8,16,31],
	"0": [14,17,19,21,25,17,14], "1": [4,12,4,4,4,4,14], "2": [14,17,1,2,4,8,31],
	"3": [31,2,4,2,1,17,14], "4": [2,6,10,18,31,2,2], "5": [31,16,30,1,1,17,14],
	"6": [6,8,16,30,17,17,14], "7": [31,1,2,4,8,8,8], "8": [14,17,17,14,17,17,14],
	"9": [14,17,17,15,1,2,12],
	".": [0,0,0,0,0,12,12], ",": [0,0,0,0,12,4,8], ":": [0,12,12,0,12,12,0],
	"%": [24,25,2,4,8,19,3], "/": [0,1,2,4,8,16,0], "-": [0,0,0,31,0,0,0],
	"+": [0,4,4,31,4,4,0], "'": [12,4,8,0,0,0,0], "!": [4,4,4,4,4,0,4],
	"?": [14,17,1,2,4,0,4], "<": [2,4,8,16,8,4,2], ">": [8,4,2,1,2,4,8],
	"(": [2,4,8,8,8,4,2], ")": [8,4,2,2,2,4,8],
}

static var _atlas: ImageTexture
static var _order: Array = []


static func _font() -> ImageTexture:
	if _atlas == null:
		_order = GLYPHS.keys()
		var img := Image.create(_order.size() * 6, 8, false, Image.FORMAT_RGBA8)
		for i in _order.size():
			var rows: Array = GLYPHS[_order[i]]
			for y in 7:
				for x in 5:
					if rows[y] & (16 >> x):
						img.set_pixel(i * 6 + x, y, Color.WHITE)
		_atlas = ImageTexture.create_from_image(img)
	return _atlas


static func width(s: String, scale: int) -> float:
	return maxf(s.length() * 6 - 1, 0) * scale


## Writes s with its top left corner at `at`. `scale` is canvas units per font pixel.
static func text(on: CanvasItem, at: Vector2, s: String, scale: int, color: Color) -> void:
	var atlas := _font()
	at = at.round()
	for ch in s.to_upper():
		var i := _order.find(ch)
		if i >= 0:
			on.draw_texture_rect_region(atlas, Rect2(at, Vector2(5, 7) * scale), Rect2(i * 6, 0, 5, 7), color)
		at.x += 6 * scale


static func centred(on: CanvasItem, middle: Vector2, s: String, scale: int, color: Color) -> void:
	text(on, middle - Vector2(width(s, scale), 7 * scale) / 2.0, s, scale, color)


## Snaps a rectangle to whole art pixels.
static func snap(r: Rect2) -> Rect2:
	return Rect2((r.position / UNIT).round() * UNIT, (r.size / UNIT).round() * UNIT)


## A raised plate with cut corners and a one pixel bevel.
static func plate(on: CanvasItem, rect: Rect2, fill: Color, light: Color, dark: Color) -> void:
	var r := snap(rect)
	var u := UNIT
	on.draw_rect(Rect2(r.position.x + u, r.position.y, r.size.x - u * 2, r.size.y), fill)
	on.draw_rect(Rect2(r.position.x, r.position.y + u, r.size.x, r.size.y - u * 2), fill)
	on.draw_rect(Rect2(r.position.x + u, r.position.y, r.size.x - u * 2, u), light)
	on.draw_rect(Rect2(r.position.x, r.position.y + u, u, r.size.y - u * 2), light)
	on.draw_rect(Rect2(r.position.x + u, r.end.y - u, r.size.x - u * 2, u), dark)
	on.draw_rect(Rect2(r.end.x - u, r.position.y + u, u, r.size.y - u * 2), dark)


## A screen set into a brass bezel, with faint scan lines. Returns the glass.
static func screen(on: CanvasItem, rect: Rect2) -> Rect2:
	var r := snap(rect)
	plate(on, r, Brass.BRASS, Brass.BRASS_LIGHT, Brass.BRASS_DARK)
	var glass := r.grow(-UNIT * 3)
	on.draw_rect(glass.grow(UNIT), Brass.BRASS_DARK)
	on.draw_rect(glass, Brass.GLASS)
	var y := glass.position.y + UNIT
	while y < glass.end.y - UNIT:
		on.draw_rect(Rect2(glass.position.x, y, glass.size.x, UNIT), Color(1.0, 0.7, 0.25, 0.035))
		y += UNIT * 3
	var one := Vector2(UNIT, UNIT)
	for corner in [r.position + one, Vector2(r.end.x - UNIT * 2, r.position.y + UNIT),
			Vector2(r.position.x + UNIT, r.end.y - UNIT * 2), r.end - one * 2]:
		on.draw_rect(Rect2(corner, one), Brass.BRASS_DARK)
	return glass


## A round button made of art pixels.
static func disc(on: CanvasItem, c: Vector2, radius: float, color: Color) -> void:
	var u := UNIT * 2
	var y := -radius
	while y < radius:
		var mid := y + u / 2.0
		var half := roundf(sqrt(maxf(radius * radius - mid * mid, 0.0)) / u) * u
		on.draw_rect(Rect2(roundf(c.x / u) * u - half, roundf((c.y + y) / u) * u, half * 2.0, u), color)
		y += u


## The canopy around the view: top beam, slanted struts and the hood above the dashboard.
## Built once at art resolution and drawn scaled up.
static func frame(window: Vector2, top_inset: float) -> ImageTexture:
	var w := int(window.x / UNIT)
	var h := int(window.y / UNIT)
	var inset := int(top_inset / UNIT)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for y in h:
		var down := float(y) / h
		# How far the side struts reach in: thick at the top, thin in the middle, flaring low down.
		var side := 5.0 + maxf(0.0, 0.16 - down) * 120.0 + maxf(0.0, down - 0.8) * 150.0
		for x in w:
			var from_side := mini(x, w - 1 - x)
			var from_mid := absf(x - w / 2.0) / (w / 2.0)
			var top := inset + 4.0 + pow(from_mid, 4.0) * 7.0
			var hood := h - 7.0 - pow(from_mid, 3.0) * 14.0
			var edge := INF   # distance into the frame from its inner edge
			if y < top:
				edge = top - y
			if y >= hood:
				edge = minf(edge, y - hood + 1.0)
			if from_side < side:
				edge = minf(edge, side - from_side)
			if edge == INF:
				continue
			var color := Brass.HULL
			if edge <= 1.0:
				color = Brass.BRASS_LIGHT
			elif edge <= 2.0:
				color = Brass.BRASS
			elif edge <= 3.0:
				color = Brass.BRASS_DARK
			elif rng.randf() < 0.12:
				color = Brass.HULL.lightened(0.06)
			img.set_pixel(x, y, color)
	# Rivets along the hood and down the struts.
	for x in range(10, w - 6, 16):
		var from_mid := absf(x - w / 2.0) / (w / 2.0)
		var y := int(h - 3.0 - pow(from_mid, 3.0) * 14.0)
		img.set_pixel(x, y, Brass.BRASS_LIGHT)
		img.set_pixel(x + 1, y + 1, Brass.BRASS_DARK)
	for y in range(inset + 20, h - 30, 24):
		for x in [1, w - 2]:
			img.set_pixel(x, y, Brass.BRASS_LIGHT)
			img.set_pixel(x, y + 1, Brass.BRASS_DARK)
	return ImageTexture.create_from_image(img)
