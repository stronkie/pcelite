extends Node3D
## Inside a station, base or planet port: live 3D rooms joined by a corridor.
## Every menu option walks you to its room: the hangar with your ship on the
## pad, the market, the equipment shop, the shipyard turntable, the bar, the
## bulletin board, your quarters and the observation deck.  Each kind of port
## has its own look: station, outpost, Navy battleship, Black Nova rock,
## planet spaceport.  Made in code: HD pictures can be added later.

const ROOMS = ["hangar", "market", "equipment", "shipyard", "bar", "bulletin", "commander", "sysdata"]
const SIGNS = {"hangar": "HANGAR", "market": "MARKET", "equipment": "EQUIPMENT", "shipyard": "SHIPYARD", "bar": "THE BAR",
	"bulletin": "BULLETIN BOARD", "commander": "QUARTERS", "sysdata": "OBSERVATION DECK"}

var kind = "station"
var cam: Camera3D
var room = ""
var room_x = {}
var views = {}
var moving: Tween
var t = 0.0
var anims: Array = []        # [node, kind, data]
var walkers: Array = []
var ship_node: Node3D
var pad_pos = Vector3.ZERO
var exit_pos = Vector3.ZERO
var yard_node: Node3D
var yard_label: Label3D
var market_board: Label3D
var bulletin_board: Label3D
var neon: Label3D
var mat_wall: StandardMaterial3D
var mat_floor: StandardMaterial3D
var mat_trim: StandardMaterial3D
var light_col = Color(0.85, 0.9, 1.0)
var accent = Color(0.3, 0.8, 1.0)
var outdoor = false
var sway = Vector3.ZERO
var arriving = false

func setup(k: String) -> void:
	kind = k
	outdoor = k == "port"
	_style()
	_env()
	var x = 0.0
	for r in ROOMS:
		room_x[r] = x
		x += 60.0
	_corridor(x)
	for r in ROOMS:
		call("_room_" + r, room_x[r])
	cam = Camera3D.new()
	cam.fov = 62
	cam.near = 0.05
	cam.far = 6000
	add_child(cam)
	cam.current = true
	room = "hangar"
	_place_cam(views["hangar"])

# ------------------------------------------------------------------ looks
func _style() -> void:
	var tex = {"station": "stations/station", "outpost": "stations/outpost", "battleship": "stations/battleship", "pirbase": "stations/pirbase", "port": "stations/outpost"}.get(kind, "stations/station")
	var tint = {"station": Color(0.75, 0.8, 0.88), "outpost": Color(0.8, 0.7, 0.55), "battleship": Color(0.55, 0.6, 0.68), "pirbase": Color(0.55, 0.45, 0.4), "port": Color(0.9, 0.85, 0.78)}.get(kind, Color.WHITE)
	light_col = {"station": Color(0.85, 0.92, 1.0), "outpost": Color(1.0, 0.85, 0.6), "battleship": Color(0.75, 0.85, 1.0), "pirbase": Color(1.0, 0.45, 0.3), "port": Color(1.0, 0.95, 0.85)}.get(kind, Color.WHITE)
	accent = {"station": Color(0.3, 0.8, 1.0), "outpost": Color(1.0, 0.65, 0.2), "battleship": Color(0.4, 0.6, 1.0), "pirbase": Color(1.0, 0.25, 0.15), "port": Color(1.0, 0.75, 0.3)}.get(kind, accent)
	mat_wall = StandardMaterial3D.new()
	mat_wall.albedo_texture = Art.tex(tex + ".png")
	mat_wall.albedo_color = tint
	mat_wall.uv1_triplanar = true
	mat_wall.uv1_scale = Vector3(0.12, 0.12, 0.12)
	mat_wall.metallic = 0.35; mat_wall.roughness = 0.6
	mat_floor = StandardMaterial3D.new()
	mat_floor.albedo_texture = _floor_tex()
	mat_floor.uv1_triplanar = true
	mat_floor.uv1_scale = Vector3(0.25, 0.25, 0.25)
	mat_floor.albedo_color = tint.darkened(0.25)
	mat_floor.metallic = 0.6; mat_floor.roughness = 0.35
	mat_trim = StandardMaterial3D.new()
	mat_trim.albedo_color = Color(0.12, 0.13, 0.15); mat_trim.metallic = 0.7; mat_trim.roughness = 0.3

func _floor_tex() -> Texture2D:
	var img = Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var v = 0.32 + 0.04 * sin(x * 0.7) * sin(y * 0.9)
			if x % 64 < 2 or y % 64 < 2: v = 0.16
			if (x + 8) % 64 < 3 and (y + 8) % 64 < 3: v = 0.55
			img.set_pixel(x, y, Color(v, v, v * 1.05))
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
		var pm = PanoramaSkyMaterial.new()
		pm.panorama = Art.tex("space/sky_%d.jpg" % int(Game.cur_sys()["star"]))
		pm.energy_multiplier = 0.8
		sky.sky_material = pm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = light_col.darkened(0.5)
	e.ambient_light_energy = 0.95 if kind != "pirbase" else 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	e.glow_intensity = 0.8
	e.glow_hdr_threshold = 0.85
	e.ssao_enabled = true
	e.fog_enabled = kind == "pirbase" or kind == "outpost"
	e.fog_light_color = light_col.darkened(0.7)
	e.fog_density = 0.004
	we.environment = e
	add_child(we)
	var sun = DirectionalLight3D.new()
	var sc: Array = Game.cur_sys()["sun_colour"]
	sun.light_color = Color(sc[0], sc[1], sc[2]).lerp(Color.WHITE, 0.5)
	sun.light_energy = 1.2 if outdoor else 0.5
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
	(parent if parent else self).add_child(l)
	return l

