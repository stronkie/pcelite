extends Node3D
## Inside a station, base or planet port.
##
## The station has a fixed map, like a real space station: three junction nodes on one
## spine of narrow modules, and every room is fixed to a node through its own short
## hatch tunnel:
##
##                 BULLETIN        QUARTERS            OBSERVATION
##                    |               |                     |
##   HANGAR ==== JUNCTION 01 ===== JUNCTION 02 ===== JUNCTION 03 ==== SHIPYARD
##                    |               |                     |
##                EQUIPMENT         MARKET                 BAR
##
## Walls, racks and furniture are solid: walking (by the menu, or yourself in walk mode)
## only goes through the modules, hatches and doors.  The walls are covered with rack
## panels, screens, handrails, cables and signs, the look of the ISS.  The people are
## the characters of the World of Stronkie PC Edition.

const EYE = 1.7
const MW = 2.6                 # module inside width
const MH = 2.5                 # module inside height
const NS = 4.6                 # junction node inside size
const NH = 3.2                 # junction node height
const HW = 1.8                 # hatch / tunnel width
const HH = 2.2                 # hatch / tunnel height
const FRAMING = 0.3            # the station menus cover the right half: look a bit to the right of things
const NODES = {"N1": Vector3(0, 0, 0), "N2": Vector3(22, 0, 0), "N3": Vector3(44, 0, 0)}
const NODE_TITLE = {"N1": "JUNCTION 01  |  DOCKING", "N2": "JUNCTION 02  |  TRADE", "N3": "JUNCTION 03  |  CROSSING"}
const SPINE = [["N1", "N2", false], ["N2", "N3", true]]     # [from, to, windows]
## room: [node, direction from the node, tunnel length, width, depth, height]
const ROOMS = {
	"hangar": ["N1", Vector3(-1, 0, 0), 3.6, 46.0, 56.0, 18.0],
	"bulletin": ["N1", Vector3(0, 0, -1), 3.0, 9.0, 8.0, 3.2],
	"equipment": ["N1", Vector3(0, 0, 1), 3.0, 11.0, 9.0, 3.4],
	"commander": ["N2", Vector3(0, 0, -1), 3.0, 8.0, 7.0, 2.8],
	"market": ["N2", Vector3(0, 0, 1), 3.0, 16.0, 14.0, 6.0],
	"sysdata": ["N3", Vector3(0, 0, -1), 3.0, 13.0, 9.0, 4.2],
	"bar": ["N3", Vector3(0, 0, 1), 3.0, 12.0, 11.0, 3.6],
	"shipyard": ["N3", Vector3(1, 0, 0), 6.0, 26.0, 30.0, 12.0]}
const SIGNS = {"hangar": "HANGAR", "market": "MARKET", "equipment": "EQUIPMENT", "shipyard": "SHIPYARD", "bar": "THE BAR",
	"bulletin": "BULLETIN BOARD", "commander": "QUARTERS", "sysdata": "OBSERVATION DECK"}
const SUBSIGN = {"hangar": "DOCKING BAY 1", "market": "TRADE HALL", "equipment": "OUTFITTING", "shipyard": "SHIP SALES",
	"bar": "CREW BAR", "bulletin": "CONTRACTS / NEWS", "commander": "CREW QUARTERS H2", "sysdata": "CUPOLA"}
const PAGE_OF = {"hangar": "home", "market": "market", "equipment": "equipment", "shipyard": "shipyard", "bar": "bar",
	"bulletin": "bulletin", "commander": "commander", "sysdata": "sysdata"}
## who the bar patrons are (Data.PATRONS order) in the PC Edition costumes
const PATRON_LOOK = ["queen", "edmund", "roger", "pilotguard", "lyra", "zooma", "gobbo", "vex", "quill", "roger",
	"bix", "guard", "lumi", "pip", "gobbo", "rabbit", "bix", "sage"]

var kind = "station"
var st = null                  # the station screen
var cam: Camera3D
var room = ""
var rooms = {}                 # name -> {node, w, d, h, stand, look}
var wp = {}                    # walk map: waypoint -> position
var links = {}                 # walk map: waypoint -> [waypoints]
var doors: Array = []
var people: Array = []
var t = 0.0
var walk = {}
var rng = RandomNumberGenerator.new()
var ship_node: Node3D
var hangar: Node3D
var pad_pos = Vector3.ZERO
var bay_l: Node3D
var bay_r: Node3D
var bay_open = 0.0
var bay_lights: Array = []
var yard_node: Node3D
var yard_label: Label3D
var yard_screen: MeshInstance3D
var market_board: Label3D
var bulletin_board: Label3D
var mat_rack: StandardMaterial3D
var mat_rack_tri: StandardMaterial3D
var mat_screen: StandardMaterial3D
var mat_floor: StandardMaterial3D
var mat_wall: StandardMaterial3D
var mat_trim: StandardMaterial3D
var mat_dark: StandardMaterial3D
var mat_rail: StandardMaterial3D
var mat_hazard: StandardMaterial3D
var mat_cloth: StandardMaterial3D
var light_col = Color(0.85, 0.9, 1.0)
var accent = Color(0.3, 0.8, 1.0)
var outdoor = false
var arriving = false
var ship_anim = {}
var people_info = {}
var font: Font
# walking around yourself
var free_walk = false
var body: CharacterBody3D
var yaw = 0.0
var pitch = 0.0
var hud: CanvasLayer
var hint: Label
var cross: Label
var minimap: Control
var map_rects: Array = []

func setup(k: String) -> void:
	kind = k
	outdoor = k == "port"
	rng.seed = 1000 + int(Game.c["system"])
	font = load("res://fonts/FiraSans-Bold.ttf")
	var pj = FileAccess.open("res://art/people/people.json", FileAccess.READ)
	if pj: people_info = JSON.parse_string(pj.get_as_text())
	_style()
	_env()
	_build()
	cam = Camera3D.new()
	cam.fov = 66
	cam.near = 0.03
	cam.far = 8000
	add_child(cam)
	cam.current = true
	_make_hud()
	room = "hangar"
	_stand_cam("hangar")

# ------------------------------------------------------------------ looks
func _style() -> void:
	var tint = {"station": Color(1, 1, 1), "outpost": Color(1.0, 0.92, 0.8), "battleship": Color(0.86, 0.9, 1.0), "pirbase": Color(0.8, 0.7, 0.62), "port": Color(1.0, 0.97, 0.92)}.get(kind, Color.WHITE)
	light_col = {"station": Color(0.9, 0.95, 1.0), "outpost": Color(1.0, 0.88, 0.7), "battleship": Color(0.82, 0.88, 1.0), "pirbase": Color(1.0, 0.7, 0.5), "port": Color(1.0, 0.96, 0.9)}.get(kind, Color.WHITE)
	accent = {"station": Color(0.3, 0.8, 1.0), "outpost": Color(1.0, 0.65, 0.2), "battleship": Color(0.4, 0.6, 1.0), "pirbase": Color(1.0, 0.3, 0.15), "port": Color(1.0, 0.75, 0.3)}.get(kind, accent)
	mat_rack = StandardMaterial3D.new()
	mat_rack.albedo_texture = Art.tex("station_int/panels.png")
	mat_rack.albedo_color = tint
	mat_rack.metallic = 0.25; mat_rack.roughness = 0.55
	mat_rack.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_rack.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat_rack_tri = StandardMaterial3D.new()
	mat_rack_tri.albedo_texture = mat_rack.albedo_texture
	mat_rack_tri.albedo_color = tint.darkened(0.1)
	mat_rack_tri.uv1_triplanar = true; mat_rack_tri.uv1_scale = Vector3(0.2, 0.2, 0.2)
	mat_rack_tri.metallic = 0.25; mat_rack_tri.roughness = 0.6
	mat_screen = StandardMaterial3D.new()
	mat_screen.albedo_texture = Art.tex("station_int/screens.png")
	mat_screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_screen.albedo_color = Color(1.1, 1.1, 1.1)
	mat_floor = StandardMaterial3D.new()
	mat_floor.albedo_texture = Art.tex("station_int/floor.png")
	mat_floor.uv1_triplanar = true; mat_floor.uv1_scale = Vector3(0.5, 0.5, 0.5)
	mat_floor.metallic = 0.6; mat_floor.roughness = 0.45
	mat_wall = StandardMaterial3D.new()
	mat_wall.albedo_texture = Art.tex("station_int/plates.png")
	mat_wall.uv1_triplanar = true; mat_wall.uv1_scale = Vector3(0.3, 0.3, 0.3)
	mat_wall.albedo_color = tint.darkened(0.05)
	mat_wall.metallic = 0.3; mat_wall.roughness = 0.65
	mat_trim = _mat(Color(0.3, 0.31, 0.34), 0.7, 0.35)
	mat_dark = _mat(Color(0.12, 0.13, 0.15), 0.5, 0.5)
	mat_rail = _mat(Color(0.18, 0.32, 0.6), 0.5, 0.35)
	mat_hazard = StandardMaterial3D.new()
	mat_hazard.albedo_texture = Art.tex("station_int/hazard.png")
	mat_hazard.uv1_triplanar = true; mat_hazard.uv1_scale = Vector3(1.6, 1.6, 1.6)
	mat_cloth = _mat(Color(0.62, 0.6, 0.55), 0.0, 0.95)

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
		sky.sky_material = ps
	else:
		## only seen through the windows and the open bay doors
		var pm = PanoramaSkyMaterial.new()
		pm.panorama = Art.tex("space/sky_%d.jpg" % int(Game.cur_sys()["star"]))
		pm.energy_multiplier = 0.8
		sky.sky_material = pm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = light_col.darkened(0.5)
	e.ambient_light_energy = 0.9 if kind != "pirbase" else 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_hdr_threshold = 0.95
	e.ssao_enabled = true
	e.ssao_intensity = 1.6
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
func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
	var b = BoxMesh.new(); b.size = size
	var mi = MeshInstance3D.new(); mi.mesh = b; mi.material_override = mat; mi.position = pos
	parent.add_child(mi)
	return mi

