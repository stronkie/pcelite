class_name Models
extends RefCounted
## The 3D models: the Amiga ships (convex hulls of their points) as solid,
## lit, textured meshes.  A model can be replaced by a real 3D model: put
## <name>.glb in the 'art/models' folder next to the .exe.

static var meshes := {}
static var mats := {}

const TEX := {"sparrow": "ships/sparrow", "falcon": "ships/falcon", "condor": "ships/condor", "mule": "ships/mule",
	"valkyrie": "ships/valkyrie", "talon": "ships/talon", "corsair": "ships/corsair", "lancer": "ships/lancer",
	"hauler": "ships/hauler", "kharr": "ships/kharr", "nightfall": "ships/nightfall", "mothership": "ships/mothership",
	"missile": "ships/missile", "station": "stations/station", "outpost": "stations/outpost", "battleship": "stations/battleship",
	"pirbase": "stations/pirbase", "gate": "stations/gate", "ring": "stations/ring", "asteroid": "stations/asteroid",
	"fragment": "stations/asteroid", "crate": "stations/crate", "canister": "stations/crate", "mine": "ships/missile",
	"hole": "stations/gate", "lazarus": "stations/lazarus"}

static func material(name: String) -> StandardMaterial3D:
	if mats.has(name):
		return mats[name]
	var m = StandardMaterial3D.new()
	var t: Texture2D = Art.tex(TEX.get(name, "ships/sparrow") + ".png")
	if t:
		m.albedo_texture = t
		m.uv1_triplanar = true
		var sc = 0.25
		if name in ["station", "outpost", "battleship", "pirbase", "gate", "ring"]: sc = 0.04
		if name in ["asteroid", "fragment"]: sc = 0.12
		if name == "mothership": sc = 0.03
		m.uv1_scale = Vector3(sc, sc, sc)
	m.metallic = 0.55 if not (name in ["asteroid", "fragment", "pirbase", "kharr", "mothership"]) else 0.05
	m.roughness = 0.45 if m.metallic > 0.1 else 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if t:
		m.emission_enabled = true
		m.emission_texture = t
		m.emission = Color(1, 1, 1)
		m.emission_energy_multiplier = 0.12 if not (name in ["kharr", "mothership"]) else 0.2
		m.rim_enabled = true
		m.rim = 0.35
		m.rim_tint = 0.6
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mats[name] = m
	return m

static func mesh(name: String) -> ArrayMesh:
	if meshes.has(name):
		return meshes[name]
	var md: Dictionary = Data.models.get(name, Data.models["hauler" if name == "lazarus" else "sparrow"])
	var pts: Array = md["pts"]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre = Vector3.ZERO
	for p in pts: centre += _v(p)
	centre /= max(1, pts.size())
	for face in md["faces"]:
		var vs: Array = []
		for i in face: vs.append(_v(pts[int(i)]))
		if vs.size() < 3: continue
		var n = (vs[1] - vs[0]).cross(vs[2] - vs[0]).normalized()
		var fc = Vector3.ZERO
		for v in vs: fc += v
		fc /= vs.size()
		if n.dot(fc - centre) < 0: n = -n
		for k in range(1, vs.size() - 1):
			var a: Vector3 = vs[0]; var b: Vector3 = vs[k]; var c: Vector3 = vs[k + 1]
			# Godot: clockwise front faces seen from outside
			if (b - a).cross(c - a).dot(n) > 0:
				var t = b; b = c; c = t
			for v in [a, b, c]:
				st.set_normal(n)
				st.set_uv(Vector2(v.x, v.y) * 0.01)
				st.add_vertex(v)
	var m = st.commit()
	meshes[name] = m
	return m

static func _v(p) -> Vector3:
	return Vector3(float(p[0]), float(p[1]), -float(p[2]))