func _text(s: String, pos: Vector3, size := 0.6, col := Color.WHITE, parent: Node3D = null) -> Label3D:
	var l = Label3D.new()
	l.text = s
	l.font = load("res://fonts/FiraSans-Bold.ttf")
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = col
	l.outline_size = 0
	l.shaded = false
	l.double_sided = true
	l.position = pos
	(parent if parent else self).add_child(l)
	return l

## a room: floor, walls, ceiling with light strips, a door to the corridor (z = 0 side)
func _shell(x: float, w: float, d: float, h: float, window := false, ceiling := true) -> Node3D:
	var r = Node3D.new()
	r.position = Vector3(x, 0, -d * 0.5 - 3.0)
	add_child(r)
	_box(Vector3(w, 0.3, d), Vector3(0, -0.15, 0), mat_floor, r)
	if ceiling:
		_box(Vector3(w, 0.3, d), Vector3(0, h, 0), mat_wall, r)
		for k in 3:
			_box(Vector3(w * 0.8, 0.08, 0.5), Vector3(0, h - 0.2, -d * 0.3 + k * d * 0.3), _glow(light_col, 2.0), r)
	_box(Vector3(0.4, h, d), Vector3(-w * 0.5, h * 0.5, 0), mat_wall, r)
	_box(Vector3(0.4, h, d), Vector3(w * 0.5, h * 0.5, 0), mat_wall, r)
	# back wall (maybe a window to space)
	if window:
		_box(Vector3(w, h * 0.3, 0.4), Vector3(0, h * 0.15, -d * 0.5), mat_wall, r)
		_box(Vector3(w, h * 0.12, 0.4), Vector3(0, h * 0.94, -d * 0.5), mat_wall, r)
		for k in 5:
			_box(Vector3(0.3, h, 0.5), Vector3(-w * 0.5 + w * k / 4.0, h * 0.5, -d * 0.5), mat_trim, r)
		var glass = StandardMaterial3D.new()
		glass.albedo_color = Color(0.5, 0.7, 1.0, 0.08)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.metallic = 1.0; glass.roughness = 0.0
		_box(Vector3(w, h * 0.58, 0.05), Vector3(0, h * 0.59, -d * 0.5), glass, r)
	else:
		_box(Vector3(w, h, 0.4), Vector3(0, h * 0.5, -d * 0.5), mat_wall, r)
	# front wall with a door
	var dw = 4.0
	_box(Vector3((w - dw) * 0.5, h, 0.4), Vector3(-(w + dw) * 0.25, h * 0.5, d * 0.5), mat_wall, r)
	_box(Vector3((w - dw) * 0.5, h, 0.4), Vector3((w + dw) * 0.25, h * 0.5, d * 0.5), mat_wall, r)
	_box(Vector3(dw, h - 3.2, 0.4), Vector3(0, 3.2 + (h - 3.2) * 0.5, d * 0.5), mat_wall, r)
	_box(Vector3(dw + 0.4, 0.15, 0.6), Vector3(0, 3.2, d * 0.5), _glow(accent, 3.0), r)
	_light(Vector3(0, h * 0.8, 0), light_col, 2.2, maxf(w, d) * 1.2, r)
	return r

func _corridor(length: float) -> void:
	var c = Node3D.new()
	add_child(c)
	_box(Vector3(length + 20, 0.3, 6), Vector3(length * 0.5 - 30, -0.15, 0), mat_floor, c)
	_box(Vector3(length + 20, 0.3, 6), Vector3(length * 0.5 - 30, 4.5, 0), mat_wall, c)
	_box(Vector3(length + 20, 4.6, 0.4), Vector3(length * 0.5 - 30, 2.3, 3.0), mat_wall, c)
	for k in int(length / 8.0) + 3:
		var x = -30 + k * 8.0
		_box(Vector3(0.6, 0.06, 4.0), Vector3(x, 4.3, 0), _glow(light_col, 1.6), c)
		_box(Vector3(0.3, 4.6, 0.3), Vector3(x, 2.3, 2.8), mat_trim, c)
		_box(Vector3(1.6, 0.05, 0.1), Vector3(x, 0.02, 2.5), _glow(accent, 2.0), c)
		if k % 2 == 0: _light(Vector3(x, 3.8, 0), light_col, 0.9, 10, c)
	for r in ROOMS:
		_text(SIGNS[r], Vector3(room_x[r], 3.9, -2.75), 0.55, accent.lightened(0.3), c)

func _person(pos: Vector3, col: Color, sitting := false, parent: Node3D = null, face := 0.0) -> Node3D:
	var p = Node3D.new()
	p.position = pos
	p.rotation.y = face
	(parent if parent else self).add_child(p)
	var body = CapsuleMesh.new(); body.radius = 0.24; body.height = 1.0
	var b = MeshInstance3D.new(); b.mesh = body; b.material_override = _mat(col, 0.1, 0.8)
	b.position = Vector3(0, 1.05 if not sitting else 0.95, 0)
	p.add_child(b)
	var hd = SphereMesh.new(); hd.radius = 0.15; hd.height = 0.3
	var skins = [Color(0.95, 0.78, 0.65), Color(0.75, 0.55, 0.4), Color(0.5, 0.35, 0.25), Color(0.9, 0.7, 0.55)]
	var h = MeshInstance3D.new(); h.mesh = hd; h.material_override = _mat(skins[int(abs(col.r * 10)) % 4], 0.0, 0.7)
	h.position = Vector3(0, 1.72 if not sitting else 1.62, 0)
	p.add_child(h)
	if not sitting:
		for sx in [-0.11, 0.11]:
			_box(Vector3(0.14, 0.62, 0.16), Vector3(sx, 0.31, 0), _mat(col.darkened(0.5), 0.1, 0.8), p)
	anims.append([p, "idle", {"base": p.position, "ph": randf() * TAU}])
	return p

