extends Control
## The maps: SYSTEM (the star system you are in: planets, station, gates,
## lanes, bases and ships; click a place to make it your nav target or fly
## there), GALAXY (the 33 stars in 3D, turn it with the mouse) and STAR CHART
## (flat, with the jump gates in blue and the known jump holes in red).

var chart = false             # old flag: open on the star chart
var mode = -1                 # 0 system, 1 galaxy, 2 chart
var back: Callable
var yaw = 0.4
var pitch = 0.5
var zoom = 1.0
var szoom = 1.0
var span = Vector2.ZERO
var dragging = false
var hover = -1
var sel = -1
var sys_sel = null
var info: Label
var canvas: Control
var title_l: Label
var help_l: Label
var pos2d = {}
var sys_pos = []
var btn_box: VBoxContainer
var tabs: Array = []
var t = 0.0

func _ready() -> void:
	if mode < 0: mode = 2 if chart else 1
	var bg = UI.image("backgrounds/map.jpg")
	UI.full(bg); add_child(bg)
	canvas = Control.new()
	UI.full(canvas)
	canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	canvas.draw.connect(_draw_map)
	add_child(canvas)
	title_l = UI.label("", 36, UI.ORANGE, true)
	title_l.position = Vector2(40, 22)
	add_child(title_l)
	var th = UI.hbox(10)
	th.position = Vector2(40, 76)
	add_child(th)
	for i in 3:
		var ii = i
		var b = UI.button(["1  SYSTEM MAP", "2  GALAXY MAP", "3  STAR CHART"][i], func(): _set_mode(ii), 22, 230)
		th.add_child(b)
		tabs.append(b)
	help_l = UI.label("", 20, UI.GREY)
	help_l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help_l.offset_top = -46; help_l.offset_bottom = -16; help_l.offset_left = 40; help_l.offset_right = 1300
	add_child(help_l)
	var p = UI.panel()
	p.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	p.offset_left = -500; p.offset_right = -24; p.offset_top = 90; p.offset_bottom = -70
	add_child(p)
	var v = UI.vbox(10)
	p.add_child(v)
	var sc = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	info = UI.wrap_label("", 22)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(info)
	btn_box = UI.vbox(8)
	v.add_child(btn_box)
	sel = int(Game.c["target"])
	_set_mode(mode)

func _flight():
	var m = get_tree().root.get_node_or_null("Main")
	return m.flight if m else null

func _set_mode(m: int) -> void:
	mode = m
	title_l.text = ["SYSTEM MAP - " + str(Game.cur_sys()["name"]), "GALAXY MAP - THE STARS NEAR SOL", "STAR CHART - JUMP GATES AND HOLES"][m]
	help_l.text = ["CLICK A PLACE: NAV TARGET    WHEEL: ZOOM    DRAG: MOVE    ESC: BACK",
		"CLICK A STAR: TARGET STAR    DRAG: TURN    WHEEL: ZOOM    ESC: BACK",
		"CLICK A STAR: TARGET STAR    WHEEL: ZOOM    ESC: BACK"][m]
	for i in 3:
		tabs[i].modulate = UI.YELLOW if i == m else Color.WHITE
	_buttons()
	_info()
	canvas.queue_redraw()

func _buttons() -> void:
	for c in btn_box.get_children(): c.queue_free()
	var f = _flight()
	if mode == 0:
		if f:
			btn_box.add_child(UI.button("SET AS NAV TARGET", _sys_nav, 22))
			btn_box.add_child(UI.button("AUTOPILOT THERE", _sys_auto, 22))
	else:
		btn_box.add_child(UI.button("SET AS TARGET STAR", _set_target, 22))
		if f: btn_box.add_child(UI.button("PLOT COURSE (H)", _plot, 22))
		if Game.dev["on"] and f:
			btn_box.add_child(UI.button("DEV: TELEPORT THERE", _dev_tp, 22))
	btn_box.add_child(UI.button("BACK  (ESC)", func(): back.call(), 22))

