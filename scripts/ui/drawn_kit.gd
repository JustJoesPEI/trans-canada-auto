class_name DrawnKit
extends RefCounted
## Things the wheels draw as real objects (docs/style.md, the interface):
## label-maker tape, rounded boxes turned with what they're on, and round
## rims shaded as tubes, all lit from the top left as the brochure's sun,
## whichever way the thing is turned. Shapes go into a ShapeBatch; a tape's
## letters are drawn after the batch is flushed (tape_letters).
##
## Used by the vehicle wheel (the car's steering wheel, VehicleWheel) and
## the weapon wheel (the tapes and a loonie, WeaponWheel).

## Where the light comes from (screen space, y down): the top left.
const LIGHT := Vector2(-0.6, -0.8)
## Label-maker tape: black, red for the one pointed at, raised white capitals.
const TAPE := Color("#1e2024")
const TAPE_RED := Color("#a1281f")
const TAPE_LETTER := Color("#f5f4ee")


## A colour on a surface facing `normal`, in the light.
static func lit(c: Color, normal: Vector2, amount := 0.35) -> Color:
	var f := normal.normalized().dot(LIGHT.normalized())
	return c.lightened(f * amount) if f > 0.0 else c.darkened(-f * amount)


## A rounded box in a frame (turned and placed by xf).
static func round_box(b: ShapeBatch, xf: Transform2D, rect: Rect2, radius: float, c: Color, filled := true, width := 1.0) -> void:
	var pts := PackedVector2Array()
	var rr := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var corners := [rect.position + Vector2(rect.size.x - rr, rr), rect.end - Vector2(rr, rr), Vector2(rect.position.x + rr, rect.end.y - rr), rect.position + Vector2(rr, rr)]
	for ci in 4:
		for s in 5:
			var a := -PI * 0.5 + ci * PI * 0.5 + s * PI * 0.125
			pts.append(xf * (corners[ci] + Vector2.from_angle(a) * rr))
	if filled:
		b.draw_colored_polygon(pts, c)
	else:
		pts.append(pts[0])
		b.draw_polyline(pts, c, width, true)


## A ring round in section (a tube: a steering wheel's rim, a can's rolled
## edge), each band across it facing a little in or out. `shade(angle,
## tilt, colour)` may change a piece (grips on a wheel); null leaves it.
static func tube_ring(b: ShapeBatch, mid: Vector2, r: float, t: float, c: Color, amount := 0.2, shade: Callable = Callable()) -> void:
	var segs := 72
	var rings := 6
	for j in rings:
		var u0 := float(j) / rings
		var u1 := float(j + 1) / rings
		var r0 := r - t * 0.5 + t * u0
		var r1 := r - t * 0.5 + t * u1
		var tilt := lerpf(-1.0, 1.0, (u0 + u1) * 0.5) # -1 faces in, 1 out
		var face := sqrt(maxf(0.0, 1.0 - tilt * tilt))
		for i in segs:
			var a0 := TAU * i / segs
			var a1 := TAU * (i + 1) / segs
			var am := (a0 + a1) * 0.5
			var col := lit(c, Vector2.from_angle(am) * tilt, amount).darkened((1.0 - face) * 0.3)
			if shade.is_valid():
				col = shade.call(am, tilt, col, i)
			b.draw_colored_polygon(PackedVector2Array([
				mid + Vector2.from_angle(a0) * r0, mid + Vector2.from_angle(a1) * r0,
				mid + Vector2.from_angle(a1) * r1, mid + Vector2.from_angle(a0) * r1]), col)


## How wide a tape for `title` is (px).
static func tape_width(font: Font, title: String, fs: int, k: float) -> float:
	var w := 0.0
	for ch in title:
		w += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 2.0 * k
	return w + 22.0 * k


## A strip of label-maker tape centred at `at`, tilted; its shapes now, and
## what tape_letters needs after the flush.
static func tape(b: ShapeBatch, font: Font, title: String, fs: int, at: Vector2, tilt: float, colour: Color, letter: Color, k: float, seed := 0) -> Dictionary:
	var w := tape_width(font, title, fs, k)
	var h := fs + 14.0 * k
	var xf := Transform2D(tilt, at)
	var rect := Rect2(Vector2(-w * 0.5, -h * 0.5), Vector2(w, h))
	round_box(b, Transform2D(tilt, at + Vector2(2, 5) * k), rect, 5.0 * k, Color(0, 0, 0, 0.35))
	round_box(b, xf, rect, 5.0 * k, colour)
	# The sheen along the top and the pressed edge along the bottom.
	b.draw_line(xf * Vector2(-w * 0.5 + 6 * k, -h * 0.5 + 3 * k), xf * Vector2(w * 0.5 - 6 * k, -h * 0.5 + 3 * k), colour.lightened(0.25), maxf(1.0, k), true)
	b.draw_line(xf * Vector2(-w * 0.5 + 6 * k, h * 0.5 - 3 * k), xf * Vector2(w * 0.5 - 6 * k, h * 0.5 - 3 * k), colour.darkened(0.35), maxf(1.0, k), true)
	return {"xf": xf, "text": title, "fs": fs, "x": -w * 0.5 + 11.0 * k, "y": fs * 0.36, "gap": 2.0 * k, "colour": letter, "seed": seed, "k": k, "w": w, "h": h}


## A tape's raised capitals, each pressed a little off the line.
static func tape_letters(ci: CanvasItem, font: Font, t: Dictionary) -> void:
	ci.draw_set_transform_matrix(t["xf"])
	var x: float = t["x"]
	var fs: int = t["fs"]
	var k: float = t["k"]
	var i := 0
	for ch in str(t["text"]):
		var dy := sin(float(int(t["seed"]) * 13 + i * 7)) * 1.1 * k
		ci.draw_char(font, Vector2(x, float(t["y"]) + dy + k), ch, fs, Color(0, 0, 0, 0.45))
		ci.draw_char(font, Vector2(x, float(t["y"]) + dy), ch, fs, t["colour"])
		x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + float(t["gap"])
		i += 1
	ci.draw_set_transform(Vector2.ZERO)


## Text round an arc (stamped round a lid's edge), reading clockwise, its
## middle at angle `mid_a`.
static func arc_text(ci: CanvasItem, font: Font, text: String, fs: int, centre: Vector2, r: float, mid_a: float, c: Color) -> void:
	var total := 0.0
	for ch in text:
		total += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var a := mid_a - total / r * 0.5
	for ch in text:
		var cw := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var am := a + cw / r * 0.5
		ci.draw_set_transform(centre + Vector2.from_angle(am) * r, am + PI * 0.5)
		ci.draw_char(font, Vector2(-cw * 0.5, fs * 0.35), ch, fs, c)
		a += cw / r
	ci.draw_set_transform(Vector2.ZERO)