func _walker(a: Vector3, b: Vector3, col: Color) -> void:
	var p = _person(a, col)
	anims.pop_back()
	walkers.append({"n": p, "a": a, "b": b, "t": randf(), "speed": randf_range(0.06, 0.12)})

func _space_window(parent: Node3D, pos: Vector3, planet_r := 60.0, dist := 260.0) -> void:
	## a planet and the sun outside a window (the real planet of this system)
	var s = Game.cur_sys()
	var pl: Dictionary = s["planets"][0]
	var mi = MeshInstance3D.new()
	var sp = SphereMesh.new(); sp.radius = planet_r; sp.height = planet_r * 2; sp.radial_segments = 64; sp.rings = 32
	mi.mesh = sp
	var pm = StandardMaterial3D.new()
	pm.albedo_texture = Art.tex("planets/%s.jpg" % Data.slug(pl["name"]))
	pm.roughness = 1.0
	mi.material_override = pm
	mi.position = pos + Vector3(-dist * 0.3, -planet_r * 0.6, -dist)
	parent.add_child(mi)
	anims.append([mi, "spin", {"v": 0.02}])

# ------------------------------------------------------------------ the rooms
func _room_hangar(x: float) -> void:
	var w = 46.0; var d = 44.0; var h = 18.0
	var r: Node3D
	if outdoor:
		r = Node3D.new(); r.position = Vector3(x, 0, -d * 0.5 - 3.0); add_child(r)
		_box(Vector3(160, 0.3, 160), Vector3(0, -0.2, -40), mat_floor, r)
		var rng = RandomNumberGenerator.new(); rng.seed = int(Game.c["system"]) * 7 + 1
		for k in 26:
			var a = -PI * 0.9 + k * PI * 1.8 / 25.0
			var hh = rng.randf_range(14, 70)
			var bpos = Vector3(cos(a) * 120 * 0.6, hh * 0.5, -60 + sin(a) * 90 - 40)
			var tower = _box(Vector3(rng.randf_range(8, 18), hh, rng.randf_range(8, 18)), bpos, _mat(Color(0.25, 0.27, 0.32), 0.5, 0.4), r)
			for j in int(hh / 6):
				_box(Vector3(6, 0.4, 0.2), bpos + Vector3(0, -hh * 0.5 + 3 + j * 6, 5.2), _glow(Color(1.0, 0.85, 0.55), 2.0), r)
		_light(Vector3(0, 12, 0), light_col, 1.0, 50, r)
	else:
		r = _shell(x, w, d, h, false)
		# the big bay door to space, with a force field
		var bay = Node3D.new(); bay.position = Vector3(0, 0, -d * 0.5); r.add_child(bay)
		for c in r.get_children():
			if c is MeshInstance3D and absf(c.position.z + d * 0.5) < 0.5 and c.position.y > 0.5 and c.mesh is BoxMesh and c.mesh.size.x > w * 0.9:
				c.queue_free()
		_box(Vector3(w, h * 0.25, 0.4), Vector3(0, h * 0.875, -d * 0.5), mat_wall, r)
		_box(Vector3(w * 0.2, h, 0.4), Vector3(-w * 0.4, h * 0.5, -d * 0.5), mat_wall, r)
		_box(Vector3(w * 0.2, h, 0.4), Vector3(w * 0.4, h * 0.5, -d * 0.5), mat_wall, r)
		var ff = StandardMaterial3D.new()
		ff.albedo_color = Color(0.3, 0.6, 1.0, 0.07); ff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ff.emission_enabled = true; ff.emission = Color(0.2, 0.5, 1.0); ff.emission_energy_multiplier = 0.25
		ff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_box(Vector3(w * 0.6, h * 0.75, 0.05), Vector3(0, h * 0.375, -d * 0.5), ff, r)
		for k in 8:
			var lamp = _box(Vector3(0.6, 0.6, 0.6), Vector3(-w * 0.3 + (k % 2) * w * 0.6, 1.0 + (k / 2) * 3.5, -d * 0.5 + 0.5), _glow(Color(1, 0.6, 0.1), 4.0), r)
			anims.append([lamp, "blink", {"ph": k * 0.4}])
		_space_window(r, Vector3(0, 0, -d * 0.5), 90, 1400)
		# cranes
		for sx in [-1, 1]:
			_box(Vector3(1.2, h * 0.9, 1.2), Vector3(sx * w * 0.38, h * 0.45, 4), mat_trim, r)
			var arm = _box(Vector3(14, 1.0, 1.0), Vector3(sx * (w * 0.38 - 7), h * 0.85, 4), mat_trim, r)
			anims.append([arm, "sway", {"base": arm.position, "ph": sx * 1.0}])
	# the landing pad and your ship
	pad_pos = r.position + Vector3(0, 0.15, 2.0)
	exit_pos = r.position + Vector3(0, 6, -d * 0.5 - 45) if not outdoor else r.position + Vector3(0, 160, -60)
	_cyl(9.0, 0.3, Vector3(0, 0.15, 2.0), _mat(Color(0.2, 0.21, 0.24), 0.6, 0.4), r)
	var ring = TorusMesh.new(); ring.inner_radius = 8.2; ring.outer_radius = 8.6
	var rm = MeshInstance3D.new(); rm.mesh = ring; rm.material_override = _glow(Color(1.0, 0.8, 0.2), 3.0); rm.position = Vector3(0, 0.33, 2.0)
	r.add_child(rm)
	for k in 8:
		var a = k * TAU / 8
		var dl = _box(Vector3(0.4, 0.1, 1.2), Vector3(cos(a) * 7.0, 0.32, 2.0 + sin(a) * 7.0), _glow(accent, 3.0), r)
		dl.rotation.y = -a
		anims.append([dl, "chase", {"k": k}])
	ship_node = Models.make(Game.ship()["model"])
	ship_node.scale = Vector3.ONE * 3.2
	add_child(ship_node)
	ship_node.position = pad_pos + Vector3(0, 1.5, 0)
	ship_node.rotation.y = PI
	_light(pad_pos + Vector3(6, 7, 6), Color(1, 0.95, 0.85), 3.0, 22)
	_walker(pad_pos + Vector3(-12, 0, 8), pad_pos + Vector3(-4, 0, 12), Color(0.9, 0.55, 0.1))
	_walker(pad_pos + Vector3(10, 0, 10), pad_pos + Vector3(14, 0, -6), Color(0.85, 0.85, 0.9))
	var drone = _box(Vector3(1.2, 0.6, 1.6), pad_pos + Vector3(5, 0.4, 9), _mat(Color(0.9, 0.7, 0.1), 0.4, 0.5))
	walkers.append({"n": drone, "a": pad_pos + Vector3(14, 0.4, 9), "b": pad_pos + Vector3(-14, 0.4, 11), "t": 0.3, "speed": 0.05})
	views["hangar"] = [pad_pos + Vector3(14, 6, 20), pad_pos + Vector3(0, 2, 0)]

