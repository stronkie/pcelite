extends Node3D
## Inside a station, base or planet port.
##
## One main corridor with a moving walkway, the hangar at its end and the
## rooms on both sides.  Every room is a closed box (floor, ceiling, four
## walls) with a sliding door to the corridor, so nothing of space shows
## except where it should: the hangar's bay doors when they open and the big
## window of the observation deck.  Choosing a menu option walks you there
## at eye height: out of the door, along the corridor, in through the other
## door.  The people are the characters of the World of Stronkie remake.

const ROOMS = ["hangar", "market", "equipment", "shipyard", "bar", "bulletin", "commander", "sysdata"]
const SIGNS = {"hangar": "HANGAR", "market": "MARKET", "equipment": "EQUIPMENT", "shipyard": "SHIPYARD", "bar": "THE BAR",
	"bulletin": "BULLETIN BOARD", "commander": "QUARTERS", "sysdata": "OBSERVATION DECK"}
## rooms along the corridor: [name, side (-1 left / +1 right), width, depth, height]
const LAYOUT = [["market", -1, 22.0, 24.0, 9.0], ["equipment", -1, 18.0, 18.0, 7.0], ["bulletin", -1, 14.0, 14.0, 6.0], ["commander", -1, 12.0, 12.0, 4.2],
	["bar", 1, 22.0, 20.0, 6.5], ["shipyard", 1, 28.0, 34.0, 14.0], ["sysdata", 1, 20.0, 20.0, 8.0]]
const EYE = 1.7
const CW = 3.0                 # half the corridor width (inside)
const CH = 4.5                 # corridor height
const DOOR_W = 3.0
const DOOR_H = 3.2
const FRAMING = 0.3            # the station menus cover the right half: look a bit to the right of things
## who the bar patrons are (Data.PATRONS order) in the remake's costumes
const PATRON_LOOK = ["queen", "edmund", "roger", "pilotguard", "lyra", "zooma", "gobbo", "vex", "quill", "roger",
	"bix", "guard", "lumi", "pip", "gobbo", "rabbit", "bix", "sage"]

var kind = "station"
var cam: Camera3D
var room = ""
var rooms = {}                 # name -> {node, w, d, h, stand, look}
var doors: Array = []
var people: Array = []
var t = 0.0
var walk = {}                  # the walk between rooms in progress
var corridor_len = 0.0
var ship_node: Node3D
var hangar: Node3D
var pad_pos = Vector3.ZERO     # hangar-local
var bay_l: Node3D
var bay_r: Node3D
var bay_open = 0.0
var bay_lights: Array = []
var yard_node: Node3D
var yard_label: Label3D
var yard_screen: MeshInstance3D
var market_board: Label3D
var bulletin_board: Label3D
var belt_mat: StandardMaterial3D
var mat_wall: StandardMaterial3D
var mat_floor: StandardMaterial3D
var mat_trim: StandardMaterial3D
var mat_panel: StandardMaterial3D
var light_col = Color(0.85, 0.9, 1.0)
var accent = Color(0.3, 0.8, 1.0)
var outdoor = false
var arriving = false
var ship_anim = {}
var people_info = {}
var font: Font

func setup(k: String) -> void:
	kind = k
	outdoor = k == "port"
	font = load("res://fonts/FiraSans-Bold.ttf")
	var pj = FileAccess.open("res://art/people/people.json", FileAccess.READ)
	if pj: people_info = JSON.parse_string(pj.get_as_text())
	_style()
	_env()
	_build_layout()
	cam = Camera3D.new()
	cam.fov = 64
	cam.near = 0.05
	cam.far = 8000
	add_child(cam)
	cam.current = true
	room = "hangar"
	_stand_cam("hangar")

# ------------------------------------------------------------------ looks
func _style() -> void:
	var tex = {"station": "stations/station", "outpost": "stations/outpost", "battleship": "stations/battleship", "pirbase": "stations/pirbase", "port": "stations/outpost"}.get(kind, "stations/station")
	var tint = {"station": Color(0.78, 0.8, 0.84), "outpost": Color(0.8, 0.72, 0.6), "battleship": Color(0.6, 0.64, 0.7), "pirbase": Color(0.55, 0.47, 0.42), "port": Color(0.88, 0.84, 0.78)}.get(kind, Color.WHITE)
	light_col = {"station": Color(0.92, 0.95, 1.0), "outpost": Color(1.0, 0.88, 0.7), "battleship": Color(0.82, 0.88, 1.0), "pirbase": Color(1.0, 0.65, 0.45), "port": Color(1.0, 0.96, 0.88)}.get(kind, Color.WHITE)
	accent = {"station": Color(0.3, 0.8, 1.0), "outpost": Color(1.0, 0.65, 0.2), "battleship": Color(0.4, 0.6, 1.0), "pirbase": Color(1.0, 0.3, 0.15), "port": Color(1.0, 0.75, 0.3)}.get(kind, accent)
	mat_wall = StandardMaterial3D.new()
	mat_wall.albedo_texture = Art.tex(tex + ".png")
	mat_wall.albedo_color = tint
	mat_wall.uv1_triplanar = true
	mat_wall.uv1_scale = Vector3(0.18, 0.18, 0.18)
	mat_wall.metallic = 0.2; mat_wall.roughness = 0.7
	mat_panel = StandardMaterial3D.new()
	mat_panel.albedo_texture = _panel_tex()
	mat_panel.albedo_color = tint.lightened(0.15)
	mat_panel.uv1_triplanar = true
	mat_panel.uv1_scale = Vector3(0.25, 0.25, 0.25)
	mat_panel.metallic = 0.25; mat_panel.roughness = 0.55
	mat_floor = StandardMaterial3D.new()
	mat_floor.albedo_texture = _floor_tex()
	mat_floor.uv1_triplanar = true
	mat_floor.uv1_scale = Vector3(0.25, 0.25, 0.25)
	mat_floor.albedo_color = tint.lightened(0.2)
	mat_floor.metallic = 0.3; mat_floor.roughness = 0.55
	mat_trim = StandardMaterial3D.new()
	mat_trim.albedo_color = Color(0.22, 0.23, 0.26); mat_trim.metallic = 0.6; mat_trim.roughness = 0.35

func _floor_tex() -> Texture2D:
	var img = Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var v = 0.34 + 0.03 * sin(x * 0.7) * sin(y * 0.9)
			if x % 64 < 2 or y % 64 < 2: v = 0.18
			if (x + 8) % 64 < 3 and (y + 8) % 64 < 3: v = 0.55
			img.set_pixel(x, y, Color(v, v, v * 1.04))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _panel_tex() -> Texture2D:
	## wall panels: big plates with seams and a few vents
	var img = Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var v = 0.62 + 0.03 * sin(x * 0.11 + y * 0.07)
			if x % 128 < 3 or y % 128 < 3: v = 0.3
			if x % 128 > 124 or y % 128 > 124: v = 0.75
			if y % 128 > 90 and y % 128 < 110 and x % 128 > 20 and x % 128 < 60 and (y % 4) < 2: v = 0.25
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _belt_tex() -> Texture2D:
	var img = Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var v = 0.08
			var c = absi(x - 32)
			if (y + c) % 32 < 5 and c < 20: v = 0.9
			img.set_pixel(x, y, Color(v * 0.4, v * 0.8, v) if v > 0.5 else Color(v, v, v * 1.2))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _env() -> void:
	var we = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	if outdoor:
		var ps = ProceduralSkyMaterial.new()
		var pc: Array = Game.cur_sys()["planets"][max(0, int(Game.c["port"]) - 1)]["colour"]
		var pcol = Color(pc[0], pc[1], pc[2])
		ps.sky_top_color = pcol.lerp(Color(0.2, 0.35, 0.8), 0.6).darkened(0.2)
		ps.sky_horizon_color = pcol.lerp(Color(1.0, 0.75, 0.5), 0.5)
		ps.ground_bottom_color = pcol.darkened(0.6)
		ps.ground_horizon_color = pcol.darkened(0.2)
		ps.sun_angle_max = 30
		sky.sky_material = ps
	else:
		## only seen through the open bay doors and the observation window
		var pm = PanoramaSkyMaterial.new()
		pm.panorama = Art.tex("space/sky_%d.jpg" % int(Game.cur_sys()["star"]))
		pm.energy_multiplier = 0.8
		sky.sky_material = pm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = light_col.darkened(0.45)
	e.ambient_light_energy = 1.35 if kind != "pirbase" else 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	e.glow_intensity = 0.6
	e.glow_hdr_threshold = 0.9
	e.ssao_enabled = true
	we.environment = e
	add_child(we)
	var sun = DirectionalLight3D.new()
	var sc: Array = Game.cur_sys()["sun_colour"]
	sun.light_color = Color(sc[0], sc[1], sc[2]).lerp(Color.WHITE, 0.5)
	sun.light_energy = 1.2 if outdoor else 0.0
	sun.rotation = Vector3(-0.7, 0.6, 0)
	sun.shadow_enabled = outdoor
	add_child(sun)