## a node with the model, sized for the game; nose looks down -Z
static func make(name: String, tint := Color.WHITE) -> Node3D:
	var root = Node3D.new()
	var sc: float = Data.MODEL_SCALE.get(name, 0.05)
	var ext = Art.ext_dir.path_join("models").path_join(name + ".glb")
	if FileAccess.file_exists(ext):
		var doc = GLTFDocument.new()
		var state = GLTFState.new()
		if doc.append_from_file(ext, state) == OK:
			var scene = doc.generate_scene(state)
			if scene:
				root.add_child(scene)
				var r: float = Data.models.get(name, {"radius": 50})["radius"] * sc
				var aabb = _aabb(scene)
				var big = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
				if big > 0.001:
					scene.scale = Vector3.ONE * (r * 2.0 / big)
				return root
	if name in ["gate", "ring"]:
		return _make_ring(name)
	if name == "station":
		return _make_station()
	if name == "mothership":
		return _make_mothership()
	if name == "sparrow" and Art.tex("ships/cobra_top.jpg") != null:
		return _make_cobra(Data.models.get(name, {"radius": 67})["radius"] * sc)
	var mi = MeshInstance3D.new()
	mi.mesh = mesh(name)
	var mat = material(name)
	if tint != Color.WHITE:
		mat = mat.duplicate()
		mat.albedo_color = tint
	mi.material_override = mat
	mi.scale = Vector3.ONE * sc
	root.add_child(mi)
	# decal lines (windows, vents, the docking slot) as thin glowing strips
	var md: Dictionary = Data.models.get(name, {})
	if md.has("decals") and md["decals"].size() > 0:
		var im = ImmediateMesh.new()
		im.surface_begin(Mesh.PRIMITIVE_LINES)
		for e in md["decals"]:
			im.surface_add_vertex(_v(md["pts"][int(e[0])]) * 1.003)
			im.surface_add_vertex(_v(md["pts"][int(e[1])]) * 1.003)
		im.surface_end()
		var dl = MeshInstance3D.new()
		dl.mesh = im
		var lm = StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = Color(0.5, 0.9, 1.0) if name != "station" else Color(1.0, 0.85, 0.4)
		lm.emission_enabled = true
		lm.emission = lm.albedo_color
		lm.emission_energy_multiplier = 3.0
		dl.material_override = lm
		dl.scale = Vector3.ONE * sc
		root.add_child(dl)
	return root

static func _aabb(n: Node) -> AABB:
	var box = AABB()
	var first = true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		var b = mi.get_aabb()
		if first: box = b; first = false
		else: box = box.merge(b)
	return box

static func radius(name: String) -> float:
	if name == "station": return 54.0
	if name == "gate": return 84.0
	if name == "ring": return 28.0
	if name == "mothership": return 85.0
	return float(Data.models.get(name, {"radius": 50})["radius"]) * float(Data.MODEL_SCALE.get(name, 0.05))

static func ring_mesh(ro: float, ri: float, depth: float, seg := 8, ph := PI / 8) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h = depth * 0.5
	for i in seg:
		var a0 = ph + i * TAU / seg
		var a1 = ph + (i + 1) * TAU / seg
		var d0 = Vector3(cos(a0), sin(a0), 0); var d1 = Vector3(cos(a1), sin(a1), 0)
		var nm = ((d0 + d1) * 0.5).normalized()
		_quad(st, d0 * ro + Vector3(0, 0, -h), d1 * ro + Vector3(0, 0, -h), d1 * ro + Vector3(0, 0, h), d0 * ro + Vector3(0, 0, h), nm)
		_quad(st, d0 * ri + Vector3(0, 0, h), d1 * ri + Vector3(0, 0, h), d1 * ri + Vector3(0, 0, -h), d0 * ri + Vector3(0, 0, -h), -nm)
		_quad(st, d0 * ri + Vector3(0, 0, -h), d1 * ri + Vector3(0, 0, -h), d1 * ro + Vector3(0, 0, -h), d0 * ro + Vector3(0, 0, -h), Vector3(0, 0, -1))
		_quad(st, d0 * ro + Vector3(0, 0, h), d1 * ro + Vector3(0, 0, h), d1 * ri + Vector3(0, 0, h), d0 * ri + Vector3(0, 0, h), Vector3(0, 0, 1))
	return st.commit()

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.add_vertex(v)