func _room_market(x: float) -> void:
	var w = 34.0; var d = 30.0; var h = 11.0
	var r = _shell(x, w, d, h)
	var crate = StandardMaterial3D.new()
	crate.albedo_texture = Art.tex("stations/crate.png"); crate.uv1_triplanar = true; crate.uv1_scale = Vector3(0.4, 0.4, 0.4)
	var rng = RandomNumberGenerator.new(); rng.seed = 5
	for k in 40:
		var cx = rng.randf_range(-w * 0.42, w * 0.42); var cz = rng.randf_range(-d * 0.42, -d * 0.05)
		var stack = rng.randi_range(1, 3)
		for j in stack:
			var cb = _box(Vector3(1.6, 1.6, 1.6), Vector3(cx, 0.8 + j * 1.6, cz), crate, r)
			cb.rotation.y = rng.randf() * 0.3
	var cols = [Color(0.7, 0.2, 0.15), Color(0.15, 0.4, 0.7), Color(0.2, 0.55, 0.3), Color(0.8, 0.6, 0.1)]
	for k in 4:
		_box(Vector3(6, 2.6, 2.6), Vector3(-w * 0.35 + k * 6.8, 1.3, d * 0.2), _mat(cols[k], 0.5, 0.5), r)
	# the crane above the goods
	var crane = Node3D.new(); crane.position = Vector3(0, h - 1.5, -d * 0.2); r.add_child(crane)
	_box(Vector3(1.0, 0.8, d * 0.7), Vector3.ZERO, mat_trim, crane)
	_box(Vector3(0.08, 4.0, 0.08), Vector3(0, -2.4, 0), mat_trim, crane)
	_box(Vector3(2.0, 1.2, 2.0), Vector3(0, -4.8, 0), crate, crane)
	anims.append([crane, "slide", {"base": crane.position, "amp": w * 0.35, "speed": 0.15}])
	_box(Vector3(w * 0.9, 0.5, 0.6), Vector3(0, h - 1.5, -d * 0.2 - d * 0.35), mat_trim, r)
	# the price board
	var board = _box(Vector3(12, 6, 0.3), Vector3(0, 6, -d * 0.5 + 0.5), _mat(Color(0.02, 0.03, 0.05), 0.2, 0.3), r)
	market_board = _text("", Vector3(0, 6, -d * 0.5 + 0.7), 0.32, Color(0.5, 1.0, 0.6), r)
	market_board.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	market_board.width = 1100
	update_market_board()
	for k in 3:
		_walker(r.position + Vector3(-12 + k * 6, 0, 4), r.position + Vector3(-10 + k * 7, 0, -8), cols[k].lightened(0.2))
	views["market"] = [r.position + Vector3(10, 5, 14), r.position + Vector3(-2, 3, -10)]

func update_market_board() -> void:
	if market_board == null or Game.market["price"].is_empty(): return
	var lines = ["   %s  MARKET" % Game.port_name(), ""]
	for i in Data.goods.size():
		lines.append("%-14s %9s   %2dT" % [Data.goods[i]["name"], Data.cr(int(Game.market["price"][i])), Game.market["qty"][i]])
	market_board.text = "\n".join(lines)

