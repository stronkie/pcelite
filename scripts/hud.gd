extends Control
## The flight display: cockpit frame, scanner, bars, targets, messages, radio.

var flight
var t = 0.0
var cockpit_tex: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	cockpit_tex = Art.tex("ui/cockpit.png")

func _process(d: float) -> void:
	t += d
	queue_redraw()

func _col(e) -> Color:
	match e.kind:
		"ship":
			if e.role == Data.R_WING: return Color(0.3, 1.0, 1.0)
			if e.hostile: return UI.RED
			if e.role == Data.R_POLICE: return Color(0.4, 0.6, 1.0)
			return Color(0.85, 0.85, 0.9)
		"station", "base": return UI.GREEN
		"rock", "frag", "crate": return UI.YELLOW
		"missile", "mine": return Color(1, 0.5, 0.1)
		"gate", "ring": return Color(0.3, 0.8, 1.0)
		"hole": return UI.RED
	return UI.GREY

func _draw() -> void:
	var f = flight
	if f == null or f.pl == null or f.cam == null: return
	var vs = size
	var font: Font = UI.font_m if UI.font_m else ThemeDB.fallback_font
	var fb: Font = UI.font_b if UI.font_b else ThemeDB.fallback_font
	var cam: Camera3D = f.cam
	if f.demo: return
	if f.cine.size() > 0:
		# film bars, a caption, the fade
		var bh = vs.y * 0.1
		draw_rect(Rect2(0, 0, vs.x, bh), Color.BLACK)
		draw_rect(Rect2(0, vs.y - bh, vs.x, bh), Color.BLACK)
		var cap = {"out_station": "LAUNCHING FROM " + str(f.sysd["station"]), "in_station": "DOCKING AT " + str(f.sysd["station"]),
			"out_planet": "TAKE-OFF", "in_planet": "ENTERING THE ATMOSPHERE", "out_base": "LEAVING THE BASE", "in_base": "DOCKING",
			"out_gate": "ARRIVING IN " + str(f.sysd["name"])}.get(str(f.cine["kind"]), "")
		_center(fb, cap, vs.y - bh * 0.45, 30, Color(1, 1, 1, 0.9))
		draw_string(font, Vector2(vs.x - 330, bh * 0.6), "SPACE: SKIP", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.GREY)
		if f.fade_a > 0: draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, f.fade_a))
		return
	var cockpit: bool = Game.opt["cockpit"] and int(Game.opt["camera"]) == 0 and f.dead_t < 0
	# white flash (gate jumps), hit flashes round the edges
	if f.flash > 0:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 1, 1, f.flash))
	if f.hit_flash.a > 0.01:
		var hc: Color = f.hit_flash
		for i in 12:
			var w = 14.0 * (12 - i)
			var c2 = Color(hc.r, hc.g, hc.b, hc.a * 0.09)
			draw_rect(Rect2(0, 0, w, vs.y), c2); draw_rect(Rect2(vs.x - w, 0, w, vs.y), c2)
			draw_rect(Rect2(0, 0, vs.x, w * 0.6), c2); draw_rect(Rect2(0, vs.y - w * 0.6, vs.x, w * 0.6), c2)
	_lens_flare(vs)
	if cockpit and cockpit_tex:
		draw_texture_rect(cockpit_tex, Rect2(Vector2.ZERO, vs), false)
	if f.dead_t >= 0:
		_center(fb, "YOUR SHIP IS DESTROYED - GAME OVER", vs.y * 0.4, 48, UI.RED)
		return
	# brackets on things
	var nt = f.nav_target()
	for e in f.ents:
		if e == f.pl or e.dead: continue
		if not (e.is_ship() or e.kind in ["missile", "crate", "frag", "mine"] or e == nt or e == f.lock): continue
		var d: float = e.position.distance_to(f.pl.position)
		if d > 5000 and e != nt and e != f.lock: continue
		if cam.is_position_behind(e.position): continue
		var p = cam.unproject_position(e.position)
		var c = _col(e)
		var r = clampf(e.radius * 900.0 / maxf(d, 1.0), 10, 90)
		_bracket(p, r, Color(c.r, c.g, c.b, 0.85), 2.0)
		if e.is_ship() and d < 1500:
			draw_string(font, p + Vector2(r + 4, -r), e.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c)
			var hp: float = clampf(e.hull / maxf(e.max_hull, 1.0), 0, 1)
			draw_rect(Rect2(p + Vector2(-r, r + 4), Vector2(2 * r * hp, 4)), c)
	# the nav target
	if nt:
		var d2: float = nt.position.distance_to(f.pl.position)
		var label: String = "%s  %s" % [nt.label, _dist(d2)]
		if not cam.is_position_behind(nt.position):
			var p2 = cam.unproject_position(nt.position)
			if Rect2(Vector2.ZERO, vs).has_point(p2):
				_diamond(p2, 22, UI.CYAN)
				draw_string(font, p2 + Vector2(26, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UI.CYAN)
			else:
				_edge_arrow(p2, vs, UI.CYAN, label, font)
		else:
			var p3 = cam.unproject_position(f.pl.position * 2.0 - nt.position)
			_edge_arrow(vs - p3, vs, UI.CYAN, label, font)
	if f.lock and is_instance_valid(f.lock) and not cam.is_position_behind(f.lock.position):
		var lp = cam.unproject_position(f.lock.position)
		draw_arc(lp, 30 + sin(t * 8) * 3, 0, TAU, 32, UI.RED, 3)
	# the target star in the sky
	var ts = int(Game.c["target"])
	if f.star_dirs.has(ts):
		var sp = cam.global_position + f.star_dirs[ts] * 5000.0
		if not cam.is_position_behind(sp):
			var p4 = cam.unproject_position(sp)
			draw_arc(p4, 14, 0, TAU, 20, UI.YELLOW, 1.5)
			draw_string(font, p4 + Vector2(18, 5), "TARGET STAR: " + str(Data.systems[ts]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.YELLOW)
	_target_panel(nt, vs, font, fb)
	# crosshair and the mouse pointer
	var c0 = vs * 0.5
	draw_line(c0 + Vector2(-18, 0), c0 + Vector2(-6, 0), Color(0.6, 1, 0.7, 0.8), 2)
	draw_line(c0 + Vector2(18, 0), c0 + Vector2(6, 0), Color(0.6, 1, 0.7, 0.8), 2)
	draw_line(c0 + Vector2(0, -18), c0 + Vector2(0, -6), Color(0.6, 1, 0.7, 0.8), 2)
	draw_line(c0 + Vector2(0, 18), c0 + Vector2(0, 6), Color(0.6, 1, 0.7, 0.8), 2)
	if Game.opt["mouse"] and not f.autopilot and f.lane.is_empty():
		var m: Vector2 = f.mouse_pos
		draw_line(m + Vector2(-14, 0), m + Vector2(14, 0), UI.RED, 2)
		draw_line(m + Vector2(0, -14), m + Vector2(0, 14), UI.RED, 2)
		draw_arc(m, 9, 0, TAU, 20, Color(1, 0.3, 0.2, 0.7), 1.5)
	# the scanner
	_scanner(Vector2(vs.x * 0.5, vs.y - 120), Vector2(260, 85))
	# bars (left)
	var x = 40.0; var y = vs.y - 250.0
	var sh: float = f.shield / maxf(Game.max_shield(), 1.0)
	_bar(x, y, "SHIELDS", sh, Color(0.3, 0.7, 1.0), font); y += 34
	_bar(x, y, "HULL", float(Game.c["hull"]) / maxf(Game.max_hull(), 1.0), UI.GREEN if Game.c["hull"] > Game.max_hull() * 0.3 else UI.RED, font); y += 34
	_bar(x, y, "FUEL", float(Game.c["fuel"]) / Game.MAX_FUEL, UI.YELLOW, font); y += 34
	_bar(x, y, "LASER TEMP", f.heat / 100.0, UI.RED if f.overheated else Color(1, 0.6, 0.2), font); y += 34
	var spd: float = f.pl.vel.length()
	_bar(x, y, "SPEED %d" % int(spd * 10), clampf(spd / (f.pl.max_speed * 1.7), 0, 1), UI.WHITE, font); y += 34
	if f.cruise == 1:
		_bar(x, y, "CRUISE CHARGING", 1.0 - f.cruise_t / 3.0, UI.CYAN, font)
	# right panel
	var rx = vs.x - 430.0; var ry = vs.y - 250.0
	var lines = [
		["SYSTEM", str(f.sysd["name"])], ["CREDITS", Data.cr(Game.credits())],
		["MISSILES", "%d%s" % [Game.c["missiles"], "  ARMED" if f.missile_armed and f.lock else ""]],
		["BATT/NANO", "%d / %d" % [Game.c["batt"], Game.c["nano"]]], ["MINES/DISR", "%d / %d" % [Game.c["mines"], Game.c["disrupt"]]],
		["HOLD", "%d / %dT" % [Game.cargo_used(), Game.cargo_cap()]]]
	for l in lines:
		draw_string(font, Vector2(rx, ry), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.GREY)
		draw_string(font, Vector2(rx + 140, ry), l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UI.WHITE)
		ry += 30
	# states (top)
	var st = []
	if f.cruise == 2: st.append("CRUISE")
	if f.engine_kill: st.append("ENGINE KILL")
	if f.autopilot: st.append("DOCKING COMPUTER" if f.dock_comp else "AUTOPILOT")
	if f.lane.size() > 0: st.append("TRADE LANE")
	if f.tractor: st.append("TRACTOR")
	if Game.dev["on"] or Game.dev["god"]: st.append("DEV")
	if Game.wing_count() > 0 or f.wing_mode != "form": st.append("WINGMEN: " + {"form": "FORM UP", "attack": "ATTACK", "free": "FREE"}[f.wing_mode])
	if st.size() > 0:
		_center(fb, "  ".join(st), 70, 26, UI.CYAN)
	_center(font, "MISSION: " + Game.objective(), 34, 18, Color(0.8, 0.85, 0.95, 0.8))
	# messages
	var my = vs.y * 0.24
	for m in f.msgs:
		var col: Color = m[2]
		col.a = clampf(m[1], 0, 1)
		_center(fb, m[0], my, 28, col)
		my += 36
	# radio (left top)
	var ry2 = 120.0
	for r in f.radio:
		draw_string(font, Vector2(40, ry2), "RADIO: " + r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.6, 1, 0.8, clampf(r[1], 0, 1)))
		ry2 += 26
	if f.paused:
		_center(fb, "PAUSED - PRESS P", vs.y * 0.5, 44, UI.YELLOW)
	if f.quit_ask:
		_center(fb, "QUIT TO THE TITLE?  Y / N", vs.y * 0.5, 44, UI.YELLOW)

func _dist(d: float) -> String:
	var km = d * 10.0
	if km >= 1000: return "%.1f MM" % (km / 1000.0)
	return "%d KM" % int(km)

func _center(font: Font, s: String, y: float, sz: int, col: Color) -> void:
	var w = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string(font, Vector2((size.x - w) * 0.5 + 2, y + 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, col.a * 0.7))
	draw_string(font, Vector2((size.x - w) * 0.5, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _bar(x: float, y: float, name: String, v: float, col: Color, font: Font) -> void:
	draw_string(font, Vector2(x, y - 4), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.GREY)
	draw_rect(Rect2(x + 150, y - 16, 220, 14), Color(0.1, 0.12, 0.16, 0.8))
	draw_rect(Rect2(x + 150, y - 16, 220 * clampf(v, 0, 1), 14), col)

func _bracket(p: Vector2, r: float, c: Color, w: float) -> void:
	var l = r * 0.4
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var cp = p + Vector2(sx * r, sy * r)
			draw_line(cp, cp - Vector2(sx * l, 0), c, w)
			draw_line(cp, cp - Vector2(0, sy * l), c, w)

func _diamond(p: Vector2, r: float, c: Color) -> void:
	var pts = PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0), p + Vector2(0, -r)])
	draw_polyline(pts, c, 2.5)

