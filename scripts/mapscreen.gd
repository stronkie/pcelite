extends Control
## The galaxy map (G, a 3D view of the 33 stars you can turn with the
## mouse) and the star chart (C, flat, with the jump gates in blue and the
## known jump holes in red).  Click a star to make it the target star.

var chart = false
var back: Callable
var yaw = 0.4
var pitch = 0.5
var zoom = 1.0
var dragging = false
var hover = -1
var sel = -1
var info: Label
var canvas: Control
var pos2d = {}

func _ready() -> void:
	var bg = UI.image("backgrounds/map.jpg")
	UI.full(bg); add_child(bg)
	canvas = Control.new()
	UI.full(canvas)
	canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	canvas.draw.connect(_draw_map)
	add_child(canvas)
	var t = UI.label("STAR CHART - JUMP GATES AND HOLES" if chart else "GALAXY MAP - THE STARS NEAR SOL", 38, UI.ORANGE, true)
	t.position = Vector2(40, 24)
	add_child(t)
	var help = UI.label("CLICK A STAR: TARGET STAR    %sWHEEL: ZOOM    ESC: BACK" % ("" if chart else "DRAG: TURN    "), 22, UI.GREY)
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help.position = Vector2(40, -50)
	help.offset_top = -50; help.offset_bottom = -20; help.offset_left = 40; help.offset_right = 1200
	add_child(help)
	var p = UI.panel()
	p.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	p.offset_left = -520; p.offset_right = -30; p.offset_top = 100; p.offset_bottom = -100
	add_child(p)
	var v = UI.vbox(10)
	p.add_child(v)
	info = UI.wrap_label("", 24)
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(info)
	v.add_child(UI.button("SET AS TARGET STAR", _set_target, 24))
	v.add_child(UI.button(("GALAXY MAP" if chart else "STAR CHART"), _swap, 24))
	v.add_child(UI.button("BACK  (ESC)", func(): back.call(), 24))
	sel = int(Game.c["target"])
	_info()

func _swap() -> void:
	chart = not chart
	get_child(2).text = "STAR CHART - JUMP GATES AND HOLES" if chart else "GALAXY MAP - THE STARS NEAR SOL"
	canvas.queue_redraw()

func _proj(s: Dictionary) -> Vector3:
	var area = Vector2(size.x - 560, size.y)
	var c = Vector2(area.x * 0.5 + 10, area.y * 0.52)
	var x = float(s["x"]); var y = float(s["y"]); var z = float(s["z"])
	if chart:
		var sc = minf(area.x, area.y) / 40.0 * zoom
		return Vector3(c.x + x * sc, c.y - y * sc, 0)
	var ca = cos(yaw); var sa = sin(yaw)
	var x1 = x * ca - y * sa
	var y1 = x * sa + y * ca
	var cb = cos(pitch); var sb = sin(pitch)
	var y2 = y1 * cb - z * sb
	var z2 = y1 * sb + z * cb
	var sc2 = minf(area.x, area.y) / 36.0 * zoom
	return Vector3(c.x + x1 * sc2, c.y - z2 * sc2, y2)