# ------------------------------------------------------------------ building blocks
func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var b = BoxMesh.new(); b.size = size
	var mi = MeshInstance3D.new(); mi.mesh = b; mi.material_override = mat; mi.position = pos
	(parent if parent else self).add_child(mi)
	return mi

func _cyl(r: float, h: float, pos: Vector3, mat: Material, parent: Node3D = null, r2 := -1.0) -> MeshInstance3D:
	var c = CylinderMesh.new(); c.top_radius = r if r2 < 0 else r2; c.bottom_radius = r; c.height = h; c.radial_segments = 24
	var mi = MeshInstance3D.new(); mi.mesh = c; mi.material_override = mat; mi.position = pos
	(parent if parent else self).add_child(mi)
	return mi

func _glow(col: Color, e := 3.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = e
	return m

func _mat(col: Color, metal := 0.3, rough := 0.6) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = col; m.metallic = metal; m.roughness = rough
	return m

func _light(pos: Vector3, col: Color, energy := 2.0, rng := 18.0, parent: Node3D = null) -> OmniLight3D:
	var l = OmniLight3D.new()
	l.position = pos; l.light_color = col; l.light_energy = energy; l.omni_range = rng
	l.omni_attenuation = 0.8
	(parent if parent else self).add_child(l)
	return l

func _text(s: String, pos: Vector3, size := 0.6, col := Color.WHITE, parent: Node3D = null) -> Label3D:
	var l = Label3D.new()
	l.text = s
	l.font = font
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = col
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.position = pos
	(parent if parent else self).add_child(l)
	return l

func _picture(path: String, size: Vector2, pos: Vector3, parent: Node3D, glow := 0.9, rot_y := 0.0) -> MeshInstance3D:
	## a framed screen showing a picture
	var mi = MeshInstance3D.new()
	var q = QuadMesh.new(); q.size = size
	mi.mesh = q
	var m = StandardMaterial3D.new()
	m.albedo_texture = Art.tex(path)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(glow, glow, glow)
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	var fr = _box(Vector3(size.x + 0.16, size.y + 0.16, 0.06), Vector3(0, 0, -0.05), mat_trim, mi)
	return mi

## a closed room: floor, ceiling, walls, the door to the corridor at local +z
func _shell(name: String, center: Vector3, rot: float, w: float, d: float, h: float, opts := {}) -> Node3D:
	var r = Node3D.new()
	r.name = name
	r.position = center
	r.rotation.y = rot
	add_child(r)
	var hw = w * 0.5; var hd = d * 0.5
	_box(Vector3(w + 0.8, 0.3, d + 0.8), Vector3(0, -0.15, 0), mat_floor, r)
	if not opts.get("open", false):
		_box(Vector3(w + 0.8, 0.3, d + 0.8), Vector3(0, h + 0.15, 0), mat_wall, r)
		# light panels in the ceiling
		var nx = maxi(1, int(w / 7.0)); var nz = maxi(1, int(d / 7.0))
		for i in nx:
			for j in nz:
				_box(Vector3(2.4, 0.06, 1.0), Vector3(-hw + (i + 0.5) * w / nx, h - 0.03, -hd + (j + 0.5) * d / nz), _glow(light_col, 1.8), r)
		_box(Vector3(0.4, h + 0.6, d + 0.8), Vector3(-hw - 0.2, h * 0.5, 0), mat_panel, r)
		_box(Vector3(0.4, h + 0.6, d + 0.8), Vector3(hw + 0.2, h * 0.5, 0), mat_panel, r)
		if not opts.get("no_back", false):
			_box(Vector3(w + 0.8, h + 0.6, 0.4), Vector3(0, h * 0.5, -hd - 0.2), mat_panel, r)
		# a skirting strip of light along the walls
		for sx in [-1, 1]:
			_box(Vector3(0.05, 0.06, d), Vector3(sx * (hw - 0.03), 0.25, 0), _glow(accent, 1.5), r)
		_light(Vector3(0, h * 0.8, 0), light_col, 2.2, maxf(w, d) * 1.3, r)
	# the front wall with its door
	var fz = hd + 0.2
	var top = maxf(h + 0.3, CH + 0.6)
	_box(Vector3(hw + 0.4 - DOOR_W * 0.5, top, 0.4), Vector3(-(hw + 0.4 + DOOR_W * 0.5) * 0.5, top * 0.5 - 0.15, fz), mat_panel, r)
	_box(Vector3(hw + 0.4 - DOOR_W * 0.5, top, 0.4), Vector3((hw + 0.4 + DOOR_W * 0.5) * 0.5, top * 0.5 - 0.15, fz), mat_panel, r)
	_box(Vector3(DOOR_W, top - DOOR_H, 0.4), Vector3(0, DOOR_H + (top - DOOR_H) * 0.5 - 0.15, fz), mat_panel, r)
	_door(r, Vector3(0, 0, fz))
	# the sign above the door, on the corridor side
	_text(SIGNS[name], Vector3(0, DOOR_H + 0.55, fz + 0.22), 0.42, accent.lightened(0.35), r)
	rooms[name] = {"node": r, "w": w, "d": d, "h": h, "stand": Vector3(0, EYE, hd - 4), "look": Vector3(0, EYE, 0)}
	return r

func _door(parent: Node3D, pos: Vector3) -> void:
	var frame = _glow(accent, 2.2)
	_box(Vector3(DOOR_W + 0.3, 0.12, 0.5), pos + Vector3(0, DOOR_H + 0.06, 0), frame, parent)
	for sx in [-1, 1]:
		_box(Vector3(0.12, DOOR_H, 0.5), pos + Vector3(sx * (DOOR_W * 0.5 + 0.06), DOOR_H * 0.5, 0), mat_trim, parent)
	var pm = _mat(Color(0.32, 0.34, 0.38), 0.6, 0.35)
	var l = _box(Vector3(DOOR_W * 0.5, DOOR_H, 0.12), pos + Vector3(-DOOR_W * 0.25, DOOR_H * 0.5, 0), pm, parent)
	var rr = _box(Vector3(DOOR_W * 0.5, DOOR_H, 0.12), pos + Vector3(DOOR_W * 0.25, DOOR_H * 0.5, 0), pm, parent)
	for p in [l, rr]:
		_box(Vector3(0.06, DOOR_H * 0.7, 0.14), Vector3((0.7 if p == l else -0.7), 0, 0), _glow(accent, 1.2), p)
	doors.append({"l": l, "r": rr, "base": pos, "open": 0.0, "parent": parent})

# ------------------------------------------------------------------ the layout
func _build_layout() -> void:
	# rooms along the corridor
	var xs = {-1: 0.6, 1: 0.6}
	var covered = {-1: [], 1: []}
	for L in LAYOUT:
		var side: int = L[1]; var w: float = L[2]; var d: float = L[3]
		var x0: float = xs[side]
		var cx = x0 + w * 0.5 + 0.4
		var center = Vector3(cx, 0, side * (CW + 0.4 + d * 0.5))
		_shell(L[0], center, 0.0 if side < 0 else PI, w, d, L[4])
		covered[side].append([x0, x0 + w + 0.8])
		xs[side] = x0 + w + 1.2
	corridor_len = maxf(xs[-1], xs[1]) + 2.0
	_corridor(covered)
	# the hangar at the west end of the corridor
	var hd = 56.0 if not outdoor else 40.0
	hangar = _shell("hangar", Vector3(-hd * 0.5 - 0.4, 0, 0), PI * 0.5, 46.0, hd, 18.0, {"no_back": not outdoor, "open": outdoor})
	for r in ROOMS:
		if r != "hangar": call("_room_" + r, rooms[r]["node"])
	_room_hangar(hangar)
	_corridor_people()

func _corridor(covered: Dictionary) -> void:
	var c = Node3D.new(); c.name = "corridor"
	add_child(c)
	var L = corridor_len
	_box(Vector3(L + 0.8, 0.3, CW * 2 + 0.8), Vector3(L * 0.5, -0.15, 0), mat_floor, c)
	_box(Vector3(L + 0.8, 0.3, CW * 2 + 0.8), Vector3(L * 0.5, CH + 0.15, 0), mat_wall, c)
	_box(Vector3(0.4, CH + 0.6, CW * 2 + 0.8), Vector3(L + 0.2, CH * 0.5, 0), mat_panel, c)
	# walls between the rooms
	for side in [-1, 1]:
		var segs = covered[side].duplicate()
		segs.sort_custom(func(a, b): return a[0] < b[0])
		var x = -0.4
		for s in segs + [[L + 0.4, L + 0.4]]:
			if s[0] - x > 0.05:
				_box(Vector3(s[0] - x, CH + 0.6, 0.4), Vector3((s[0] + x) * 0.5, CH * 0.5, side * (CW + 0.2)), mat_panel, c)
			x = maxf(x, s[1])
	# the moving walkway down the middle
	belt_mat = StandardMaterial3D.new()
	belt_mat.albedo_texture = _belt_tex()
	belt_mat.uv1_scale = Vector3(1, L / 2.0, 1)
	belt_mat.emission_enabled = true; belt_mat.emission_texture = belt_mat.albedo_texture; belt_mat.emission_energy_multiplier = 0.6
	belt_mat.roughness = 0.3
	var belt = MeshInstance3D.new()
	var bp = PlaneMesh.new(); bp.size = Vector2(1.6, L - 4.0)
	belt.mesh = bp; belt.material_override = belt_mat
	belt.position = Vector3(L * 0.5, 0.03, 0)
	belt.rotation.y = PI * 0.5
	c.add_child(belt)
	for sx in [-1, 1]:
		_box(Vector3(L - 4.0, 0.9, 0.12), Vector3(L * 0.5, 0.45, sx * 0.95), mat_trim, c)
		_box(Vector3(L - 4.0, 0.05, 0.16), Vector3(L * 0.5, 0.92, sx * 0.95), _glow(accent, 1.6), c)
	# lights, ribs, signs
	var n = int(L / 6.0)
	for k in n + 1:
		var x = k * L / n
		_box(Vector3(0.5, 0.05, CW * 1.6), Vector3(x, CH - 0.03, 0), _glow(light_col, 1.6), c)
		for sx in [-1, 1]:
			if not _near_door(x, sx):
				_box(Vector3(0.35, CH, 0.25), Vector3(x, CH * 0.5, sx * (CW - 0.12)), mat_trim, c)
		if k % 2 == 0: _light(Vector3(x, CH - 0.6, 0), light_col, 0.9, 9, c)
	var hs = _text("WELCOME TO " + Game.port_name(), Vector3(L - 0.02, CH - 1.0, 0), 0.4, accent.lightened(0.3), c)
	hs.rotation.y = -PI * 0.5

func _near_door(x: float, side: int) -> bool:
	for r in rooms:
		if r == "hangar": continue
		var n: Node3D = rooms[r]["node"]
		if signf(n.position.z) == side and absf(n.position.x - x) < DOOR_W * 0.5 + 0.8: return true
	return false

func _stand(name: String, stand: Vector3, look: Vector3) -> void:
	rooms[name]["stand"] = stand
	rooms[name]["look"] = look

# ------------------------------------------------------------------ the people (World of Stronkie remake)
func _sprite(look: String) -> Sprite3D:
	var s = Sprite3D.new()
	s.texture = Art.tex("people/%s.png" % look)
	s.hframes = 7; s.vframes = 4
	var ppm = 284.0 / 1.8; var cell_h = 320.0; var feet = 4.0
	if people_info is Dictionary and people_info.has("px_per_m"):
		ppm = float(people_info["px_per_m"]); cell_h = float(people_info["cell"][1]); feet = float(people_info.get("feet", 4))
	s.pixel_size = 1.0 / ppm
	s.offset = Vector2(0, cell_h * 0.5 - feet)
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	s.shaded = false
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.modulate = light_col.lerp(Color.WHITE, 0.4).darkened(0.08)
	return s

## a person standing (facing: hangar/room-local direction) or walking a loop of points
func _person(parent: Node3D, look: String, pos: Vector3, facing := Vector3(0, 0, 1), path: Array = [], speed := 1.3, mode := "") -> Dictionary:
	var s = _sprite(look)
	parent.add_child(s)
	s.position = pos
	var p = {"s": s, "parent": parent, "facing": facing.normalized(), "path": path, "i": 0, "speed": speed, "dist": randf() * 3.0,
		"wait": randf_range(0.0, 2.0), "mode": mode, "look": look, "ph": randf() * 10.0}
	people.append(p)
	return p

func _update_person(p: Dictionary, dt: float) -> void:
	var s: Sprite3D = p["s"]
	if not is_instance_valid(s): return
	var moving = false
	var dir: Vector3 = p["facing"]
	var path: Array = p["path"]
	if path.size() > 1:
		if p["wait"] > 0:
			p["wait"] -= dt
		else:
			var target: Vector3 = path[p["i"]]
			var to = target - s.position
			to.y = 0
			var step = p["speed"] * dt
			if to.length() <= step:
				s.position = Vector3(target.x, s.position.y, target.z)
				p["i"] = (p["i"] + 1) % path.size()
				if randf() < 0.35: p["wait"] = randf_range(1.0, 3.5)
			else:
				dir = to.normalized()
				s.position += dir * step
				p["facing"] = dir
				p["dist"] += step
				moving = true
	# which drawing: from the side, the front or the back, as the camera sees it
	var wdir: Vector3 = p["parent"].global_transform.basis * dir
	wdir.y = 0
	if wdir.length() < 0.01: wdir = Vector3(0, 0, 1)
	wdir = wdir.normalized()
	var to_cam = cam.global_position - s.global_position
	to_cam.y = 0
	to_cam = to_cam.normalized() if to_cam.length() > 0.01 else Vector3(0, 0, 1)
	var dp = wdir.dot(to_cam)
	var row = 0
	s.flip_h = false
	if dp > 0.6: row = 1
	elif dp < -0.6: row = 2
	else:
		row = 0
		s.flip_h = wdir.dot(cam.global_transform.basis.x) < 0
	var col = 0
	if moving:
		col = 1 + int(p["dist"] / 0.16) % 6
	elif p["mode"] == "dance":
		row = 3; s.flip_h = false
		col = int(t * 4 + p["ph"]) % maxi(1, int(people_info.get("people", {}).get(p["look"], {}).get("dance", 2)) if people_info is Dictionary else 2)
	s.frame = row * 7 + col

# ------------------------------------------------------------------ the rooms
func _room_hangar(r: Node3D) -> void:
	var w = 46.0; var d = 56.0 if not outdoor else 40.0; var h = 18.0
	var hd = d * 0.5
	if outdoor:
		# the landing field of a planet spaceport, with the city around it
		_box(Vector3(220, 0.3, 220), Vector3(0, -0.2, -60), mat_floor, r)
		var rng = RandomNumberGenerator.new(); rng.seed = int(Game.c["system"]) * 7 + 1
		for k in 26:
			var a = -PI * 0.9 + k * PI * 1.8 / 25.0
			var hh = rng.randf_range(14, 70)
			var bpos = Vector3(cos(a) * 80, hh * 0.5, -70 + sin(a) * 60 - 30)
			var tower = _box(Vector3(rng.randf_range(8, 18), hh, rng.randf_range(8, 18)), bpos, _mat(Color(0.25, 0.27, 0.32), 0.5, 0.4), r)
			for j in int(hh / 6):
				_box(Vector3(6, 0.4, 0.2), bpos + Vector3(0, -hh * 0.5 + 3 + j * 6, 5.2), _glow(Color(1.0, 0.85, 0.55), 2.0), r)
		_light(Vector3(0, 12, 0), light_col, 1.0, 50, r)
	else:
		# the bay at the far end: two big doors, open only for take-off and landing
		var bw = 30.0; var bh = 14.0
		_box(Vector3(w + 0.8, h + 0.6 - bh, 0.6), Vector3(0, bh + (h - bh) * 0.5 + 0.15, -hd - 0.3), mat_panel, r)
		for sx in [-1, 1]:
			_box(Vector3((w - bw) * 0.5 + 0.4, bh, 0.6), Vector3(sx * (bw * 0.5 + (w - bw) * 0.25 + 0.1), bh * 0.5, -hd - 0.3), mat_panel, r)
		var dm = _mat(Color(0.3, 0.3, 0.32), 0.6, 0.45)
		var stripe = _mat(Color(0.9, 0.7, 0.1), 0.2, 0.6)
		bay_l = Node3D.new(); r.add_child(bay_l)
		bay_r = Node3D.new(); r.add_child(bay_r)
		for pr in [[bay_l, -1], [bay_r, 1]]:
			var nd: Node3D = pr[0]
			nd.position = Vector3(pr[1] * bw * 0.25, 0, -hd - 0.1)
			_box(Vector3(bw * 0.5, bh, 0.5), Vector3(0, bh * 0.5, 0), dm, nd)
			for j in 6:
				var sb = _box(Vector3(bw * 0.5 - 0.6, 0.5, 0.06), Vector3(0, 1.2 + j * 2.2, 0.27), stripe if j % 2 == 0 else mat_trim, nd)
		_box(Vector3(bw + 1, 0.3, 0.8), Vector3(0, bh + 0.15, -hd + 0.2), _glow(Color(1, 0.6, 0.1), 2.0), r)
		for k in 6:
			var lamp = _box(Vector3(0.5, 0.5, 0.5), Vector3((-1 if k % 2 == 0 else 1) * (bw * 0.5 + 1.0), 2 + (k / 2) * 4.5, -hd + 0.4), _glow(Color(1, 0.55, 0.1), 4.0), r)
			lamp.visible = false
			bay_lights.append(lamp)
		_space_window(r, Vector3(0, 0, -hd), 90, 1400)
		# gantries and racks along the walls
		for sx in [-1, 1]:
			_box(Vector3(4, 0.3, d * 0.8), Vector3(sx * (w * 0.5 - 2), 6, -2), mat_trim, r)
			_box(Vector3(0.1, 1.0, d * 0.8), Vector3(sx * (w * 0.5 - 4), 6.6, -2), mat_trim, r)
			for k in 5:
				_box(Vector3(0.4, 6, 0.4), Vector3(sx * (w * 0.5 - 4), 3, -hd + 6 + k * 10), mat_trim, r)
				_box(Vector3(2.4, 2.4, 2.4), Vector3(sx * (w * 0.5 - 1.6), 1.2, -hd + 8 + k * 10), _mat(Color(0.35, 0.3, 0.2) if k % 2 else Color(0.2, 0.28, 0.35), 0.3, 0.6), r)
		for k in 4:
			_light(Vector3(-12 + (k % 2) * 24, h - 2, -14 + (k / 2) * 24), light_col, 2.2, 30, r)
	# the landing pad
	pad_pos = Vector3(0, 0.15, -6)
	_cyl(10.0, 0.3, pad_pos, _mat(Color(0.2, 0.21, 0.24), 0.6, 0.4), r)
	var ring = TorusMesh.new(); ring.inner_radius = 9.2; ring.outer_radius = 9.6
	var rm = MeshInstance3D.new(); rm.mesh = ring; rm.material_override = _glow(Color(1.0, 0.8, 0.2), 2.5); rm.position = pad_pos + Vector3(0, 0.18, 0)
	r.add_child(rm)
	for k in 8:
		var a = k * TAU / 8
		var dl = _box(Vector3(0.4, 0.1, 1.2), pad_pos + Vector3(cos(a) * 7.5, 0.18, sin(a) * 7.5), _glow(accent, 2.5), r)
		dl.rotation.y = -a
	set_ship(Game.ship()["model"])
	var sl = SpotLight3D.new()
	sl.position = pad_pos + Vector3(8, 14, 10); sl.light_energy = 5; sl.spot_range = 40; sl.spot_angle = 35
	r.add_child(sl)
	sl.look_at(r.to_global(pad_pos), Vector3.UP)
	# the crew
	_person(r, "pilotguard", pad_pos + Vector3(-12, 0, 6), Vector3.RIGHT, [pad_pos + Vector3(-12, 0, 6), pad_pos + Vector3(-12, 0, -8), pad_pos + Vector3(-6, 0, -12)], 1.4)
	_person(r, "bix", pad_pos + Vector3(11, 0, 8), Vector3.LEFT, [pad_pos + Vector3(11, 0, 8), pad_pos + Vector3(13, 0, -4)], 1.1)
	_person(r, "guard", Vector3(-3.5, 0, hd - 1.5), Vector3(0, 0, -1))
	_person(r, "roger", pad_pos + Vector3(6, 0, 12), Vector3(-1, 0, -0.5))
	_stand("hangar", Vector3(9, EYE, hd - 6), pad_pos + Vector3(0, 3, 0))

func set_ship(model: String) -> void:
	if is_instance_valid(ship_node): ship_node.queue_free()
	ship_node = Models.make(model)
	ship_node.scale = Vector3.ONE * 3.2
	hangar.add_child(ship_node)
	ship_node.position = pad_pos + Vector3(0, 1.6, 0)
	ship_node.rotation = Vector3.ZERO

func _space_window(parent: Node3D, pos: Vector3, planet_r := 60.0, dist := 260.0) -> void:
	## the planet of this system outside (seen only through a window or open bay doors)
	var s = Game.cur_sys()
	var pl: Dictionary = s["planets"][0]
	var mi = MeshInstance3D.new()
	var sp = SphereMesh.new(); sp.radius = planet_r; sp.height = planet_r * 2; sp.radial_segments = 64; sp.rings = 32
	mi.mesh = sp
	var pm = StandardMaterial3D.new()
	pm.albedo_texture = Art.tex("planets/%s.jpg" % Data.slug(pl["name"]))
	pm.roughness = 1.0
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = pm
	mi.position = pos + Vector3(-dist * 0.3, -planet_r * 0.4, -dist)
	parent.add_child(mi)

func _room_market(r: Node3D) -> void:
	var w = 22.0; var d = 24.0; var h = 9.0
	var crate = StandardMaterial3D.new()
	crate.albedo_texture = Art.tex("stations/crate.png"); crate.uv1_triplanar = true; crate.uv1_scale = Vector3(0.4, 0.4, 0.4)
	var rng = RandomNumberGenerator.new(); rng.seed = 5
	# stacks of crates along the left wall
	for k in 14:
		var cz = -d * 0.42 + k * 1.75
		var stack = rng.randi_range(1, 3)
		for j in stack:
			var cb = _box(Vector3(1.6, 1.6, 1.6), Vector3(-w * 0.5 + 1.2, 0.8 + j * 1.6, cz), crate, r)
			cb.rotation.y = rng.randf_range(-0.08, 0.08)
	# four stalls with counters
	var cols = [Color(0.7, 0.2, 0.15), Color(0.15, 0.4, 0.7), Color(0.2, 0.55, 0.3), Color(0.8, 0.6, 0.1)]
	for k in 4:
		var sp = Vector3(-4 + (k % 2) * 9, 0, -6 + (k / 2) * 7)
		_box(Vector3(4.5, 1.0, 1.2), sp + Vector3(0, 0.5, 0), _mat(Color(0.3, 0.2, 0.12), 0.1, 0.6), r)
		_box(Vector3(4.7, 0.08, 1.4), sp + Vector3(0, 1.04, 0), _mat(Color(0.12, 0.12, 0.13), 0.7, 0.3), r)
		for sx in [-1, 1]:
			_box(Vector3(0.1, 2.4, 0.1), sp + Vector3(sx * 2.2, 2.2, -0.5), mat_trim, r)
		_box(Vector3(5.0, 0.12, 2.4), sp + Vector3(0, 3.4, 0), _mat(cols[k], 0.1, 0.8), r)
		for j in 3:
			_box(Vector3(0.6, 0.4, 0.5), sp + Vector3(-1.4 + j * 1.4, 1.28, 0.1), crate, r)
		_light(sp + Vector3(0, 3.0, 0.8), Color(1.0, 0.85, 0.65), 0.9, 6, r)
	# the price board and the goods on screens
	_box(Vector3(10, 4.6, 0.2), Vector3(0, 5.4, -d * 0.5 + 0.12), _mat(Color(0.02, 0.03, 0.05), 0.0, 1.0), r)
	market_board = _text("", Vector3(-4.7, 5.4, -d * 0.5 + 0.25), 0.26, Color(0.5, 1.0, 0.6), r)
	market_board.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	update_market_board()
	for i in Data.goods.size():
		var gx = (i % 4); var gy = i / 4
		var pic = _picture("goods/%s.png" % Data.slug(Data.goods[i]["name"]), Vector2(2.1, 1.4), Vector3(w * 0.5 - 0.1, 2.0 + gy * 1.75, -6.5 + gx * 2.4), r, 0.95, -PI * 0.5)
	# the traders
	_person(r, "gobbo", Vector3(-4, 0, -7.0), Vector3(0, 0, 1))
	_person(r, "edmund", Vector3(5, 0, -7.0), Vector3(0, 0, 1))
	_person(r, "pip", Vector3(1, 0, 4), Vector3.LEFT, [Vector3(1, 0, 4), Vector3(-6, 0, 2), Vector3(-6, 0, -9), Vector3(1, 0, -3)], 1.2)
	_person(r, "vex", Vector3(7, 0, 6), Vector3.LEFT, [Vector3(7, 0, 6), Vector3(7, 0, -2), Vector3(3, 0, -3), Vector3(3, 0, 6)], 1.3)
	_person(r, "rabbit", Vector3(-2, 0, 7), Vector3.RIGHT, [Vector3(-2, 0, 7), Vector3(8, 0, 9)], 1.6)
	_stand("market", Vector3(2, EYE, d * 0.5 - 3), Vector3(-1, 2.6, -d * 0.5))

func update_market_board() -> void:
	if market_board == null or Game.market["price"].is_empty(): return
	var lines = ["%s  MARKET" % Game.port_name(), ""]
	for i in Data.goods.size():
		lines.append("%-14s %9s   %2dT" % [Data.goods[i]["name"], Data.cr(int(Game.market["price"][i])), Game.market["qty"][i]])
	market_board.text = "\n".join(lines)

func _room_equipment(r: Node3D) -> void:
	var w = 18.0; var d = 18.0; var h = 7.0
	# the counter and the shopkeeper
	_box(Vector3(8, 1.1, 1.2), Vector3(-1, 0.55, -4), mat_trim, r)
	_box(Vector3(8.2, 0.08, 1.4), Vector3(-1, 1.14, -4), _glow(accent, 0.8), r)
	_person(r, "bix", Vector3(-1, 0, -5.4), Vector3(0, 0, 1))
	# the equipment on screens along the back wall
	var n = Data.equip.size()
	for i in n:
		var ex = (i % 6); var ey = i / 6
		_picture("equipment/eq_%02d.png" % i, Vector2(2.2, 1.47), Vector3(-6.5 + ex * 2.6, 1.6 + ey * 1.8, -d * 0.5 + 0.1), r, 0.95)
	# shelves with boxes
	for k in 3:
		_box(Vector3(1.0, 3.2, 5), Vector3(w * 0.5 - 0.7, 1.6, -5 + k * 5.5), _mat(Color(0.45, 0.47, 0.5), 0.4, 0.5), r)
		for j in 3:
			_box(Vector3(0.8, 0.5, 1.2), Vector3(w * 0.5 - 0.7, 0.6 + j * 1.0, -6 + k * 5.5 + (j % 2) * 1.5), _mat(Color(0.75, 0.5, 0.15), 0.3, 0.5), r)
	_person(r, "quill", Vector3(3, 0, 2), Vector3.LEFT, [Vector3(3, 0, 2), Vector3(-3, 0, -2), Vector3(5, 0, -2)], 1.1)
	_light(Vector3(-1, h - 1.2, -3), Color(1, 0.95, 0.85), 1.4, 10, r)
	_stand("equipment", Vector3(2.5, EYE, d * 0.5 - 2.5), Vector3(-1.5, 2.0, -d * 0.5))

func _room_shipyard(r: Node3D) -> void:
	var w = 28.0; var d = 34.0; var h = 14.0
	_cyl(9.0, 0.6, Vector3(0, 0.3, -4), _mat(Color(0.18, 0.19, 0.22), 0.7, 0.3), r)
	var ring = TorusMesh.new(); ring.inner_radius = 8.6; ring.outer_radius = 9.0
	var rm = MeshInstance3D.new(); rm.mesh = ring; rm.material_override = _glow(accent, 2.5); rm.position = Vector3(0, 0.62, -4); r.add_child(rm)
	yard_node = Node3D.new(); yard_node.position = Vector3(0, 3.0, -4); r.add_child(yard_node)
	yard_label = _text("", Vector3(0, 11.2, -d * 0.5 + 0.3), 0.9, accent.lightened(0.3), r)
	yard_screen = _picture("shipyard/sparrow.jpg", Vector2(12, 6.75), Vector3(0, 6.8, -d * 0.5 + 0.12), r, 0.85)
	for sx in [-1, 1]:
		var sl = SpotLight3D.new()
		sl.position = Vector3(sx * 9, h - 2, 6)
		sl.light_energy = 6; sl.spot_range = 40; sl.spot_angle = 30; sl.light_color = Color(1, 0.97, 0.9)
		r.add_child(sl)
		sl.look_at(r.to_global(yard_node.position), Vector3.UP)
	_person(r, "roger", Vector3(-7, 0, 3), Vector3(1, 0, 0.6))
	_person(r, "pilotguard", Vector3(8, 0, 6), Vector3.LEFT, [Vector3(8, 0, 6), Vector3(9, 0, -10), Vector3(-9, 0, -10), Vector3(-9, 0, 8)], 1.2)
	show_ship(int(Game.c["ship"]))
	_stand("shipyard", Vector3(5, EYE, d * 0.5 - 4), Vector3(0, 3.5, -4))

func show_ship(i: int) -> void:
	if yard_node == null: return
	for c in yard_node.get_children(): c.queue_free()
	var s: Dictionary = Data.ships[i]
	var m = Models.make(s["model"])
	m.scale = Vector3.ONE * 3.2
	yard_node.add_child(m)
	if yard_label: yard_label.text = str(s["name"]).replace("  ", " - ")
	if yard_screen:
		var t2 = Art.tex("shipyard/%s.jpg" % s["model"])
		if t2: (yard_screen.material_override as StandardMaterial3D).albedo_texture = t2

func _room_bar(r: Node3D) -> void:
	var w = 22.0; var d = 20.0; var h = 6.5
	var wood = _mat(Color(0.32, 0.17, 0.08), 0.1, 0.5)
	# warm, dim light
	for c in r.get_children():
		if c is MeshInstance3D and c.mesh is BoxMesh and c.mesh.size.y < 0.1 and c.position.y > h - 0.1:
			c.material_override = _glow(Color(1.0, 0.6, 0.35), 0.9)
	# the counter, the shelf and the bottles
	_box(Vector3(12, 1.1, 1.2), Vector3(-3, 0.55, -5.5), wood, r)
	_box(Vector3(12.2, 0.08, 1.4), Vector3(-3, 1.14, -5.5), _mat(Color(0.1, 0.1, 0.1), 0.8, 0.15), r)
	_box(Vector3(12, 0.05, 0.05), Vector3(-3, 1.0, -4.88), _glow(Color(1, 0.3, 0.8), 2.5), r)
	_box(Vector3(12, 3.2, 0.4), Vector3(-3, 1.6, -d * 0.5 + 0.2), wood, r)
	var bcols = [Color(0.2, 0.8, 0.3), Color(0.9, 0.5, 0.1), Color(0.6, 0.1, 0.1), Color(0.3, 0.5, 1.0), Color(0.9, 0.9, 0.5)]
	for k in 22:
		_cyl(0.09, 0.42, Vector3(-8.2 + k * 0.5, 2.1 + (k % 2) * 0.85, -d * 0.5 + 0.5), _glow(bcols[k % 5], 1.2), r, 0.05)
	for k in 5:
		_cyl(0.25, 0.75, Vector3(-7 + k * 2, 0.38, -4.2), _mat(Color(0.15, 0.15, 0.17), 0.8, 0.3), r)
		_cyl(0.36, 0.1, Vector3(-7 + k * 2, 0.78, -4.2), _mat(Color(0.6, 0.15, 0.15), 0.1, 0.6), r)
	# tables with lamps
	for k in 4:
		var tp = Vector3(5 + (k % 2) * 4.5, 0, -4 + (k / 2) * 5)
		_cyl(0.1, 1.0, tp + Vector3(0, 0.5, 0), mat_trim, r)
		_cyl(0.9, 0.08, tp + Vector3(0, 1.02, 0), wood, r)
		_cyl(0.08, 0.15, tp + Vector3(0, 1.12, 0), _glow(Color(1, 0.7, 0.3), 4.0), r)
		_light(tp + Vector3(0, 2.2, 0), Color(1.0, 0.55, 0.3), 1.0, 5, r)
	# the jukebox and the neon signs (steady)
	_box(Vector3(1.4, 2.0, 0.8), Vector3(w * 0.5 - 1.2, 1.0, 3), _mat(Color(0.5, 0.1, 0.3), 0.4, 0.4), r)
	_box(Vector3(1.0, 0.9, 0.05), Vector3(w * 0.5 - 1.2, 1.4, 2.58), _glow(Color(1.0, 0.5, 0.9), 2.0), r).rotation.y = 0
	_text("THE BAR", Vector3(-3, 4.6, -d * 0.5 + 0.45), 1.4, Color(1.0, 0.35, 0.8), r)
	var tap = _text("STRONKIE SOFT ON TAP", Vector3(w * 0.5 - 0.25, 3.8, -3), 0.42, Color(0.3, 1.0, 1.0), r)
	tap.rotation.y = -PI * 0.5
	for c in r.get_children():
		if c is OmniLight3D: c.light_energy = 0.7; c.light_color = Color(1.0, 0.7, 0.45)
	_light(Vector3(-3, 3.8, -7), Color(1.0, 0.35, 0.7), 1.5, 9, r)
	# the barman and the regulars
	_person(r, "edmund", Vector3(-6, 0, -7), Vector3(1, 0, 0), [Vector3(-7.5, 0, -7), Vector3(1.5, 0, -7)], 0.8)
	var spots = [[Vector3(-6, 0, -3.6), Vector3(0, 0, -1)], [Vector3(-2, 0, -3.6), Vector3(0, 0, -1)], [Vector3(4.2, 0, -2.6), Vector3(1, 0, 0)], [Vector3(10.2, 0, 1.6), Vector3(-1, 0, 0)]]
	for k in 4:
		var who = int(Game.patrons[k]["who"]) if Game.patrons.size() > k else k * 4
		_person(r, PATRON_LOOK[who % PATRON_LOOK.size()], spots[k][0], spots[k][1])
	_person(r, "lumi", Vector3(w * 0.5 - 3.2, 0, 4.5), Vector3(0, 0, 1), [], 1.0, "dance")
	_person(r, "quill", Vector3(9.5, 0, -5.5), Vector3(-1, 0, 0.3))
	_stand("bar", Vector3(3, EYE, d * 0.5 - 2.5), Vector3(-2.5, 1.6, -6))

func _room_bulletin(r: Node3D) -> void:
	var w = 14.0; var d = 14.0; var h = 6.0
	var scr = StandardMaterial3D.new()
	scr.albedo_color = Color(0.02, 0.08, 0.12); scr.emission_enabled = true; scr.emission = Color(0.05, 0.22, 0.32); scr.emission_energy_multiplier = 1.0
	_box(Vector3(11, 3.6, 0.15), Vector3(0, 3.0, -d * 0.5 + 0.1), scr, r)
	bulletin_board = _text("", Vector3(-5.2, 3.0, -d * 0.5 + 0.22), 0.2, Color(0.6, 1.0, 0.9), r)
	bulletin_board.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bulletin_board.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bulletin_board.width = 1040 * 5.0
	update_bulletin()
	_box(Vector3(3, 1.0, 1.0), Vector3(4.5, 0.5, 2), mat_trim, r)
	_box(Vector3(1.2, 0.8, 0.08), Vector3(4.5, 1.4, 1.6), _glow(accent, 1.0), r)
	_person(r, "sage", Vector3(-2.5, 0, -3.5), Vector3(0, 0, -1))
	_person(r, "pip", Vector3(3, 0, -3), Vector3(0, 0, -1), [Vector3(3, 0, -3), Vector3(4, 0, 3), Vector3(-4, 0, 2)], 1.0)
	_stand("bulletin", Vector3(1.0, EYE, d * 0.5 - 2.0), Vector3(-1, 2.8, -d * 0.5))

func update_bulletin() -> void:
	if bulletin_board == null: return
	var lines = ["BULLETIN BOARD  -  " + Game.port_name(), ""]
	for o in Game.offers:
		lines.append(Game.offer_text(o) + ("   (TAKEN)" if o.get("taken", false) else ""))
	var nw = Game.news_for(int(Game.c["system"]))
	lines.append("")
	lines.append("NEWS: " + (str(Data.NEWS[nw]["text"]) if nw >= 0 else "QUIET TIMES"))
	lines.append("WANTED: BLACK NOVA PIRATES - BOUNTIES PAID HERE")
	bulletin_board.text = "\n".join(lines)

func _room_commander(r: Node3D) -> void:
	var w = 12.0; var d = 12.0; var h = 4.2
	var cloth = _mat(Color(0.2, 0.25, 0.4), 0.0, 0.9)
	_box(Vector3(2.4, 0.6, 4.4), Vector3(-4, 0.3, -3.2), mat_trim, r)
	_box(Vector3(2.2, 0.25, 4.2), Vector3(-4, 0.72, -3.2), cloth, r)
	_box(Vector3(2.0, 0.3, 0.8), Vector3(-4, 0.95, -5.0), _mat(Color(0.85, 0.85, 0.9), 0.0, 0.9), r)
	_box(Vector3(1.6, 3.4, 0.8), Vector3(5.2, 1.7, 3), mat_trim, r)
	_box(Vector3(3.2, 0.1, 1.4), Vector3(2.5, 1.0, -5.0), mat_trim, r)
	for sx in [-1, 1]: _box(Vector3(0.1, 1.0, 1.2), Vector3(2.5 + sx * 1.5, 0.5, -5.0), mat_trim, r)
	# a wall screen with your ship
	_picture("shipyard/%s.jpg" % Game.ship()["model"], Vector2(3.2, 1.8), Vector3(2.5, 2.4, -d * 0.5 + 0.08), r, 0.9)
	var frame = _picture("portraits/pete.png", Vector2(0.9, 1.12), Vector3(-w * 0.5 + 0.08, 2.2, 1.5), r, 0.9, PI * 0.5)
	_light(Vector3(2, 3.2, -3), Color(1, 0.85, 0.65), 1.2, 8, r)
	_stand("commander", Vector3(1.5, EYE, d * 0.5 - 1.8), Vector3(-0.5, 1.4, -d * 0.5))

func _room_sysdata(r: Node3D) -> void:
	var w = 20.0; var d = 20.0; var h = 8.0
	# the one big window to space
	for c in r.get_children():
		if c is MeshInstance3D and absf(c.position.z + d * 0.5 + 0.2) < 0.05: c.queue_free()
	var ww = 16.0; var wh = 5.0; var wy = 1.2
	_box(Vector3(w + 0.8, wy, 0.4), Vector3(0, wy * 0.5, -d * 0.5 - 0.2), mat_panel, r)
	_box(Vector3(w + 0.8, h + 0.3 - wy - wh, 0.4), Vector3(0, wy + wh + (h - wy - wh) * 0.5 + 0.15, -d * 0.5 - 0.2), mat_panel, r)
	for sx in [-1, 1]:
		_box(Vector3((w - ww) * 0.5 + 0.4, wh, 0.4), Vector3(sx * (ww * 0.5 + (w - ww) * 0.25 + 0.1), wy + wh * 0.5, -d * 0.5 - 0.2), mat_panel, r)
	for k in 5:
		_box(Vector3(0.25, wh, 0.5), Vector3(-ww * 0.5 + k * ww / 4.0, wy + wh * 0.5, -d * 0.5 - 0.2), mat_trim, r)
	var glass = StandardMaterial3D.new()
	glass.albedo_color = Color(0.5, 0.7, 1.0, 0.06)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 1.0; glass.roughness = 0.0
	_box(Vector3(ww, wh, 0.05), Vector3(0, wy + wh * 0.5, -d * 0.5 - 0.2), glass, r)
	_space_window(r, Vector3(0, 0, -d * 0.5), 90, 320)
	# the hologram table
	_cyl(1.6, 0.9, Vector3(0, 0.45, 1), mat_trim, r)
	_cyl(1.3, 0.06, Vector3(0, 0.93, 1), _glow(accent, 1.6), r)
	var s = Game.cur_sys()
	var globe = MeshInstance3D.new(); var gs = SphereMesh.new(); gs.radius = 0.8; gs.height = 1.6
	globe.mesh = gs
	var gm = StandardMaterial3D.new(); gm.albedo_texture = Art.tex("planets/%s.jpg" % Data.slug(s["planets"][0]["name"]))
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(0.8, 0.95, 1.1)
	globe.material_override = gm; globe.position = Vector3(0, 2.0, 1); globe.name = "globe"
	r.add_child(globe)
	_text(str(s["name"]), Vector3(0, 3.2, 1), 0.5, accent.lightened(0.4), r)
	# benches and people looking out
	for k in 2:
		_box(Vector3(4, 0.5, 1.0), Vector3(-5 + k * 10, 0.25, -5.5), mat_trim, r)
	_person(r, "queen", Vector3(-4.5, 0, -7.2), Vector3(0, 0, -1))
	_person(r, "zooma", Vector3(5.5, 0, -7.4), Vector3(0, 0, -1))
	_person(r, "guard", Vector3(7, 0, 4), Vector3.LEFT, [Vector3(7, 0, 4), Vector3(-7, 0, 4), Vector3(-7, 0, -3), Vector3(7, 0, -3)], 0.9)
	_stand("sysdata", Vector3(1.5, EYE, d * 0.5 - 2.0), Vector3(0, 3.0, -d * 0.5))

func _corridor_people() -> void:
	var L = corridor_len
	var c = get_node("corridor")
	_person(c, "lyra", Vector3(6, 0, 2.0), Vector3.RIGHT, [Vector3(6, 0, 2.0), Vector3(L - 4, 0, 2.0)], 1.2)
	_person(c, "pilotguard", Vector3(L - 6, 0, -2.0), Vector3.LEFT, [Vector3(L - 6, 0, -2.0), Vector3(5, 0, -2.0)], 1.0)
	_person(c, "pip", Vector3(L * 0.5, 0, -2.2), Vector3.RIGHT, [Vector3(L * 0.5, 0, -2.2), Vector3(L * 0.8, 0, -2.2)], 1.3)

# ------------------------------------------------------------------ walking around
func _world(name: String, local: Vector3) -> Vector3:
	return rooms[name]["node"].to_global(local)

func _stand_cam(name: String) -> void:
	var rm = rooms[name]
	cam.global_position = _world(name, rm["stand"])
	_aim(_world(name, rm["look"]), FRAMING)

func _aim(target: Vector3, yaw_off: float) -> void:
	var dir = target - cam.global_position
	if dir.length() < 0.01: return
	if absf(dir.normalized().y) > 0.97: dir.y = signf(dir.y) * 0.97 * dir.length()
	cam.look_at(cam.global_position + dir, Vector3.UP)
	cam.rotate_object_local(Vector3.UP, -yaw_off)

## the points of the walk from one room to another: [point, metres per second]
func _route(from: String, to: String, midway := false) -> Array:
	var pts = []
	var a = rooms[from]; var b = rooms[to]
	pts.append([cam.global_position, 5.5 if not midway else 14.0])
	if not midway:
		pts.append([_world(from, Vector3(0, EYE, a["d"] * 0.5 - 1.2)), 5.5])
		pts.append([_world(from, Vector3(0, EYE, a["d"] * 0.5 + 2.2)), 14.0])
	pts.append([_world(to, Vector3(0, EYE, b["d"] * 0.5 + 2.2)), 5.5])
	pts.append([_world(to, Vector3(0, EYE, b["d"] * 0.5 - 1.2)), 5.5])
	pts.append([_world(to, b["stand"]), 5.5])
	return pts

## returns how long the walk takes
func goto(r: String, instant := false) -> float:
	if not rooms.has(r): return 0.0
	if r == room and not instant and walk.is_empty(): return 0.0
	var from = room
	room = r
	if instant or from == "" or arriving:
		walk = {}
		_stand_cam(r)
		_ambience()
		return 0.0
	var cp = cam.global_position
	var in_corr = cp.x > 0.5 and cp.x < corridor_len and absf(cp.z) < CW - 0.3
	var route = _route(from, r, not walk.is_empty() and in_corr)
	var pts = []; var times = [0.0]; var lens = [0.0]
	for p in route: pts.append(p[0])
	for i in range(1, pts.size()):
		var dl = pts[i - 1].distance_to(pts[i])
		lens.append(lens[i - 1] + dl)
		times.append(times[i - 1] + dl / route[i - 1][1])
	var total = times[-1]
	if total < 0.05:
		_stand_cam(r); return 0.0
	# where we were looking
	var prev_look = cam.global_position - cam.global_transform.basis.z * 5.0
	walk = {"pts": pts, "times": times, "lens": lens, "T": total, "t": 0.0, "prev": prev_look,
		"look": _world(r, rooms[r]["look"])}
	return total

func _walk_pos(s: float) -> Vector3:
	var pts: Array = walk["pts"]; var lens: Array = walk["lens"]
	s = clampf(s, 0.0, lens[-1])
	for i in range(1, pts.size()):
		if s <= lens[i] or i == pts.size() - 1:
			var seg = maxf(0.0001, lens[i] - lens[i - 1])
			return pts[i - 1].lerp(pts[i], clampf((s - lens[i - 1]) / seg, 0.0, 1.0))
	return pts[-1]

func _walk_step(dt: float) -> void:
	walk["t"] += dt
	var T: float = walk["T"]
	var u = clampf(walk["t"] / T, 0.0, 1.0)
	var e = u * u * (3.0 - 2.0 * u)
	# time -> distance (each part of the walk has its own speed)
	var times: Array = walk["times"]; var lens: Array = walk["lens"]
	var tt = e * T
	var s = lens[-1]
	for i in range(1, times.size()):
		if tt <= times[i]:
			var f = (tt - times[i - 1]) / maxf(0.0001, times[i] - times[i - 1])
			s = lerpf(lens[i - 1], lens[i], f)
			break
	var L: float = lens[-1]
	var pos = _walk_pos(s)
	pos.y += sin(s * 2.3) * 0.025 * (1.0 - smoothstep(L - 2.0, L, s)) * smoothstep(0.0, 1.0, s)
	cam.global_position = pos
	var ahead = _walk_pos(s + 4.0)
	ahead.y = EYE + pos.y - EYE
	var w0 = 1.0 - smoothstep(0.0, 3.0, s)
	var w1 = smoothstep(L - 5.0, L, s)
	var tgt = ahead.lerp(walk["prev"], w0).lerp(walk["look"], w1)
	_aim(tgt, FRAMING * maxf(w0, w1))
	if u >= 1.0:
		walk = {}
		_stand_cam(room)
		_ambience()

func _ambience() -> void:
	match room:
		"bar": Snd.ambience("amb_bar", -8)
		"market": Snd.ambience("amb_market", -10)
		_: Snd.ambience("amb_hangar", -14)

# ------------------------------------------------------------------ the ship arriving and leaving
func _bay_target() -> float:
	return 1.0 if ship_anim.size() > 0 else 0.0

func arrive_anim(done: Callable) -> void:
	walk = {}
	room = "hangar"
	_stand_cam("hangar")
	if ship_node == null: done.call(); return
	arriving = true
	var land = ship_node.position
	var hd = rooms["hangar"]["d"] * 0.5
	var start = Vector3(0, 9, -hd - 140) if not outdoor else Vector3(-60, 120, -160)
	ship_node.position = start
	ship_anim = {"kind": "in", "t": 0.0, "from": start, "to": land, "done": done}
	Snd.play("reentry" if outdoor else "launch", -6, 0.8)

func launch_anim(done: Callable) -> void:
	walk = {}
	room = "hangar"
	_stand_cam("hangar")
	if ship_node == null: done.call(); return
	arriving = true
	var hd = rooms["hangar"]["d"] * 0.5
	var out = Vector3(0, 9, -hd - 200) if not outdoor else Vector3(40, 220, -200)
	ship_anim = {"kind": "out", "t": 0.0, "from": ship_node.position, "to": out, "done": done}
	Snd.play("launch", -2)

func _ship_step(dt: float) -> void:
	var a = ship_anim
	a["t"] += dt
	var tt: float = a["t"]
	var wait = 0.0 if outdoor else 1.3          # the bay doors open first
	if a["kind"] == "in":
		var k = clampf((tt - wait) / 3.2, 0.0, 1.0)
		var e = 1.0 - pow(1.0 - k, 3.0)
		var hover = a["to"] + Vector3(0, 4, 0)
		if k < 1.0:
			ship_node.position = a["from"].lerp(hover, e)
			ship_node.rotation = Vector3(0.12 * (1.0 - e), 0, 0)
		else:
			var k2 = clampf((tt - wait - 3.2) / 1.0, 0.0, 1.0)
			ship_node.position = hover.lerp(a["to"], k2 * k2 * (3.0 - 2.0 * k2))
			if k2 >= 1.0 and not a.has("landed"):
				a["landed"] = true
				Snd.play("clamp", -2)
		if tt > wait + 4.4 + (1.2 if not outdoor else 0.0):
			ship_anim = {}
			arriving = false
			_stand_cam(room)
			a["done"].call()
	else:
		var lift = a["from"] + Vector3(0, 4, 0)
		if tt < wait:
			ship_node.position = a["from"].lerp(lift, smoothstep(0.0, wait, tt))
		else:
			var k = clampf((tt - wait) / 2.6, 0.0, 1.0)
			ship_node.position = lift.lerp(a["to"], k * k * k)
			if outdoor: ship_node.rotation.x = 0.5 * minf(1.0, k * 3.0)
		if tt > wait + 2.6:
			ship_anim = {}
			a["done"].call()
	# the camera keeps the ship in view
	var tgt = hangar.to_global(ship_node.position)
	var stand_look = _world("hangar", rooms["hangar"]["look"])
	var f = clampf(cam.global_position.distance_to(tgt) / 60.0, 0.0, 1.0)
	_aim(stand_look.lerp(tgt, 0.75), FRAMING * (1.0 - f))

# ------------------------------------------------------------------ life
func _process(dt: float) -> void:
	t += dt
	if not walk.is_empty():
		_walk_step(dt)
	if ship_anim.size() > 0:
		_ship_step(dt)
	# the bay doors
	if bay_l:
		var target = _bay_target()
		bay_open = move_toward(bay_open, target, dt / 1.3)
		var e = bay_open * bay_open * (3.0 - 2.0 * bay_open)
		var bw = 30.0
		bay_l.position.x = -bw * 0.25 - e * bw * 0.52
		bay_r.position.x = bw * 0.25 + e * bw * 0.52
		var blink = (bay_open > 0.0 and bay_open < 1.0) or ship_anim.size() > 0
		for k in bay_lights.size():
			bay_lights[k].visible = blink and fmod(t * 2.0 + k * 0.25, 1.0) < 0.5
	# sliding doors open when you come near
	if cam:
		for d in doors:
			var wp: Vector3 = d["parent"].to_global(d["base"] + Vector3(0, EYE, 0))
			var near = cam.global_position.distance_to(wp) < 5.0
			var was = d["open"]
			d["open"] = move_toward(d["open"], 1.0 if near else 0.0, dt / 0.35)
			if was == 0.0 and d["open"] > 0.0 and not walk.is_empty(): Snd.play("door", -12)
			var o = d["open"] * DOOR_W * 0.5
			d["l"].position.x = d["base"].x - DOOR_W * 0.25 - o
			d["r"].position.x = d["base"].x + DOOR_W * 0.25 + o
		for p in people:
			_update_person(p, dt)
	if belt_mat:
		belt_mat.uv1_offset.y = fmod(t * 0.4, 1.0)
	if yard_node:
		yard_node.rotate_y(dt * 0.25)
	var sd = rooms.get("sysdata", {}).get("node")
	if sd and sd.has_node("globe"):
		sd.get_node("globe").rotate_y(dt * 0.15)