func _room_equipment(x: float) -> void:
	var w = 30.0; var d = 26.0; var h = 10.0
	var r = _shell(x, w, d, h)
	for k in 5:
		var rx = -w * 0.38 + k * w * 0.19
		_box(Vector3(3.2, 6, 1.0), Vector3(rx, 3, -d * 0.42), mat_trim, r)
		for j in 3:
			var it = j % 3
			var py = 1.4 + j * 1.9
			if it == 0:
				var m = _cyl(0.18, 2.2, Vector3(rx, py, -d * 0.4), _mat(Color(0.8, 0.8, 0.85), 0.7, 0.3), r)
				m.rotation.z = PI / 2
			elif it == 1:
				_cyl(0.12, 2.6, Vector3(rx, py, -d * 0.4), _mat(Color(0.3, 0.3, 0.35), 0.8, 0.3), r).rotation.z = PI / 2
				_box(Vector3(0.6, 0.6, 0.6), Vector3(rx + 1.2, py, -d * 0.4), _glow(Color(1, 0.3, 0.2), 2.0), r)
			else:
				var sp = SphereMesh.new(); sp.radius = 0.45; sp.height = 0.9
				var smi = MeshInstance3D.new(); smi.mesh = sp; smi.material_override = _glow(Color(0.3, 0.7, 1.0), 1.5)
				smi.position = Vector3(rx, py, -d * 0.4); r.add_child(smi)
				anims.append([smi, "pulse", {"ph": k}])
	# a robot arm
	var arm = Node3D.new(); arm.position = Vector3(w * 0.25, 0, -2); r.add_child(arm)
	_cyl(0.8, 1.0, Vector3(0, 0.5, 0), mat_trim, arm)
	var j1 = Node3D.new(); j1.position = Vector3(0, 1.0, 0); arm.add_child(j1)
	_box(Vector3(0.5, 3.0, 0.5), Vector3(0, 1.5, 0), _mat(Color(0.9, 0.55, 0.1), 0.5, 0.4), j1)
	var j2 = Node3D.new(); j2.position = Vector3(0, 3.0, 0); j1.add_child(j2)
	_box(Vector3(0.4, 0.4, 2.6), Vector3(0, 0, -1.3), _mat(Color(0.9, 0.55, 0.1), 0.5, 0.4), j2)
	var tip = _box(Vector3(0.3, 0.3, 0.3), Vector3(0, 0, -2.7), _glow(Color(0.6, 0.8, 1.0), 6.0), j2)
	anims.append([j1, "arm1", {}]); anims.append([j2, "arm2", {}])
	var sparks = CPUParticles3D.new()
	sparks.amount = 40; sparks.lifetime = 0.6; sparks.spread = 60; sparks.gravity = Vector3(0, -9, 0)
	sparks.initial_velocity_min = 2; sparks.initial_velocity_max = 5; sparks.direction = Vector3(0, 1, 0)
	var q = QuadMesh.new(); q.size = Vector2(0.05, 0.05); var sm = _glow(Color(1, 0.8, 0.4), 6.0); sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; q.material = sm
	sparks.mesh = q
	tip.add_child(sparks)
	# the holo display of a laser
	_cyl(1.4, 0.3, Vector3(-w * 0.2, 0.9, 2), _glow(accent, 1.5), r)
	var holo = _cyl(0.25, 2.8, Vector3(-w * 0.2, 2.6, 2), _glow(accent.lightened(0.3), 2.5), r)
	holo.rotation.z = PI / 2
	anims.append([holo, "spin", {"v": 1.0}])
	_person(r.position + Vector3(-w * 0.2 + 2.5, 0, 4), Color(0.2, 0.3, 0.6), false, null, -0.8)
	views["equipment"] = [r.position + Vector3(6, 4.5, 12), r.position + Vector3(-2, 2.5, -6)]

func _room_shipyard(x: float) -> void:
	var w = 46.0; var d = 40.0; var h = 16.0
	var r = _shell(x, w, d, h, true)
	_space_window(r, Vector3(0, 0, -d * 0.5), 80, 300)
	var tt = _cyl(10.0, 0.6, Vector3(0, 0.3, -4), _mat(Color(0.18, 0.19, 0.22), 0.7, 0.3), r)
	var ring = TorusMesh.new(); ring.inner_radius = 9.6; ring.outer_radius = 10.1
	var rm = MeshInstance3D.new(); rm.mesh = ring; rm.material_override = _glow(accent, 3.0); rm.position = Vector3(0, 0.62, -4); r.add_child(rm)
	yard_node = Node3D.new(); yard_node.position = r.position + Vector3(0, 3.0, -4); add_child(yard_node)
	anims.append([yard_node, "spin", {"v": 0.3}])
	yard_label = _text("", r.position + Vector3(0, 11, -4), 1.0, accent.lightened(0.3))
	for sx in [-1, 1]:
		var sl = SpotLight3D.new()
		sl.position = r.position + Vector3(sx * 12, h - 2, 6)
		sl.light_energy = 6; sl.spot_range = 40; sl.spot_angle = 30; sl.light_color = Color(1, 0.97, 0.9)
		add_child(sl)
		sl.look_at(yard_node.position, Vector3.UP)
	show_ship(int(Game.c["ship"]))
	views["shipyard"] = [r.position + Vector3(14, 8, 18), r.position + Vector3(0, 3, -4)]