static func _part(root: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	root.add_child(mi)
	return mi

static func _glow_mat(col: Color, e := 3.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = e
	return m

static func _make_ring(name: String) -> Node3D:
	var root = Node3D.new()
	var gate = name == "gate"
	var ro = 76.0 if gate else 27.0
	var ri = 54.0 if gate else 19.0
	var dp = 14.0 if gate else 6.0
	var mat = material(name)
	_part(root, ring_mesh(ro, ri, dp), mat)
	var lights = _glow_mat(Color(0.3, 0.8, 1.0) if gate else Color(1.0, 0.75, 0.25), 4.0)
	_part(root, ring_mesh(ri + 1.0, ri, dp * 1.15, 16, 0.0), lights)
	if gate:
		var bm = BoxMesh.new(); bm.size = Vector3(10, 34, 26)
		for k in 4:
			var a = k * TAU / 4 + PI / 4
			_part(root, bm, mat, Vector3(cos(a), sin(a), 0) * (ro + 8), Vector3(0, 0, a))
	else:
		var bm2 = BoxMesh.new(); bm2.size = Vector3(4, 4, 9)
		for k in 4:
			var a2 = k * TAU / 4
			_part(root, bm2, lights, Vector3(cos(a2), sin(a2), 0) * (ro + 1.5))
	return root

static func _make_station() -> Node3D:
	## a Freelancer style station: hub, habitat ring, spokes, docking bay
	## (the slot looks down -Z), solar panels
	var root = Node3D.new()
	var mat = material("station")
	var hub = CylinderMesh.new(); hub.top_radius = 15; hub.bottom_radius = 15; hub.height = 74; hub.radial_segments = 24
	_part(root, hub, mat, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	var cap = CylinderMesh.new(); cap.top_radius = 20; cap.bottom_radius = 24; cap.height = 12; cap.radial_segments = 24
	_part(root, cap, mat, Vector3(0, 0, 30), Vector3(PI / 2, 0, 0))
	var tor = TorusMesh.new(); tor.inner_radius = 44; tor.outer_radius = 54; tor.rings = 48; tor.ring_segments = 16
	_part(root, tor, mat, Vector3(0, 0, 6), Vector3(PI / 2, 0, 0))
	var win = TorusMesh.new(); win.inner_radius = 53.6; win.outer_radius = 54.4; win.rings = 64; win.ring_segments = 4
	_part(root, win, _glow_mat(Color(1.0, 0.85, 0.55), 2.0), Vector3(0, 0, 6), Vector3(PI / 2, 0, 0))
	var sp = BoxMesh.new(); sp.size = Vector3(5, 32, 5)
	for k in 4:
		var a = k * TAU / 4
		_part(root, sp, mat, Vector3(cos(a), sin(a), 0) * 30 + Vector3(0, 0, 6), Vector3(0, 0, a - PI / 2))
	var bay = BoxMesh.new(); bay.size = Vector3(30, 18, 16)
	_part(root, bay, mat, Vector3(0, 0, -38))
	var slot = BoxMesh.new(); slot.size = Vector3(16, 7, 1)
	_part(root, slot, _glow_mat(Color(1.0, 0.7, 0.3), 2.5), Vector3(0, 0, -46.2))
	var inner = BoxMesh.new(); inner.size = Vector3(14, 5.6, 0.6)
	_part(root, inner, _glow_mat(Color(0.02, 0.02, 0.05), 0.0), Vector3(0, 0, -46.8))
	var edge = BoxMesh.new(); edge.size = Vector3(1.2, 1.2, 1.2)
	for x in [-9, 9]:
		for y in [-4.5, 4.5]:
			_part(root, edge, _glow_mat(Color(0.3, 1.0, 0.4), 5.0), Vector3(x, y, -46.6))
	var pan = BoxMesh.new(); pan.size = Vector3(70, 0.8, 22)
	var pm = StandardMaterial3D.new()
	pm.albedo_color = Color(0.12, 0.18, 0.4); pm.metallic = 0.8; pm.roughness = 0.25
	for sx in [-1, 1]:
		_part(root, pan, pm, Vector3(sx * 70, 0, 34))
	var mast = CylinderMesh.new(); mast.top_radius = 1; mast.bottom_radius = 1; mast.height = 50
	_part(root, mast, mat, Vector3(0, 0, 60), Vector3(PI / 2, 0, 0))
	var bl = SphereMesh.new(); bl.radius = 1.6; bl.height = 3.2
	_part(root, bl, _glow_mat(Color(1, 0.2, 0.2), 6.0), Vector3(0, 0, 86))
	return root

# ------------------------------------------------------------------ Gateway Station (Sol): "Trident Hub"
## Built in the shape of Mark's picture art/stations/sol_station_views.png
## (top, bottom, rear / left, front, right views) and painted with it: every
## surface takes its colour from the view that looks at it.
const TRIDENT_S := 0.35          # picture pixels -> game units

static var _trident_mat: ShaderMaterial

static func trident_material() -> ShaderMaterial:
	if _trident_mat: return _trident_mat
	var sh = Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D views : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 sheet = vec2(1536.0, 1024.0);
uniform float glow = 2.5;
varying vec3 lp;
varying vec3 ln;
vec3 look(vec2 px) {
	return texture(views, px / sheet).rgb;
}
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	vec3 n = normalize(ln);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	// the six views: centre of the rings in the picture, pixels per unit
	vec3 top = look(vec2(340.0 + lp.z * 1.0, 210.0 + lp.x * 1.0));
	vec3 bot = look(vec2(843.0 + lp.z * 1.02, 208.0 - lp.x * 1.02));
	vec3 lft = look(vec2(274.0 + lp.z * 0.96, 724.0 - lp.y * 0.96));
	vec3 rgt = look(vec2(1259.0 - lp.z * 0.96, 724.0 - lp.y * 0.96));
	vec3 frn = look(vec2(766.0 + lp.x * 1.12, 732.0 - lp.y * 1.12));
	vec3 rea = look(vec2(1275.0 - lp.x * 0.9, 255.0 - lp.y * 0.9));
	vec3 cy = n.y > 0.0 ? top : bot;
	vec3 cx = n.x < 0.0 ? lft : rgt;
	vec3 cz = n.z < 0.0 ? frn : rea;
	vec3 c = cx * w.x + cy * w.y + cz * w.z;
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(0.16, 0.17, 0.19), c, smoothstep(0.02, 0.09, lum));
	ALBEDO = c * 1.25;
	METALLIC = 0.15;
	ROUGHNESS = 0.7;
	SPECULAR = 0.25;
	vec3 hot = max(c - vec3(0.42, 0.36, 0.25), vec3(0.0));
	EMISSION = hot * vec3(1.6, 1.25, 0.8) * glow;
}"""
	var m = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("views", Art.tex("stations/sol_station_views.png"))
	_trident_mat = m
	return m

static func _tbox(root: Node3D, size: Vector3, centre: Vector3, mat: Material) -> void:
	var b = BoxMesh.new(); b.size = size
	_part(root, b, mat, centre)

static func _tcyl(root: Node3D, r0: float, r1: float, y0: float, y1: float, mat: Material, seg := 32, x := 0.0, z := 0.0) -> void:
	var c = CylinderMesh.new(); c.top_radius = r1; c.bottom_radius = r0; c.height = absf(y1 - y0); c.radial_segments = seg
	_part(root, c, mat, Vector3(x, (y0 + y1) * 0.5, z))

static func _tring(root: Node3D, ri: float, ro: float, h: float, y: float, mat: Material) -> Node3D:
	## a hab ring with a square section, made from 48 blocks so it shows segments
	var ring = Node3D.new()
	ring.position = Vector3(0, y, 0)
	root.add_child(ring)
	var mi = MeshInstance3D.new()
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg = 64
	for i in seg:
		var a0 = i * TAU / seg; var a1 = (i + 1) * TAU / seg
		var d0 = Vector3(cos(a0), 0, sin(a0)); var d1 = Vector3(cos(a1), 0, sin(a1))
		var hh = h * 0.5
		var top = Vector3(0, hh, 0); var bot = Vector3(0, -hh, 0)
		_quad(st, d0 * ro + bot, d1 * ro + bot, d1 * ro + top, d0 * ro + top, ((d0 + d1) * 0.5).normalized())
		_quad(st, d0 * ri + top, d1 * ri + top, d1 * ri + bot, d0 * ri + bot, -((d0 + d1) * 0.5).normalized())
		_quad(st, d0 * ri + top, d0 * ro + top, d1 * ro + top, d1 * ri + top, Vector3.UP)
		_quad(st, d0 * ro + bot, d0 * ri + bot, d1 * ri + bot, d1 * ro + bot, Vector3.DOWN)
	mi.mesh = st.commit()
	mi.material_override = mat
	ring.add_child(mi)
	# the spokes to the core
	for k in 4:
		var a = PI / 4 + k * PI / 2
		var b = BoxMesh.new(); b.size = Vector3(ri - 36, 8, 8)
		var sp = MeshInstance3D.new(); sp.mesh = b; sp.material_override = mat
		sp.position = Vector3(cos(a), 0, sin(a)) * (36 + (ri - 36) * 0.5)
		sp.rotation = Vector3(0, -a, 0)
		ring.add_child(sp)
	return ring

static func make_trident() -> Node3D:
	var root = Node3D.new()
	var body = Node3D.new()
	body.scale = Vector3.ONE * TRIDENT_S
	root.add_child(body)
	var m = trident_material()
	# the core and its towers with spires
	_tcyl(body, 40, 40, -60, 60, m)
	_tcyl(body, 46, 38, 60, 95, m); _tcyl(body, 30, 26, 95, 130, m); _tcyl(body, 20, 16, 130, 160, m); _tcyl(body, 9, 0.5, 160, 240, m, 12)
	for k in 4:
		var a = k * PI / 2 + PI / 4
		_tcyl(body, 3, 0.3, 120, 200, m, 6, cos(a) * 22, sin(a) * 22)
	_tcyl(body, 38, 30, -100, -60, m); _tcyl(body, 26, 20, -140, -100, m); _tcyl(body, 14, 10, -170, -140, m); _tcyl(body, 8, 0.5, -255, -170, m, 12)
	for k in 3:
		var a2 = k * TAU / 3
		_tcyl(body, 0.3, 2.5, -215, -140, m, 6, cos(a2) * 14, sin(a2) * 14)
	# two hab rings (they turn slowly)
	var r1 = _tring(body, 118, 150, 34, 63, m)
	var r2 = _tring(body, 118, 150, 34, -60, m)
	r1.name = "ring_up"; r2.name = "ring_down"
	# the main beam (the long axis, the bay at -Z) and the cross arm
	_tbox(body, Vector3(40, 60, 335), Vector3(0, 0, 17.5), m)
	_tbox(body, Vector3(430, 40, 36), Vector3(0, 0, 0), m)
	# towers with spires at the arm ends and at the back
	for tp in [Vector3(-200, 0, 0), Vector3(200, 0, 0), Vector3(0, 0, 178)]:
		_tbox(body, Vector3(26, 140, 26), tp + Vector3(0, 5, 0), m)
		_tcyl(body, 4, 0.3, 75, 170, m, 6, tp.x, tp.z)
		_tcyl(body, 3, 0.3, 75, 140, m, 6, tp.x + 8, tp.z - 6)
		_tcyl(body, 0.3, 3, -150, -65, m, 6, tp.x, tp.z)
	# the landing bay: the docking entrance faces -Z
	_tbox(body, Vector3(140, 22, 150), Vector3(0, 29, -225), m)       # deck roof
	_tbox(body, Vector3(140, 22, 150), Vector3(0, -29, -225), m)      # floor
	_tbox(body, Vector3(40, 80, 150), Vector3(-50, 0, -225), m)       # side walls
	_tbox(body, Vector3(40, 80, 150), Vector3(50, 0, -225), m)
	_tbox(body, Vector3(60, 36, 10), Vector3(0, 0, -155), m)          # back wall of the bay
	# the lit entrance and the bay inside
	var inner = StandardMaterial3D.new()
	inner.albedo_color = Color(0.2, 0.21, 0.24); inner.metallic = 0.5; inner.roughness = 0.4
	_tbox(body, Vector3(58, 2, 150), Vector3(0, -17.5, -225), inner)
	var stripe = _glow_mat(Color(1.0, 0.6, 0.15), 2.0)
	for k in 8:
		var sb = BoxMesh.new(); sb.size = Vector3(4, 0.6, 10)
		_part(body, sb, stripe, Vector3(-20, -16.3, -170 - k * 18))
		_part(body, sb, stripe, Vector3(20, -16.3, -170 - k * 18))
	var edge = _glow_mat(Color(0.3, 1.0, 0.45), 5.0)
	var red = _glow_mat(Color(1.0, 0.25, 0.2), 5.0)
	for x in [-31, 31]:
		for y in [-18, 18]:
			var bl = SphereMesh.new(); bl.radius = 2.2; bl.height = 4.4
			_part(body, bl, edge if x < 0 else red, Vector3(x, y, -301))
	for k in 6:
		var lt = BoxMesh.new(); lt.size = Vector3(50, 1.2, 2)
		_part(body, lt, _glow_mat(Color(1.0, 0.85, 0.5), 3.0), Vector3(0, 17, -165 - k * 24))
	var beacon = _glow_mat(Color(1, 0.2, 0.15), 8.0)
	for tip in [Vector3(0, 240, 0), Vector3(0, -255, 0), Vector3(-200, 170, 0), Vector3(200, 170, 0), Vector3(0, 170, 178)]:
		var bs = SphereMesh.new(); bs.radius = 3; bs.height = 6
		var bmi = _part(body, bs, beacon, tip)
		bmi.name = "beacon"
	return root

static func _make_mothership() -> Node3D:
	## the Kharr mothership: an alien hive with spines and a green heart
	var root = Node3D.new()
	var m = material("mothership")
	var body = SphereMesh.new(); body.radius = 45; body.height = 90; body.radial_segments = 32; body.rings = 16
	var b = _part(root, body, m)
	b.scale = Vector3(1.0, 0.45, 1.7)
	var head = SphereMesh.new(); head.radius = 22; head.height = 44
	_part(root, head, m, Vector3(0, 6, -70)).scale = Vector3(1, 0.6, 1.3)
	var spine = CylinderMesh.new(); spine.top_radius = 0.5; spine.bottom_radius = 6; spine.height = 70; spine.radial_segments = 8
	for k in 10:
		var a = k * TAU / 10
		var sp = _part(root, spine, m, Vector3(cos(a) * 40, sin(a) * 16, sin(k * 1.7) * 30))
		sp.rotation = Vector3(0, 0, a - PI / 2)
		sp.position += Vector3(cos(a), sin(a) * 0.4, 0) * 30
	for k in 6:
		var tl = _part(root, spine, m, Vector3((k - 2.5) * 12, 0, 80))
		tl.rotation = Vector3(-PI / 2 - 0.2, 0, (k - 2.5) * 0.15)
	var core = SphereMesh.new(); core.radius = 14; core.height = 28
	_part(root, core, _glow_mat(Color(0.4, 1.0, 0.3), 5.0), Vector3(0, -16, 0))
	var eye = SphereMesh.new(); eye.radius = 5; eye.height = 10
	for sx in [-1, 1]:
		_part(root, eye, _glow_mat(Color(0.6, 1.0, 0.2), 6.0), Vector3(sx * 10, 10, -92))
	var lt = SphereMesh.new(); lt.radius = 1.8; lt.height = 3.6
	for k in 16:
		var a2 = k * TAU / 16
		_part(root, lt, _glow_mat(Color(0.3, 1.0, 0.4), 4.0), Vector3(cos(a2) * 44, -6, sin(a2) * 74))
	var light = OmniLight3D.new(); light.light_color = Color(0.4, 1.0, 0.3); light.light_energy = 4; light.omni_range = 160; light.position = Vector3(0, -30, 0)
	root.add_child(light)
	return root


# ------------------------------------------------------------------ the player's ship from Mark's photos
## A Cobra Mk III shaped hull built from the top view photo (outline 100 px = 1 unit,
## nose at the top of the picture), painted with the top view, the rear view on the
## back and the engines.  Nose toward -Z like every ship.
const COBRA_LEN = 9.4
static func _cobra_hw(z: float) -> float:
	return 2.2 + 7.0 * clampf(z / 7.17, 0.0, 1.0)

static func _cobra_ht(z: float) -> float:
	return lerpf(0.35, 1.15, smoothstep(0.0, 3.2, z))

static func _cobra_hb(z: float) -> float:
	return lerpf(0.4, 1.35, smoothstep(0.0, 4.0, z))

static func _cobra_mat(path: String, dark := 1.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_texture = Art.tex(path)
	m.albedo_color = Color(dark, dark, dark)
	m.metallic = 0.3; m.roughness = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func _top_uv(x: float, z: float) -> Vector2:
	return Vector2((960.0 + x * 100.0) / 1920.0, (83.0 + z * 100.0) / 1280.0)

static func _rear_uv(x: float, y: float) -> Vector2:
	return Vector2((960.0 + x * 100.0) / 1920.0, (520.0 - y * 280.0) / 1280.0)

static func _make_cobra(radius: float) -> Node3D:
	var root = Node3D.new()
	var body = Node3D.new()
	root.add_child(body)
	var oz = COBRA_LEN * 0.5
	var NU = 24; var NV = 18; var ZT = 7.37
	var top = SurfaceTool.new(); top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bot = SurfaceTool.new(); bot.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid_t = []; var grid_b = []
	for j in NV + 1:
		var z = ZT * j / float(NV)
		var rt = []; var rb = []
		for i in NU + 1:
			var u = -1.0 + 2.0 * i / float(NU)
			var x = u * _cobra_hw(z)
			var f = 1.0 - pow(absf(u), 1.25)
			rt.append(Vector3(x, _cobra_ht(z) * f, z - oz))
			rb.append(Vector3(x, -_cobra_hb(z) * pow(maxf(0.0, 1.0 - absf(u)), 0.9), z - oz))
		grid_t.append(rt); grid_b.append(rb)
	for j in NV:
		for i in NU:
			for g in [[grid_t, top, false], [grid_b, bot, true]]:
				var G: Array = g[0]; var st: SurfaceTool = g[1]
				var a: Vector3 = G[j][i]; var b: Vector3 = G[j][i + 1]; var c: Vector3 = G[j + 1][i + 1]; var d: Vector3 = G[j + 1][i]
				var tris = [[a, b, c], [a, c, d]] if not g[2] else [[a, c, b], [a, d, c]]
				for tr in tris:
					for v in tr:
						st.set_uv(_top_uv(v.x, v.z + oz) if not g[2] else _top_uv(-v.x, v.z + oz))
						st.add_vertex(v)
	# the back and the nose: close the gap between top and bottom
	var rear = SurfaceTool.new(); rear.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nose = SurfaceTool.new(); nose.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in NU:
		for e in [[NV, rear, true], [0, nose, false]]:
			var j: int = e[0]; var st: SurfaceTool = e[1]
			var a: Vector3 = grid_t[j][i]; var b: Vector3 = grid_t[j][i + 1]; var c: Vector3 = grid_b[j][i + 1]; var d: Vector3 = grid_b[j][i]
			var tris = [[a, c, b], [a, d, c]] if e[2] else [[a, b, c], [a, c, d]]
			for tr in tris:
				for v in tr:
					if e[2]: st.set_uv(_rear_uv(v.x, v.y))
					else: st.set_uv(_top_uv(v.x * 0.9, 0.15 - v.y * 0.1))
					st.add_vertex(v)
	for pr in [[top, "ships/cobra_top.jpg", 1.0], [bot, "ships/cobra_top.jpg", 0.45], [rear, "ships/cobra_rear.jpg", 1.0], [nose, "ships/cobra_top.jpg", 0.8]]:
		var st: SurfaceTool = pr[0]
		st.generate_normals()
		var mi = MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _cobra_mat(pr[1], pr[2])
		body.add_child(mi)
	# the canopy
	var can = MeshInstance3D.new()
	var sp = SphereMesh.new(); sp.radius = 1.0; sp.height = 2.0; sp.is_hemisphere = true
	can.mesh = sp
	var cm = StandardMaterial3D.new()
	cm.albedo_color = Color(0.55, 0.7, 0.85, 0.75); cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.metallic = 0.9; cm.roughness = 0.08
	can.material_override = cm
	can.scale = Vector3(0.95, 0.55, 1.25)
	can.position = Vector3(0, _cobra_ht(2.2) - 0.08, 2.2 - oz)
	body.add_child(can)
	# the two engines
	var em = _cobra_mat("ships/cobra_top.jpg", 0.75)
	for sx in [-1, 1]:
		var cyl = MeshInstance3D.new()
		var cy = CylinderMesh.new(); cy.top_radius = 0.85; cy.bottom_radius = 0.95; cy.height = 2.1; cy.radial_segments = 20
		cyl.mesh = cy
		var m2 = StandardMaterial3D.new(); m2.albedo_color = Color(0.35, 0.37, 0.4); m2.metallic = 0.8; m2.roughness = 0.35
		cyl.material_override = m2
		cyl.rotation.x = PI * 0.5
		cyl.position = Vector3(sx * 1.8, -0.15, ZT + 0.9 - oz)
		body.add_child(cyl)
		var noz = MeshInstance3D.new()
		var nz = CylinderMesh.new(); nz.top_radius = 0.7; nz.bottom_radius = 0.7; nz.height = 0.05; nz.radial_segments = 20
		noz.mesh = nz
		var dm = StandardMaterial3D.new()
		dm.albedo_color = Color(0.05, 0.06, 0.08)
		dm.emission_enabled = true; dm.emission = Color(0.15, 0.35, 0.9); dm.emission_energy_multiplier = 0.8
		noz.material_override = dm
		noz.rotation.x = PI * 0.5
		noz.position = Vector3(sx * 1.8, -0.15, ZT + 1.96 - oz)
		body.add_child(noz)
	body.scale = Vector3.ONE * (radius / 10.3)
	return root