func _edge_arrow(p: Vector2, vs: Vector2, c: Color, label: String, font: Font) -> void:
	var cen = vs * 0.5
	var d = (p - cen)
	if d.length() < 1: d = Vector2(0, -1)
	d = d.normalized()
	var m = 70.0
	var tx = (vs.x * 0.5 - m) / maxf(absf(d.x), 0.001)
	var ty = (vs.y * 0.5 - m) / maxf(absf(d.y), 0.001)
	var q = cen + d * minf(tx, ty)
	var a = d.angle()
	var pts = PackedVector2Array([q + Vector2(20, 0).rotated(a), q + Vector2(-10, 12).rotated(a), q + Vector2(-10, -12).rotated(a)])
	draw_colored_polygon(pts, c)
	draw_string(font, q - d * 40 + Vector2(-80, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c)

func _scanner(c: Vector2, r: Vector2) -> void:
	var f = flight
	var pts = PackedVector2Array()
	for k in 49:
		var a = k * TAU / 48.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, Color(0.02, 0.06, 0.1, 0.65))
	draw_polyline(pts, Color(0.3, 0.7, 1.0, 0.8), 2)
	draw_line(c - Vector2(r.x, 0), c + Vector2(r.x, 0), Color(0.3, 0.7, 1.0, 0.3), 1)
	draw_line(c - Vector2(0, r.y), c + Vector2(0, r.y), Color(0.3, 0.7, 1.0, 0.3), 1)
	var inv: Transform3D = f.pl.global_transform.affine_inverse()
	var rng = 3000.0
	for e in f.ents:
		if e == f.pl or e.dead or e.kind in ["sun", "planet", "belt"]: continue
		if e.kind == "hole" and not e.visible: continue
		var l: Vector3 = inv * e.position
		if l.length() > rng: continue
		var sx = l.x / rng * r.x
		var sy = l.z / rng * r.y
		var hy = -l.y / rng * r.y * 1.2
		var base = c + Vector2(sx, sy)
		var col = _col(e)
		draw_line(base, base + Vector2(0, hy), Color(col.r, col.g, col.b, 0.6), 1.5)
		draw_rect(Rect2(base + Vector2(-3, hy - 3), Vector2(6, 6)), col)