func show_ship(i: int) -> void:
	if yard_node == null: return
	for c in yard_node.get_children(): c.queue_free()
	var s: Dictionary = Data.ships[i]
	var m = Models.make(s["model"])
	m.scale = Vector3.ONE * 3.5
	yard_node.add_child(m)
	if yard_label: yard_label.text = str(s["name"]).replace("  ", " - ")

func _room_bar(x: float) -> void:
	var w = 30.0; var d = 26.0; var h = 7.0
	var old_light = light_col
	light_col = Color(1.0, 0.6, 0.35)
	var r = _shell(x, w, d, h, true)
	light_col = old_light
	_space_window(r, Vector3(0, 0, -d * 0.5), 50, 240)
	for c in r.get_children():
		if c is OmniLight3D: c.light_energy = 0.8
	var wood = _mat(Color(0.32, 0.17, 0.08), 0.1, 0.5)
	# the counter, the shelf and the bottles
	_box(Vector3(14, 1.1, 1.4), Vector3(-4, 0.55, -6), wood, r)
	_box(Vector3(14.2, 0.1, 1.6), Vector3(-4, 1.12, -6), _mat(Color(0.1, 0.1, 0.1), 0.8, 0.15), r)
	_box(Vector3(14, 0.06, 0.06), Vector3(-4, 1.0, -5.28), _glow(Color(1, 0.3, 0.8), 3.0), r)
	_box(Vector3(14, 3.5, 0.5), Vector3(-4, 1.75, -9.5), wood, r)
	var bcols = [Color(0.2, 0.8, 0.3), Color(0.9, 0.5, 0.1), Color(0.6, 0.1, 0.1), Color(0.3, 0.5, 1.0), Color(0.9, 0.9, 0.5)]
	for k in 26:
		var b = _cyl(0.1, 0.45, Vector3(-10.5 + k * 0.5, 2.0 + (k % 2) * 0.9, -9.15), _glow(bcols[k % 5], 1.4), r, 0.06)
	for k in 6:
		_cyl(0.28, 0.8, Vector3(-9 + k * 2, 0.4, -4.4), _mat(Color(0.15, 0.15, 0.17), 0.8, 0.3), r)
		_cyl(0.4, 0.1, Vector3(-9 + k * 2, 0.82, -4.4), _mat(Color(0.6, 0.15, 0.15), 0.1, 0.6), r)
	# tables
	for k in 4:
		var tp = Vector3(6 + (k % 2) * 5, 0, -6 + (k / 2) * 6)
		_cyl(0.12, 1.0, tp + Vector3(0, 0.5, 0), mat_trim, r)
		_cyl(1.0, 0.08, tp + Vector3(0, 1.02, 0), wood, r)
		_box(Vector3(0.1, 0.05, 0.1), tp + Vector3(0, 1.1, 0), _glow(Color(1, 0.7, 0.3), 5.0), r)
		_light(tp + Vector3(0, 2.5, 0), Color(1.0, 0.55, 0.3), 1.2, 6, r)
	# neon signs
	neon = _text("THE BAR", Vector3(-4, 5.2, -9.6 + 0.3), 1.6, Color(1.0, 0.35, 0.8), r)
	_text("STRONKIE SOFT ON TAP", Vector3(8.5, 5.0, -d * 0.5 + 0.5), 0.5, Color(0.3, 1.0, 1.0), r)
	_light(Vector3(-4, 4.5, -8), Color(1.0, 0.3, 0.7), 2.0, 12, r)
	# the barman robot and the patrons
	var robot = Node3D.new(); r.add_child(robot)
	_cyl(0.35, 1.3, Vector3(0, 0.9, 0), _mat(Color(0.7, 0.72, 0.75), 0.8, 0.3), robot)
	_box(Vector3(0.5, 0.35, 0.4), Vector3(0, 1.75, 0), _mat(Color(0.7, 0.72, 0.75), 0.8, 0.3), robot)
	_box(Vector3(0.36, 0.08, 0.05), Vector3(0, 1.78, 0.21), _glow(Color(1, 0.2, 0.2), 4.0), robot)
	walkers.append({"n": robot, "a": r.position + Vector3(-10, 0, -7.8), "b": r.position + Vector3(2, 0, -7.8), "t": 0.0, "speed": 0.05, "local": false})
	robot.position = r.position + Vector3(-4, 0, -7.8)
	robot.reparent(self)
	for k in 3:
		var p = int(Game.patrons[k]["who"]) if Game.patrons.size() > k else k
		var pcol = [Color(0.6, 0.15, 0.15), Color(0.35, 0.3, 0.2), Color(0.2, 0.3, 0.6), Color(0.25, 0.4, 0.25), Color(0.5, 0.5, 0.55), Color(0.4, 0.3, 0.1), Color(0.5, 0.2, 0.5), Color(0.15, 0.15, 0.15)][p % 8]
		if k == 0: _person(r.position + Vector3(-7, 0, -4.4), pcol, true, null, PI)
		elif k == 1: _person(r.position + Vector3(6, 0, -4.8), pcol, true, null, -1.2)
		else: _person(r.position + Vector3(11, 0, 1.0), pcol, false, null, 2.4)
	_person(r.position + Vector3(10, 0, -5.5), Color(0.3, 0.3, 0.35), true, null, 1.6)
	views["bar"] = [r.position + Vector3(8, 2.6, 9), r.position + Vector3(-3, 1.8, -6)]