## a box you can't walk through
func _solid(size: Vector3, pos: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi = _box(size, pos, mat, parent)
	_collider(mi, size)
	return mi

func _collider(n: Node3D, size: Vector3, offset := Vector3.ZERO) -> StaticBody3D:
	var sb = StaticBody3D.new()
	var cs = CollisionShape3D.new()
	var sh = BoxShape3D.new(); sh.size = size
	cs.shape = sh
	cs.position = offset
	sb.add_child(cs)
	n.add_child(sb)
	return sb

func _cyl(r: float, h: float, pos: Vector3, mat: Material, parent: Node3D, r2 := -1.0, solid := false) -> MeshInstance3D:
	var c = CylinderMesh.new(); c.top_radius = r if r2 < 0 else r2; c.bottom_radius = r; c.height = h; c.radial_segments = 20
	var mi = MeshInstance3D.new(); mi.mesh = c; mi.material_override = mat; mi.position = pos
	parent.add_child(mi)
	if solid:
		var sb = StaticBody3D.new(); var cs = CollisionShape3D.new(); var sh = CylinderShape3D.new()
		sh.radius = maxf(r, r2); sh.height = h; cs.shape = sh; sb.add_child(cs); mi.add_child(sb)
	return mi

func _bar(a: Vector3, b: Vector3, r: float, mat: Material, parent: Node3D) -> MeshInstance3D:
	## a rod from a to b (handrails, cables)
	var c = CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = a.distance_to(b); c.radial_segments = 8
	var mi = MeshInstance3D.new(); mi.mesh = c; mi.material_override = mat
	parent.add_child(mi)
	mi.position = (a + b) * 0.5
	var dir = (b - a).normalized()
	var axis = Vector3.UP.cross(dir)
	if axis.length() > 0.001:
		mi.basis = Basis(axis.normalized(), acos(clampf(Vector3.UP.dot(dir), -1, 1)))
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

func _light(pos: Vector3, col: Color, energy := 1.0, rng_ := 6.0, parent: Node3D = null) -> OmniLight3D:
	var l = OmniLight3D.new()
	l.position = pos; l.light_color = col; l.light_energy = energy; l.omni_range = rng_
	l.omni_attenuation = 1.0
	(parent if parent else self).add_child(l)
	return l

func _text(s: String, pos: Vector3, size: float, col: Color, parent: Node3D, rot_y := 0.0) -> Label3D:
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
	l.rotation.y = rot_y
	parent.add_child(l)
	return l

func _picture(path: String, size: Vector2, pos: Vector3, parent: Node3D, glow := 0.9, rot_y := 0.0) -> MeshInstance3D:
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
	_box(Vector3(size.x + 0.08, size.y + 0.08, 0.05), Vector3(0, 0, -0.03), mat_dark, mi)
	return mi

func _screen(parent: Node3D, pos: Vector3, rot_y: float, idx := -1, w := 0.62) -> void:
	## a glowing display in a dark frame, from the screens atlas (4 x 2 pages)
	if idx < 0: idx = rng.randi_range(0, 7)
	var mi = MeshInstance3D.new()
	var q = QuadMesh.new(); q.size = Vector2(w, w * 0.625)
	mi.mesh = q
	var m: StandardMaterial3D = mat_screen.duplicate()
	m.uv1_scale = Vector3(0.25, 0.5, 1)
	m.uv1_offset = Vector3((idx % 4) * 0.25, (idx / 4) * 0.5, 0)
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	_box(Vector3(w + 0.08, w * 0.625 + 0.08, 0.1), Vector3(0, 0, -0.055), mat_dark, mi)

## a wall covered with rack panels: a grid of panels from the atlas, some sticking out.
## origin = bottom left corner as seen from inside; right / up run along the wall
func _racks(parent: Node3D, origin: Vector3, right: Vector3, up: Vector3, width: float, height: float, cell := 0.62, depth := true) -> void:
	if width < 0.1 or height < 0.1: return
	var stl = SurfaceTool.new()
	stl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n = right.cross(up).normalized()
	var cols = maxi(1, int(round(width / cell))); var rows = maxi(1, int(round(height / cell)))
	var cw = width / cols; var chh = height / rows
	for i in cols:
		for j in rows:
			var c = rng.randi_range(0, 31)
			var u0 = (c % 8) / 8.0 + 0.002; var v0 = (c / 8) / 4.0 + 0.002
			var du = 1.0 / 8.0 - 0.004; var dv = 1.0 / 4.0 - 0.004
			var d = 0.0
			if depth:
				var rr = rng.randf()
				d = 0.0 if rr < 0.55 else (0.03 if rr < 0.8 else (0.07 if rr < 0.93 else 0.12))
			var p0 = origin + right * (i * cw) + up * (j * chh) + n * d
			var p1 = p0 + right * cw; var p2 = p1 + up * chh; var p3 = p0 + up * chh
			_quad(stl, p0, p1, p2, p3, n, Vector2(u0, v0 + dv), Vector2(u0 + du, v0 + dv), Vector2(u0 + du, v0), Vector2(u0, v0))
			if d > 0.0:
				var e = Vector2(u0 + 0.002, v0 + 0.002)        # the dark bevel at the edge of the cell
				var b0 = p0 - n * d; var b1 = p1 - n * d; var b2 = p2 - n * d; var b3 = p3 - n * d
				_quad(stl, b0, b1, p1, p0, -up, e, e, e, e)
				_quad(stl, p3, p2, b2, b3, up, e, e, e, e)
				_quad(stl, b0, p0, p3, b3, -right, e, e, e, e)
				_quad(stl, p1, b1, b2, p2, right, e, e, e, e)
	var mi = MeshInstance3D.new()
	mi.mesh = stl.commit()
	mi.material_override = mat_rack
	parent.add_child(mi)

func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	for v in [[a, ua], [b, ub], [c, uc], [a, ua], [c, uc], [d, ud]]:
		s.set_normal(n)
		s.set_uv(v[1])
		s.add_vertex(v[0])

func _hazard_frame(parent: Node3D, center: Vector3, right: Vector3, w: float, h: float) -> void:
	## yellow and black stripes down both sides of a hatch, and a lintel over it
	for sx in [-1, 1]:
		_box(Vector3(0.14, h, 0.14), center + right * (sx * (w * 0.5 + 0.09)) + Vector3(0, h * 0.5, 0), mat_hazard, parent)
	var lintel = MeshInstance3D.new()
	var bm = BoxMesh.new(); bm.size = Vector3(w + 0.36, 0.14, 0.16)
	lintel.mesh = bm; lintel.material_override = mat_trim
	lintel.position = center + Vector3(0, h + 0.07, 0)
	lintel.basis = Basis.looking_at(right.cross(Vector3.UP), Vector3.UP)
	parent.add_child(lintel)

# ------------------------------------------------------------------ the map
func _build() -> void:
	var dirs = {}
	for n in NODES: dirs[n] = []
	for s in SPINE:
		var a: Vector3 = NODES[s[0]]; var b: Vector3 = NODES[s[1]]
		dirs[s[0]].append([(b - a).normalized(), "spine", s[1]])
		dirs[s[1]].append([(a - b).normalized(), "spine", s[0]])
	for r in ROOMS:
		dirs[ROOMS[r][0]].append([ROOMS[r][1], "room", r])
	for n in NODES:
		_node(n, NODES[n], dirs[n])
		wp[n] = NODES[n] + Vector3(0, EYE, 0)
	for s in SPINE:
		_module(NODES[s[0]], NODES[s[1]], s[2])
		_link(s[0], s[1])
		map_rects.append([NODES[s[0]].lerp(NODES[s[1]], 0.5), Vector2(NODES[s[0]].distance_to(NODES[s[1]]) - NS, MW), Color(0.45, 0.5, 0.6), ""])
	for n in NODES:
		map_rects.append([NODES[n], Vector2(NS, NS), Color(0.55, 0.62, 0.75), n])
	for r in ROOMS:
		var R: Array = ROOMS[r]
		var npos: Vector3 = NODES[R[0]]; var dir: Vector3 = R[1]
		var tl: float = R[2]; var w: float = R[3]; var d: float = R[4]; var h: float = R[5]
		if r == "hangar" and outdoor: d = 40.0
		var a = npos + dir * (NS * 0.5)
		var b = a + dir * tl
		_tunnel(a, b, r)
		var center = b + dir * (d * 0.5)
		var rot = atan2(-dir.x, -dir.z)
		_shell(r, center, rot, w, d, h)
		# the walk map
		wp[r + "_hatch"] = npos + dir * (NS * 0.5 - 0.7) + Vector3(0, EYE, 0)
		wp[r + "_in"] = b + dir * 1.2 + Vector3(0, EYE, 0)
		_link(R[0], r + "_hatch"); _link(r + "_hatch", r + "_in"); _link(r + "_in", r + "_stand")
		var along_x = absf(dir.x) > 0.5
		map_rects.append([a.lerp(b, 0.5), Vector2(tl, HW) if along_x else Vector2(HW, tl), Color(0.4, 0.45, 0.55), ""])
		var ms = Vector2(minf(d, 14.0), minf(w, 12.0)) if along_x else Vector2(w, d)
		var mc = b + dir * (ms.x * 0.5) if along_x else center
		map_rects.append([mc, ms, Color(0.25, 0.55, 0.8) if r != "hangar" else Color(0.7, 0.55, 0.25), SIGNS[r]])
	for r in ROOMS:
		if r != "hangar": call("_room_" + r, rooms[r]["node"])
	_room_hangar(hangar)
	for r in ROOMS:
		wp[r + "_stand"] = rooms[r]["node"].to_global(rooms[r]["stand"])
	_corridor_people()
	_space_view()

func _link(a: String, b: String) -> void:
	if not links.has(a): links[a] = []
	if not links.has(b): links[b] = []
	links[a].append(b); links[b].append(a)

## a junction node: a square room with hatches on its sides and the big direction sign
func _node(name: String, pos: Vector3, exits: Array) -> void:
	var n = Node3D.new(); n.name = name; n.position = pos
	add_child(n)
	var hs = NS * 0.5
	_solid(Vector3(NS + 0.6, 0.3, NS + 0.6), Vector3(0, -0.15, 0), mat_floor, n)
	_solid(Vector3(NS + 0.6, 0.3, NS + 0.6), Vector3(0, NH + 0.15, 0), mat_rack_tri, n)
	_racks(n, Vector3(-hs, NH - 0.01, -hs), Vector3(1, 0, 0), Vector3(0, 0, 1), NS, NS, 0.77, false)
	for sx in [-1, 1]:
		_box(Vector3(0.25, 0.04, NS - 0.6), Vector3(sx * 1.4, NH - 0.03, 0), _glow(light_col, 2.2), n)
	_light(Vector3(0, NH - 0.5, 0), light_col, 1.2, 7.5, n)
	for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var ex = null
		for e in exits:
			if (e[0] as Vector3).distance_to(side) < 0.1: ex = e
		var right = Vector3(-side.z, 0, side.x)               # seen from inside, looking at this wall
		var wc = side * (hs + 0.15)
		var inner = side * (hs - 0.01)
		if ex == null:
			var thick = Vector3(0.3, NH + 0.6, NS + 0.6) if absf(side.x) > 0.5 else Vector3(NS + 0.6, NH + 0.6, 0.3)
			_solid(thick, wc + Vector3(0, NH * 0.5, 0), mat_dark, n)
			_racks(n, inner - right * hs, right, Vector3.UP, NS, NH, 0.64)
			continue
		var ow = MW if ex[1] == "spine" else HW
		var oh = MH if ex[1] == "spine" else HH
		var seg = (NS - ow) * 0.5
		for sx in [-1, 1]:
			var c = wc + right * (sx * (ow * 0.5 + seg * 0.5 + 0.15))
			var sz = Vector3(0.3, NH + 0.6, seg + 0.3) if absf(side.x) > 0.5 else Vector3(seg + 0.3, NH + 0.6, 0.3)
			_solid(sz, c + Vector3(0, NH * 0.5, 0), mat_dark, n)
		var tsz = Vector3(0.3, NH - oh + 0.3, ow) if absf(side.x) > 0.5 else Vector3(ow, NH - oh + 0.3, 0.3)
		_solid(tsz, wc + Vector3(0, oh + (NH - oh) * 0.5 + 0.15, 0), mat_dark, n)
		_racks(n, inner - right * hs, right, Vector3.UP, seg, NH, 0.64)
		_racks(n, inner + right * (ow * 0.5), right, Vector3.UP, seg, NH, 0.64)
		_racks(n, inner - right * (ow * 0.5) + Vector3(0, oh, 0), right, Vector3.UP, ow, NH - oh, 0.64, false)
		_hazard_frame(n, side * (hs - 0.08), right, ow, oh)
		if ex[1] == "room":
			var rname: String = ex[2]
			var pp = inner + right * (ow * 0.5 + 0.75) + Vector3(0, 1.55, 0)
			var plate = _box(Vector3(1.05, 0.44, 0.04), pp - side * 0.14, _mat(Color(0.92, 0.88, 0.7), 0.0, 0.8), n)
			plate.basis = Basis.looking_at(side, Vector3.UP)
			var lbl = _text(SIGNS[rname] + "\n" + SUBSIGN[rname], pp - side * 0.17, 0.12, Color(0.08, 0.08, 0.1), n)
			lbl.basis = Basis.looking_at(side, Vector3.UP)
	# the big sign: on each face the way to everything, arrows as you see them from there
	var sign = Node3D.new(); sign.position = Vector3(0, NH - 0.62, 0)
	n.add_child(sign)
	for face in [Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		var holder = Node3D.new()
		holder.basis = Basis.looking_at(face, Vector3.UP)
		sign.add_child(holder)
		_box(Vector3(2.9, 0.9, 0.14), Vector3.ZERO, mat_dark, holder)
		_box(Vector3(2.9, 0.04, 0.16), Vector3(0, -0.47, 0), _glow(Color(0.8, 0.9, 1.0), 2.0), holder)
		var view = -face
		var rr = view.cross(Vector3.UP)
		var parts = []
		for e in exits:
			var ed: Vector3 = e[0]
			var what = SIGNS[e[2]] if e[1] == "room" else _beyond(e[2])
			if ed.dot(view) > 0.5: parts.append("↑ " + what)
			elif ed.dot(rr) > 0.5: parts.append("→ " + what)
			elif ed.dot(rr) < -0.5: parts.insert(0, "← " + what)
			else: parts.append("↓ " + what)
		_text(NODE_TITLE[name], Vector3(0, 0.2, -0.075), 0.2, Color(0.95, 0.97, 1.0), holder, PI)
		_text("    ".join(parts), Vector3(0, -0.17, -0.075), 0.1, Color(0.75, 0.88, 1.0), holder, PI)
	for k in 2:
		_bar(Vector3(-1.2 + k * 2.4, 0.45, 0), Vector3(-1.2 + k * 2.4, 0.62, 0), 0.02, mat_trim, sign)

func _beyond(to: String) -> String:
	## what lies through a spine module: the next junction and its rooms
	var names = []
	for r in ROOMS:
		if ROOMS[r][0] == to: names.append(SIGNS[r])
	return NODE_TITLE[to].split("|")[0].strip_edges() + " • " + " / ".join(names.slice(0, 2))

## a spine module between two nodes, along x
func _module(na: Vector3, nb: Vector3, windows: bool) -> void:
	var m = Node3D.new()
	add_child(m)
	m.position = na + Vector3(NS * 0.5, 0, 0)
	var L = (nb.x - na.x) - NS
	var hw = MW * 0.5
	var bev = 0.42
	_solid(Vector3(L, 0.3, MW + 0.6), Vector3(L * 0.5, -0.15, 0), mat_floor, m)
	_solid(Vector3(L, 0.3, MW + 0.6), Vector3(L * 0.5, MH + 0.15, 0), mat_rack_tri, m)
	for sx in [-1, 1]:
		if windows and sx < 0: continue
		_solid(Vector3(L, MH + 0.6, 0.3), Vector3(L * 0.5, MH * 0.5, sx * (hw + 0.15)), mat_dark, m)
		var o = Vector3(0, 0.12, -hw) if sx < 0 else Vector3(L, 0.12, hw)
		var right = Vector3(1, 0, 0) if sx < 0 else Vector3(-1, 0, 0)
		_racks(m, o, right, Vector3.UP, L, MH - bev - 0.12, 0.6)
	if windows:
		# big windows on the north side, with the planet outside
		var pier = 0.75; var ww = 1.9; var wy0 = 0.62; var wy1 = MH - bev - 0.05
		var nwin = int((L - pier) / (ww + pier))
		var used = nwin * (ww + pier) + pier
		var x0 = (L - used) * 0.5
		_solid(Vector3(L, wy0, 0.3), Vector3(L * 0.5, wy0 * 0.5, -hw - 0.15), mat_dark, m)
		_racks(m, Vector3(0, 0.0, -hw), Vector3(1, 0, 0), Vector3.UP, L, wy0, 0.6, false)
		_solid(Vector3(L, MH + 0.3 - wy1, 0.3), Vector3(L * 0.5, (wy1 + MH + 0.3) * 0.5, -hw - 0.15), mat_dark, m)
		var glass = StandardMaterial3D.new()
		glass.albedo_color = Color(0.6, 0.75, 1.0, 0.05); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.metallic = 1.0; glass.roughness = 0.0
		var cuts = [[0.0, x0 + pier]]
		for k in nwin:
			var wx = x0 + pier + k * (ww + pier)
			cuts.append([wx + ww, minf(L, wx + ww + pier)])
			var gl = _box(Vector3(ww, wy1 - wy0, 0.03), Vector3(wx + ww * 0.5, (wy0 + wy1) * 0.5, -hw - 0.15), glass, m)
			_collider(gl, Vector3(ww, wy1 - wy0, 0.3))
			for ex in [wx - 0.05, wx + ww + 0.05]:
				_box(Vector3(0.1, wy1 - wy0 + 0.1, 0.36), Vector3(ex, (wy0 + wy1) * 0.5, -hw - 0.1), mat_trim, m)
			for yy in [wy0, wy1]:
				_box(Vector3(ww + 0.2, 0.1, 0.36), Vector3(wx + ww * 0.5, yy, -hw - 0.1), mat_trim, m)
			_bar(Vector3(wx + 0.2, 1.05, -hw + 0.12), Vector3(wx + ww - 0.2, 1.05, -hw + 0.12), 0.022, mat_rail, m)
		cuts[-1][1] = L
		for c in cuts:
			var cl: float = c[1] - c[0]
			if cl < 0.05: continue
			_solid(Vector3(cl, wy1 - wy0, 0.3), Vector3((c[0] + c[1]) * 0.5, (wy0 + wy1) * 0.5, -hw - 0.15), mat_dark, m)
			_racks(m, Vector3(c[0], wy0, -hw), Vector3(1, 0, 0), Vector3.UP, cl, wy1 - wy0, 0.6)
	# the upper corners at 45 degrees, the ceiling panels, the light strips
	_racks(m, Vector3(0, MH - bev, -hw), Vector3(1, 0, 0), Vector3(0, 1, 1).normalized(), L, bev * 1.414, 0.6, false)
	_racks(m, Vector3(L, MH - bev, hw), Vector3(-1, 0, 0), Vector3(0, 1, -1).normalized(), L, bev * 1.414, 0.6, false)
	_racks(m, Vector3(0, MH - 0.005, -hw + bev), Vector3(1, 0, 0), Vector3(0, 0, 1), L, MW - bev * 2, 0.6, false)
	var lm = _glow(light_col, 2.4)
	var k = 0.0
	while k < L - 1.0:
		_box(Vector3(1.3, 0.04, 0.32), Vector3(k + 1.0, MH - 0.02, 0), lm, m)
		k += 2.2
	var li = 0.0
	while li < L:
		_light(Vector3(li + 2.0, MH - 0.35, 0), light_col, 0.75, 5.5, m)
		li += 4.4
	# handrails, cables, things on the walls
	for sx in [-1, 1]:
		var z = sx * (hw - 0.16)
		if not (windows and sx < 0):
			_bar(Vector3(0.3, 1.05, z), Vector3(L - 0.3, 1.05, z), 0.024, mat_rail, m)
			var bk = 0.6
			while bk < L - 0.3:
				_box(Vector3(0.05, 0.05, 0.14), Vector3(bk, 1.05, sx * (hw - 0.08)), mat_trim, m)
				bk += 1.5
		for c in 4:
			var col = [Color(0.85, 0.85, 0.82), Color(0.15, 0.15, 0.17), Color(0.2, 0.35, 0.7), Color(0.6, 0.6, 0.62)][c]
			var cz = sx * (hw - 0.22 - c * 0.045)
			var cy = MH - 0.22 - c * 0.035
			_bar(Vector3(0.0, cy, cz), Vector3(L, cy, cz), 0.018 + c * 0.004, _mat(col, 0.2, 0.7), m)
	_wall_props(m, L, hw, windows)
	for sz in [-0.9, 0.9]:
		_box(Vector3(L, 0.02, 0.16), Vector3(L * 0.5, 0.01, sz), _mat(Color(0.75, 0.6, 0.15), 0.2, 0.6), m)

func _wall_props(m: Node3D, L: float, hw: float, windows: bool) -> void:
	var labels = ["O2 LINE - SECT D12", "PWR-CONDUIT 07B", "CAUTION: HIGH VOLTAGE", "COOLANT LOOP B", "DATA BUS 3", "INTERCOM", "CAUTION: LOW HEADROOM 2.5M"]
	var x = 1.0
	while x < L - 1.0:
		for sx in [-1, 1]:
			if windows and sx < 0: continue
			var z = sx * (hw - 0.02)
			var face = PI if sx > 0 else 0.0
			var inward = -sx
			var r = rng.randf()
			if r < 0.22:
				_screen(m, Vector3(x, 1.55, z + inward * 0.14), face)
			elif r < 0.36:
				var bag = _box(Vector3(0.55, 0.42, 0.22), Vector3(x, 0.65, z + inward * 0.13), mat_cloth, m)
				_box(Vector3(0.06, 0.44, 0.24), Vector3(0.15, 0, 0), _mat(Color(0.2, 0.2, 0.22), 0, 0.8), bag)
			elif r < 0.44:
				var ext = _cyl(0.07, 0.42, Vector3(x, 0.55, z + inward * 0.1), _mat(Color(0.75, 0.08, 0.06), 0.3, 0.4), m)
				_cyl(0.035, 0.08, Vector3(0, 0.25, 0), mat_dark, ext)
				_text("FIRE\nEXTINGUISHER", Vector3(x, 0.95, z + inward * 0.05), 0.07, Color(0.9, 0.15, 0.1), m, face)
			elif r < 0.5:
				_box(Vector3(0.36, 0.3, 0.14), Vector3(x, 0.7, z + inward * 0.08), _mat(Color(0.92, 0.92, 0.9), 0, 0.7), m)
				_text("+", Vector3(x, 0.72, z + inward * 0.16), 0.3, Color(0.85, 0.1, 0.1), m, face)
			elif r < 0.62:
				_text(labels[rng.randi_range(0, labels.size() - 1)], Vector3(x, 1.95, z + inward * 0.06), 0.075, Color(0.1, 0.1, 0.1), m, face)
		x += rng.randf_range(1.1, 1.8)

## a short hatch tunnel from a node to a room
func _tunnel(a: Vector3, b: Vector3, rname: String) -> void:
	var dir = (b - a).normalized()
	var m = Node3D.new()
	add_child(m)
	m.position = a
	m.basis = Basis.looking_at(dir, Vector3.UP)      # local -z = towards the room
	var L = a.distance_to(b)
	var hw = HW * 0.5
	_solid(Vector3(HW + 0.6, 0.3, L), Vector3(0, -0.15, -L * 0.5), mat_floor, m)
	_solid(Vector3(HW + 0.6, 0.3, L), Vector3(0, HH + 0.15, -L * 0.5), mat_rack_tri, m)
	for sx in [-1, 1]:
		_solid(Vector3(0.3, HH + 0.6, L), Vector3(sx * (hw + 0.15), HH * 0.5, -L * 0.5), mat_dark, m)
		var o = Vector3(-hw, 0, 0) if sx < 0 else Vector3(hw, 0, -L)
		var right = Vector3(0, 0, -1) if sx < 0 else Vector3(0, 0, 1)
		_racks(m, o, right, Vector3.UP, L, HH, 0.55)
	_racks(m, Vector3(-hw, HH - 0.005, 0), Vector3(0, 0, -1), Vector3(1, 0, 0), L, HW, 0.6, false)
	_box(Vector3(0.3, 0.04, L * 0.7), Vector3(0, HH - 0.02, -L * 0.5), _glow(light_col, 2.0), m)
	_light(Vector3(0, HH - 0.3, -L * 0.5), light_col, 0.7, 4.0, m)
	for sx in [-1, 1]:
		_bar(Vector3(sx * (hw - 0.12), 1.0, -0.3), Vector3(sx * (hw - 0.12), 1.0, -L + 0.3), 0.022, mat_rail, m)
	if L > 4.0:
		_text(SIGNS[rname] + "  →", Vector3(hw - 0.05, 1.85, -L * 0.5), 0.12, Color(0.1, 0.1, 0.1), m, -PI * 0.5)

## a room: floor, ceiling, walls, the hatch door to its tunnel at local +z
func _shell(name: String, center: Vector3, rot: float, w: float, d: float, h: float) -> Node3D:
	var r = Node3D.new()
	r.name = name
	r.position = center
	r.rotation.y = rot
	add_child(r)
	if name == "hangar": hangar = r
	var open = name == "hangar" and outdoor
	var hw = w * 0.5; var hd = d * 0.5
	_solid(Vector3(w + 0.6, 0.3, d + 0.6), Vector3(0, -0.15, 0), mat_floor, r)
	if not open:
		_solid(Vector3(w + 0.6, 0.3, d + 0.6), Vector3(0, h + 0.15, 0), mat_wall, r)
		var nx = maxi(1, int(w / 3.5)); var nz = maxi(1, int(d / 3.5))
		for i in nx:
			for j in nz:
				_box(Vector3(1.4, 0.05, 0.4), Vector3(-hw + (i + 0.5) * w / nx, h - 0.03, -hd + (j + 0.5) * d / nz), _glow(light_col, 2.0), r)
		for sx in [-1, 1]:
			_solid(Vector3(0.3, h + 0.6, d + 0.6), Vector3(sx * (hw + 0.15), h * 0.5, 0), mat_wall, r)
		if name != "hangar":
			_solid(Vector3(w + 0.6, h + 0.6, 0.3), Vector3(0, h * 0.5, -hd - 0.15), mat_wall, r)
		var band = minf(2.4, h - 0.4)
		if name != "hangar" and name != "shipyard":
			_racks(r, Vector3(-hw + 0.005, 0.0, hd), Vector3(0, 0, -1), Vector3.UP, d, band, 0.62)
			_racks(r, Vector3(hw - 0.005, 0.0, -hd), Vector3(0, 0, 1), Vector3.UP, d, band, 0.62)
		_light(Vector3(0, h * 0.8, 0), light_col, 1.4, maxf(w, d) * 1.2, r)
	# the front wall with the hatch door
	var fz = hd + 0.15
	var top = maxf(h + 0.3, HH + 0.6) if not open else 6.0
	var side_w = hw + 0.3 - HW * 0.5
	for sx in [-1, 1]:
		_solid(Vector3(side_w, top, 0.3), Vector3(sx * (HW * 0.5 + side_w * 0.5), top * 0.5 - 0.15, fz), mat_wall, r)
	_solid(Vector3(HW, top - HH, 0.3), Vector3(0, HH + (top - HH) * 0.5 - 0.15, fz), mat_wall, r)
	_door(r, Vector3(0, 0, fz))
	_hazard_frame(r, Vector3(0, 0, hd - 0.05), Vector3(1, 0, 0), HW, HH)
	_text(SIGNS[name], Vector3(0, HH + 0.35, hd - 0.02), 0.22, accent.lightened(0.3), r, PI)
	rooms[name] = {"node": r, "w": w, "d": d, "h": h, "stand": Vector3(0, EYE, hd - 3.0), "look": Vector3(0, EYE, 0)}
	return r

func _door(parent: Node3D, pos: Vector3) -> void:
	var pm = _mat(Color(0.55, 0.57, 0.6), 0.6, 0.4)
	var l = _box(Vector3(HW * 0.5, HH, 0.1), pos + Vector3(-HW * 0.25, HH * 0.5, 0), pm, parent)
	var rr = _box(Vector3(HW * 0.5, HH, 0.1), pos + Vector3(HW * 0.25, HH * 0.5, 0), pm, parent)
	for p in [l, rr]:
		_box(Vector3(0.3, 0.3, 0.12), Vector3(0, 0.35, 0), mat_dark, p)
		_box(Vector3(0.05, HH * 0.6, 0.12), Vector3((0.4 if p == l else -0.4), 0, 0), _glow(accent, 1.0), p)
	var col = _collider(parent, Vector3(HW, HH, 0.3), pos + Vector3(0, HH * 0.5, 0))
	doors.append({"l": l, "r": rr, "base": pos, "open": 0.0, "parent": parent, "col": col})

func _stand(name: String, stand: Vector3, look: Vector3) -> void:
	rooms[name]["stand"] = stand
	rooms[name]["look"] = look

func _space_view() -> void:
	## the planet of this system, seen through the windows on the north side and the observation deck
	if outdoor: return
	var s = Game.cur_sys()
	var pl: Dictionary = s["planets"][0]
	var mi = MeshInstance3D.new()
	var sp = SphereMesh.new(); sp.radius = 320; sp.height = 640; sp.radial_segments = 96; sp.rings = 48
	mi.mesh = sp
	var pm = StandardMaterial3D.new()
	pm.albedo_texture = Art.tex("planets/%s.jpg" % Data.slug(pl["name"]))
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = pm
	mi.position = Vector3(30, -200, -760)
	mi.rotation = Vector3(0.3, 0.4, 0.1)
	add_child(mi)

# ------------------------------------------------------------------ the people (World of Stronkie PC Edition)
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
	s.modulate = light_col.lerp(Color.WHITE, 0.4).darkened(0.12)
	return s

func _person(parent: Node3D, look: String, pos: Vector3, facing := Vector3(0, 0, 1), path: Array = [], speed := 1.2, mode := "") -> Dictionary:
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
		s.flip_h = wdir.dot(cam.global_transform.basis.x) < 0
	var col = 0
	if moving:
		col = 1 + int(p["dist"] / 0.16) % 6
	elif p["mode"] == "dance":
		row = 3; s.flip_h = false
		var nd = 2
		if people_info is Dictionary: nd = int(people_info.get("people", {}).get(p["look"], {}).get("dance", 2))
		col = int(t * 4 + p["ph"]) % maxi(1, nd)
	s.frame = row * 7 + col

func _corridor_people() -> void:
	var a: Vector3 = NODES["N1"]; var b: Vector3 = NODES["N2"]; var c: Vector3 = NODES["N3"]
	_person(self, "lyra", a + Vector3(3, 0, 0.6), Vector3.RIGHT, [a + Vector3(3, 0, 0.6), b + Vector3(-3, 0, 0.6)], 1.1)
	_person(self, "pilotguard", c + Vector3(-3, 0, -0.6), Vector3.LEFT, [c + Vector3(-3, 0, -0.6), b + Vector3(3, 0, -0.6)], 1.0)
	_person(self, "pip", b + Vector3(1.4, 0, 1.4), Vector3(-1, 0, -1))
	_person(self, "guard", a + Vector3(-1.5, 0, -1.6), Vector3(1, 0, 0.4))

# ------------------------------------------------------------------ the rooms
func _room_hangar(r: Node3D) -> void:
	var w = 46.0; var d: float = rooms["hangar"]["d"]; var h = 18.0
	var hd = d * 0.5
	if outdoor:
		_box(Vector3(220, 0.3, 220), Vector3(0, -0.2, -60), mat_floor, r)
		var rr = RandomNumberGenerator.new(); rr.seed = int(Game.c["system"]) * 7 + 1
		for k in 26:
			var a = -PI * 0.9 + k * PI * 1.8 / 25.0
			var hh = rr.randf_range(14, 70)
			var bpos = Vector3(cos(a) * 80, hh * 0.5, -70 + sin(a) * 60 - 30)
			_box(Vector3(rr.randf_range(8, 18), hh, rr.randf_range(8, 18)), bpos, _mat(Color(0.25, 0.27, 0.32), 0.5, 0.4), r)
			for j in int(hh / 6):
				_box(Vector3(6, 0.4, 0.2), bpos + Vector3(0, -hh * 0.5 + 3 + j * 6, 5.2), _glow(Color(1.0, 0.85, 0.55), 2.0), r)
		_light(Vector3(0, 12, 0), light_col, 1.0, 50, r)
		for sx in [-1, 1]:
			_collider(r, Vector3(0.3, 4, d + 40), Vector3(sx * 30, 2, -10))
		_collider(r, Vector3(60, 4, 0.3), Vector3(0, 2, -hd - 20))
	else:
		var bw = 30.0; var bh = 14.0
		_solid(Vector3(w + 0.6, h + 0.6 - bh, 0.6), Vector3(0, bh + (h - bh) * 0.5 + 0.15, -hd - 0.3), mat_wall, r)
		for sx in [-1, 1]:
			_solid(Vector3((w - bw) * 0.5 + 0.3, bh, 0.6), Vector3(sx * (bw * 0.5 + (w - bw) * 0.25 + 0.075), bh * 0.5, -hd - 0.3), mat_wall, r)
		_collider(r, Vector3(bw, bh, 0.6), Vector3(0, bh * 0.5, -hd - 0.3))
		var dm = _mat(Color(0.32, 0.33, 0.35), 0.6, 0.45)
		bay_l = Node3D.new(); r.add_child(bay_l)
		bay_r = Node3D.new(); r.add_child(bay_r)
		for pr in [[bay_l, -1], [bay_r, 1]]:
			var nd: Node3D = pr[0]
			nd.position = Vector3(pr[1] * bw * 0.25, 0, -hd - 0.1)
			_box(Vector3(bw * 0.5, bh, 0.5), Vector3(0, bh * 0.5, 0), dm, nd)
			for j in 6:
				_box(Vector3(bw * 0.5 - 0.6, 0.5, 0.06), Vector3(0, 1.2 + j * 2.2, 0.27), mat_hazard if j % 2 == 0 else mat_trim, nd)
		_box(Vector3(bw + 1, 0.3, 0.8), Vector3(0, bh + 0.15, -hd + 0.2), _glow(Color(1, 0.6, 0.1), 2.0), r)
		for k in 6:
			var lamp = _box(Vector3(0.5, 0.5, 0.5), Vector3((-1 if k % 2 == 0 else 1) * (bw * 0.5 + 1.0), 2 + (k / 2) * 4.5, -hd + 0.4), _glow(Color(1, 0.55, 0.1), 4.0), r)
			lamp.visible = false
			bay_lights.append(lamp)
		var mi = MeshInstance3D.new()
		var sp = SphereMesh.new(); sp.radius = 90; sp.height = 180
		mi.mesh = sp
		var pm = StandardMaterial3D.new()
		pm.albedo_texture = Art.tex("planets/%s.jpg" % Data.slug(Game.cur_sys()["planets"][0]["name"]))
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = pm
		mi.position = Vector3(-420, -36, -hd - 1400)
		r.add_child(mi)
		for sx in [-1, 1]:
			var o = Vector3(sx * (w * 0.5 - 0.01), 0, (hd if sx < 0 else -hd))
			_racks(r, o, Vector3(0, 0, -1 if sx < 0 else 1), Vector3.UP, d, 4.2, 1.05)
			_solid(Vector3(4, 0.3, d * 0.8), Vector3(sx * (w * 0.5 - 2), 6, -2), mat_trim, r)
			_box(Vector3(0.1, 1.0, d * 0.8), Vector3(sx * (w * 0.5 - 4), 6.6, -2), mat_trim, r)
			for k in 5:
				_solid(Vector3(0.4, 6, 0.4), Vector3(sx * (w * 0.5 - 4), 3, -hd + 6 + k * 10), mat_trim, r)
				_solid(Vector3(2.4, 2.4, 2.4), Vector3(sx * (w * 0.5 - 1.6), 1.2, -hd + 8 + k * 10), _mat(Color(0.35, 0.3, 0.2) if k % 2 else Color(0.2, 0.28, 0.35), 0.3, 0.6), r)
		for k in 4:
			_light(Vector3(-12 + (k % 2) * 24, h - 2, -14 + (k / 2) * 24), light_col, 2.2, 30, r)
		for k in 3:
			_screen(r, Vector3(-7 + k * 7, 3.6, hd - 0.05), PI, [6, 4, 0][k], 2.4)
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
	var sb = StaticBody3D.new(); var cs = CollisionShape3D.new(); var sh = CylinderShape3D.new()
	sh.radius = 8.5; sh.height = 6; cs.shape = sh; sb.add_child(cs); sb.position = pad_pos + Vector3(0, 3, 0)
	r.add_child(sb)
	var sl = SpotLight3D.new()
	sl.position = pad_pos + Vector3(8, 14, 10); sl.light_energy = 5; sl.spot_range = 40; sl.spot_angle = 35
	r.add_child(sl)
	sl.look_at(r.to_global(pad_pos), Vector3.UP)
	_person(r, "pilotguard", pad_pos + Vector3(-12, 0, 6), Vector3.RIGHT, [pad_pos + Vector3(-12, 0, 6), pad_pos + Vector3(-12, 0, -8), pad_pos + Vector3(-6, 0, -13)], 1.3)
	_person(r, "bix", pad_pos + Vector3(11, 0, 9), Vector3.LEFT, [pad_pos + Vector3(11, 0, 9), pad_pos + Vector3(13, 0, -4)], 1.0)
	_person(r, "guard", Vector3(-2.4, 0, hd - 1.5), Vector3(0, 0, -1))
	_person(r, "roger", pad_pos + Vector3(6, 0, 12), Vector3(-1, 0, -0.5))
	_stand("hangar", Vector3(6, EYE, hd - 5), pad_pos + Vector3(0, 3, 0))

func set_ship(model: String) -> void:
	if is_instance_valid(ship_node): ship_node.queue_free()
	ship_node = Models.make(model)
	ship_node.scale = Vector3.ONE * 3.2
	hangar.add_child(ship_node)
	ship_node.position = pad_pos + Vector3(0, 1.6, 0)
	ship_node.rotation = Vector3.ZERO

func _room_market(r: Node3D) -> void:
	var w = 16.0; var d = 14.0
	var crate = StandardMaterial3D.new()
	crate.albedo_texture = Art.tex("stations/crate.png"); crate.uv1_triplanar = true; crate.uv1_scale = Vector3(0.4, 0.4, 0.4)
	for k in 6:
		var stack = rng.randi_range(1, 3)
		for j in stack:
			_solid(Vector3(1.3, 1.3, 1.3), Vector3(-w * 0.5 + 1.0, 0.65 + j * 1.3, -d * 0.5 + 1.2 + k * 1.45), crate, r)
	var cols = [Color(0.7, 0.2, 0.15), Color(0.15, 0.4, 0.7), Color(0.2, 0.55, 0.3)]
	for k in 3:
		var sp = Vector3(-3.5 + k * 4.5, 0, -2.5)
		_solid(Vector3(3.2, 1.0, 1.0), sp + Vector3(0, 0.5, 0), _mat(Color(0.3, 0.32, 0.36), 0.5, 0.4), r)
		_box(Vector3(3.3, 0.06, 1.1), sp + Vector3(0, 1.03, 0), _mat(Color(0.12, 0.12, 0.13), 0.7, 0.3), r)
		for sx in [-1, 1]:
			_box(Vector3(0.08, 2.2, 0.08), sp + Vector3(sx * 1.55, 2.1, -0.45), mat_trim, r)
		_box(Vector3(3.6, 0.1, 1.8), sp + Vector3(0, 3.2, 0), _mat(cols[k], 0.1, 0.8), r)
		for j in 3:
			_box(Vector3(0.5, 0.35, 0.4), sp + Vector3(-1.0 + j * 1.0, 1.24, 0.05), crate, r)
		_light(sp + Vector3(0, 2.9, 0.6), Color(1.0, 0.85, 0.65), 0.8, 5, r)
	_box(Vector3(8.4, 3.0, 0.15), Vector3(0, 3.6, -d * 0.5 + 0.1), _mat(Color(0.02, 0.03, 0.05), 0.0, 1.0), r)
	market_board = _text("", Vector3(-4.0, 3.6, -d * 0.5 + 0.2), 0.18, Color(0.5, 1.0, 0.6), r)
	market_board.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	update_market_board()
	for i in Data.goods.size():
		var gx = (i % 4); var gy = i / 4
		_picture("goods/%s.png" % Data.slug(Data.goods[i]["name"]), Vector2(1.5, 1.0), Vector3(w * 0.5 - 0.06, 2.9 + gy * 1.15, -3.0 + gx * 1.7), r, 0.95, -PI * 0.5)
	_person(r, "gobbo", Vector3(-3.5, 0, -3.5), Vector3(0, 0, 1))
	_person(r, "edmund", Vector3(1.0, 0, -3.5), Vector3(0, 0, 1))
	_person(r, "pip", Vector3(-4.5, 0, 2.0), Vector3.LEFT, [Vector3(-4.5, 0, 2.0), Vector3(-4.5, 0, -0.2), Vector3(-1.0, 0, 0.6)], 1.1)
	_person(r, "vex", Vector3(6.2, 0, 3), Vector3.LEFT, [Vector3(6.2, 0, 3), Vector3(6.2, 0, -0.5), Vector3(4, 0, -0.5)], 1.2)
	_person(r, "rabbit", Vector3(-4, 0, -0.6), Vector3.RIGHT, [Vector3(-4, 0, -0.6), Vector3(4.5, 0, -0.6)], 1.4)
	_stand("market", Vector3(1.2, EYE, d * 0.5 - 2.4), Vector3(-1.0, 2.2, -d * 0.5))

func update_market_board() -> void:
	if market_board == null or Game.market["price"].is_empty(): return
	var lines = ["%s  MARKET" % Game.port_name(), ""]
	for i in Data.goods.size():
		lines.append("%-14s %9s   %2dT" % [Data.goods[i]["name"], Data.cr(int(Game.market["price"][i])), Game.market["qty"][i]])
	market_board.text = "\n".join(lines)

func _room_equipment(r: Node3D) -> void:
	var w = 11.0; var d = 9.0
	_solid(Vector3(6.0, 1.1, 0.9), Vector3(-0.5, 0.55, -1.8), mat_trim, r)
	_box(Vector3(6.1, 0.06, 1.0), Vector3(-0.5, 1.13, -1.8), _glow(accent, 0.8), r)
	_person(r, "bix", Vector3(-0.5, 0, -2.9), Vector3(0, 0, 1))
	for i in Data.equip.size():
		var ex = (i % 8); var ey = i / 8
		_picture("equipment/eq_%02d.png" % i, Vector2(1.1, 0.73), Vector3(-4.55 + ex * 1.3, 1.25 + ey * 0.9, -d * 0.5 + 0.06), r, 0.95)
	for k in 2:
		_solid(Vector3(0.8, 2.2, 2.6), Vector3(w * 0.5 - 0.55, 1.1, -2.2 + k * 3.2), _mat(Color(0.45, 0.47, 0.5), 0.4, 0.5), r)
		for j in 3:
			_box(Vector3(0.7, 0.4, 1.0), Vector3(w * 0.5 - 0.55, 0.5 + j * 0.75, -2.2 + k * 3.2 + (j % 2) * 0.6 - 0.3), _mat(Color(0.75, 0.5, 0.15), 0.3, 0.5), r)
	_person(r, "quill", Vector3(-3.8, 0, 1.2), Vector3.LEFT, [Vector3(-3.8, 0, 1.2), Vector3(-3.8, 0, -0.4), Vector3(3.2, 0, -0.4)], 1.0)
	_stand("equipment", Vector3(1.6, EYE, d * 0.5 - 2.0), Vector3(-1.0, 1.4, -d * 0.5))

func _room_shipyard(r: Node3D) -> void:
	var w = 26.0; var d = 30.0; var h = 12.0
	_cyl(8.0, 0.6, Vector3(0, 0.3, -3), _mat(Color(0.18, 0.19, 0.22), 0.7, 0.3), r)
	var ring = TorusMesh.new(); ring.inner_radius = 7.6; ring.outer_radius = 8.0
	var rm = MeshInstance3D.new(); rm.mesh = ring; rm.material_override = _glow(accent, 2.5); rm.position = Vector3(0, 0.62, -3); r.add_child(rm)
	var sb = StaticBody3D.new(); var cs = CollisionShape3D.new(); var sh = CylinderShape3D.new()
	sh.radius = 8.0; sh.height = 6; cs.shape = sh; sb.add_child(cs); sb.position = Vector3(0, 3, -3)
	r.add_child(sb)
	yard_node = Node3D.new(); yard_node.position = Vector3(0, 3.0, -3); r.add_child(yard_node)
	yard_label = _text("", Vector3(0, 10.0, -d * 0.5 + 0.25), 0.8, accent.lightened(0.3), r)
	yard_screen = _picture("shipyard/sparrow.jpg", Vector2(11, 6.2), Vector3(0, 6.0, -d * 0.5 + 0.1), r, 0.85)
	for sx in [-1, 1]:
		_racks(r, Vector3(sx * (w * 0.5 - 0.01), 0, (d * 0.5 if sx < 0 else -d * 0.5)), Vector3(0, 0, -1 if sx < 0 else 1), Vector3.UP, d, 3.6, 0.9)
		var sl = SpotLight3D.new()
		sl.position = Vector3(sx * 8, h - 2, 6)
		sl.light_energy = 6; sl.spot_range = 40; sl.spot_angle = 30; sl.light_color = Color(1, 0.97, 0.9)
		r.add_child(sl)
		sl.look_at(r.to_global(yard_node.position), Vector3.UP)
	_person(r, "roger", Vector3(-6, 0, 7), Vector3(1, 0, -0.4))
	_person(r, "pilotguard", Vector3(9.5, 0, 8), Vector3.LEFT, [Vector3(9.5, 0, 8), Vector3(10.5, 0, -11), Vector3(-10.5, 0, -11), Vector3(-10.5, 0, 9)], 1.1)
	show_ship(int(Game.c["ship"]))
	_stand("shipyard", Vector3(4, EYE, d * 0.5 - 4), Vector3(0, 3.5, -3))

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
	var w = 12.0; var d = 11.0; var h = 3.6
	var wood = _mat(Color(0.32, 0.17, 0.08), 0.1, 0.5)
	for c in r.get_children():
		if c is MeshInstance3D and c.mesh is BoxMesh and c.mesh.size.y < 0.1 and c.position.y > h - 0.1:
			c.material_override = _glow(Color(1.0, 0.6, 0.35), 0.8)
		if c is OmniLight3D:
			c.light_energy = 0.8; c.light_color = Color(1.0, 0.7, 0.45)
	_solid(Vector3(7, 1.1, 0.9), Vector3(-1.5, 0.55, -3.0), wood, r)
	_box(Vector3(7.1, 0.06, 1.0), Vector3(-1.5, 1.13, -3.0), _mat(Color(0.1, 0.1, 0.1), 0.8, 0.15), r)
	_box(Vector3(7, 0.04, 0.04), Vector3(-1.5, 1.0, -2.53), _glow(Color(1, 0.3, 0.8), 2.5), r)
	_solid(Vector3(7, 2.2, 0.35), Vector3(-1.5, 1.1, -d * 0.5 + 0.2), wood, r)
	var bcols = [Color(0.2, 0.8, 0.3), Color(0.9, 0.5, 0.1), Color(0.6, 0.1, 0.1), Color(0.3, 0.5, 1.0), Color(0.9, 0.9, 0.5)]
	for k in 16:
		_cyl(0.07, 0.34, Vector3(-4.6 + k * 0.4, 1.6 + (k % 2) * 0.55, -d * 0.5 + 0.45), _glow(bcols[k % 5], 1.2), r, 0.04)
	for k in 4:
		_cyl(0.2, 0.7, Vector3(-4 + k * 1.6, 0.35, -2.2), _mat(Color(0.15, 0.15, 0.17), 0.8, 0.3), r, -1.0, true)
		_cyl(0.3, 0.08, Vector3(-4 + k * 1.6, 0.72, -2.2), _mat(Color(0.6, 0.15, 0.15), 0.1, 0.6), r)
	for k in 3:
		var tp = Vector3(3.5 + (k % 2) * 1.6, 0, -1.6 + k * 2.0)
		_cyl(0.08, 1.0, tp + Vector3(0, 0.5, 0), mat_trim, r)
		_cyl(0.65, 0.06, tp + Vector3(0, 1.02, 0), wood, r, -1.0, true)
		_cyl(0.06, 0.12, tp + Vector3(0, 1.11, 0), _glow(Color(1, 0.7, 0.3), 4.0), r)
		_light(tp + Vector3(0, 2.0, 0), Color(1.0, 0.55, 0.3), 0.8, 4, r)
	_solid(Vector3(0.8, 1.8, 1.2), Vector3(w * 0.5 - 0.6, 0.9, 2.8), _mat(Color(0.5, 0.1, 0.3), 0.4, 0.4), r)
	_box(Vector3(0.05, 0.8, 0.9), Vector3(w * 0.5 - 1.02, 1.3, 2.8), _glow(Color(1.0, 0.5, 0.9), 2.0), r)
	_text("THE BAR", Vector3(-1.5, 2.85, -d * 0.5 + 0.4), 0.9, Color(1.0, 0.35, 0.8), r)
	_text("STRONKIE SOFT ON TAP", Vector3(w * 0.5 - 0.05, 2.6, -1.5), 0.32, Color(0.3, 1.0, 1.0), r, -PI * 0.5)
	_light(Vector3(-1.5, 2.8, -4), Color(1.0, 0.35, 0.7), 1.2, 6, r)
	_person(r, "edmund", Vector3(-3.5, 0, -4.2), Vector3(1, 0, 0), [Vector3(-4.5, 0, -4.2), Vector3(1.5, 0, -4.2)], 0.7)
	var spots = [[Vector3(-4, 0, -1.7), Vector3(0, 0, -1)], [Vector3(-0.8, 0, -1.7), Vector3(0, 0, -1)], [Vector3(2.6, 0, -1.0), Vector3(1, 0, 0)], [Vector3(4.3, 0, 2.8), Vector3(-1, 0, 0)]]
	for k in 4:
		var who = int(Game.patrons[k]["who"]) if Game.patrons.size() > k else k * 4
		_person(r, PATRON_LOOK[who % PATRON_LOOK.size()], spots[k][0], spots[k][1])
	_person(r, "lumi", Vector3(w * 0.5 - 2.4, 0, 4.0), Vector3(0, 0, 1), [], 1.0, "dance")
	_stand("bar", Vector3(1.6, EYE, d * 0.5 - 1.8), Vector3(-1.5, 1.5, -3.5))

func _room_bulletin(r: Node3D) -> void:
	var d = 8.0
	var scr = StandardMaterial3D.new()
	scr.albedo_color = Color(0.02, 0.08, 0.12); scr.emission_enabled = true; scr.emission = Color(0.05, 0.22, 0.32); scr.emission_energy_multiplier = 1.0
	_box(Vector3(7.4, 2.2, 0.12), Vector3(0, 1.6, -d * 0.5 + 0.08), scr, r)
	bulletin_board = _text("", Vector3(-3.5, 1.6, -d * 0.5 + 0.16), 0.13, Color(0.6, 1.0, 0.9), r)
	bulletin_board.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bulletin_board.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bulletin_board.width = 7.0 / bulletin_board.pixel_size
	update_bulletin()
	_solid(Vector3(2.0, 1.0, 0.8), Vector3(3.0, 0.5, 1.2), mat_trim, r)
	_screen(r, Vector3(3.0, 1.35, 0.79), 0.0, 4, 0.7)
	_person(r, "sage", Vector3(-1.5, 0, -2.4), Vector3(0, 0, -1))
	_person(r, "pip", Vector3(1.5, 0, -2.0), Vector3(0, 0, -1), [Vector3(1.5, 0, -2.0), Vector3(-3.0, 0, -0.5)], 0.9)
	_stand("bulletin", Vector3(0.6, EYE, d * 0.5 - 1.8), Vector3(-0.6, 1.6, -d * 0.5))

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
	var w = 8.0; var d = 7.0
	var cloth = _mat(Color(0.2, 0.25, 0.4), 0.0, 0.9)
	_solid(Vector3(2.0, 0.55, 3.6), Vector3(-2.8, 0.28, -1.5), mat_trim, r)
	_box(Vector3(1.9, 0.22, 3.5), Vector3(-2.8, 0.66, -1.5), cloth, r)
	_box(Vector3(1.6, 0.25, 0.6), Vector3(-2.8, 0.85, -3.0), _mat(Color(0.85, 0.85, 0.9), 0.0, 0.9), r)
	_solid(Vector3(1.2, 2.4, 0.7), Vector3(3.3, 1.2, 1.6), mat_trim, r)
	_solid(Vector3(2.4, 0.08, 1.0), Vector3(1.6, 0.95, -2.9), mat_trim, r)
	_picture("shipyard/%s.jpg" % Game.ship()["model"], Vector2(2.4, 1.35), Vector3(1.6, 1.85, -d * 0.5 + 0.06), r, 0.9)
	_picture("portraits/pete.jpg", Vector2(0.7, 0.88), Vector3(-w * 0.5 + 0.06, 1.9, 1.0), r, 0.9, PI * 0.5)
	_light(Vector3(1.2, 2.4, -1.5), Color(1, 0.85, 0.65), 1.0, 6, r)
	_stand("commander", Vector3(0.8, EYE, d * 0.5 - 1.5), Vector3(-0.4, 1.3, -d * 0.5))

func _room_sysdata(r: Node3D) -> void:
	var w = 13.0; var d = 9.0; var h = 4.2
	# the back wall becomes windows: take the plain wall away and build a frame with glass
	for c in r.get_children():
		if c is MeshInstance3D and absf(c.position.z + d * 0.5 + 0.15) < 0.05 and c.position.y > 0.5: c.queue_free()
	var ww = 11.0; var wy0 = 0.7; var wy1 = 3.7
	_solid(Vector3(w + 0.6, wy0, 0.3), Vector3(0, wy0 * 0.5, -d * 0.5 - 0.15), mat_wall, r)
	_solid(Vector3(w + 0.6, h + 0.3 - wy1, 0.3), Vector3(0, (wy1 + h + 0.3) * 0.5, -d * 0.5 - 0.15), mat_wall, r)
	for sx in [-1, 1]:
		_solid(Vector3((w - ww) * 0.5 + 0.3, wy1 - wy0, 0.3), Vector3(sx * (ww * 0.5 + (w - ww) * 0.25 + 0.075), (wy0 + wy1) * 0.5, -d * 0.5 - 0.15), mat_wall, r)
	for k in 5:
		_box(Vector3(0.18, wy1 - wy0, 0.4), Vector3(-ww * 0.5 + k * ww / 4.0, (wy0 + wy1) * 0.5, -d * 0.5 - 0.1), mat_trim, r)
	var glass = StandardMaterial3D.new()
	glass.albedo_color = Color(0.5, 0.7, 1.0, 0.05); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 1.0; glass.roughness = 0.0
	var gl = _box(Vector3(ww, wy1 - wy0, 0.04), Vector3(0, (wy0 + wy1) * 0.5, -d * 0.5 - 0.15), glass, r)
	_collider(gl, Vector3(ww, wy1 - wy0, 0.3))
	_bar(Vector3(-ww * 0.5 + 0.3, 1.0, -d * 0.5 + 0.15), Vector3(ww * 0.5 - 0.3, 1.0, -d * 0.5 + 0.15), 0.025, mat_rail, r)
	_cyl(1.0, 0.9, Vector3(-4.2, 0.45, 1.6), mat_trim, r, -1.0, true)
	_cyl(0.85, 0.05, Vector3(-4.2, 0.93, 1.6), _glow(accent, 1.6), r)
	var s = Game.cur_sys()
	var globe = MeshInstance3D.new(); var gs = SphereMesh.new(); gs.radius = 0.45; gs.height = 0.9
	globe.mesh = gs
	var gm = StandardMaterial3D.new(); gm.albedo_texture = Art.tex("planets/%s.jpg" % Data.slug(s["planets"][0]["name"]))
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(0.8, 0.95, 1.1)
	globe.material_override = gm; globe.position = Vector3(-4.2, 1.6, 1.6); globe.name = "globe"
	r.add_child(globe)
	_text(str(s["name"]), Vector3(-4.2, 2.45, 1.6), 0.3, accent.lightened(0.4), r)
	for k in 2:
		_solid(Vector3(3, 0.45, 0.8), Vector3(-3.5 + k * 7, 0.23, -2.6), mat_trim, r)
	_person(r, "queen", Vector3(-3.5, 0, -3.5), Vector3(0, 0, -1))
	_person(r, "zooma", Vector3(4.0, 0, -3.6), Vector3(0, 0, -1))
	_person(r, "guard", Vector3(5, 0, -1.2), Vector3.LEFT, [Vector3(5, 0, -1.2), Vector3(-5, 0, -1.2)], 0.8)
	_stand("sysdata", Vector3(1.0, EYE, d * 0.5 - 1.6), Vector3(0, 2.1, -d * 0.5))

# ------------------------------------------------------------------ walking by the menu, over the map
func _stand_cam(name: String) -> void:
	var rm = rooms[name]
	cam.global_position = rm["node"].to_global(rm["stand"])
	_aim(rm["node"].to_global(rm["look"]), FRAMING)

func _aim(target: Vector3, yaw_off: float) -> void:
	var dir = target - cam.global_position
	if dir.length() < 0.01: return
	if absf(dir.normalized().y) > 0.97: dir.y = signf(dir.y) * 0.97 * dir.length()
	cam.look_at(cam.global_position + dir, Vector3.UP)
	cam.rotate_object_local(Vector3.UP, -yaw_off)

func _route(from: String, to: String) -> Array:
	## the shortest way over the walk map (waypoint names)
	var prev = {from: ""}
	var q = [from]
	while q.size() > 0:
		var c: String = q.pop_front()
		if c == to: break
		for n in links.get(c, []):
			if not prev.has(n):
				prev[n] = c
				q.append(n)
	if not prev.has(to): return [from, to]
	var path = [to]
	while path[0] != from: path.insert(0, prev[path[0]])
	return path

func _nearest_wp(pos: Vector3) -> String:
	var best = ""; var bd = 1e9
	for k in wp:
		if k.ends_with("_stand"): continue
		var d = (wp[k] as Vector3).distance_to(pos)
		if d < bd:
			bd = d; best = k
	return best

func _room_at(pos: Vector3) -> String:
	for r in rooms:
		var lp = rooms[r]["node"].to_local(pos)
		if absf(lp.x) < rooms[r]["w"] * 0.5 and absf(lp.z) < rooms[r]["d"] * 0.5 and lp.y < rooms[r]["h"] + 1.0: return r
	return ""

## returns roughly how long the walk takes
func goto(r: String, instant := false) -> float:
	if not rooms.has(r): return 0.0
	if free_walk: _end_free_walk(false)
	if r == room and walk.is_empty() and not instant: return 0.0
	var from = room
	room = r
	if instant or from == "" or arriving:
		walk = {}
		_stand_cam(r)
		_ambience()
		return 0.0
	var start = from + "_stand" if walk.is_empty() else str(walk["next"])
	return _walk_names(_route(start, r + "_stand"), r)

func _walk_names(names: Array, r: String) -> float:
	var pts = [cam.global_position]; var nm = [""]
	for n in names:
		if pts.size() == 1 and (wp[n] as Vector3).distance_to(pts[0]) < 0.05: continue
		pts.append(wp[n]); nm.append(n)
	var lens = [0.0]
	for i in range(1, pts.size()):
		lens.append(lens[i - 1] + pts[i - 1].distance_to(pts[i]))
	var total: float = lens[-1]
	if total < 0.05:
		walk = {}
		_stand_cam(r); _ambience()
		return 0.0
	var prev_look = cam.global_position - cam.global_transform.basis.z * 5.0
	walk = {"pts": pts, "nm": nm, "lens": lens, "L": total, "s": 0.0, "v": 0.0, "prev": prev_look,
		"look": rooms[r]["node"].to_global(rooms[r]["look"]), "next": nm[1] if nm.size() > 1 else r + "_stand"}
	return total / 5.0

func _walk_pos(s: float) -> Vector3:
	var pts: Array = walk["pts"]; var lens: Array = walk["lens"]
	s = clampf(s, 0.0, lens[-1])
	for i in range(1, pts.size()):
		if s <= lens[i] or i == pts.size() - 1:
			var seg = maxf(0.0001, lens[i] - lens[i - 1])
			return pts[i - 1].lerp(pts[i], clampf((s - lens[i - 1]) / seg, 0.0, 1.0))
	return pts[-1]

func _walk_step(dt: float) -> void:
	var L: float = walk["L"]
	var s: float = walk["s"]
	# speed up, keep a walking pace, slow down at the end
	var remain = L - s
	var target_v = minf(6.0, sqrt(maxf(0.05, remain) * 6.0) + 0.4)
	walk["v"] = move_toward(walk["v"], target_v, dt * 6.0)
	s = minf(L, s + walk["v"] * dt)
	walk["s"] = s
	var lens: Array = walk["lens"]
	for i in range(1, lens.size()):
		if s < lens[i]:
			walk["next"] = walk["nm"][i]
			break
	var pos = _walk_pos(s)
	pos.y += sin(s * 2.4) * 0.018 * smoothstep(0.0, 1.0, s) * (1.0 - smoothstep(L - 1.5, L, s))
	cam.global_position = pos
	var ahead = _walk_pos(s + 2.2)
	ahead.y = pos.y
	var w0 = 1.0 - smoothstep(0.0, 1.6, s)
	var w1 = smoothstep(L - 3.5, L, s)
	var tgt = ahead.lerp(walk["prev"], w0).lerp(walk["look"], w1)
	_aim(tgt, FRAMING * maxf(w0, w1))
	if s >= L - 0.001:
		walk = {}
		_stand_cam(room)
		_ambience()

func _ambience() -> void:
	match room:
		"bar": Snd.ambience("amb_bar", -8)
		"market": Snd.ambience("amb_market", -10)
		_: Snd.ambience("amb_hangar", -14)

# ------------------------------------------------------------------ walking around yourself
func _make_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 5
	add_child(hud)
	minimap = Control.new()
	minimap.set_script(load("res://scripts/stationmap.gd"))
	minimap.inter = self
	hud.add_child(minimap)
	hint = Label.new()
	hint.add_theme_font_override("font", font)
	hint.add_theme_font_size_override("font_size", 24)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 8)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -900; hint.offset_right = 900; hint.offset_top = -120; hint.offset_bottom = -40
	hint.visible = false
	hud.add_child(hint)
	cross = Label.new()
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 28)
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.offset_left = -8; cross.offset_top = -20
	cross.visible = false
	hud.add_child(cross)
	body = CharacterBody3D.new()
	var cs = CollisionShape3D.new()
	var cap = CapsuleShape3D.new(); cap.radius = 0.3; cap.height = 1.7
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	body.add_child(cs)
	add_child(body)
	body.position = Vector3(0, -50, 0)