func _draw_map() -> void:
	var f = UI.font_s if UI.font_s else ThemeDB.fallback_font
	pos2d.clear()
	var here = int(Game.c["system"])
	var holes: Array = Game.c["holes"]
	# the plane of Sol on the galaxy map
	if not chart:
		var o = _proj({"x": 0, "y": 0, "z": 0})
		for r in [5, 10, 15, 20, 25]:
			var pts = PackedVector2Array()
			for k in 65:
				var a = k * TAU / 64.0
				var q = _proj({"x": cos(a) * r, "y": sin(a) * r, "z": 0})
				pts.append(Vector2(q.x, q.y))
			canvas.draw_polyline(pts, Color(0.3, 0.4, 0.6, 0.25), 1.0)
		canvas.draw_string(f, Vector2(o.x + 8, o.y + 24), "", HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	# the gate network
	var route: Array = Data.route(here, sel, holes) if sel >= 0 else []
	var route_set = {}
	if route.size() > 0 and int(route[0]) >= 0:
		for li in route: route_set[int(li)] = true
	for li in Data.links.size():
		var l: Dictionary = Data.links[li]
		if int(l["src"]) > int(l["dst"]): continue
		var hole = int(l["kind"]) == 2
		if hole and not (holes.has(li) or holes.has(int(l["rev"]))): continue
		var a = _proj(Data.systems[int(l["src"])]); var b = _proj(Data.systems[int(l["dst"])])
		var col = Color(1, 0.3, 0.25, 0.8) if hole else Color(0.3, 0.6, 1.0, 0.55)
		var w = 2.0
		if route_set.has(li) or route_set.has(int(l["rev"])):
			col = Color(1, 0.9, 0.3, 1); w = 4.0
		canvas.draw_line(Vector2(a.x, a.y), Vector2(b.x, b.y), col, w, true)
	# stars
	var order = range(Data.systems.size())
	if not chart:
		order.sort_custom(func(i, j): return _proj(Data.systems[i]).z > _proj(Data.systems[j]).z)
	for i in order:
		var s: Dictionary = Data.systems[i]
		var p = _proj(s)
		var p2 = Vector2(p.x, p.y)
		pos2d[i] = p2
		if not chart:
			var base = _proj({"x": s["x"], "y": s["y"], "z": 0})
			canvas.draw_line(p2, Vector2(base.x, base.y), Color(0.5, 0.6, 0.8, 0.35), 1.0)
		var sc: Array = s["sun_colour"]
		var col = Color(sc[0], sc[1], sc[2])
		var r = 6.0 + float(s["star"] == 4) * 3.0
		canvas.draw_circle(p2, r * 2.2, Color(col.r, col.g, col.b, 0.15))
		canvas.draw_circle(p2, r, col)
		if i == here:
			canvas.draw_arc(p2, 16, 0, TAU, 32, UI.GREEN, 3.0)
		if i == sel:
			canvas.draw_arc(p2, 22, 0, TAU, 32, UI.YELLOW, 3.0)
		if i == hover:
			canvas.draw_arc(p2, 19, 0, TAU, 32, UI.WHITE, 2.0)
		var tc = UI.WHITE if (i == here or i == sel or i == hover) else Color(0.8, 0.85, 0.95, 0.85)
		canvas.draw_string(f, p2 + Vector2(12, -8), str(s["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tc)

func _info() -> void:
	if sel < 0:
		info.text = ""
		return
	var s: Dictionary = Data.systems[sel]
	var here = int(Game.c["system"])
	var j = Data.jumps(here, sel, Game.c["holes"])
	var t = "%s\n\n%s\n%s\n%s\nTECH LEVEL %d\nPOPULATION %.1f BILLION\n\n%.2f LY FROM HERE\n%s\n\n%s" % [
		s["name"], Data.STAR_NAMES[int(s["star"])], Data.GOV_NAMES[int(s["gov"])], Data.ECON_NAMES[int(s["econ"])], s["tech"],
		float(s["pop"]) / 10.0, Data.ly(here, sel), ("YOU ARE HERE" if sel == here else (("%d GATE JUMPS" % j) if j >= 0 else "NO KNOWN ROUTE")), s["desc"]]
	if sel == int(Game.c["target"]):
		t += "\n\n(THE TARGET STAR - IN FLIGHT PRESS H)"
	info.text = t

func _set_target() -> void:
	if sel >= 0 and sel != int(Game.c["system"]):
		Game.c["target"] = sel
		Snd.play("beep")
		_info()
		canvas.queue_redraw()

func _nearest(p: Vector2) -> int:
	var best = -1; var bd = 26.0
	for i in pos2d:
		var d: float = pos2d[i].distance_to(p)
		if d < bd: bd = d; best = i
	return best

func _gui_input(e: InputEvent) -> void:
	pass

func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if dragging and not chart:
			yaw -= e.relative.x * 0.006
			pitch = clampf(pitch + e.relative.y * 0.006, -1.5, 1.5)
			canvas.queue_redraw()
		var h = _nearest(e.position)
		if h != hover:
			hover = h
			canvas.queue_redraw()
	elif e is InputEventMouseButton and e.pressed:
		if e.position.x > size.x - 540:
			return
		if e.button_index == MOUSE_BUTTON_LEFT:
			var n = _nearest(e.position)
			if n >= 0:
				sel = n
				_set_target()
				_info()
				canvas.queue_redraw()
			else:
				dragging = true
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = minf(zoom * 1.1, 4.0); canvas.queue_redraw()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = maxf(zoom / 1.1, 0.4); canvas.queue_redraw()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			dragging = true
	elif e is InputEventMouseButton and not e.pressed:
		dragging = false
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_ESCAPE, KEY_G, KEY_C, KEY_5, KEY_6]:
			get_viewport().set_input_as_handled()
			back.call()

func _process(_d: float) -> void:
	if not chart and not dragging:
		yaw += _d * 0.03
		canvas.queue_redraw()