# ------------------------------------------------------------------ the galaxy
func _proj(s: Dictionary) -> Vector3:
	var area = Vector2(size.x - 540, size.y - 120)
	var c = Vector2(area.x * 0.5 + 10, area.y * 0.5 + 100)
	var x = float(s["x"]); var y = float(s["y"]); var z = float(s["z"])
	if mode == 2:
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
	if mode == 0:
		_draw_system(); return
	var f = UI.font_s if UI.font_s else ThemeDB.fallback_font
	pos2d.clear()
	var here = int(Game.c["system"])
	var holes: Array = Game.c["holes"]
	if mode == 1:
		for r in [5, 10, 15, 20, 25]:
			var pts = PackedVector2Array()
			for k in 65:
				var a = k * TAU / 64.0
				var q = _proj({"x": cos(a) * r, "y": sin(a) * r, "z": 0})
				pts.append(Vector2(q.x, q.y))
			canvas.draw_polyline(pts, Color(0.3, 0.4, 0.6, 0.25), 1.0)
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
			col = Color(1, 0.9, 0.3, 0.75 + 0.25 * sin(t * 5)); w = 4.0
		canvas.draw_line(Vector2(a.x, a.y), Vector2(b.x, b.y), col, w, true)
	var order = range(Data.systems.size())
	if mode == 1:
		order.sort_custom(func(i, j): return _proj(Data.systems[i]).z > _proj(Data.systems[j]).z)
	for i in order:
		var s: Dictionary = Data.systems[i]
		var p = _proj(s)
		var p2 = Vector2(p.x, p.y)
		pos2d[i] = p2
		if mode == 1:
			var base = _proj({"x": s["x"], "y": s["y"], "z": 0})
			canvas.draw_line(p2, Vector2(base.x, base.y), Color(0.5, 0.6, 0.8, 0.35), 1.0)
		var sc: Array = s["sun_colour"]
		var col = Color(sc[0], sc[1], sc[2])
		var r = 6.0 + float(s["star"] == 4) * 3.0
		canvas.draw_circle(p2, r * (2.2 + 0.3 * sin(t * 2 + i)), Color(col.r, col.g, col.b, 0.15))
		canvas.draw_circle(p2, r, col)
		if i == here: canvas.draw_arc(p2, 16, 0, TAU, 32, UI.GREEN, 3.0)
		if i == sel: canvas.draw_arc(p2, 22 + 2 * sin(t * 4), 0, TAU, 32, UI.YELLOW, 3.0)
		if i == hover: canvas.draw_arc(p2, 19, 0, TAU, 32, UI.WHITE, 2.0)
		var tc = UI.WHITE if (i == here or i == sel or i == hover) else Color(0.8, 0.85, 0.95, 0.85)
		canvas.draw_string(f, p2 + Vector2(12, -8), str(s["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tc)

# ------------------------------------------------------------------ the system
func _sys_items() -> Array:
	## [label, world position, colour, kind, ent or null]
	var out = []
	var f = _flight()
	if f:
		for e in f.ents:
			if e.dead: continue
			if e.kind in ["sun", "planet", "station", "base", "gate", "belt", "derelict"] or (e.kind == "hole" and e.visible) or e.is_ship():
				if e == f.pl: continue
				out.append([e.label, e.global_position, _kcol(e), e.kind, e])
		return out
	var s = Game.cur_sys()
	out.append(["THE SUN", Data.v3(s["sun_pos"]), Color(1, 0.9, 0.4), "sun", null])
	for p in s["planets"]: out.append([p["name"], Data.v3(p["pos"]), Color(0.5, 0.8, 1.0), "planet", null])
	out.append([s["station"], Data.v3([0, 0, -58000]), UI.GREEN, "station", null])
	if s["belt_pos"] != null: out.append([s["belt"], Data.v3(s["belt_pos"]), UI.YELLOW, "belt", null])
	for b in s["bases"]: out.append([b["name"], Data.v3(b["pos"]), UI.GREEN, "base", null])
	for li in Data.usable_links(int(Game.c["system"]), Game.c["holes"]):
		var l = Data.links[li]
		out.append([("GATE TO " if int(l["kind"]) == 1 else "JUMP HOLE TO ") + str(Data.systems[int(l["dst"])]["name"]), Data.v3(l["pos"]), Color(0.3, 0.8, 1.0) if int(l["kind"]) == 1 else UI.RED, "gate", null])
	return out

func _kcol(e) -> Color:
	match e.kind:
		"sun": return Color(1, 0.9, 0.4)
		"planet": return Color(0.5, 0.8, 1.0)
		"station", "base": return UI.GREEN
		"gate": return Color(0.3, 0.8, 1.0)
		"hole": return UI.RED
		"belt": return UI.YELLOW
		"derelict": return UI.CYAN
		"ship":
			if e.role == Data.R_WING: return Color(0.3, 1, 1)
			if e.hostile: return UI.RED
			return Color(0.85, 0.85, 0.9)
	return UI.GREY

func _s2(p: Vector3) -> Vector2:
	var area = Vector2(size.x - 540, size.y - 120)
	var c = Vector2(area.x * 0.5 + 10, area.y * 0.5 + 100) + span
	var sc = minf(area.x, area.y) / 30000.0 * szoom
	return c + Vector2(p.x, p.z) * sc

func _draw_system() -> void:
	var f = UI.font_s if UI.font_s else ThemeDB.fallback_font
	var fl = _flight()
	sys_pos = []
	var s = Game.cur_sys()
	for p in s["planets"]:
		var r = Data.v3(p["pos"]).length()
		if r > 1: canvas.draw_arc(_s2(Vector3.ZERO), (_s2(Vector3(r, 0, 0)) - _s2(Vector3.ZERO)).x, 0, TAU, 96, Color(0.4, 0.5, 0.7, 0.3), 1.0)
	var st_pos = Data.v3([0, 0, -58000])
	for li in Data.usable_links(int(Game.c["system"]), Game.c["holes"]):
		var l = Data.links[li]
		if int(l["kind"]) == 1:
			var gp = Data.v3(l["pos"])
			var u = (gp - st_pos).normalized()
			canvas.draw_line(_s2(st_pos + u * 140), _s2(gp - u * 220), Color(1, 0.8, 0.3, 0.6 + 0.3 * sin(t * 3)), 3.0)
	for it in _sys_items():
		var p2 = _s2(it[1])
		var col: Color = it[2]
		var r = 5.0
		match it[3]:
			"sun": r = 16.0
			"planet": r = 10.0
			"station", "base": r = 7.0
		if it[3] == "ship":
			canvas.draw_rect(Rect2(p2 - Vector2(3, 3), Vector2(6, 6)), col)
		elif it[3] in ["gate", "hole"]:
			canvas.draw_arc(p2, 8, 0, TAU, 8, col, 3.0)
		else:
			canvas.draw_circle(p2, r, col)
		if it[3] != "ship" or (it[4] and it[4].hostile):
			canvas.draw_string(f, p2 + Vector2(12, 6), str(it[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)
		var key = it[4] if it[4] else it[0]
		if sys_sel != null and typeof(sys_sel) == typeof(key) and sys_sel == key:
			canvas.draw_arc(p2, 16 + 2 * sin(t * 5), 0, TAU, 24, UI.YELLOW, 2.5)
		sys_pos.append([p2, it])
	if fl and fl.pl:
		var pp = _s2(fl.pl.global_position)
		var fw: Vector3 = fl.pl.fwd()
		var d = Vector2(fw.x, fw.z).normalized() if Vector2(fw.x, fw.z).length() > 0.01 else Vector2(0, -1)
		var pts = PackedVector2Array([pp + d * 14, pp + d.rotated(2.5) * 9, pp + d.rotated(-2.5) * 9])
		canvas.draw_colored_polygon(pts, UI.WHITE)
		canvas.draw_string(f, pp + Vector2(12, -10), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.WHITE)

func _sys_nav() -> void:
	var fl = _flight()
	if fl == null or sys_sel == null or not (sys_sel is Object) or not is_instance_valid(sys_sel): return
	var i = fl.nav.find(sys_sel)
	if i < 0:
		fl.nav.append(sys_sel); i = fl.nav.size() - 1
	fl.nav_i = i
	fl.say("NAV TARGET: " + sys_sel.label, UI.CYAN)
	Snd.play("beep")

func _sys_auto() -> void:
	_sys_nav()
	var fl = _flight()
	if fl and sys_sel is Object:
		back.call()
		fl._start_autopilot()

func _plot() -> void:
	_set_target()
	var fl = _flight()
	if fl:
		back.call()
		fl._course()

func _dev_tp() -> void:
	_set_target()
	var fl = _flight()
	if fl:
		back.call()
		fl.dev_jump()

# ------------------------------------------------------------------ info
func _info() -> void:
	if mode == 0:
		if sys_sel == null or (sys_sel is Object and not is_instance_valid(sys_sel)):
			var s = Game.cur_sys()
			info.text = "%s\n\n%s\n%s\n%s\nTECH LEVEL %d\n\n%s" % [s["name"], Data.STAR_NAMES[int(s["star"])], Data.GOV_NAMES[int(s["gov"])], Data.ECON_NAMES[int(s["econ"])], s["tech"], s["desc"]]
		else:
			var fl = _flight()
			var nm = sys_sel.label if sys_sel is Object else str(sys_sel)
			var d = ""
			if fl and sys_sel is Object:
				d = "\n\n%d KM AWAY" % int(fl.pl.global_position.distance_to(sys_sel.global_position) * 10.0)
				if sys_sel.is_ship():
					d += "\n%s\nHULL %d%%\n%s" % [sys_sel.def.get("name", ""), int(100.0 * sys_sel.hull / maxf(1, sys_sel.max_hull)), "HOSTILE" if sys_sel.hostile else "NOT HOSTILE"]
			info.text = nm + d
		return
	if sel < 0:
		info.text = ""; return
	var s: Dictionary = Data.systems[sel]
	var here = int(Game.c["system"])
	var j = Data.jumps(here, sel, Game.c["holes"])
	var tx = "%s\n\n%s\n%s\n%s\nTECH LEVEL %d\nPOPULATION %.1f BILLION\n\n%.2f LY FROM HERE\n%s\n\n%s" % [
		s["name"], Data.STAR_NAMES[int(s["star"])], Data.GOV_NAMES[int(s["gov"])], Data.ECON_NAMES[int(s["econ"])], s["tech"],
		float(s["pop"]) / 10.0, Data.ly(here, sel), ("YOU ARE HERE" if sel == here else (("%d GATE JUMPS" % j) if j >= 0 else "NO KNOWN ROUTE")), s["desc"]]
	var tp = Game.trade_tips_for(sel) if Game.has_method("trade_tips_for") else ""
	if tp != "": tx += "\n\n" + tp
	if sel == int(Game.c["target"]):
		tx += "\n\n(THE TARGET STAR - IN FLIGHT PRESS H)"
	info.text = tx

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

func _nearest_sys(p: Vector2):
	var best = null; var bd = 22.0
	for sp in sys_pos:
		var d: float = sp[0].distance_to(p)
		if d < bd: bd = d; best = sp[1][4] if sp[1][4] else sp[1][0]
	return best

func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if dragging:
			if mode == 1:
				yaw -= e.relative.x * 0.006
				pitch = clampf(pitch + e.relative.y * 0.006, -1.5, 1.5)
			elif mode == 0:
				span += e.relative
		if mode != 0:
			hover = _nearest(e.position)
	elif e is InputEventMouseButton and e.pressed:
		if e.position.x > size.x - 520 or e.position.y < 120:
			return
		if e.button_index == MOUSE_BUTTON_LEFT:
			if mode == 0:
				var n0 = _nearest_sys(e.position)
				if n0 != null:
					sys_sel = n0; Snd.play("beep", -8); _info()
				else:
					dragging = true
				return
			var n = _nearest(e.position)
			if n >= 0:
				sel = n
				_set_target()
				_info()
			else:
				dragging = true
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP:
			if mode == 0: szoom = minf(szoom * 1.15, 40.0)
			else: zoom = minf(zoom * 1.1, 4.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mode == 0: szoom = maxf(szoom / 1.15, 0.3)
			else: zoom = maxf(zoom / 1.1, 0.4)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			dragging = true
	elif e is InputEventMouseButton and not e.pressed:
		dragging = false
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: _set_mode(0); get_viewport().set_input_as_handled()
			KEY_2: _set_mode(1); get_viewport().set_input_as_handled()
			KEY_3: _set_mode(2); get_viewport().set_input_as_handled()
			KEY_ESCAPE, KEY_G, KEY_C, KEY_Y:
				get_viewport().set_input_as_handled()
				back.call()

func _process(d: float) -> void:
	t += d
	if mode == 1 and not dragging:
		yaw += d * 0.03
	canvas.queue_redraw()
	if mode == 0 and Engine.get_process_frames() % 20 == 0:
		_info()