func start_free_walk() -> void:
	if arriving or ship_anim.size() > 0: return
	walk = {}
	free_walk = true
	var p = cam.global_position
	body.global_position = Vector3(p.x, 0.02, p.z)
	var f = -cam.global_transform.basis.z
	yaw = atan2(-f.x, -f.z)
	pitch = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hint.visible = true
	cross.visible = true
	minimap.big = true
	minimap.queue_redraw()

func _end_free_walk(go_back := true) -> void:
	if not free_walk: return
	free_walk = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hint.visible = false
	cross.visible = false
	minimap.big = false
	if not go_back: return
	# back to the menu of the room you are in (or the nearest one), walking there over the map
	var here = _room_at(cam.global_position)
	var target = here
	if target == "":
		var bd = 1e9
		for r in rooms:
			var d = (wp[r + "_in"] as Vector3).distance_to(cam.global_position)
			if d < bd:
				bd = d; target = r
	room = target
	var names = [target + "_stand"] if here != "" else _route(_nearest_wp(cam.global_position), target + "_stand")
	_walk_names(names, target)
	if st: st.walk_done(PAGE_OF[target])

func _physics_process(dt: float) -> void:
	if not free_walk: return
	var mv = Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): mv.y += 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): mv.y -= 1
	if Input.is_key_pressed(KEY_A): mv.x -= 1
	if Input.is_key_pressed(KEY_D): mv.x += 1
	if Input.is_key_pressed(KEY_LEFT): yaw += dt * 2.0
	if Input.is_key_pressed(KEY_RIGHT): yaw -= dt * 2.0
	var fwd = Vector3(-sin(yaw), 0, -cos(yaw)); var rt = Vector3(cos(yaw), 0, -sin(yaw))
	var spd = 5.0 if Input.is_key_pressed(KEY_SHIFT) else 2.8
	var v = fwd * mv.y + rt * mv.x
	if v.length() > 1.0: v = v.normalized()
	body.velocity = v * spd
	body.move_and_slide()
	body.position.y = 0.02
	var moving = body.velocity.length() > 0.2
	cam.global_position = body.global_position + Vector3(0, EYE + (sin(t * 9.0) * 0.02 if moving else 0.0), 0)
	cam.rotation = Vector3(pitch, yaw, 0)
	var here = _room_at(cam.global_position)
	var where = SIGNS.get(here, "")
	if here == "":
		where = NODE_TITLE.get(_nearest_wp(cam.global_position), "")
	hint.text = ("%s\n" % where if where != "" else "") + "W A S D / ARROWS: WALK    MOUSE: LOOK    SHIFT: RUN    " + ("E: USE THE %s    " % SIGNS[here] if here != "" else "") + "TAB / ESC: BACK TO THE MENU"
	minimap.queue_redraw()