func _room_bulletin(x: float) -> void:
	var w = 26.0; var d = 22.0; var h = 9.0
	var r = _shell(x, w, d, h)
	var scr = StandardMaterial3D.new()
	scr.albedo_color = Color(0.02, 0.08, 0.12); scr.emission_enabled = true; scr.emission = Color(0.05, 0.25, 0.35); scr.emission_energy_multiplier = 1.0
	for k in 3:
		var sx = -8 + k * 8
		var s = _box(Vector3(7, 4.5, 0.2), Vector3(sx, 4.2, -d * 0.5 + 0.4), scr, r)
		s.rotation.y = (1 - k) * 0.25
	bulletin_board = _text("", r.position + Vector3(0, 4.2, -d * 0.5 + 0.7), 0.26, Color(0.6, 1.0, 0.9))
	bulletin_board.width = 1500
	update_bulletin()
	_box(Vector3(5, 1.1, 1.2), Vector3(0, 0.55, -2), mat_trim, r)
	_box(Vector3(1.6, 1.0, 0.1), Vector3(0, 1.5, -2), _glow(accent, 1.5), r)
	for k in 2:
		_person(r.position + Vector3(-5 + k * 9, 0, -3 - k), Color(0.3 + k * 0.3, 0.3, 0.35), false, null, PI + (k - 0.5) * 0.5)
	views["bulletin"] = [r.position + Vector3(4, 3.4, 9), r.position + Vector3(0, 3.6, -8)]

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

func _room_commander(x: float) -> void:
	var w = 18.0; var d = 16.0; var h = 4.5
	var r = _shell(x, w, d, h, true)
	_space_window(r, Vector3(0, 0, -d * 0.5), 70, 230)
	var cloth = _mat(Color(0.2, 0.25, 0.4), 0.0, 0.9)
	_box(Vector3(2.4, 0.6, 4.4), Vector3(-6, 0.3, -2), mat_trim, r)
	_box(Vector3(2.2, 0.25, 4.2), Vector3(-6, 0.72, -2), cloth, r)
	_box(Vector3(2.0, 3.6, 0.8), Vector3(7.5, 1.8, 2), mat_trim, r)
	_box(Vector3(3.2, 0.1, 1.4), Vector3(3, 1.0, -5.5), mat_trim, r)
	var scr = _box(Vector3(1.6, 1.0, 0.06), Vector3(3, 1.6, -6.0), _glow(accent, 1.2), r)
	var frame = MeshInstance3D.new(); var fq = QuadMesh.new(); fq.size = Vector2(1.2, 1.5); frame.mesh = fq
	var fm = StandardMaterial3D.new(); fm.albedo_texture = Art.tex("portraits/pete.png"); fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	frame.material_override = fm; frame.position = Vector3(-8.7, 2.4, 3); frame.rotation.y = PI / 2
	r.add_child(frame)
	_light(Vector3(3, 2.5, -4), Color(1, 0.85, 0.65), 1.0, 7, r)
	views["commander"] = [r.position + Vector3(4, 2.0, 6), r.position + Vector3(-2, 1.6, -6)]

func _room_sysdata(x: float) -> void:
	var w = 30.0; var d = 24.0; var h = 10.0
	var r = _shell(x, w, d, h, true)
	_space_window(r, Vector3(0, 0, -d * 0.5), 90, 300)
	_cyl(2.0, 1.0, Vector3(0, 0.5, -2), mat_trim, r)
	_cyl(1.6, 0.1, Vector3(0, 1.05, -2), _glow(accent, 2.0), r)
	var s = Game.cur_sys()
	var globe = MeshInstance3D.new(); var gs = SphereMesh.new(); gs.radius = 1.4; gs.height = 2.8
	globe.mesh = gs
	var gm = StandardMaterial3D.new(); gm.albedo_texture = Art.tex("planets/%s.jpg" % Data.slug(s["planets"][0]["name"]))
	gm.emission_enabled = true; gm.emission_texture = gm.albedo_texture; gm.emission_energy_multiplier = 0.8
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	globe.material_override = gm; globe.position = Vector3(0, 3.0, -2)
	r.add_child(globe)
	anims.append([globe, "spin", {"v": 0.3}])
	_text(str(s["name"]), Vector3(0, 5.2, -2), 0.8, accent.lightened(0.4), r)
	for k in 3:
		_box(Vector3(4, 0.9, 1.0), Vector3(-10 + k * 10, 0.45, 5), mat_trim, r)
		_person(r.position + Vector3(-10 + k * 10, 0, 6), Color(0.25, 0.3, 0.45), true, null, 0)
	views["sysdata"] = [r.position + Vector3(6, 3.2, 10), r.position + Vector3(0, 3, -4)]

# ------------------------------------------------------------------ moving around
func _place_cam(v: Array) -> void:
	cam.position = v[0]
	cam.look_at(v[1], Vector3.UP)

func goto(r: String, instant := false) -> void:
	if not views.has(r): return
	if r == room and not instant: return
	var from = room
	room = r
	if moving: moving.kill()
	if instant or from == "":
		_place_cam(views[r]); return
	Snd.play("door", -8)
	var x0 = room_x[from]; var x1 = room_x[r]
	var pts = [views[from][0], Vector3(x0, 1.8, -1.5), Vector3(x0, 1.8, 0.8), Vector3(x1, 1.8, 0.8), Vector3(x1, 1.8, -1.5), views[r][0]]
	var looks = [views[from][1], Vector3(x0, 1.8, 0.8), Vector3(x1, 1.8, 0.8), Vector3(x1 + (1 if x1 > x0 else -1) * 0.1, 1.8, -8), views[r][1], views[r][1]]
	moving = create_tween()
	var dist = absf(x1 - x0)
	var segs = [0.35, 0.25, maxf(0.35, dist / 60.0), 0.25, 0.5]
	for i in range(1, pts.size()):
		var a = pts[i - 1]; var b = pts[i]; var la = looks[i - 1]; var lb = looks[i]
		moving.tween_method(_cam_seg.bind(a, b, la, lb), 0.0, 1.0, segs[i - 1]).set_trans(Tween.TRANS_SINE)
	moving.tween_callback(_ambience)