func _target_panel(nt, vs: Vector2, font: Font, fb: Font) -> void:
	if nt == null: return
	var f = flight
	var x = vs.x - 430.0; var y = 110.0
	draw_rect(Rect2(x - 12, y - 30, 410, 150 if nt.is_ship() else 70), Color(0.02, 0.05, 0.1, 0.6))
	draw_string(fb, Vector2(x, y), nt.label, HORIZONTAL_ALIGNMENT_LEFT, 390, 22, _col(nt))
	var d: float = nt.position.distance_to(f.pl.position)
	draw_string(font, Vector2(x, y + 26), _dist(d) + ("   " + str(nt.def.get("name", "")) if nt.is_ship() else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.GREY)
	if nt.is_ship():
		draw_string(font, Vector2(x, y + 52), "SHIELD", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.GREY)
		draw_rect(Rect2(x + 80, y + 40, 200, 10), Color(0.1, 0.1, 0.15))
		draw_rect(Rect2(x + 80, y + 40, 200 * clampf(nt.shield / maxf(1.0, nt.max_hull * 0.35), 0, 1), 10), Color(0.3, 0.7, 1.0))
		draw_string(font, Vector2(x, y + 74), "HULL", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.GREY)
		draw_rect(Rect2(x + 80, y + 62, 200, 10), Color(0.1, 0.1, 0.15))
		draw_rect(Rect2(x + 80, y + 62, 200 * clampf(nt.hull / maxf(1.0, nt.max_hull), 0, 1), 10), UI.GREEN)
		var role = {Data.R_PIRATE: "BLACK NOVA", Data.R_POLICE: "NAVY", Data.R_TRADER: "TRADER", Data.R_ALIEN: "KHARR", Data.R_BOSS: "BLACK NOVA", Data.R_MOTHER: "KHARR", Data.R_WING: "YOUR WINGMAN"}.get(nt.role, "")
		var b = int(nt.def.get("bounty", 0))
		draw_string(font, Vector2(x, y + 100), "%s%s%s" % [role, "   HOSTILE" if nt.hostile else "", ("   BOUNTY %d CR" % b) if b > 0 and nt.role in [Data.R_PIRATE, Data.R_BOSS, Data.R_ALIEN] else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.RED if nt.hostile else UI.CYAN)

func _lens_flare(vs: Vector2) -> void:
	var f = flight
	var sun = null
	for e in f.ents:
		if e.kind == "sun": sun = e; break
	if sun == null or f.cam.is_position_behind(sun.position): return
	var p = f.cam.unproject_position(sun.position)
	if not Rect2(-200, -200, vs.x + 400, vs.y + 400).has_point(p): return
	# hidden behind a planet or the station?
	var dir = (sun.position - f.cam.global_position).normalized()
	for e in f.ents:
		if e.kind in ["planet", "station"]:
			var oc = e.position - f.cam.global_position
			var tt = oc.dot(dir)
			if tt > 0 and (oc - dir * tt).length() < e.radius: return
	var c = vs * 0.5
	var k = clampf(1.0 - (p - c).length() / (vs.x * 0.7), 0, 1)
	if k <= 0: return
	var sc: Array = f.sysd["sun_colour"]
	var col = Color(sc[0], sc[1], sc[2])
	for i in 6:
		var t2 = [0.3, 0.55, 0.8, 1.1, 1.4, 1.75][i]
		var q = p.lerp(c, t2 * 1.0) if t2 <= 1.0 else c + (c - p) * (t2 - 1.0)
		var r = [40, 18, 70, 26, 110, 34][i]
		draw_circle(q, r, Color(col.r, col.g * 0.9, col.b * 0.8 + 0.2 * (i % 2), 0.05 * k))
		draw_arc(q, r, 0, TAU, 32, Color(col.r, col.g, col.b, 0.08 * k), 2.0)
	draw_line(p - Vector2(vs.x * 0.3 * k, 0), p + Vector2(vs.x * 0.3 * k, 0), Color(col.r, col.g, col.b, 0.25 * k), 3.0)
