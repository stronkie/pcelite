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
		m.emission_energy_multiplier = 0.12 if not (name in ["kharr", "mothership"]) else 0.5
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