func _cam_seg(k: float, a: Vector3, b: Vector3, la: Vector3, lb: Vector3) -> void:
	cam.position = a.lerp(b, k)
	var lk = la.lerp(lb, k)
	if cam.position.distance_to(lk) > 0.01:
		cam.look_at(lk, Vector3.UP)

func _ambience() -> void:
	match room:
		"bar": Snd.ambience("amb_bar", -8)
		"market": Snd.ambience("amb_market", -10)
		_: Snd.ambience("amb_hangar", -14)

# ------------------------------------------------------------------ the ship arriving and leaving
func arrive_anim(done: Callable) -> void:
	if ship_node == null: done.call(); return
	goto("hangar", true)
	arriving = true
	var end = ship_node.position
	ship_node.position = exit_pos
	ship_node.look_at(end, Vector3.UP)
	var tw = create_tween()
	tw.tween_property(ship_node, "position", end + Vector3(0, 4, 0), 2.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(_cam_follow, 0.0, 1.0, 2.4)
	tw.tween_property(ship_node, "rotation", Vector3(0, PI, 0), 0.6)
	tw.tween_property(ship_node, "position", end, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(_arrived.bind(done))
	Snd.play("reentry" if outdoor else "launch", -6, 0.8)

func launch_anim(done: Callable) -> void:
	goto("hangar", true)
	arriving = true
	if ship_node == null: done.call(); return
	Snd.play("launch", -2)
	var tw = create_tween()
	tw.tween_property(ship_node, "position", ship_node.position + Vector3(0, 4, 0), 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_method(_turn_out, 0.0, 1.0, 0.7)
	tw.tween_method(_fly_out, 0.0, 1.0, 2.2)
	tw.tween_callback(done)

func _cam_follow(_k: float) -> void:
	cam.look_at(ship_node.position, Vector3.UP)

func _arrived(done: Callable) -> void:
	arriving = false
	Snd.play("clamp", -2)
	_place_cam(views["hangar"])
	done.call()

func _turn_out(k: float) -> void:
	var dir = exit_pos - ship_node.position
	var q = ship_node.global_transform.basis.get_rotation_quaternion()
	var look = Basis.looking_at(dir.normalized(), Vector3.UP).get_rotation_quaternion()
	ship_node.global_transform.basis = Basis(q.slerp(look, k)).scaled(Vector3.ONE * 3.2)

func _fly_out(k: float) -> void:
	ship_node.position = ship_node.position.lerp(exit_pos, k * k * 0.12)
	cam.look_at(ship_node.position, Vector3.UP)

# ------------------------------------------------------------------ life
func _process(dt: float) -> void:
	t += dt
	for a in anims:
		var n: Node3D = a[0]
		if not is_instance_valid(n): continue
		var d: Dictionary = a[2]
		match a[1]:
			"idle":
				n.position.y = d["base"].y + sin(t * 1.3 + d["ph"]) * 0.015
				n.rotation.y += sin(t * 0.4 + d["ph"]) * 0.002
			"spin": n.rotate_y(dt * d["v"])
			"blink": n.visible = fmod(t + d["ph"], 1.2) < 0.6
			"chase": n.visible = int(t * 8) % 8 == d["k"] or int(t * 8 + 4) % 8 == d["k"]
			"sway": n.position.x = d["base"].x + sin(t * 0.3 + d["ph"]) * 2.0
			"slide": n.position.x = d["base"].x + sin(t * d["speed"] * TAU) * d["amp"]
			"pulse": n.scale = Vector3.ONE * (1.0 + 0.12 * sin(t * 3 + d["ph"]))
			"arm1": n.rotation = Vector3(sin(t * 0.7) * 0.5, sin(t * 0.3) * 1.2, 0)
			"arm2": n.rotation = Vector3(0.5 + sin(t * 1.1) * 0.4, 0, 0)
	for w in walkers:
		var n: Node3D = w["n"]
		if not is_instance_valid(n): continue
		w["t"] += dt * w["speed"]
		var k = 0.5 - 0.5 * cos(w["t"] * TAU)
		var p = w["a"].lerp(w["b"], k)
		var dir = (w["b"] - w["a"]) * (1 if fmod(w["t"], 1.0) < 0.5 else -1)
		n.global_position = p
		if dir.length() > 0.01:
			n.rotation.y = atan2(-dir.x, -dir.z) + PI
	if neon:
		neon.modulate.a = 0.75 + 0.25 * (1.0 if fmod(t, 3.7) > 0.12 else 0.0) * (0.9 + 0.1 * sin(t * 30))
	if cam and not arriving and (moving == null or not moving.is_running()) and views.has(room):
		var v = views[room]
		cam.position = v[0] + Vector3(sin(t * 0.25) * 0.4, sin(t * 0.33) * 0.15, cos(t * 0.21) * 0.3)
		cam.look_at(v[1], Vector3.UP)