func _unhandled_input(e: InputEvent) -> void:
	if free_walk:
		if e is InputEventMouseMotion:
			yaw -= e.relative.x * 0.0025
			pitch = clampf(pitch - e.relative.y * 0.0025, -1.2, 1.2)
		elif e is InputEventKey and e.pressed and not e.echo:
			if e.keycode == KEY_TAB or e.keycode == KEY_ESCAPE:
				_end_free_walk(true)
			elif e.keycode == KEY_E or e.keycode == KEY_ENTER or e.keycode == KEY_SPACE:
				if _room_at(cam.global_position) != "": _end_free_walk(true)
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if _room_at(cam.global_position) != "": _end_free_walk(true)
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_SPACE and not walk.is_empty():
		walk["s"] = walk["L"] - 0.001        # skip the walk
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ the ship arriving and leaving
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
	if free_walk: _end_free_walk(false)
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
	var wait = 0.0 if outdoor else 1.3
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
			return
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
			return
	var tgt = hangar.to_global(ship_node.position)
	var stand_look = hangar.to_global(rooms["hangar"]["look"])
	var f = clampf(cam.global_position.distance_to(tgt) / 60.0, 0.0, 1.0)
	_aim(stand_look.lerp(tgt, 0.75), FRAMING * (1.0 - f))

