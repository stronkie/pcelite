extends Control
## The map of the station you are in: every module, junction and room in its fixed place,
## with you on it.  Small at the bottom while you use the station menus, big at the top
## right while you walk around yourself.

var inter = null
var big = false
var font: Font
var bounds = Rect2()

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = load("res://fonts/FiraSans-Bold.ttf")

func _bounds() -> Rect2:
	if bounds.size.x > 0: return bounds
	var mn = Vector2(1e9, 1e9); var mx = Vector2(-1e9, -1e9)
	for r in inter.map_rects:
		var c: Vector3 = r[0]; var s: Vector2 = r[1]
		mn = mn.min(Vector2(c.x - s.x * 0.5, c.z - s.y * 0.5)); mx = mx.max(Vector2(c.x + s.x * 0.5, c.z + s.y * 0.5))
	bounds = Rect2(mn, mx - mn).grow(2.0)
	return bounds

func _draw() -> void:
	if inter == null or inter.map_rects.is_empty() or inter.cam == null: return
	var vs = get_viewport_rect().size
	var area: Rect2
	if big:
		area = Rect2(vs.x - 24 - 640, 24, 640, 330)
	else:
		var x0 = 345.0; var x1 = vs.x - 915.0
		if x1 - x0 < 280: return
		area = Rect2(x0, vs.y - 24 - 200, x1 - x0, 200)
	draw_rect(area, Color(0.02, 0.04, 0.08, 0.72))
	draw_rect(area, Color(0.3, 0.6, 0.9, 0.8), false, 2.0)
	draw_string(font, area.position + Vector2(10, 22), "STATION MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.65, 0.25))
	var b = _bounds()
	var inner = area.grow(-14)
	inner.position.y += 14; inner.size.y -= 14
	var k = minf(inner.size.x / b.size.x, inner.size.y / b.size.y)
	var off = inner.position + (inner.size - b.size * k) * 0.5
	var P = func(x: float, z: float) -> Vector2: return off + (Vector2(x, z) - b.position) * k
	var here = inter._room_at(inter.cam.global_position)
	for r in inter.map_rects:
		var c: Vector3 = r[0]; var s: Vector2 = r[1]
		var p0: Vector2 = P.call(c.x - s.x * 0.5, c.z - s.y * 0.5)
		var rect = Rect2(p0, s * k)
		var col: Color = r[2]
		var lit = r[3] != "" and inter.SIGNS.get(here, "-") == r[3]
		draw_rect(rect, col.lerp(Color.WHITE, 0.35) if lit else col.darkened(0.2))
		draw_rect(rect, Color(0.8, 0.9, 1.0, 0.6), false, 1.0)
	for r in inter.map_rects:
		if r[3] == "" or str(r[3]).begins_with("N"): continue
		var c: Vector3 = r[0]
		var fs = 13 if big else 11
		var tw = font.get_string_size(r[3], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, P.call(c.x, c.z) + Vector2(-tw * 0.5, fs * 0.35), r[3], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1))
	# you
	var cp = inter.cam.global_position
	var f = -inter.cam.global_transform.basis.z
	var pp: Vector2 = P.call(cp.x, cp.z)
	var dir = Vector2(f.x, f.z).normalized() if Vector2(f.x, f.z).length() > 0.01 else Vector2(0, -1)
	var side = Vector2(-dir.y, dir.x)
	var sz = 9.0 if big else 7.0
	draw_colored_polygon(PackedVector2Array([pp + dir * sz * 1.4, pp - dir * sz * 0.7 + side * sz * 0.8, pp - dir * sz * 0.7 - side * sz * 0.8]), Color(1.0, 0.85, 0.2))
	draw_circle(pp, 2.5, Color(0.1, 0.1, 0.1))