# ------------------------------------------------------------------ life
func _process(dt: float) -> void:
	t += dt
	if not walk.is_empty() and not free_walk:
		_walk_step(dt)
	if ship_anim.size() > 0:
		_ship_step(dt)
	if bay_l:
		var target = 1.0 if ship_anim.size() > 0 else 0.0
		bay_open = move_toward(bay_open, target, dt / 1.3)
		var e = bay_open * bay_open * (3.0 - 2.0 * bay_open)
		var bw = 30.0
		bay_l.position.x = -bw * 0.25 - e * bw * 0.52
		bay_r.position.x = bw * 0.25 + e * bw * 0.52
		var blink = (bay_open > 0.0 and bay_open < 1.0) or ship_anim.size() > 0
		for k in bay_lights.size():
			bay_lights[k].visible = blink and fmod(t * 2.0 + k * 0.25, 1.0) < 0.5
	if cam:
		for d in doors:
			var dp: Vector3 = d["parent"].to_global(d["base"] + Vector3(0, EYE, 0))
			var near = cam.global_position.distance_to(dp) < 3.2
			var was: float = d["open"]
			d["open"] = move_toward(was, 1.0 if near else 0.0, dt / 0.35)
			if was == 0.0 and d["open"] > 0.0: Snd.play("door", -12)
			var o = d["open"] * HW * 0.5
			d["l"].position.x = d["base"].x - HW * 0.25 - o
			d["r"].position.x = d["base"].x + HW * 0.25 + o
			var col: StaticBody3D = d["col"]
			var want = Node.PROCESS_MODE_DISABLED if d["open"] > 0.6 else Node.PROCESS_MODE_INHERIT
			if col.process_mode != want: col.process_mode = want
		for p in people:
			_update_person(p, dt)
	if yard_node:
		yard_node.rotate_y(dt * 0.25)
	var sd = rooms.get("sysdata", {}).get("node")
	if sd and sd.has_node("globe"):
		sd.get_node("globe").rotate_y(dt * 0.15)
	if minimap and not free_walk and Engine.get_process_frames() % 4 == 0:
		minimap.queue_redraw()

func _exit_tree() -> void:
	if free_walk: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
