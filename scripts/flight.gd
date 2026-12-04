extends Node3D
## Flying in a star system: the Enhanced Edition, flown like Freelancer.
## Mouse flight, cruise engine, engine kill, jump gates and holes, trade
## lanes, bases, autopilot, combat with lasers, turrets, missiles, mines and
## the cruise disruptor, loot and the tractor beam, mining, wingmen, radio.

var main
var sysd: Dictionary
var ents: Array = []
var pl: Ent
var cam: Camera3D
var cam_rig: Node3D
var hud
var env: WorldEnvironment
var sun_light: DirectionalLight3D
var station: Ent
var nav: Array = []
var nav_i = 0
var lock: Ent = null
var missile_armed = false

# player state
var throttle = 0.35
var shield = 0.0
var heat = 0.0
var overheated = false
var cruise = 0                # 0 off, 1 charging, 2 on
var cruise_t = 0.0
var engine_kill = false
var drift = Vector3.ZERO
var autopilot = false
var auto_target: Ent = null
var dock_comp = false
var tractor = false
var lane = {}                 # active trade lane: from, to, t, len
var jumping = 0.0
var gate_msg_t = 0.0
var jump_link = -1
var dead_t = -1.0
var shield_wait = 0.0
var fire_cd = 0.0
var turret_cd = 0.0
var fuel_t = 0.0
var spawn_t = 6.0
var mouse_pos = Vector2.ZERO
var roll_v = 0.0
var pitch_v = 0.0
var yaw_v = 0.0
var msgs: Array = []           # [text, time, colour]
var radio: Array = []
var story_delay = -1.0
var story_next = ""
var quit_ask = false
var paused = false
var flash = 0.0
var beams: Array = []
var hail_t = 0.0
var dust: CPUParticles3D
var lane_rings: Array = []
var kharr_launch = 10.0
var bounty_spawned = false
var warned_hostile = false
var mass_lock = false
var last_hit_by: Ent = null
var lane_cd = 0.0
var demo = false              # the title screen fly-by
var cine = {}                 # a camera move: launch, docking, landing, gate exit
var cine_cam: Camera3D
var fade_a = 0.0
var shake = 0.0
var hit_flash = Color(0, 0, 0, 0)
var wing_mode = "form"        # form, attack, free
var music_t = 0.0
var combat_t = 0.0
var streaks: Array = []
var tunnel: MeshInstance3D
var flames: CPUParticles3D
var flame_light: OmniLight3D
var escort: Ent = null
var star_dirs = {}

const LASERS := {5: {"rate": 0.25, "dmg": 4.0, "heat": 6.0, "col": Color(1.0, 0.25, 0.2)},
	6: {"rate": 0.15, "dmg": 5.0, "heat": 7.0, "col": Color(0.3, 1.0, 0.4)},
	7: {"rate": 0.3, "dmg": 3.0, "heat": 5.0, "col": Color(1.0, 0.8, 0.2)},
	8: {"rate": 0.12, "dmg": 9.0, "heat": 7.5, "col": Color(0.4, 0.7, 1.0)}}
const LASER_RANGE := 900.0
const CRUISE_SPEED := 330.0
const LANE_SPEED := 950.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

# ================================================================== building a system
func start(arrival: String, port: int, link := -1) -> void:
	_clear_world()
	sysd = Game.cur_sys()
	shield = Game.max_shield()
	_build_env()
	_build_system()
	_make_player()
	_place_player(arrival, port, link)
	_build_nav()
	if demo:
		pl.visible = false
		_start_demo()
		return
	_story_system()
	_spawn_wings()
	_contract_arrival()
	_start_escort(arrival, port)
	_start_cine(arrival, port)
	if hud == null:
		hud = load("res://scripts/hud.gd").new()
		hud.flight = self
		var layer = CanvasLayer.new()
		layer.layer = 2
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(layer)
		hud.theme = UI.theme()
		UI.full(hud)
		layer.add_child(hud)
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN if Game.opt["mouse"] else Input.MOUSE_MODE_HIDDEN
	mouse_pos = get_viewport().get_visible_rect().size * 0.5
	Input.warp_mouse(mouse_pos)

func _clear_world() -> void:
	for e in ents:
		if is_instance_valid(e): e.queue_free()
	ents.clear()
	for b in beams:
		if is_instance_valid(b[0]): b[0].queue_free()
	beams.clear()
	for r in lane_rings:
		if is_instance_valid(r): r.queue_free()
	lane_rings.clear()
	if env: env.queue_free()
	if sun_light: sun_light.queue_free()
	if cam_rig: cam_rig.queue_free()
	if dust: dust.queue_free()
	env = null; sun_light = null; cam_rig = null; dust = null
	for st in streaks:
		if is_instance_valid(st): st.queue_free()
	streaks.clear()
	if is_instance_valid(cine_cam): cine_cam.queue_free()
	cine_cam = null
	if is_instance_valid(flames): flames.queue_free()
	flames = null
	cine = {}; escort = null; fade_a = 0.0
	lock = null; autopilot = false; auto_target = null; lane = {}; cruise = 0; engine_kill = false
	tractor = false; dock_comp = false; jumping = 0.0; bounty_spawned = false; kharr_launch = 10.0

func _build_env() -> void:
	env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var pm = PanoramaSkyMaterial.new()
	pm.panorama = Art.tex("space/sky_%d.jpg" % int(sysd["star"]))
	pm.energy_multiplier = 0.7
	sky.sky_material = pm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.3, 0.3, 0.32)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.0
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_bloom = 0.08
	e.glow_hdr_threshold = 0.9
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.set_glow_level(3, 1.0)
	e.set_glow_level(5, 0.6)
	env.environment = e
	add_child(env)
	_neighbour_stars()

func _ent(kind: String, label := "") -> Ent:
	var e = Ent.new()
	e.kind = kind
	e.label = label
	add_child(e)
	ents.append(e)
	return e

func _build_system() -> void:
	# the sun
	var sc: Array = sysd["sun_colour"]
	var scol = Color(sc[0], sc[1], sc[2])
	var sun = _ent("sun", "THE SUN")
	sun.big = true
	sun.position = Data.v3(sysd["sun_pos"])
	sun.radius = float(sysd["sun_size"]) * Data.SCALE * 1.4
	var sm = MeshInstance3D.new()
	var sph = SphereMesh.new(); sph.radius = sun.radius; sph.height = sun.radius * 2; sph.radial_segments = 64; sph.rings = 32
	sm.mesh = sph
	var smat = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_texture = Art.tex("suns/sun_%d.jpg" % int(sysd["star"]))
	smat.albedo_color = Color(1.6, 1.5, 1.4)
	sm.material_override = smat
	sun.add_child(sm)
	var glow = MeshInstance3D.new()
	var q = QuadMesh.new(); q.size = Vector2(sun.radius * 9, sun.radius * 9)
	glow.mesh = q
	var gm = ShaderMaterial.new()
	gm.shader = _glow_shader()
	gm.set_shader_parameter("col", Color(scol.r, scol.g, scol.b, 1.0))
	glow.material_override = gm
	sun.add_child(glow)
	sun_light = DirectionalLight3D.new()
	sun_light.light_color = scol.lerp(Color.WHITE, 0.5)
	sun_light.light_energy = 1.5
	sun_light.shadow_enabled = int(Game.opt.get("quality", 1)) == 1
	sun_light.directional_shadow_max_distance = 700.0
	add_child(sun_light)
	sun_light.look_at_from_position(sun.position, Vector3.ZERO, Vector3.UP)
	# planets
	for i in sysd["planets"].size():
		var p: Dictionary = sysd["planets"][i]
		var pe = _ent("planet", p["name"])
		pe.big = true
		pe.position = Data.v3(p["pos"])
		pe.radius = float(p["radius"]) * Data.SCALE
		pe.data = {"index": i, "port": p["port"], "giant": p["giant"]}
		var mi = MeshInstance3D.new()
		var ps = SphereMesh.new(); ps.radius = pe.radius; ps.height = pe.radius * 2; ps.radial_segments = 96; ps.rings = 48
		mi.mesh = ps
		mi.material_override = _planet_mat(p, (sun.position - pe.position).normalized())
		pe.add_child(mi)
		_planet_extras(pe, p)
		pe.spin = Vector3(0, 0.004, 0)
		var at = MeshInstance3D.new()
		var asp = SphereMesh.new(); asp.radius = pe.radius * 1.035; asp.height = asp.radius * 2; asp.radial_segments = 64; asp.rings = 32
		at.mesh = asp
		var am = ShaderMaterial.new()
		am.shader = _atmo_shader()
		var pc: Array = p["colour"]
		am.set_shader_parameter("col", Color(pc[0], pc[1], pc[2]).lerp(Color(0.5, 0.75, 1.0), 0.5))
		am.set_shader_parameter("sun_dir", (sun.position - pe.position).normalized())
		at.material_override = am
		pe.add_child(at)
	# the station: its docking slot looks away from planet 0
	station = _ent("station", sysd["station"])
	station.big = true
	station.model = "station"
	station.position = Data.v3([0, 0, -58000])
	var away = station.position.normalized()
	var S = Models.TRIDENT_S
	if sysd["key"] == "SOL":
		# Gateway Station: the Trident Hub from Mark's picture
		station.add_child(Models.make_trident())
		station.radius = 150.0 * S
		station.data = {"away": away, "trident": true, "slot_r": 9.0, "slot_in": 150.0 * S, "slot_out": 300.0 * S + 160.0,
			"dock_at": 292.0 * S, "mouth": 300.0 * S, "boxes": [
				[Vector3(-70, -40, -300) * S, Vector3(70, 40, -150) * S],
				[Vector3(-215, -20, -18) * S, Vector3(215, 20, 18) * S],
				[Vector3(-20, -30, -150) * S, Vector3(20, 30, 190) * S],
				[Vector3(-13, -70, 165) * S, Vector3(13, 75, 191) * S]]}
	else:
		station.add_child(Models.make("station"))
		station.radius = Models.radius("station")
		station.data = {"away": away, "slot_r": 7.0, "slot_in": 0.0, "slot_out": 120.0, "dock_at": 44.0, "mouth": 46.0, "boxes": []}
	station.look_at(station.position + away, Vector3.UP)
	var slot_light = OmniLight3D.new()
	slot_light.light_color = Color(1.0, 0.85, 0.5)
	slot_light.light_energy = 3.0
	slot_light.omni_range = 70
	slot_light.position = Vector3(0, 0, -float(station.data["mouth"]) - 6.0)
	station.add_child(slot_light)
	# the belt
	if sysd["belt_pos"] != null:
		var be = _ent("belt", sysd["belt"])
		be.big = true
		be.position = Data.v3(sysd["belt_pos"])
		be.radius = 300
		var rnd = RandomNumberGenerator.new()
		rnd.seed = int(sysd["id"]) * 77 + 5
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Models.mesh("asteroid")
		mm.instance_count = 1400 if int(Game.opt.get("quality", 1)) == 1 else 400
		for k in mm.instance_count:
			var a = rnd.randf() * TAU
			var rr = rnd.randf_range(250, 1300)
			var pos = be.position + Vector3(cos(a) * rr, rnd.randf_range(-70, 70) * (1.0 - rr / 1600.0), sin(a) * rr)
			var rsc = rnd.randf_range(0.02, 0.25) * (2.5 if rnd.randf() < 0.05 else 1.0)
			var bs = Basis.from_euler(Vector3(rnd.randf() * TAU, rnd.randf() * TAU, rnd.randf() * TAU)).scaled(Vector3.ONE * rsc)
			mm.set_instance_transform(k, Transform3D(bs, pos))
		var mmi = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = Models.material("asteroid")
		add_child(mmi)
		lane_rings.append(mmi)
		for k in 34:
			var r = _ent("rock", "ASTEROID")
			r.model = "asteroid"
			var m = Models.make("asteroid")
			var s = rnd.randf_range(0.5, 2.2)
			m.scale = Vector3.ONE * s
			r.add_child(m)
			r.radius = Models.radius("asteroid") * s
			r.hull = 18.0 * s
			r.max_hull = r.hull
			r.position = be.position + Vector3(rnd.randf_range(-1, 1), rnd.randf_range(-0.25, 0.25), rnd.randf_range(-1, 1)) * 420
			r.rotation = Vector3(rnd.randf() * TAU, rnd.randf() * TAU, 0)
			r.spin = Vector3(rnd.randf_range(-0.3, 0.3), rnd.randf_range(-0.3, 0.3), 0)
			r.data = {"size": s, "plat": rnd.randf() < 0.18}
	# gates, holes and trade lanes
	for li in sysd["links"]:
		var l: Dictionary = Data.links[int(li)]
		var dname: String = Data.systems[int(l["dst"])]["name"]
		var gp = Data.v3(l["pos"])
		var u = (gp - station.position).normalized()
		if int(l["kind"]) == 1:
			var g = _ent("gate", "GATE TO " + dname)
			g.big = true
			g.position = gp
			g.model = "gate"
			g.add_child(Models.make("gate"))
			g.add_child(_gate_energy(52.0))
			g.radius = Models.radius("gate")
			g.look_at(gp + u, Vector3.UP if absf(u.y) < 0.95 else Vector3.RIGHT)
			g.data = {"link": int(li), "u": u}
			var a = station.position + u * 140.0
			var b = gp - u * 220.0
			var ra = _ring(a, u, "LANE TO " + dname + " GATE")
			var rb = _ring(b, u, "LANE TO " + str(sysd["station"]))
			ra.data = {"to": rb, "link": int(li)}
			rb.data = {"to": ra, "link": int(li)}
			var L = a.distance_to(b)
			var n = int(L / 500.0)
			for k in range(1, n):
				var mid = Models.make("ring")
				add_child(mid)
				mid.position = a.lerp(b, float(k) / n)
				mid.look_at(mid.position + u, Vector3.UP if absf(u.y) < 0.95 else Vector3.RIGHT)
				lane_rings.append(mid)
		else:
			var h = _ent("hole", "JUMP HOLE TO " + dname)
			h.big = true
			h.position = gp
			h.radius = 62.0
			h.data = {"link": int(li), "u": u}
			h.add_child(_hole_fx())
			h.visible = Game.c["holes"].has(int(li))
	# bases
	for bi in sysd["bases"].size():
		var b: Dictionary = sysd["bases"][bi]
		var be = _ent("base", b["name"])
		be.big = true
		be.model = b["kind"]
		be.position = Data.v3(b["pos"])
		be.add_child(Models.make(b["kind"]))
		be.radius = Models.radius(b["kind"])
		be.data = {"index": bi, "kind": b["kind"]}
		be.spin = Vector3(0, 0.02, 0) if b["kind"] != "battleship" else Vector3.ZERO
		var lt = OmniLight3D.new()
		lt.light_color = {"outpost": Color(1, 0.8, 0.5), "battleship": Color(0.6, 0.7, 1.0), "pirbase": Color(1, 0.3, 0.2)}.get(b["kind"], Color.WHITE)
		lt.light_energy = 2.0; lt.omni_range = be.radius * 3
		be.add_child(lt)

func _neighbour_stars() -> void:
	## the other 32 stars, shining in the sky in their real directions
	star_dirs.clear()
	var here: Dictionary = sysd
	var hp = Vector3(here["x"], here["y"], here["z"])
	for s in Data.systems:
		if int(s["id"]) == int(here["id"]): continue
		var d = Vector3(s["x"], s["y"], s["z"]) - hp
		var dir = Vector3(d.x, d.z, -d.y).normalized()
		star_dirs[int(s["id"])] = dir
		var mi = MeshInstance3D.new()
		var lum = [1.0, 0.7, 0.35, 1.3, 2.2][int(s["star"])] / maxf(1.0, d.length() * 0.25)
		var q = QuadMesh.new(); var sz = clampf(lum * 700.0, 120.0, 900.0); q.size = Vector2(sz, sz)
		mi.mesh = q
		var gm = ShaderMaterial.new()
		gm.shader = _glow_shader()
		var sc: Array = s["sun_colour"]
		gm.set_shader_parameter("col", Color(sc[0], sc[1], sc[2]) * clampf(lum * 1.5, 0.4, 2.0))
		mi.material_override = gm
		mi.position = dir * 70000.0
		env.add_child(mi)

func _planet_mat(p: Dictionary, sun_dir: Vector3) -> Material:
	var st = str(p.get("style", "rock"))
	var m = ShaderMaterial.new()
	var sh = Shader.new()
	sh.code = """shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D lights_tex : filter_linear_mipmap;
uniform vec3 sun_dir;
uniform float lights = 0.0;
uniform float spec = 0.0;
varying vec3 wn;
void vertex() { wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	ALBEDO = c;
	float water = smoothstep(0.05, 0.25, c.b - max(c.r, c.g));
	ROUGHNESS = mix(0.95, 0.35, water * spec);
	SPECULAR = 0.5 * water * spec;
	float night = smoothstep(0.05, -0.25, dot(wn, normalize(sun_dir)));
	float l = texture(lights_tex, UV * vec2(9.0, 4.5)).r * texture(lights_tex, UV * vec2(31.0, 15.5)).r;
	l = smoothstep(0.45, 0.7, l) * lights * (1.0 - water);
	EMISSION = vec3(1.0, 0.75, 0.4) * l * night * 1.2;
}"""
	m.shader = sh
	m.set_shader_parameter("tex", Art.tex("planets/%s.jpg" % Data.slug(p["name"])))
	m.set_shader_parameter("sun_dir", sun_dir)
	if st in ["city", "earth", "jungle", "ocean"]:
		var nt = NoiseTexture2D.new()
		nt.width = 1024; nt.height = 512; nt.seamless = true
		var fn = FastNoiseLite.new(); fn.noise_type = FastNoiseLite.TYPE_CELLULAR; fn.frequency = 0.03; fn.seed = hash(p["name"])
		nt.noise = fn
		m.set_shader_parameter("lights_tex", nt)
		m.set_shader_parameter("lights", 1.0 if st in ["city", "earth"] else 0.4)
		m.set_shader_parameter("spec", 1.0)
	return m

func _planet_extras(pe: Ent, p: Dictionary) -> void:
	var st = str(p.get("style", "rock"))
	if st in ["earth", "jungle", "ocean", "city"] and int(Game.opt.get("quality", 1)) == 1:
		var cl = MeshInstance3D.new()
		var sp = SphereMesh.new(); sp.radius = pe.radius * 1.012; sp.height = sp.radius * 2; sp.radial_segments = 96; sp.rings = 48
		cl.mesh = sp
		var nt = NoiseTexture2D.new()
		nt.width = 1024; nt.height = 512; nt.seamless = true
		var fn = FastNoiseLite.new(); fn.frequency = 0.012; fn.fractal_octaves = 6; fn.seed = hash(p["name"]) + 3
		nt.noise = fn
		var ramp = Gradient.new()
		ramp.set_color(0, Color(1, 1, 1, 0)); ramp.set_color(1, Color(1, 1, 1, 0.95))
		ramp.set_offset(0, 0.5); ramp.set_offset(1, 0.8)
		nt.color_ramp = ramp
		var cm = StandardMaterial3D.new()
		cm.albedo_texture = nt
		cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cm.roughness = 1.0
		cl.material_override = cm
		pe.add_child(cl)
		pe.set_meta("clouds", cl)
	if p.get("giant", false):
		var ring = MeshInstance3D.new()
		var stl = SurfaceTool.new()
		stl.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ri = pe.radius * 1.45; var ro = pe.radius * 2.4
		for i in 128:
			var a0 = i * TAU / 128; var a1 = (i + 1) * TAU / 128
			var v = [Vector3(cos(a0) * ri, 0, sin(a0) * ri), Vector3(cos(a0) * ro, 0, sin(a0) * ro), Vector3(cos(a1) * ro, 0, sin(a1) * ro), Vector3(cos(a1) * ri, 0, sin(a1) * ri)]
			var uv = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for k in [0, 1, 2, 0, 2, 3]:
				stl.set_normal(Vector3.UP); stl.set_uv(uv[k]); stl.add_vertex(v[k])
		ring.mesh = stl.commit()
		var rm = ShaderMaterial.new()
		var rs = Shader.new()
		rs.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec4 col : source_color;
void fragment() {
	float r = UV.x;
	float bands = 0.55 + 0.45 * sin(r * 70.0) * sin(r * 23.0 + 1.0);
	float gap = smoothstep(0.58, 0.6, r) * (1.0 - smoothstep(0.62, 0.64, r));
	ALBEDO = col.rgb * bands;
	ALPHA = (0.75 * bands) * (1.0 - gap) * smoothstep(0.0, 0.05, r) * (1.0 - smoothstep(0.95, 1.0, r));
	ROUGHNESS = 1.0;
}"""
		rm.shader = rs
		var pc: Array = p["colour"]
		rm.set_shader_parameter("col", Color(pc[0], pc[1], pc[2]).lightened(0.3))
		ring.material_override = rm
		ring.rotation = Vector3(0.35, 0, 0.2)
		pe.add_child(ring)

func _ring(p: Vector3, u: Vector3, label: String) -> Ent:
	var r = _ent("ring", label)
	r.big = true
	r.model = "ring"
	r.position = p
	r.add_child(Models.make("ring"))
	r.add_child(_gate_energy(18.0, Color(1.0, 0.8, 0.3)))
	r.radius = Models.radius("ring")
	r.look_at(p + u, Vector3.UP if absf(u.y) < 0.95 else Vector3.RIGHT)
	return r

func _gate_energy(r: float, col := Color(0.3, 0.7, 1.0)) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.5; cm.radial_segments = 48
	mi.mesh = cm
	mi.rotation = Vector3(PI / 2, 0, 0)
	var m = ShaderMaterial.new()
	m.shader = _energy_shader()
	m.set_shader_parameter("col", col)
	mi.material_override = m
	return mi

func _hole_fx() -> Node3D:
	var n = Node3D.new()
	var mi = MeshInstance3D.new()
	var s = SphereMesh.new(); s.radius = 55; s.height = 110
	mi.mesh = s
	var m = ShaderMaterial.new()
	m.shader = _energy_shader()
	m.set_shader_parameter("col", Color(1.0, 0.3, 0.25))
	mi.material_override = m
	n.add_child(mi)
	return n

# ------------------------------------------------------------------ shaders
static var _sh := {}
func _glow_shader() -> Shader:
	if _sh.has("glow"): return _sh["glow"]
	var s = Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 col : source_color;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float g = pow(max(0.0, 1.0 - d), 3.0) * 1.6 + pow(max(0.0, 1.0 - d), 12.0) * 3.0;
	ALBEDO = col.rgb * g; ALPHA = 1.0;
}"""
	_sh["glow"] = s
	return s

func _atmo_shader() -> Shader:
	if _sh.has("atmo"): return _sh["atmo"]
	var s = Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front;
uniform vec4 col : source_color;
uniform vec3 sun_dir;
varying vec3 wn;
void vertex() { wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	float lit = clamp(dot(-wn, normalize(sun_dir)) * 0.8 + 0.35, 0.0, 1.0);
	ALBEDO = col.rgb * rim * lit * 1.4; ALPHA = 1.0;
}"""
	_sh["atmo"] = s
	return s

func _energy_shader() -> Shader:
	if _sh.has("energy"): return _sh["energy"]
	var s = Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 col : source_color;
void fragment() {
	vec2 c = UV - vec2(0.5);
	float r = length(c) * 2.0;
	float a = atan(c.y, c.x);
	float sw = 0.5 + 0.5 * sin(a * 6.0 + r * 14.0 - TIME * 3.0);
	float e = (0.25 + 0.75 * sw) * smoothstep(1.0, 0.2, r) * 0.55;
	ALBEDO = col.rgb * e; ALPHA = 1.0;
}"""
	_sh["energy"] = s
	return s

# ------------------------------------------------------------------ the player
func _make_player() -> void:
	pl = _ent("ship", "YOU")
	var md: String = Game.ship()["model"]
	pl.model = md
	pl.radius = Models.radius(md)
	pl.max_speed = float(Game.ship()["speed"]) * 1.7
	pl.hull = Game.c["hull"]
	pl.max_hull = Game.max_hull()
	var body = Models.make(md)
	body.name = "body"
	pl.add_child(body)
	pl.engine = _engine_glow(pl, Color(0.4, 0.75, 1.0))
	cam_rig = Node3D.new()
	pl.add_child(cam_rig)
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 90000.0
	cam.fov = 70
	cam_rig.add_child(cam)
	cam.current = true
	_set_camera()
	dust = CPUParticles3D.new()
	dust.amount = 600
	dust.lifetime = 4.0
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(60, 60, 60)
	dust.gravity = Vector3.ZERO
	dust.initial_velocity_min = 0; dust.initial_velocity_max = 0.2
	var dq = QuadMesh.new(); dq.size = Vector2(0.06, 0.06)
	var dm = StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.albedo_color = Color(0.8, 0.85, 1.0, 0.6)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dq.material = dm
	dust.mesh = dq
	pl.add_child(dust)

func _set_camera() -> void:
	var body: Node3D = pl.get_node_or_null("body")
	if int(Game.opt["camera"]) == 1:
		cam.position = Vector3(0, pl.radius * 1.3, pl.radius * 4.2)
		cam.rotation = Vector3(-0.12, 0, 0)
		if body: body.visible = true
	else:
		cam.position = Vector3(0, pl.radius * 0.18, -pl.radius * 0.35)
		cam.rotation = Vector3.ZERO
		if body: body.visible = false

func _engine_glow(e: Ent, col: Color) -> Node3D:
	var mi = MeshInstance3D.new()
	var s = SphereMesh.new(); s.radius = e.radius * 0.18; s.height = s.radius * 2
	mi.mesh = s
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 4.0
	mi.material_override = m
	mi.position = Vector3(0, 0, e.radius * 0.75)
	if e.model == "sparrow":     # the Cobra: a small glow between its two engines
		s.radius = e.radius * 0.1; s.height = s.radius * 2
		mi.position = Vector3(0, -e.radius * 0.015, e.radius * 0.45)
	e.add_child(mi)
	return mi

func _place_player(arrival: String, port: int, link: int) -> void:
	pl.global_transform = Transform3D.IDENTITY
	if arrival == "gate" and link >= 0:
		# arrive at the gate that leads back
		var rev: int = int(Data.links[link]["rev"])
		var gp = Data.v3(Data.links[rev]["pos"])
		var u = (gp - station.position).normalized()
		pl.position = gp - u * 130.0
		pl.look_at(station.position, Vector3.UP)
		throttle = 0.5
	elif arrival == "port" and port == 0:
		var away: Vector3 = station.data["away"]
		pl.position = station.position + away * (float(station.data["mouth"]) + 30.0)
		pl.look_at(pl.position + away, Vector3.UP)
		throttle = 0.4
	elif arrival == "port" and port <= 2:
		var p: Ent = _planets()[port - 1]
		var dir = (station.position - p.position).normalized()
		if port == 2: dir = (Vector3.ZERO - p.position).normalized()
		pl.position = p.position + dir * (p.radius + 35.0)
		pl.look_at(pl.position + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
		throttle = 0.4
	elif arrival == "port":
		for e in ents:
			if e.kind == "base" and int(e.data["index"]) == port - 3:
				var dir = (station.position - e.position).normalized()
				pl.position = e.position + dir * (e.radius + 30.0)
				pl.look_at(pl.position + dir, Vector3.UP)
		throttle = 0.4
	else:
		pl.position = station.position + Vector3(0, 0, 800)
		pl.look_at(station.position, Vector3.UP)
	pl.speed = pl.max_speed * throttle
	pl.vel = pl.fwd() * pl.speed

func _planets() -> Array:
	var out = []
	for e in ents:
		if e.kind == "planet": out.append(e)
	return out

func _build_nav() -> void:
	nav = [station]
	for e in ents:
		if e.kind in ["planet", "belt", "base", "gate", "derelict"]:
			nav.append(e)
		elif e.kind == "hole" and e.visible:
			nav.append(e)
		elif e.kind == "ring" and e.position.distance_to(station.position) < 400:
			nav.append(e)
	nav_i = 0

func nav_target() -> Ent:
	if nav.is_empty(): return null
	nav_i = clampi(nav_i, 0, nav.size() - 1)
	var n: Ent = nav[nav_i]
	if not is_instance_valid(n) or n.dead:
		nav.remove_at(nav_i)
		nav_i = 0
		return nav_target()
	return n

# ================================================================== the story
func _story_system() -> void:
	var st = int(Game.c["story"])
	var s = int(Game.c["system"])
	if st == 2 and s == Data.sys_by_key("BARNARDS STAR"):
		for e in ents:
			if e.kind == "belt":
				var d = _ent("derelict", "THE LAZARUS")
				d.model = "lazarus"
				d.position = e.position + Vector3(60, 10, 0)
				d.add_child(Models.make("lazarus"))
				d.radius = Models.radius("hauler") * 2.0
				d.spin = Vector3(0.12, 0.08, 0)
				d.big = true
				say("SCANNER: A DRIFTING SHIP IN THE BARNARD DRIFT", UI.CYAN)
	elif st == 4 and s == Data.sys_by_key("WOLF 359"):
		var nf = spawn_ship("nightfall", station.position + Vector3(180, 80, 600))
		nf.hostile = true
		nf.data["story"] = "scene_vex"
		nf.label = "NIGHTFALL"
		nav.append(nf)
		say("SCANNER: A BIG SHIP NEAR THE STATION", UI.RED)
		_radio("VEX MORROW: YOU WILL DIE LIKE PETE!")
	elif st == 6 and s == Data.sys_by_key("TAU CETI"):
		var ms = spawn_ship("mothership", station.position + Vector3(-280, 120, 800))
		ms.hostile = true
		ms.data["story"] = "scene_end"
		nav.append(ms)
		say("ALERT: ALIEN SIGNAL NEAR THE STATION", UI.RED)

func _spawn_wings() -> void:
	var slot = 0
	for hw in Game.wing_count():
		var w = spawn_ship("falcon", pl.position + pl.global_transform.basis.x * (30 + hw * 12) + Vector3(0, hw * 6, 0))
		_make_wing(w, slot); slot += 1
		w.data["hired"] = true
		w.label = "WINGMAN %d" % (hw + 1)
	if Game.wing_count() > 0:
		_radio("WINGMEN: FORMING UP ON YOU, BOSS")
	var st = int(Game.c["story"])
	var s = int(Game.c["system"])
	if st == 2 and s == Data.sys_by_key("BARNARDS STAR"):
		var v = spawn_ship("falcon", pl.position - pl.global_transform.basis.x * 30)
		_make_wing(v, slot); slot += 1
		v.label = "DR VARGA"
		_radio("VARGA: I GOT YOUR BACK, KID")
	if (st == 4 and s == Data.sys_by_key("WOLF 359")) or (st == 6 and s == Data.sys_by_key("TAU CETI")):
		for k in 2:
			var n = spawn_ship("lancer", pl.position + pl.global_transform.basis.x * (40 + k * 20) + Vector3(0, 10, 0))
			_make_wing(n, slot); slot += 1
		_radio("NAVY: WINGMEN FORMING UP ON YOU")

func _make_wing(w: Ent, slot: int) -> void:
	w.role = Data.R_WING
	w.hostile = false
	w.wing_slot = slot
	w.label = "WINGMAN"

func _contract_arrival() -> void:
	var k: Dictionary = Game.c["contract"]
	if k.is_empty() or int(k["dest"]) != int(Game.c["system"]): return
	var t = int(k["type"])
	if t == 3 and int(k["done"]) < int(k["amt"]):
		for i in int(k["amt"]) - int(k["done"]):
			var p = spawn_ship("talon" if i % 2 == 0 else "corsair", pl.position + _rand_dir() * 1400)
			p.hostile = true
			p.provoked = true
		say("THE PIRATES YOU HUNT ARE HERE!", UI.RED)
	elif t == 5 and int(k["done"]) < int(k["amt"]):
		for i in int(k["amt"]) - int(k["done"]):
			var p = spawn_ship("kharr", pl.position + _rand_dir() * 1500)
			p.hostile = true
		say("THE KHARR SCOUTS ARE HERE!", UI.RED)
	elif t in [1, 2]:
		say("CONTRACT: DOCK AT %s TO FINISH IT" % sysd["station"], UI.CYAN)

func resume_after_scene(msg: String) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN if Game.opt["mouse"] else Input.MOUSE_MODE_HIDDEN
	if msg != "": say(msg, UI.YELLOW)
	Snd.play_music("space")
	match int(Game.c["story"]):
		3:
			if int(Game.c["system"]) == Data.sys_by_key("BARNARDS STAR"):
				for i in 3:
					var p = spawn_ship("talon", pl.position + _rand_dir() * 700)
					p.hostile = true; p.provoked = true
				say("WARNING: BLACK NOVA FIGHTERS INBOUND!", UI.RED)
				Snd.play("alarm")
		7:
			say("FREE PLAY: TAKE CONTRACTS, REACH ELITE", UI.CYAN)

func _rand_dir() -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)).normalized()

# ================================================================== ships
func spawn_ship(type: String, pos: Vector3) -> Ent:
	var d: Dictionary = Data.NPC[type]
	var e = _ent("ship", d["name"])
	e.def = d
	e.model = d["model"]
	e.role = int(d["role"])
	e.hull = float(d["hull"]); e.max_hull = e.hull
	e.shield = e.hull * 0.35
	e.max_speed = float(d["speed"]) * 1.7
	e.turn = float(d["turn"]) / 1000.0 * 1.6
	e.radius = Models.radius(e.model)
	e.position = pos
	e.add_child(Models.make(e.model))
	var col = {Data.R_PIRATE: Color(1, 0.45, 0.2), Data.R_POLICE: Color(0.4, 0.6, 1), Data.R_TRADER: Color(0.4, 0.75, 1), Data.R_ALIEN: Color(0.5, 1, 0.3), Data.R_BOSS: Color(1, 0.2, 0.2), Data.R_MOTHER: Color(0.5, 1, 0.3)}.get(e.role, Color(0.4, 0.75, 1))
	e.engine = _engine_glow(e, col)
	_trail(e, col, e.radius * 0.35)
	if pl and pl.position.distance_to(pos) > 1.0: e.look_at(pl.position, Vector3.UP)
	e.speed = e.max_speed * 0.6
	e.fire_t = randf_range(0.5, 2.0)
	if e.role == Data.R_PIRATE:
		e.hostile = not Game.pirates_friendly()
	elif e.role in [Data.R_ALIEN, Data.R_BOSS, Data.R_MOTHER]:
		e.hostile = true
	elif e.role == Data.R_POLICE:
		e.hostile = Game.navy_angry()
	if e.role == Data.R_TRADER:
		var dests = []
		for x in ents:
			if x.kind in ["gate", "station"]: dests.append(x)
		e.target = dests[randi() % dests.size()] if dests.size() > 0 else station
	return e

func _spawn_traffic(dt: float) -> void:
	spawn_t -= dt
	if spawn_t > 0: return
	var gov = int(sysd["gov"])
	spawn_t = randf_range(14.0, 28.0) * (0.7 if gov <= 1 else 1.0)
	var count = 0
	for e in ents:
		if e.kind == "ship" and e != pl and e.role != Data.R_WING: count += 1
	if count >= 9 or lane.size() > 0 or jumping > 0: return
	var r = randf()
	var pirate_ch = [0.6, 0.45, 0.3, 0.2, 0.15, 0.12, 0.08, 0.1][gov]
	if demo:
		pirate_ch = 0.0; r = 0.5
	if Game.free_play() and randf() < 0.12 and not demo:
		var k = spawn_ship("kharr", pl.position + _rand_dir() * 1600)
		k.hostile = true
		say("KHARR SCOUT DETECTED!", UI.RED)
	elif r < pirate_ch:
		var n = randi_range(1, 3 if gov <= 1 else 2)
		var c = pl.position + _rand_dir() * 1500
		for i in n:
			var t: String = ["talon", "talon", "corsair", "falcon"][randi() % 4]
			spawn_ship(t, c + _rand_dir() * 60)
		if not Game.pirates_friendly():
			say("PIRATES!", UI.RED)
			Snd.play("alarm", -4)
	elif r < pirate_ch + 0.35:
		var t2: String = "hauler" if randf() < 0.7 else "condor"
		var src: Ent = station
		var gates = []
		for e in ents:
			if e.kind == "gate": gates.append(e)
		if gates.size() > 0 and randf() < 0.6: src = gates[randi() % gates.size()]
		spawn_ship(t2, src.position + _rand_dir() * (src.radius + 40))
	elif gov >= 2:
		var p = spawn_ship("lancer", station.position + _rand_dir() * 200)
		p.data["patrol"] = true

# ================================================================== the main loop
func _physics_process(dt: float) -> void:
	if pl == null: return
	if demo:
		_demo_frame(dt)
		_update_npcs(dt)
		_update_beams(dt)
		_spawn_traffic(dt)
		return
	if cine.size() > 0:
		_cine_frame(dt)
		_update_npcs(dt)
		_update_beams(dt)
		return
	if dead_t >= 0:
		dead_t += dt
		if dead_t > 3.0:
			main.game_over()
		_update_npcs(dt)
		_update_beams(dt)
		return
	Game.c["time"] = float(Game.c.get("time", 0.0)) + dt
	if gate_msg_t > 0: gate_msg_t -= dt
	if jumping > 0:
		jumping -= dt
		flash = clampf(1.0 - absf(jumping - 0.8) / 0.8, 0, 1)
		pl.position += pl.fwd() * 600 * dt
		if jumping <= 0:
			_do_jump()
		return
	flash = maxf(0.0, flash - dt * 1.5)
	if lane.size() > 0:
		_lane_frame(dt)
	else:
		_player_controls(dt)
		_player_move(dt)
	_player_systems(dt)
	_update_npcs(dt)
	_update_beams(dt)
	_check_places()
	_spawn_traffic(dt)
	_story_frame(dt)
	_escort_frame()
	_sounds()

# ------------------------------------------------------------------ controls
func _steer_rate() -> float:
	return [1.0, 0.7, 1.35][int(Game.opt["steer"])]

func _player_controls(dt: float) -> void:
	var vs = get_viewport().get_visible_rect().size
	var turn = 1.5 * _steer_rate() * (0.45 if cruise == 2 else 1.0)
	var yaw = 0.0; var pitch = 0.0; var roll = 0.0
	if Game.opt["mouse"]:
		mouse_pos = get_viewport().get_mouse_position()
		var off = (mouse_pos - vs * 0.5) / (vs.y * 0.42)
		if off.length() > 1.0: off = off.normalized()
		var dz = 0.06
		if absf(off.x) > dz: yaw = -(off.x - signf(off.x) * dz) / (1 - dz)
		if absf(off.y) > dz: pitch = -(off.y - signf(off.y) * dz) / (1 - dz)
	var inv = -1.0 if Game.opt["invert"] else 1.0
	if Input.is_key_pressed(KEY_LEFT): roll += 1.0
	if Input.is_key_pressed(KEY_RIGHT): roll -= 1.0
	if Input.is_key_pressed(KEY_UP): pitch -= 1.0 * inv
	if Input.is_key_pressed(KEY_DOWN): pitch += 1.0 * inv
	if Input.is_key_pressed(KEY_Q): roll += 1.0
	if Input.is_key_pressed(KEY_E): roll -= 1.0
	if Input.is_key_pressed(KEY_A) and not Input.is_key_pressed(KEY_CTRL): yaw += 0.8
	# joystick / gamepad
	if Input.get_connected_joypads().size() > 0:
		var jx = Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		var jy = Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
		var rx = Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		if absf(jx) > 0.15: roll -= jx
		if absf(jy) > 0.15: pitch += jy * inv
		if absf(rx) > 0.15: yaw -= rx
	if absf(roll) > 0.1 or absf(pitch) > 0.3 or absf(yaw) > 0.3:
		if autopilot and (absf(roll) > 0.1 or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_DOWN)):
			autopilot = false; dock_comp = false
			say("AUTOPILOT OFF", UI.GREY)
	if autopilot:
		_autopilot(dt)
		return
	yaw_v = lerpf(yaw_v, yaw * turn, minf(1.0, dt * 6))
	pitch_v = lerpf(pitch_v, pitch * turn, minf(1.0, dt * 6))
	roll_v = lerpf(roll_v, roll * turn * 1.3, minf(1.0, dt * 5))
	pl.rotate_object_local(Vector3.UP, yaw_v * dt)
	pl.rotate_object_local(Vector3.RIGHT, pitch_v * dt)
	pl.rotate_object_local(Vector3.FORWARD, -roll_v * dt)
	pl.orthonormalize()
	if Input.is_key_pressed(KEY_W): throttle = minf(1.0, throttle + dt * 0.6)
	if Input.is_key_pressed(KEY_S): throttle = maxf(0.0, throttle - dt * 0.6)
	# fire
	var fire = Input.is_key_pressed(KEY_SPACE) or (Game.opt["mouse"] and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	if Input.get_connected_joypads().size() > 0 and (Input.is_joy_button_pressed(0, JOY_BUTTON_A) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.5):
		fire = true
	if fire: _fire_laser()

func _steer_to(dir: Vector3, dt: float, rate := 1.6) -> float:
	## turns the player toward dir, returns the angle left
	var f = pl.fwd()
	var ang = f.angle_to(dir)
	if ang < 0.0005: return 0.0
	var axis = f.cross(dir).normalized()
	if axis.length() < 0.5: axis = pl.global_transform.basis.y
	var step = minf(ang, rate * dt)
	pl.global_rotate(axis, step)
	pl.orthonormalize()
	return ang - step

func _player_move(dt: float) -> void:
	var ab = Game.opt["mouse"] and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var target_speed = pl.max_speed * throttle
	if ab: target_speed = pl.max_speed * 1.7
	if cruise == 2: target_speed = CRUISE_SPEED
	if dock_comp: target_speed = minf(target_speed, pl.max_speed * throttle)
	pl.speed = move_toward(pl.speed, target_speed, dt * (220.0 if cruise == 2 else 60.0))
	if engine_kill:
		pl.vel = drift
	else:
		pl.vel = pl.fwd() * pl.speed
	pl.position += pl.vel * dt
	_collide_player(dt)

func _collide_player(dt: float) -> void:
	for e in ents:
		if e == pl or e.dead: continue
		if e.kind in ["gate", "ring", "hole", "belt", "frag", "crate", "mine"]: continue
		if e.kind == "station" and _in_slot(e): continue
		if e.kind == "station" and e.data.has("trident"):
			_collide_boxes(e)
			continue
		var d = pl.position.distance_to(e.position)
		var rr = pl.radius + e.radius * (0.85 if e.kind in ["station", "base"] else 1.0)
		if e.kind == "sun": rr = e.radius * 1.02
		if d < rr:
			var n = (pl.position - e.position).normalized()
			pl.position = e.position + n * rr
			var sp = pl.vel.length()
			if e.kind == "sun":
				damage_player(80.0 * dt * 20, null)
			elif e.kind == "planet":
				damage_player(maxf(10.0, sp * 0.8), null)
				say("YOU HIT THE PLANET - PRESS L TO LAND, SLOWLY", UI.RED)
			else:
				if sp > 5: damage_player(sp * 0.4, null)
				if e.is_ship(): e.hull -= sp * 0.3
			pl.speed *= 0.3
			throttle = minf(throttle, 0.3)
			if cruise > 0: _cruise_off("CRUISE ENGINE OFF")
			drift = n * 5.0

func _collide_boxes(st: Ent) -> void:
	## the Trident Hub: a sphere round the core and rings, and boxes for the arms and the bay
	var lp = st.to_local(pl.position)
	var hit = false
	var rc = 165.0 * Models.TRIDENT_S
	var ring_band = absf(lp.y) < 85.0 * Models.TRIDENT_S and Vector2(lp.x, lp.z).length() < rc
	if ring_band or (lp.length() < 70.0 * Models.TRIDENT_S):
		var n = Vector3(lp.x, 0, lp.z).normalized() if Vector2(lp.x, lp.z).length() > 1 else Vector3(0, signf(lp.y + 0.01), 0)
		var r2 = Vector2(lp.x, lp.z).length()
		if absf(lp.y) > 85.0 * Models.TRIDENT_S - 4.0:
			lp.y = signf(lp.y) * 85.0 * Models.TRIDENT_S
		else:
			lp = Vector3(n.x * rc, lp.y, n.z * rc) if r2 > 50 * Models.TRIDENT_S else lp + Vector3(0, signf(lp.y + 0.01) * 4.0, 0)
		hit = true
	for b in st.data["boxes"]:
		var a: Vector3 = b[0]; var c: Vector3 = b[1]
		var m = 1.5
		if lp.x > a.x - m and lp.x < c.x + m and lp.y > a.y - m and lp.y < c.y + m and lp.z > a.z - m and lp.z < c.z + m:
			# push out along the shortest way
			var d = [lp.x - (a.x - m), (c.x + m) - lp.x, lp.y - (a.y - m), (c.y + m) - lp.y, lp.z - (a.z - m), (c.z + m) - lp.z]
			var k = 0
			for i in 6:
				if d[i] < d[k]: k = i
			match k:
				0: lp.x = a.x - m
				1: lp.x = c.x + m
				2: lp.y = a.y - m
				3: lp.y = c.y + m
				4: lp.z = a.z - m
				5: lp.z = c.z + m
			hit = true
	if hit:
		var sp = pl.vel.length()
		pl.position = st.to_global(lp)
		if sp > 8: damage_player(sp * 0.4, null)
		pl.speed *= 0.3
		throttle = minf(throttle, 0.3)
		if cruise > 0: _cruise_off("CRUISE ENGINE OFF")
		drift = Vector3.ZERO

func _in_slot(st: Ent) -> bool:
	var away: Vector3 = st.data["away"]
	var rel = pl.position - st.position
	var along = rel.dot(away)
	var lat = (rel - away * along).length()
	return lat < float(st.data["slot_r"]) and along > float(st.data["slot_in"]) and along < float(st.data["slot_out"])

# ------------------------------------------------------------------ systems
func _player_systems(dt: float) -> void:
	# heat and shields
	heat = maxf(0.0, heat - dt * 28.0)
	if overheated and heat < 40: overheated = false
	shield_wait -= dt
	if shield_wait <= 0:
		shield = minf(Game.max_shield(), shield + dt * 5.0)
	fire_cd -= dt
	turret_cd -= dt
	hail_t -= dt
	lane_cd -= dt
	# cruise engine
	if cruise == 1:
		cruise_t -= dt
		if _hostile_near(1200):
			_cruise_off("CRUISE DISRUPTED!")
		elif cruise_t <= 0:
			cruise = 2
			say("CRUISE ENGINE ON", UI.CYAN)
			Snd.play("cruise", -2)
	elif cruise == 2:
		fuel_t += dt
		if fuel_t > 5.0:
			fuel_t = 0
			if not Game.dev["fuel"]:
				Game.c["fuel"] = maxi(0, int(Game.c["fuel"]) - 1)
			if int(Game.c["fuel"]) <= 0:
				_cruise_off("NO FUEL FOR THE CRUISE ENGINE")
		if _hostile_near(1200):
			_cruise_off("CRUISE DISRUPTED!")
	# fuel scooping near the sun
	if Game.has_eq(Data.EQ_SCOOPS):
		for e in ents:
			if e.kind == "sun" and pl.position.distance_to(e.position) < e.radius * 1.8 and int(Game.c["fuel"]) < Game.MAX_FUEL:
				fuel_t += dt * 3
				if fuel_t > 1.0:
					fuel_t = 0
					Game.c["fuel"] = int(Game.c["fuel"]) + 1
					say("FUEL SCOOPING", UI.YELLOW)
	# turret
	if int(Game.ship()["turret"]) > 0 and turret_cd <= 0:
		var t = _nearest_hostile(650)
		if t:
			turret_cd = 0.7
			var from = pl.position + pl.global_transform.basis.y * pl.radius * 0.5
			_beam(from, t.position, Color(1, 0.6, 0.2), 0.05)
			_hit(t, 3.0, pl)
			Snd.play("laser", -14, 1.4)
	# tractor beam
	if tractor:
		for e in ents:
			if e.kind in ["crate", "frag"] and not e.dead:
				var d = e.position.distance_to(pl.position)
				if d < 260:
					e.position = e.position.move_toward(pl.position, dt * 55.0)
	# scooping
	for e in ents:
		if e.kind in ["crate", "frag"] and not e.dead and e.position.distance_to(pl.position) < pl.radius + 4.0:
			_scoop(e)
	# missile lock: keep the locked ship valid
	if lock and (not is_instance_valid(lock) or lock.dead): lock = null

func _hostile_near(r: float) -> bool:
	for e in ents:
		if e.is_ship() and e != pl and e.hostile and not e.dead and e.position.distance_to(pl.position) < r:
			return true
	return false

func _nearest_hostile(r: float, from := Vector3.INF) -> Ent:
	if from == Vector3.INF: from = pl.position
	var best: Ent = null; var bd = r
	for e in ents:
		if e.is_ship() and e != pl and e.hostile and not e.dead:
			var d = e.position.distance_to(from)
			if d < bd: bd = d; best = e
	return best

func _cruise_off(msg := "") -> void:
	if cruise == 0: return
	cruise = 0
	pl.speed = minf(pl.speed, pl.max_speed)
	if msg != "": say(msg, UI.RED if "DISRUPT" in msg else UI.GREY)

func _scoop(e: Ent) -> void:
	if not Game.has_eq(Data.EQ_SCOOPS):
		if hail_t <= 0:
			say("YOU NEED FUEL AND CARGO SCOOPS", UI.GREY); hail_t = 3.0
		return
	if e.kind == "crate" and e.data.get("salvage", false):
		var v: int = e.data.get("value", 500)
		Game.pay(v)
		say("SALVAGE SOLD AT ONCE: " + Data.cr(v), UI.YELLOW)
		_remove(e)
		Snd.play("scoop")
		return
	if Game.cargo_free() <= 0:
		if hail_t <= 0:
			say("CARGO HOLD FULL", UI.RED); hail_t = 2.0
		return
	var g: int = e.data.get("good", Data.G_MINERALS)
	Game.c["cargo"][g] += 1
	say(("LOOT: 1T " if e.kind == "crate" else "SCOOPED 1T ") + str(Data.goods[g]["name"]), UI.YELLOW)
	_remove(e)
	Snd.play("scoop")

# ------------------------------------------------------------------ lasers
func _aim_dir() -> Vector3:
	if not Game.opt["mouse"]:
		return pl.fwd()
	var d = cam.project_ray_normal(mouse_pos)
	var f = pl.fwd()
	if d.angle_to(f) > 0.45:
		d = f.slerp(d, 0.45 / d.angle_to(f)).normalized()
	return d

func _fire_laser() -> void:
	if fire_cd > 0 or overheated or cruise == 2: return
	var L: Dictionary = LASERS[int(Game.c["laser"])]
	fire_cd = L["rate"]
	var guns = int(Game.ship()["guns"])
	heat += float(L["heat"]) * (1.0 + 0.3 * (guns - 1))
	if heat >= 100:
		heat = 100; overheated = true
		say("LASER OVERHEATED", UI.RED)
	var dir = _aim_dir()
	var hit = _ray(pl.position, dir, LASER_RANGE, pl)
	var endp: Vector3 = pl.position + dir * LASER_RANGE if hit.is_empty() else hit["pos"]
	var b = pl.global_transform.basis
	for g in guns:
		var off = b.x * (pl.radius * 0.5 * ((g - (guns - 1) / 2.0))) - b.y * pl.radius * 0.15
		if guns == 1: off = -b.y * pl.radius * 0.2
		_beam(pl.position + off + pl.fwd() * pl.radius * 0.4, endp, L["col"], 0.06)
	Snd.play("mlaser" if int(Game.c["laser"]) == 8 else "laser", -8)
	if not hit.is_empty():
		var t: Ent = hit["ent"]
		var dmg = float(L["dmg"]) * guns
		if t.kind == "rock" and int(Game.c["laser"]) == Data.EQ_MINING: dmg *= 4.0
		if t.role == Data.R_MOTHER and int(Game.c["laser"]) != Data.EQ_MILITARY: dmg *= 0.25
		_hit(t, dmg, pl)

func _ray(from: Vector3, dir: Vector3, rng: float, skip: Ent) -> Dictionary:
	var best = {}
	var bt = rng
	for e in ents:
		if e == skip or e.dead: continue
		if not (e.is_ship() or e.kind in ["rock", "missile", "mine", "crate", "station", "base", "derelict"]): continue
		var oc = e.position - from
		var t = oc.dot(dir)
		if t < 0 or t > bt + e.radius: continue
		var dd = (oc - dir * t).length()
		var hr = e.radius * (1.1 if e.is_ship() else 0.9)
		if dd < hr:
			var th = t - sqrt(maxf(0.0, hr * hr - dd * dd))
			if th < bt:
				bt = th
				best = {"ent": e, "pos": from + dir * maxf(th, 0.0)}
	return best

func _beam(a: Vector3, b: Vector3, col: Color, life: float) -> void:
	var mi = MeshInstance3D.new()
	var bm = BoxMesh.new()
	var L = a.distance_to(b)
	if L < 0.01: return
	bm.size = Vector3(0.07, 0.07, L)
	mi.mesh = bm
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 8.0
	m.albedo_color = Color(col.r * 2.0, col.g * 2.0, col.b * 2.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.look_at_from_position(a.lerp(b, 0.5), b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	beams.append([mi, life])

func _update_beams(dt: float) -> void:
	for i in range(beams.size() - 1, -1, -1):
		beams[i][1] -= dt
		if beams[i][1] <= 0:
			if is_instance_valid(beams[i][0]): beams[i][0].queue_free()
			beams.remove_at(i)

func _hit(t: Ent, dmg: float, by: Ent) -> void:
	if t.dead: return
	if t == pl:
		damage_player(dmg, by)
		return
	if t.kind in ["station", "base", "derelict"]:
		if by == pl and t.kind != "derelict":
			Game.c["legal"] = maxi(int(Game.c["legal"]), 1)
			if hail_t <= 0:
				_radio(("%s: CEASE FIRE OR BE DESTROYED!" % t.label))
				hail_t = 3.0
			for e in ents:
				if e.is_ship() and e.role == Data.R_POLICE: e.hostile = true
		return
	var hitp = t.position + (by.position - t.position).normalized() * t.radius if by else t.position
	if t.is_ship() and t.shield > 0:
		t.shield -= dmg
		_bubble(t)
		if t.shield < 0:
			t.hull += t.shield; t.shield = 0
	else:
		t.hull -= dmg
		_spark(hitp)
		if t.is_ship() and t.hull < t.max_hull * 0.4 and not t.has_meta("smoke"):
			t.set_meta("smoke", true)
			_smoke(t)
	if t.is_ship() and by == pl and not t.hostile and t.role != Data.R_WING:
		t.hostile = true; t.provoked = true
		if t.role == Data.R_POLICE:
			Game.c["legal"] = maxi(int(Game.c["legal"]), 1)
			say("YOU ARE AN OFFENDER NOW", UI.RED)
			for e in ents:
				if e.is_ship() and e.role == Data.R_POLICE: e.hostile = true
		elif t.role == Data.R_TRADER:
			Game.c["legal"] = maxi(int(Game.c["legal"]), 1)
	if t.is_ship() and by and by != pl and t.role != Data.R_WING:
		t.target = by
	if t.hull <= 0:
		_destroy(t, by)

func damage_player(dmg: float, by: Ent) -> void:
	if Game.dev["god"] or dead_t >= 0 or cine.size() > 0: return
	dmg *= Game.diff_mul()
	shield_wait = 2.5
	last_hit_by = by
	shake = maxf(shake, clampf(dmg / 30.0, 0.1, 0.6))
	if shield > 0:
		shield -= dmg
		Snd.play("shield_hit", -6, randf_range(0.9, 1.1))
		hit_flash = Color(0.3, 0.6, 1.0, 0.35)
		if shield < Game.max_shield() * 0.25 and shield + dmg >= Game.max_shield() * 0.25:
			Snd.play("warn_shield", -6); say("SHIELDS LOW!", UI.RED)
		if shield < 0:
			Game.c["hull"] = int(Game.c["hull"]) + int(shield)
			shield = 0
	else:
		Game.c["hull"] = int(Game.c["hull"]) - int(ceil(dmg))
		Snd.play("hull_hit", -3, randf_range(0.9, 1.1))
		hit_flash = Color(1.0, 0.15, 0.1, 0.45)
		if int(Game.c["hull"]) < Game.max_hull() * 0.3:
			Snd.play("warn_hull", -8)
	if int(Game.c["hull"]) <= 0:
		Game.c["hull"] = 0
		_player_dies()

func _player_dies() -> void:
	dead_t = 0.0
	_explode(pl.position, 3.0, true)
	pl.get_node("body").visible = false
	cam.position = Vector3(0, 6, 25)
	say("YOUR SHIP IS DESTROYED - GAME OVER", UI.RED)
	Snd.stop_loops()

func _destroy(t: Ent, by: Ent) -> void:
	if t.dead: return
	t.dead = true
	var big = t.role in [Data.R_BOSS, Data.R_MOTHER]
	_explode(t.position, t.radius * (1.5 if big else 1.0), big)
	if t.kind == "rock":
		var n = randi_range(2, 4)
		for i in n:
			var f = _ent("frag", "ROCK")
			f.position = t.position + _rand_dir() * t.radius * 0.5
			f.vel = _rand_dir() * randf_range(2, 8)
			f.radius = 1.6
			var m = Models.make("fragment")
			f.add_child(m)
			f.spin = _rand_dir()
			var plat: bool = t.data.get("plat", false) and int(Game.c["laser"]) == Data.EQ_MINING and randf() < 0.5
			f.data = {"good": Data.G_PLATINUM if plat else Data.G_MINERALS}
			f.label = "PLATINUM" if plat else "MINERALS"
	if t.is_ship():
		if by == pl or (by and by.role == Data.R_WING):
			_ship_killed(t, by == pl)
		if t == escort:
			escort = null
			say(Game.escort_done(false), UI.RED)
		if t.role == Data.R_WING:
			_radio("WINGMAN DOWN! WE LOST HIM")
			if t.data.get("hired", false): Game.c["wing"] = maxi(0, Game.wing_count() - 1)
		# loot
		if int(t.def.get("cargo", 0)) > 0 and randf() < float(t.def["cargo"]) / 100.0:
			for i in randi_range(1, 2):
				var cr = _ent("crate", "CARGO CANISTER")
				cr.position = t.position + _rand_dir() * 2
				cr.vel = _rand_dir() * 3
				cr.radius = 1.8
				cr.add_child(Models.make("crate"))
				cr.spin = _rand_dir() * 0.5
				if randf() < 0.3:
					cr.data = {"salvage": true, "value": randi_range(200, 1500)}
					cr.label = "SALVAGE"
				else:
					cr.data = {"good": randi_range(0, 9)}
		if t.data.has("story"):
			story_delay = 2.0
			story_next = t.data["story"]
	if t == lock: lock = null
	_remove(t, 0.05)

func _ship_killed(t: Ent, by_player: bool) -> void:
	if by_player:
		Game.c["kills"] = int(Game.c["kills"]) + 1
		var b: int = int(t.def.get("bounty", 0)) * 10
		if b > 0 and t.role != Data.R_POLICE and t.role != Data.R_TRADER:
			Game.pay(b)
			say("BOUNTY " + Data.cr(b), UI.YELLOW)
		var old_rank = Data.rank_of(int(Game.c["kills"]) - 1)
		if Game.rank() > old_rank:
			say("RIGHT ON, COMMANDER! RANK: " + Data.RANK_NAMES[Game.rank()], UI.GREEN)
		var m = Game.check_elite()
		if m != "": say(m, UI.GREEN)
	else:
		_radio("WINGMAN: SPLASH ONE!")
	Game.rep_kill(t.role)
	var cm = Game.contract_kill(t.role)
	if cm != "": say(cm, UI.CYAN)

func _remove(e: Ent, delay := 0.0) -> void:
	e.dead = true
	ents.erase(e)
	if nav.has(e): nav.erase(e)
	if delay > 0:
		get_tree().create_timer(delay, false).timeout.connect(func(): if is_instance_valid(e): e.queue_free())
	else:
		e.queue_free()

# ------------------------------------------------------------------ effects
func _explode(p: Vector3, size: float, big := false) -> void:
	var ps = CPUParticles3D.new()
	ps.one_shot = true
	ps.amount = 70 if big else 40
	ps.lifetime = 1.6 if big else 1.0
	ps.explosiveness = 0.95
	ps.direction = Vector3(0, 0, 1)
	ps.spread = 180
	ps.gravity = Vector3.ZERO
	ps.initial_velocity_min = size * 2.0
	ps.initial_velocity_max = size * 9.0
	ps.damping_min = size * 2; ps.damping_max = size * 4
	ps.scale_amount_min = 0.6; ps.scale_amount_max = 1.8
	var q = QuadMesh.new(); q.size = Vector2(size * 0.9, size * 0.9)
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _spark_tex()
	q.material = m
	ps.mesh = q
	var g = Gradient.new()
	g.set_color(0, Color(2.5, 2.0, 1.2, 1))
	g.set_color(1, Color(0.6, 0.15, 0.05, 0))
	g.add_point(0.3, Color(2.0, 0.9, 0.3, 0.9))
	ps.color_ramp = g
	ps.position = p
	add_child(ps)
	ps.emitting = true
	var lt = OmniLight3D.new()
	lt.light_color = Color(1, 0.6, 0.3)
	lt.light_energy = 8.0
	lt.omni_range = size * 25
	lt.position = p
	add_child(lt)
	var tw = create_tween()
	tw.tween_property(lt, "light_energy", 0.0, 0.8)
	tw.tween_callback(lt.queue_free)
	get_tree().create_timer(2.5, false).timeout.connect(ps.queue_free)
	Snd.play3d(self, "bigboom" if big else "boom", p, 6.0 if big else 2.0, randf_range(0.85, 1.1), size)
	_debris(p, size, big)
	if pl and p.distance_to(pl.position) < 120: shake = maxf(shake, 0.6 if big else 0.3)

static var _stex: Texture2D
func _spark_tex() -> Texture2D:
	if _stex: return _stex
	var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d = Vector2(x - 31.5, y - 31.5).length() / 32.0
			var a = clampf(1.0 - d, 0, 1)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_stex = ImageTexture.create_from_image(img)
	return _stex

func _spark(p: Vector3) -> void:
	var ps = CPUParticles3D.new()
	ps.one_shot = true; ps.amount = 10; ps.lifetime = 0.35; ps.explosiveness = 1.0
	ps.spread = 180; ps.gravity = Vector3.ZERO
	ps.initial_velocity_min = 4; ps.initial_velocity_max = 14
	var q = QuadMesh.new(); q.size = Vector2(0.5, 0.5)
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(2.0, 1.5, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _spark_tex()
	q.material = m
	ps.mesh = q
	ps.position = p
	add_child(ps)
	ps.emitting = true
	get_tree().create_timer(1.0, false).timeout.connect(ps.queue_free)

# ================================================================== NPCs
func _update_npcs(dt: float) -> void:
	for e in ents.duplicate():
		if not is_instance_valid(e) or e.dead: continue
		e.age += dt
		if e.spin != Vector3.ZERO:
			e.rotate_object_local(Vector3.UP, e.spin.y * dt)
			e.rotate_object_local(Vector3.RIGHT, e.spin.x * dt)
		if e.kind == "planet" and e.has_meta("clouds"):
			e.get_meta("clouds").rotate_y(dt * 0.003)
		match e.kind:
			"ship":
				if e != pl: _ship_ai(e, dt)
			"missile":
				_missile_frame(e, dt)
			"mine":
				_mine_frame(e, dt)
			"frag", "crate":
				e.position += e.vel * dt
				e.vel *= (1.0 - dt * 0.2)
				if e.age > 240 or e.position.distance_to(pl.position) > 6000: _remove(e)
		if e.is_ship() and e != pl and not e.big and e.role != Data.R_WING and not e.data.has("story"):
			if e.position.distance_to(pl.position) > 7000:
				_remove(e)
	if station:
		if station.data.has("trident"):
			var body = station.get_child(0).get_child(0)
			var ru = body.get_node_or_null("ring_up"); var rd = body.get_node_or_null("ring_down")
			if ru: ru.rotate_y(dt * 0.05)
			if rd: rd.rotate_y(-dt * 0.04)
			var on = fmod(Game.c.get("time", 0.0), 1.6) < 0.25
			for b in body.get_children():
				if b.name.begins_with("beacon"): b.visible = on
		else:
			station.rotate_object_local(Vector3.FORWARD, dt * 0.12)

func _ship_ai(e: Ent, dt: float) -> void:
	if e.stun > 0:
		e.stun -= dt
		e.speed = move_toward(e.speed, 0, dt * 40)
		e.position += e.fwd() * e.speed * dt
		return
	var goal = Vector3.ZERO
	var want_speed = e.max_speed
	var tgt: Ent = null
	match e.role:
		Data.R_WING:
			if wing_mode == "attack":
				var wt = lock if lock else nav_target()
				tgt = wt if (wt and wt.is_ship() and wt != pl and not wt.dead) else _nearest_hostile(1500, e.position)
			elif wing_mode == "free":
				tgt = _nearest_hostile(3000, e.position)
			else:
				tgt = _nearest_hostile(700, pl.position)
			if tgt == null:
				var b = pl.global_transform.basis
				var side = -1.0 if e.wing_slot % 2 == 0 else 1.0
				goal = pl.position + b.x * side * (18 + 12 * (e.wing_slot / 2)) + b.z * (14 + 8 * e.wing_slot) + b.y * 4
				var d = e.position.distance_to(goal)
				want_speed = clampf(pl.vel.length() + d * 0.8, 0, maxf(e.max_speed, pl.vel.length() * 1.2))
				if lane.size() > 0 or cruise == 2:
					e.position = e.position.lerp(goal, minf(1.0, dt * 3))
					e.global_transform.basis = pl.global_transform.basis
					return
		Data.R_TRADER:
			if e.provoked:
				goal = e.position + (e.position - pl.position).normalized() * 100
			elif is_instance_valid(e.target):
				goal = e.target.position
				if e == escort: want_speed = e.max_speed * 0.8
				if e.position.distance_to(goal) < e.target.radius + 30:
					if e == escort:
						escort = null
						say(Game.escort_done(true), UI.GREEN)
						Snd.play("cash")
					_remove(e); return
		Data.R_POLICE:
			if e.hostile and dead_t < 0:
				tgt = pl
			else:
				tgt = _nearest_hostile(1200, e.position)
				if tgt == null:
					goal = station.position + Vector3(cos(e.age * 0.1 + e.get_instance_id()), 0.2, sin(e.age * 0.1 + e.get_instance_id())) * 300
					want_speed = e.max_speed * 0.5
		_:
			if e.hostile and dead_t < 0:
				tgt = e.target if (is_instance_valid(e.target) and not e.target.dead) else pl
			else:
				goal = e.position + e.fwd() * 100 + Vector3(sin(e.age * 0.3), 0, cos(e.age * 0.3)) * 50
				want_speed = e.max_speed * 0.6
	if tgt:
		var to = tgt.position - e.position
		var dist = to.length()
		if e.role == Data.R_MOTHER:
			goal = e.position + e.fwd() * 100 + Vector3(0, 0, 1)
			want_speed = e.max_speed
			kharr_launch -= dt
			if kharr_launch <= 0 and dist < 4000:
				kharr_launch = 12.0
				var k = spawn_ship("kharr", e.position + _rand_dir() * e.radius * 1.2)
				k.hostile = true
				say("THE MOTHERSHIP LAUNCHES FIGHTERS!", UI.RED)
		elif e.hull < e.max_hull * 0.2 and e.role == Data.R_PIRATE and randf() < 0.002:
			e.hostile = false
			e.provoked = false
		else:
			# attack runs: close in, pass, turn back
			if dist > 120:
				goal = tgt.position + tgt.vel * clampf(dist / 300.0, 0, 1.5)
			else:
				goal = e.position + (e.position - tgt.position).normalized() * 200 + e.global_transform.basis.y * 60
			want_speed = e.max_speed
		# fire
		e.fire_t -= dt
		var laser = float(e.def.get("laser", 0))
		var reach = 750.0 if e.role != Data.R_MOTHER else 1400.0
		if laser > 0 and dist < reach and e.fire_t <= 0:
			var aim = e.fwd().angle_to(to)
			if aim < 0.22 or e.role == Data.R_MOTHER:
				e.fire_t = randf_range(0.45, 0.9) if e.role != Data.R_MOTHER else 0.6
				var col = Color(1.0, 0.45, 0.15)
				if e.role in [Data.R_ALIEN, Data.R_MOTHER]: col = Color(0.4, 1.0, 0.3)
				if e.role == Data.R_POLICE or e.role == Data.R_WING: col = Color(0.4, 0.6, 1.0)
				var chance = clampf(0.85 - dist / 1100.0 - (tgt.vel.length() / 400.0), 0.12, 0.85) * (Game.diff_mul() if tgt == pl else 1.0)
				var endp = tgt.position + _rand_dir() * (0.0 if randf() < chance else tgt.radius * 3)
				var st0 = e.position + e.fwd() * e.radius
				if tgt == pl:
					endp = st0.lerp(endp, clampf(1.0 - 6.0 / maxf(st0.distance_to(endp), 6.0), 0.0, 1.0))
				_beam(st0, endp, col, 0.06)
				if randf() < chance:
					_hit(tgt, laser * 1.1, e)
				Snd.play3d(self, "elaser", st0, -2.0, randf_range(0.9, 1.1))
		# missiles
		if e.role in [Data.R_PIRATE, Data.R_BOSS] and tgt == pl and dist < 1200 and int(e.def["hull"]) >= 90 and randf() < dt * 0.04:
			_launch_missile(e, pl)
	if goal == Vector3.ZERO and tgt == null:
		goal = e.position + e.fwd() * 100
	var dir = (goal - e.position)
	if dir.length() > 0.01:
		dir = dir.normalized()
		var f = e.fwd()
		var ang = f.angle_to(dir)
		if ang > 0.001:
			var axis = f.cross(dir)
			if axis.length() < 0.001: axis = e.global_transform.basis.y
			e.global_rotate(axis.normalized(), minf(ang, e.turn * dt))
			e.orthonormalize()
	e.speed = move_toward(e.speed, want_speed, dt * 40)
	e.position += e.fwd() * e.speed * dt
	if e.engine: e.engine.scale = Vector3.ONE * (0.5 + e.speed / maxf(1.0, e.max_speed))
	# keep out of big things
	for b in [station]:
		var d2 = e.position.distance_to(b.position)
		if d2 < b.radius + e.radius:
			e.position = b.position + (e.position - b.position).normalized() * (b.radius + e.radius)

# ------------------------------------------------------------------ missiles and mines
func _launch_missile(from: Ent, to: Ent) -> void:
	var m = _ent("missile", "MISSILE")
	m.position = from.position + from.fwd() * (from.radius + 1)
	m.global_transform.basis = from.global_transform.basis
	m.add_child(Models.make("missile"))
	m.radius = 1.0
	m.speed = 140.0
	m.turn = 2.2
	m.target = to
	m.data = {"owner": from}
	m.engine = _engine_glow(m, Color(1, 0.7, 0.3))
	_trail(m, Color(1.0, 0.7, 0.4), 0.5)
	Snd.play3d(self, "missile", m.position, 0.0)
	if to == pl:
		say("INCOMING MISSILE!", UI.RED)
		Snd.play("alarm", -6)

func _missile_frame(m: Ent, dt: float) -> void:
	if not is_instance_valid(m.target) or m.target.dead or m.age > 18:
		_explode(m.position, 1.5); _remove(m); return
	var to = m.target.position - m.position
	var f = m.fwd()
	var ang = f.angle_to(to)
	if ang > 0.001:
		var ax = f.cross(to)
		if ax.length() > 0.0001: m.global_rotate(ax.normalized(), minf(ang, m.turn * dt))
	m.position += m.fwd() * m.speed * dt
	if to.length() < m.target.radius + 2:
		var owner = m.data.get("owner")
		_hit(m.target, 150.0 if m.target != pl else 45.0, owner if is_instance_valid(owner) else null)
		_explode(m.position, 2.5)
		_remove(m)

func _mine_frame(m: Ent, dt: float) -> void:
	if m.age < 2.0: return
	if m.age > 120: _explode(m.position, 2); _remove(m); return
	for e in ents:
		if e.is_ship() and e != pl and e.hostile and not e.dead and e.position.distance_to(m.position) < 28:
			_explode(m.position, 4, true)
			for x in ents.duplicate():
				if x.is_ship() and x != pl and not x.dead and x.position.distance_to(m.position) < 45:
					_hit(x, 80, pl)
			_remove(m)
			return

# ================================================================== places
func _check_places() -> void:
	var prev: Vector3 = pl.get_meta("prev", pl.position)
	pl.set_meta("prev", pl.position)
	for e in ents:
		if e.dead: continue
		match e.kind:
			"gate":
				if _crossed(e, prev, 50.0):
					_start_jump(int(e.data["link"]))
					return
			"hole":
				if pl.position.distance_to(e.position) < 45.0:
					if Game.learn_hole(int(e.data["link"])):
						say("A JUMP HOLE! IT IS ON YOUR STAR CHART NOW", UI.YELLOW)
					_start_jump(int(e.data["link"]))
					return
			"ring":
				if lane.is_empty() and lane_cd <= 0 and _crossed(e, prev, 20.0):
					_enter_lane(e)
					return
			"station":
				if _in_slot(e):
					var away: Vector3 = e.data["away"]
					var along = (pl.position - e.position).dot(away)
					if along < float(e.data["dock_at"]):
						if pl.vel.length() < pl.max_speed * 0.55 or dock_comp:
							_dock(0)
							return
						else:
							damage_player(20, null)
							pl.position = e.position + away * (float(e.data["mouth"]) + 10.0)
							pl.speed = 5
							say("TOO FAST - DOCK SLOWLY!", UI.RED)
			"derelict":
				if pl.position.distance_to(e.position) < e.radius + 45 and int(Game.c["story"]) == 2 and not Game.DEMO:
					e.kind = "derelict_done"
					main.play_scene("scene_lazarus", func(): pass)
					return
	# a hole you do not know yet is found by flying near it
	for e in ents:
		if e.kind == "hole" and not e.visible and pl.position.distance_to(e.position) < 600:
			e.visible = true
			if not nav.has(e): nav.append(e)
			say("UNKNOWN SIGNAL: A JUMP HOLE!", UI.YELLOW)

func _crossed(e: Ent, prev: Vector3, r: float) -> bool:
	var n: Vector3 = -e.global_transform.basis.z
	var a = (prev - e.position).dot(n)
	var b = (pl.position - e.position).dot(n)
	if (a < 0) == (b < 0): return false
	var t = a / (a - b) if absf(a - b) > 0.0001 else 0.0
	var p = prev.lerp(pl.position, t)
	return p.distance_to(e.position) < r

func _start_jump(link: int) -> void:
	if jumping > 0: return
	if not Game.demo_allows(int(Data.links[link]["dst"])):
		if gate_msg_t <= 0.0:
			say("DEMO: THIS GATE OPENS IN THE FULL GAME", UI.YELLOW)
			Snd.play("error")
		gate_msg_t = 3.0
		return
	jumping = 1.6
	jump_link = link
	autopilot = false; dock_comp = false
	_cruise_off()
	Snd.play("gate")
	_make_tunnel()
	say("JUMP SEQUENCE STARTED", UI.CYAN)

func _do_jump() -> void:
	if is_instance_valid(escort) and not escort.dead:
		say(Game.escort_done(false), UI.RED)
		escort = null
	var l: Dictionary = Data.links[jump_link]
	var dest = int(l["dst"])
	Game.c["hull"] = int(Game.c["hull"])
	var msgs2 = Game.arrived(dest)
	var link = jump_link
	if is_instance_valid(tunnel): tunnel.queue_free()
	start("gate", 0, link)
	flash = 1.0
	say("WELCOME TO " + str(sysd["name"]), UI.CYAN)
	for m in msgs2: _radio(m)
	# continue a course
	if int(Game.c["target"]) != dest and Game.has_meta("course"):
		_course(false)

func dev_jump() -> void:
	var t = int(Game.c["target"])
	if t == int(Game.c["system"]): return
	Game.arrived(t)
	var r = Data.route(int(Game.c["system"]), t, Game.c["holes"])
	start("port", 0)
	say("TELEPORTED", UI.YELLOW)

func _enter_lane(r: Ent) -> void:
	var to: Ent = r.data["to"]
	var a = r.position; var b = to.position
	# must fly along the lane direction (either way)
	if pl.vel.length() < 1: return
	lane = {"a": a, "b": b, "t": 0.0, "len": a.distance_to(b), "disrupt": -1.0, "to": to}
	if int(sysd["gov"]) <= 1 and randf() < 0.35:
		lane["disrupt"] = randf_range(0.3, 0.7)
	autopilot = false; dock_comp = false
	_cruise_off()
	pl.look_at(pl.position + (b - a).normalized(), Vector3.UP)
	say("TRADE LANE ENGAGED", UI.CYAN)
	Snd.play("cruise")

func _lane_frame(dt: float) -> void:
	lane["t"] = float(lane["t"]) + dt * LANE_SPEED / float(lane["len"])
	var t: float = lane["t"]
	var a: Vector3 = lane["a"]; var b: Vector3 = lane["b"]
	pl.position = a.lerp(b, minf(t, 1.0))
	pl.vel = (b - a).normalized() * LANE_SPEED
	pl.speed = LANE_SPEED
	if float(lane["disrupt"]) > 0 and t >= float(lane["disrupt"]):
		lane = {}
		pl.speed = pl.max_speed * 0.3
		throttle = 0.3
		say("LANE DISRUPTED - PIRATES!", UI.RED)
		pl.set_meta("prev", pl.position)
		lane_cd = 2.0
		Snd.play("alarm")
		for i in randi_range(2, 3):
			var p = spawn_ship("talon" if i < 2 else "corsair", pl.position + _rand_dir() * 250 + pl.fwd() * 200)
			p.hostile = true; p.provoked = true
		return
	if t >= 1.0:
		lane = {}
		pl.position = b + (b - a).normalized() * 30
		pl.speed = pl.max_speed * 0.5
		throttle = 0.5
		say("TRADE LANE: YOU HAVE ARRIVED", UI.CYAN)
		pl.set_meta("prev", pl.position)
		lane_cd = 2.0

func _dock(port: int) -> void:
	Game.c["hull"] = int(Game.c["hull"])
	if cine.size() > 0 and str(cine["kind"]).begins_with("in_"): return
	var kind = "in_station" if port == 0 else ("in_planet" if port <= 2 else "in_base")
	_begin_cine(kind, port)

func _finish_dock(port: int) -> void:
	Snd.stop_loops()
	main.dock(port)

# ------------------------------------------------------------------ autopilot
func _autopilot(dt: float) -> void:
	var t = auto_target
	if not is_instance_valid(t) or t.dead:
		autopilot = false; dock_comp = false
		return
	var goal = t.position
	var stop = 0.0
	match t.kind:
		"station":
			var away: Vector3 = t.data["away"]
			var appr = t.position + away * (float(t.data["mouth"]) + 110.0)
			if dock_comp:
				var rel = pl.position - t.position
				var on_axis = (rel - away * rel.dot(away)).length() < 5 and rel.dot(away) > float(t.data["mouth"]) * 0.6
				goal = t.position if (pl.position.distance_to(appr) < 25 or on_axis) else appr
			else:
				goal = appr; stop = 10
		"gate", "ring":
			var n: Vector3 = -t.global_transform.basis.z
			var front = t.position - n * 120
			if (pl.position - t.position).dot(n) > 0:
				n = -n; front = t.position - n * 120
			var lat = (pl.position - t.position) - n * (pl.position - t.position).dot(n)
			goal = t.position if (pl.position.distance_to(front) < 40 or lat.length() < 15) else front
		"planet":
			stop = t.radius + 80
		"base":
			stop = t.radius + 60
		"hole":
			goal = t.position
		_:
			stop = t.radius + 50
	var to = goal - pl.position
	var dist = to.length()
	var left = _steer_to(to.normalized(), dt, 1.5)
	var dist_stop = dist - stop
	if dist_stop < 10 and stop > 0:
		throttle = 0.0
		pl.speed = move_toward(pl.speed, 0, dt * 40)
		autopilot = false
		say("AUTOPILOT: ARRIVED", UI.CYAN)
		_cruise_off()
		if t.kind == "base": _request_dock(t)
		return
	if dist_stop > 1600 and left < 0.15 and cruise == 0 and int(Game.c["fuel"]) > 0 and not _hostile_near(1200):
		_toggle_cruise()
	if dist_stop < 900 and cruise > 0:
		_cruise_off()
	throttle = clampf(dist_stop / 200.0, 0.15, 1.0)
	if dock_comp and dist < 60: throttle = 0.35
	if left > 0.6: throttle = minf(throttle, 0.3)

func _start_autopilot() -> void:
	var t = nav_target()
	if t == null:
		say("AUTOPILOT: CHOOSE A GATE, LANE OR BASE", UI.GREY); return
	if t.kind == "base" and pl.position.distance_to(t.position) < t.radius + 700:
		_request_dock(t); return
	if t.kind == "station" and pl.position.distance_to(t.position) < 2500:
		if Game.has_eq(Data.EQ_DOCKCOMP):
			dock_comp = true
			say("DOCKING COMPUTER ON", UI.CYAN)
			Snd.play_music("dock")
		else:
			say("NO DOCKING COMPUTER FITTED - FLY SLOWLY INTO THE LIT SLOT", UI.GREY)
			return
	autopilot = true
	auto_target = t
	engine_kill = false
	if not dock_comp: say("AUTOPILOT ON - STEER TO TAKE OVER", UI.CYAN)

func _request_dock(b: Ent) -> void:
	var ok = true
	match str(b.data["kind"]):
		"battleship": ok = Game.rep(Data.FAC_NAVY) >= 0 and int(Game.c["legal"]) == 0
		"pirbase": ok = Game.rep(Data.FAC_NOVA) > -10
	if ok:
		_radio(b.label + ": DOCKING GRANTED - WELCOME")
		Snd.play("beep")
		var idx = int(b.data["index"])
		_dock(3 + idx)
	else:
		_radio(b.label + ": DOCKING DENIED - GO AWAY!")
		Snd.play("error")

func _toggle_cruise() -> void:
	if cruise > 0:
		_cruise_off("CRUISE ENGINE OFF"); return
	if int(Game.c["fuel"]) <= 0:
		say("NO FUEL FOR THE CRUISE ENGINE", UI.RED); return
	if _hostile_near(1200):
		say("CRUISE DISRUPTED!", UI.RED); return
	cruise = 1
	cruise_t = 3.0
	engine_kill = false
	say("CRUISE ENGINE CHARGING...", UI.CYAN)
	Snd.play("charge", -4)

func _course(announce := true) -> void:
	var here = int(Game.c["system"])
	var tgt = int(Game.c["target"])
	if tgt == here:
		if announce: say("YOU ARE AT THE TARGET STAR", UI.GREY)
		return
	var r = Data.route(here, tgt, Game.c["holes"])
	if r.size() == 1 and int(r[0]) < 0:
		say("NO KNOWN ROUTE TO THAT STAR", UI.RED); return
	Game.set_meta("course", tgt)
	var first: int = r[0]
	for i in nav.size():
		var e: Ent = nav[i]
		if e.kind in ["gate", "hole"] and int(e.data["link"]) == first:
			nav_i = i
	say("COURSE SET: %s, %d %s - FOLLOW N" % [Data.systems[tgt]["name"], r.size(), "JUMP" if r.size() == 1 else "JUMPS"], UI.CYAN)

# ------------------------------------------------------------------ the story in flight
func _story_frame(dt: float) -> void:
	if story_delay > 0:
		story_delay -= dt
		if story_delay <= 0 and story_next != "":
			var n = story_next
			story_next = ""
			main.play_scene(n, func(): pass)

func _sounds() -> void:
	var sp = pl.vel.length()
	Snd.loop("engine", true, -18 + throttle * 6, 0.7 + throttle * 0.6)
	Snd.loop("cruise_loop", cruise == 2, -10)
	Snd.loop("afterburn", Game.opt["mouse"] and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and cruise == 0, -10)
	Snd.loop("lane", lane.size() > 0, -6)
	Snd.loop("tractor", tractor, -12)

# ================================================================== keys
func _input(e: InputEvent) -> void:
	if demo or main.overlay or pl == null: return
	if cine.size() > 0:
		if (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]) or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
			cine["t"] = float(cine["dur"]) - 0.01
			get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			nav_i = (nav_i + (1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1) + nav.size()) % maxi(1, nav.size())
			var t = nav_target()
			if t: say("NAV TARGET: " + t.label, UI.CYAN)
			Snd.play("beep", -12)
		elif e.button_index == MOUSE_BUTTON_MIDDLE:
			var h = _nearest_hostile(4000)
			if h:
				if not nav.has(h): nav.append(h)
				nav_i = nav.find(h)
				say("TARGET: " + h.label, UI.RED)

func _unhandled_input(e: InputEvent) -> void:
	if main.overlay or demo or cine.size() > 0: return
	if not (e is InputEventKey and e.pressed and not e.echo): return
	if dead_t >= 0 or jumping > 0: return
	var k: int = e.keycode
	if e.ctrl_pressed: return
	match k:
		KEY_J, KEY_TAB: _toggle_cruise()
		KEY_Z:
			engine_kill = not engine_kill
			drift = pl.vel
			say("ENGINE KILL - DRIFTING" if engine_kill else "ENGINE ON", UI.GREY)
		KEY_N:
			nav_i = (nav_i + 1) % maxi(1, nav.size())
			var t = nav_target()
			if t: say("NAV TARGET: " + t.label, UI.CYAN)
			Snd.play("beep", -8)
		KEY_D: _start_autopilot()
		KEY_H: _course()
		KEY_G: _menu(func(): main.galaxy_map(false, _back))
		KEY_C: _menu(func(): main.galaxy_map(true, _back))
		KEY_Y: _menu(func(): main.map_screen(0, _back))
		KEY_1:
			wing_mode = "attack"; _radio("WINGMEN: ATTACKING YOUR TARGET!")
		KEY_2:
			wing_mode = "form"; _radio("WINGMEN: FORMING UP ON YOU")
		KEY_3:
			wing_mode = "free"; _radio("WINGMEN: FREE TO ENGAGE")
		KEY_O: _menu(func(): main.options(_back_opt))
		KEY_T: _lock_target()
		KEY_M: _fire_missile()
		KEY_U:
			missile_armed = false; lock = null
			say("MISSILE UNARMED", UI.GREY)
		KEY_4, KEY_KP_4: _ecm()
		KEY_V: _disruptor()
		KEY_B:
			if int(Game.c["batt"]) > 0:
				if not Game.dev.get("ammo", false): Game.c["batt"] -= 1; shield = Game.max_shield()
				say("SHIELD BATTERY USED", UI.CYAN); Snd.play("scoop")
			else: say("NO SHIELD BATTERIES LEFT", UI.RED)
		KEY_R:
			if int(Game.c["nano"]) > 0 and int(Game.c["hull"]) < Game.max_hull():
				if not Game.dev.get("ammo", false): Game.c["nano"] -= 1
				Game.c["hull"] = mini(Game.max_hull(), int(Game.c["hull"]) + Game.max_hull() / 2)
				say("NANOBOTS REPAIR THE HULL", UI.CYAN); Snd.play("scoop")
			elif int(Game.c["nano"]) <= 0: say("NO NANOBOTS LEFT", UI.RED)
		KEY_K:
			if int(Game.c["mines"]) > 0:
				if not Game.dev.get("ammo", false): Game.c["mines"] -= 1
				var m = _ent("mine", "MINE")
				m.position = pl.position - pl.fwd() * (pl.radius + 4)
				m.add_child(Models.make("mine"))
				m.radius = 1.5
				m.spin = Vector3(0.5, 0.7, 0)
				say("MINE DROPPED", UI.GREY)
			else: say("NO MINES LEFT", UI.RED)
		KEY_X:
			tractor = not tractor
			say("TRACTOR BEAM ON" if tractor else "TRACTOR BEAM OFF", UI.GREY)
		KEY_F: _hail()
		KEY_L: _land()
		KEY_I:
			Game.opt["invert"] = not Game.opt["invert"]; Game.save_options()
			say("PITCH INVERTED" if Game.opt["invert"] else "PITCH NORMAL", UI.GREY)
		KEY_P:
			_menu(func(): main.notice("PAUSED", _back))
		KEY_ESCAPE:
			_menu(func(): main.confirm("QUIT TO THE TITLE?\n(UNSAVED PROGRESS IS LOST)", func(): main.quit_to_title(), _back))
		KEY_F3:
			Game.opt["camera"] = 1 - int(Game.opt["camera"]); _set_camera(); Game.save_options()
		KEY_F4:
			Game.opt["cockpit"] = not Game.opt["cockpit"]; Game.save_options()
		KEY_F1, KEY_F2, KEY_F5, KEY_F6:
			if Game.dev["on"]: _dev_key(k)
		KEY_F7:
			if Game.dev["on"]:
				for x in ents.duplicate():
					if x.is_ship() and x != pl and x.role != Data.R_WING: _destroy(x, pl)
				say("DEV: ALL SHIPS DESTROYED", UI.YELLOW)
	if k == KEY_F3 and false: pass

func _dev_key(k: int) -> void:
	match k:
		KEY_F1: _dock(0)
		KEY_F2:
			Game.c["hull"] = Game.max_hull(); Game.c["fuel"] = Game.MAX_FUEL; shield = Game.max_shield()
			say("DEV: REPAIRED AND REFUELLED", UI.YELLOW)
		KEY_F5:
			for i in 3:
				var p = spawn_ship("talon", pl.position + pl.fwd() * 500 + _rand_dir() * 80)
				p.hostile = true; p.provoked = true
		KEY_F6: dev_jump()

func _menu(open: Callable) -> void:
	get_tree().paused = true
	open.call()

func _back() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN if Game.opt["mouse"] else Input.MOUSE_MODE_HIDDEN

func _back_opt() -> void:
	_set_camera()
	_back()

func _lock_target() -> void:
	if int(Game.c["missiles"]) <= 0:
		say("NO MISSILES LEFT", UI.RED); return
	var best: Ent = null; var ba = 0.35
	for e in ents:
		if e.is_ship() and e != pl and not e.dead and e.position.distance_to(pl.position) < 2500:
			var a = pl.fwd().angle_to(e.position - pl.position)
			if a < ba: ba = a; best = e
	if best == null:
		var nt = nav_target()
		if nt and nt.is_ship(): best = nt
	if best:
		lock = best; missile_armed = true
		say("MISSILE LOCKED - M TO FIRE", UI.RED); Snd.play("beep")
	else:
		say("NO TARGET", UI.GREY)

func _fire_missile() -> void:
	if lock == null:
		say("NO MISSILE LOCK (T)", UI.GREY); return
	if int(Game.c["missiles"]) <= 0:
		say("NO MISSILES LEFT", UI.RED); return
	if not Game.dev.get("ammo", false): Game.c["missiles"] -= 1
	if not lock.hostile and lock.role != Data.R_WING:
		lock.hostile = true; lock.provoked = true
		if lock.role in [Data.R_POLICE, Data.R_TRADER]: Game.c["legal"] = maxi(1, int(Game.c["legal"]))
	_launch_missile(pl, lock)

func _ecm() -> void:
	if not Game.has_eq(Data.EQ_ECM):
		say("NO ECM SYSTEM FITTED", UI.GREY); return
	Snd.play("ecm")
	var n = 0
	for e in ents.duplicate():
		if e.kind == "missile" and e.position.distance_to(pl.position) < 1500:
			_explode(e.position, 1.5); _remove(e); n += 1
	say("ECM: %d MISSILES DESTROYED" % n if n > 0 else "ECM", UI.CYAN)

func _disruptor() -> void:
	if int(Game.c["disrupt"]) <= 0:
		say("NO CRUISE DISRUPTORS LEFT", UI.RED); return
	var t = lock if lock else nav_target()
	if t == null or not t.is_ship():
		say("LOCK A SHIP FIRST (T)", UI.GREY); return
	if t.position.distance_to(pl.position) > 1500:
		say("DISRUPTOR: TARGET TOO FAR", UI.GREY); return
	if not Game.dev.get("ammo", false): Game.c["disrupt"] -= 1
	t.stun = 5.0
	_beam(pl.position, t.position, Color(0.7, 0.4, 1.0), 0.3)
	say("CRUISE DISRUPTOR HIT - TARGET STOPPED", UI.CYAN)
	Snd.play("ecm")

func _hail() -> void:
	var t = nav_target()
	if t == null: _radio("NOTHING ANSWERS"); return
	match t.kind:
		"station": _radio("%s: DOCKING ON REQUEST, PILOT" % t.label)
		"gate": _radio("GATE CONTROL: GATE IS OPEN, FLY THROUGH")
		"ring": _radio("LANE CONTROL: CLEAR, ENTER THE RING")
		"base": _radio("%s: PRESS D TO REQUEST DOCKING" % t.label)
		"ship":
			if t.role == Data.R_WING: _radio("WINGMAN: STAYING ON YOUR WING")
			elif t.hostile: _radio("%s: PREPARE TO DIE!" % t.label)
			elif t.role == Data.R_PIRATE: _radio("%s: YOU ARE LUCKY BLACK NOVA LIKES YOU" % t.label)
			elif t.role == Data.R_POLICE: _radio("%s: FLY SAFE, PILOT" % t.label)
			else: _radio("%s: TRADING ONLY, NO TROUBLE PLEASE" % t.label)
		_: _radio("NOTHING ANSWERS")

func _land() -> void:
	var best: Ent = null; var bd = INF
	for e in ents:
		if e.kind == "planet":
			var d = pl.position.distance_to(e.position) - e.radius
			if d < bd: bd = d; best = e
	if best == null: return
	if best.data["giant"]:
		say("YOU CANNOT LAND ON A GAS GIANT", UI.RED); return
	if bd > 160:
		say("TOO HIGH TO LAND", UI.GREY); return
	if pl.vel.length() > pl.max_speed * 0.6:
		say("TOO FAST TO LAND", UI.RED); return
	say("LANDING", UI.CYAN)
	var port = int(best.data["index"]) + 1
	_dock(port)

# ------------------------------------------------------------------ messages
func say(t: String, col := UI.WHITE) -> void:
	msgs.append([t, 4.0, col])
	if msgs.size() > 4: msgs.pop_front()

func _radio(t: String) -> void:
	radio.append([t, 10.0])
	if radio.size() > 5: radio.pop_front()
	Snd.play("beep", -12, 0.8)

func _process(dt: float) -> void:
	for m in msgs: m[1] -= dt
	while msgs.size() > 0 and msgs[0][1] <= 0: msgs.pop_front()
	for r in radio: r[1] -= dt
	while radio.size() > 0 and radio[0][1] <= 0: radio.pop_front()
	if cam:
		var target_fov = 70.0
		if cruise == 2: target_fov = 82.0
		if lane.size() > 0: target_fov = 95.0
		cam.fov = lerpf(cam.fov, target_fov, minf(1.0, dt * 3))
	if pl and pl.engine:
		pl.engine.scale = Vector3.ONE * (0.4 + throttle + (1.5 if cruise == 2 else 0.0))
	if demo or pl == null: return
	hit_flash.a = maxf(0.0, hit_flash.a - dt * 1.2)
	if cam and cine.is_empty() and dead_t < 0:
		shake = maxf(0.0, shake - dt * 1.5)
		var base = Vector3(0, pl.radius * 1.3, pl.radius * 4.2) if int(Game.opt["camera"]) == 1 else Vector3(0, pl.radius * 0.18, -pl.radius * 0.35)
		cam.position = base + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.15
	music_t -= dt
	if music_t <= 0:
		music_t = 1.0
		if _hostile_near(2500): combat_t = 10.0
		combat_t -= 1.0
		if cine.size() > 0 and str(cine["kind"]) == "in_station": Snd.play_music("dock")
		elif combat_t > 0: Snd.play_music("combat", 1.0)
		elif dock_comp: Snd.play_music("dock")
		elif cine.is_empty(): Snd.play_music("space", 3.0)
	_streaks(dt)

# ================================================================== PC Edition 1.1: camera moves
func _start_cine(arrival: String, port: int) -> void:
	var away: Vector3 = station.data["away"]
	if arrival == "port" and port == 0:
		var a = station.position + away * (float(station.data["dock_at"]) - 12.0)
		var b = station.position + away * (float(station.data["mouth"]) + 70.0)
		var side = station.global_transform.basis.x
		_set_cine("out_station", a, b, 3.8, station.position + away * (float(station.data["mouth"]) + 130.0) + side * 38 + Vector3(0, 16, 0), port)
		Snd.play("launch", -2)
	elif arrival == "port" and port <= 2:
		var p: Ent = _planets()[port - 1]
		var dir = (pl.position - p.position).normalized()
		_set_cine("out_planet", p.position + dir * (p.radius + 3.0), p.position + dir * (p.radius + 70.0), 4.5, Vector3.ZERO, port)
		Snd.play("reentry", -4, 1.2)
	elif arrival == "port":
		var bpos = pl.position
		var b2 = null
		for e in ents:
			if e.kind == "base" and int(e.data["index"]) == port - 3: b2 = e
		if b2:
			var dir2 = (pl.position - b2.position).normalized()
			_set_cine("out_base", b2.position + dir2 * b2.radius * 0.6, b2.position + dir2 * (b2.radius + 45.0), 3.2, b2.position + dir2 * (b2.radius + 90) + Vector3(30, 20, 0), port)
			Snd.play("launch", -4)
	elif arrival == "gate":
		var a3 = pl.position + (pl.position - _nearest_kind("gate").position).normalized() * -120.0 if _nearest_kind("gate") else pl.position
		_set_cine("out_gate", a3, pl.position, 2.2, a3 + Vector3(60, 25, 40) + (pl.position - a3) * 1.6, 0)

func _nearest_kind(k: String) -> Ent:
	var best: Ent = null; var bd = INF
	for e in ents:
		if e.kind == k:
			var d = e.position.distance_to(pl.position)
			if d < bd: bd = d; best = e
	return best

func _set_cine(kind: String, a: Vector3, b: Vector3, dur: float, campos: Vector3, port: int) -> void:
	cine = {"kind": kind, "t": 0.0, "dur": dur, "a": a, "b": b, "cam": campos, "port": port, "chase": campos == Vector3.ZERO}
	pl.position = a
	if a.distance_to(b) > 0.1:
		pl.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
	if not is_instance_valid(cine_cam):
		cine_cam = Camera3D.new()
		cine_cam.near = 0.05; cine_cam.far = 90000; cine_cam.fov = 60
		add_child(cine_cam)
	cine_cam.current = true
	var body = pl.get_node_or_null("body")
	if body: body.visible = true
	if kind in ["out_planet", "in_planet"]: _flames(1.0)
	autopilot = false; dock_comp = false; _cruise_off()

func _begin_cine(kind: String, port: int) -> void:
	var a = pl.position
	match kind:
		"in_station":
			var away: Vector3 = station.data["away"]
			var b = station.position + away * (float(station.data["dock_at"]) - 35.0)
			var side = station.global_transform.basis.x
			_set_cine(kind, a, b, 2.8, station.position + away * (float(station.data["mouth"]) + 90.0) + side * 30 + Vector3(0, 14, 0), port)
			Snd.play("whoosh", -2)
		"in_planet":
			var p: Ent = _planets()[port - 1]
			var dir = (pl.position - p.position).normalized()
			_set_cine(kind, a, p.position + dir * (p.radius + 1.0), 4.5, Vector3.ZERO, port)
			Snd.play("reentry", -2)
		_:
			var bt = null
			for e in ents:
				if e.kind == "base" and int(e.data["index"]) == port - 3: bt = e
			var b2 = bt.position if bt else a + pl.fwd() * 100
			_set_cine(kind, a, b2, 2.8, a + (a - b2).normalized() * 30 + Vector3(25, 18, 0), port)
			Snd.play("whoosh", -2)

func _cine_frame(dt: float) -> void:
	cine["t"] = float(cine["t"]) + dt
	var k = clampf(float(cine["t"]) / float(cine["dur"]), 0, 1)
	var kind: String = cine["kind"]
	var e = k * k * (3 - 2 * k)
	if kind.begins_with("in_"): e = k * k
	elif kind.begins_with("out_"): e = 1.0 - (1.0 - k) * (1.0 - k)
	var a: Vector3 = cine["a"]; var b: Vector3 = cine["b"]
	pl.position = a.lerp(b, e)
	pl.vel = (b - a) / float(cine["dur"])
	if kind in ["out_planet", "in_planet"]:
		_flames(1.0 - k if kind == "out_planet" else k)
	if cine["chase"]:
		var f = (b - a).normalized()
		var up = Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT
		cine_cam.position = pl.position - f * (14 - 4 * k) + up * 5 + f.cross(up).normalized() * 6
	else:
		cine_cam.position = cine["cam"]
	if cine_cam.position.distance_to(pl.position) > 0.1:
		cine_cam.look_at(pl.position, Vector3.UP)
	if kind.begins_with("in_"):
		fade_a = clampf((k - 0.6) / 0.35, 0, 1)
	else:
		fade_a = clampf(1.0 - k * 3.5, 0, 1)
	if k >= 1.0:
		var port = int(cine["port"])
		cine = {}
		_flames(0.0)
		if kind.begins_with("in_"):
			fade_a = 1.0
			_finish_dock(port)
			return
		fade_a = 0.0
		cam.current = true
		_set_camera()
		pl.speed = pl.max_speed * 0.4
		throttle = 0.4
		pl.vel = pl.fwd() * pl.speed
		pl.set_meta("prev", pl.position)
		if kind == "out_station": say("LAUNCHED FROM " + str(sysd["station"]), UI.CYAN)
		lane_cd = 1.0

func _flames(k: float) -> void:
	if k > 0.01 and not is_instance_valid(flames):
		flames = CPUParticles3D.new()
		flames.amount = 70; flames.lifetime = 0.35; flames.local_coords = false
		flames.direction = Vector3(0, 0, 1); flames.spread = 25
		flames.initial_velocity_min = 8; flames.initial_velocity_max = 20
		flames.gravity = Vector3.ZERO
		flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		flames.emission_sphere_radius = pl.radius * 0.8
		var q = QuadMesh.new(); q.size = Vector2(pl.radius * 0.45, pl.radius * 0.45)
		var m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = _spark_tex()
		q.material = m
		flames.mesh = q
		var g = Gradient.new()
		g.set_color(0, Color(3.0, 2.2, 1.2, 1)); g.set_color(1, Color(1.2, 0.2, 0.05, 0))
		flames.color_ramp = g
		flames.position = Vector3(0, 0, -pl.radius * 0.9)
		pl.add_child(flames)
		flame_light = OmniLight3D.new()
		flame_light.light_color = Color(1.0, 0.55, 0.25); flame_light.omni_range = 30
		pl.add_child(flame_light)
	if is_instance_valid(flames):
		flames.emitting = k > 0.05
		flames.speed_scale = 0.5 + k
		flame_light.light_energy = k * 6.0
		if k <= 0.01:
			flames.queue_free(); flame_light.queue_free()

func _make_tunnel() -> void:
	if not is_instance_valid(cam): return
	tunnel = MeshInstance3D.new()
	var cm = CylinderMesh.new(); cm.top_radius = 18; cm.bottom_radius = 18; cm.height = 900; cm.radial_segments = 32; cm.cap_top = false; cm.cap_bottom = false
	tunnel.mesh = cm
	tunnel.rotation = Vector3(PI / 2, 0, 0)
	tunnel.position = Vector3(0, 0, -300)
	var sm = ShaderMaterial.new()
	var sh = Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
void fragment() {
	float s = fract(UV.y * 30.0 + TIME * 6.0);
	float lines = smoothstep(0.92, 1.0, fract(UV.x * 24.0 + UV.y * 3.0)) + smoothstep(0.85, 1.0, s) * 0.6;
	vec3 c = mix(vec3(0.2, 0.5, 1.0), vec3(0.9, 0.4, 1.0), UV.y);
	ALBEDO = c * lines * 2.5; ALPHA = 1.0;
}"""
	sm.shader = sh
	tunnel.material_override = sm
	cam.add_child(tunnel)

# ================================================================== the title fly-by
var demo_t = 0.0
func _start_demo() -> void:
	cine_cam = Camera3D.new()
	cine_cam.near = 0.05; cine_cam.far = 90000; cine_cam.fov = 55
	add_child(cine_cam)
	cine_cam.current = true
	for i in 6:
		var tr = spawn_ship("hauler" if i % 2 == 0 else "condor", station.position + _rand_dir() * randf_range(300, 900))
	for i in 2:
		spawn_ship("lancer", station.position + _rand_dir() * 200)
	spawn_t = 8.0

func _demo_frame(dt: float) -> void:
	demo_t += dt
	var shot = int(demo_t / 14.0) % 3
	var away: Vector3 = station.data["away"]
	var look = station.position
	match shot:
		0:
			var a = demo_t * 0.06
			cine_cam.position = station.position + Vector3(cos(a) * 230, 50 + sin(a * 0.7) * 35, sin(a) * 230)
		1:
			var k = fmod(demo_t, 14.0) / 14.0
			cine_cam.position = station.position + away * (260 - 120 * k) + Vector3(45, 12, 0)
			look = station.position + away * float(station.data["mouth"])
		2:
			var tr = null
			for e in ents:
				if e.is_ship() and e != pl and e.role == Data.R_TRADER: tr = e; break
			if tr:
				cine_cam.position = cine_cam.position.lerp(tr.position - tr.fwd() * 25 + tr.global_transform.basis.y * 8 + tr.global_transform.basis.x * 10, minf(1.0, dt * 2))
				look = tr.position + tr.fwd() * 40
			else:
				cine_cam.position = station.position + Vector3(0, 300, 600)
	if cine_cam.position.distance_to(look) > 0.1:
		cine_cam.look_at(look, Vector3.UP)

# ================================================================== escort contracts
func _start_escort(arrival: String, port: int) -> void:
	var k: Dictionary = Game.c["contract"]
	if k.is_empty() or int(k["type"]) != 6 or arrival != "port" or port != 0: return
	if int(k.get("home", -1)) != int(Game.c["system"]): return
	var gate: Ent = null
	for e in ents:
		if e.kind == "gate" and int(e.data["link"]) == int(k["link"]): gate = e
	if gate == null: return
	var away: Vector3 = station.data["away"]
	escort = spawn_ship("hauler", station.position + away * (float(station.data["mouth"]) + 90.0) + station.global_transform.basis.x * 40)
	escort.label = "CONVOY: " + Data.PASSENGERS[int(k["good"])]
	escort.target = gate
	escort.big = true
	escort.data["ambush"] = randf_range(0.25, 0.6)
	escort.data["start"] = escort.position.distance_to(gate.position)
	nav.append(escort)
	nav_i = nav.size() - 1
	_radio(escort.label + ": READY WHEN YOU ARE, ESCORT")

func _escort_frame() -> void:
	if not is_instance_valid(escort) or escort.dead: return
	if escort.data.get("ambushed", false) or not is_instance_valid(escort.target): return
	var prog = 1.0 - escort.position.distance_to(escort.target.position) / maxf(1.0, float(escort.data["start"]))
	if prog >= float(escort.data["ambush"]):
		escort.data["ambushed"] = true
		for i in randi_range(2, 3):
			var p = spawn_ship("talon" if i < 2 else "corsair", escort.position + _rand_dir() * 400)
			p.hostile = true; p.provoked = true; p.target = escort
		say("PIRATES ATTACK THE CONVOY!", UI.RED)
		Snd.play("alarm", -4)

# ================================================================== effects
func _trail(e: Ent, col: Color, width: float) -> void:
	if int(Game.opt.get("quality", 1)) == 0: return
	var ps = CPUParticles3D.new()
	ps.amount = 36; ps.lifetime = 0.7; ps.local_coords = false
	ps.direction = Vector3(0, 0, 1); ps.spread = 0
	ps.initial_velocity_min = 0; ps.initial_velocity_max = 0.5
	ps.gravity = Vector3.ZERO
	var c = Curve.new(); c.add_point(Vector2(0, 1)); c.add_point(Vector2(1, 0))
	ps.scale_amount_curve = c
	var q = QuadMesh.new(); q.size = Vector2(width, width)
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _spark_tex()
	q.material = m
	ps.mesh = q
	var g = Gradient.new()
	g.set_color(0, Color(col.r * 2.0, col.g * 2.0, col.b * 2.0, 0.9)); g.set_color(1, Color(col.r, col.g, col.b, 0))
	ps.color_ramp = g
	ps.position = Vector3(0, 0, e.radius * 0.8)
	e.add_child(ps)

func _bubble(t: Ent) -> void:
	var mi = MeshInstance3D.new()
	var sp = SphereMesh.new(); sp.radius = t.radius * 1.35; sp.height = sp.radius * 2; sp.radial_segments = 24; sp.rings = 12
	mi.mesh = sp
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.3, 0.6, 1.0, 0.45)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	t.add_child(mi)
	var tw = create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(mi.queue_free)

func _smoke(t: Ent) -> void:
	var ps = CPUParticles3D.new()
	ps.amount = 30; ps.lifetime = 1.8; ps.local_coords = false
	ps.gravity = Vector3.ZERO; ps.spread = 30
	ps.initial_velocity_min = 1; ps.initial_velocity_max = 3
	var c = Curve.new(); c.add_point(Vector2(0, 0.4)); c.add_point(Vector2(1, 1.6))
	ps.scale_amount_curve = c
	var q = QuadMesh.new(); q.size = Vector2(t.radius * 0.8, t.radius * 0.8)
	var m = StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _spark_tex()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	ps.mesh = q
	var g = Gradient.new()
	g.set_color(0, Color(1.5, 0.7, 0.2, 0.8)); g.set_color(1, Color(0.2, 0.2, 0.2, 0))
	g.add_point(0.25, Color(0.35, 0.33, 0.32, 0.5))
	ps.color_ramp = g
	t.add_child(ps)

var debris: Array = []
func _debris(p: Vector3, size: float, big: bool) -> void:
	var fast = int(Game.opt.get("quality", 1)) == 0
	var n = (4 if fast else 10) * (2 if big else 1)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.24, 0.23); mat.metallic = 0.6; mat.roughness = 0.5
	mat.emission_enabled = true; mat.emission = Color(1.0, 0.4, 0.1); mat.emission_energy_multiplier = 1.5
	for i in n:
		var mi = MeshInstance3D.new()
		var b = BoxMesh.new(); b.size = Vector3(randf_range(0.1, 0.35), randf_range(0.05, 0.2), randf_range(0.1, 0.4)) * size
		mi.mesh = b
		mi.material_override = mat
		mi.position = p
		add_child(mi)
		debris.append([mi, _rand_dir() * randf_range(4, 14) * size * 0.4, _rand_dir() * randf_range(1, 5), 3.0])
	# a shock wave ring
	var ring = MeshInstance3D.new()
	var tm = TorusMesh.new(); tm.inner_radius = 0.9; tm.outer_radius = 1.0; tm.rings = 48; tm.ring_segments = 6
	ring.mesh = tm
	var rm = StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rm.albedo_color = Color(1.0, 0.7, 0.4, 0.8)
	ring.material_override = rm
	ring.position = p
	ring.rotation = Vector3(randf() * PI, randf() * PI, 0)
	add_child(ring)
	var tw = create_tween()
	tw.tween_property(ring, "scale", Vector3.ONE * size * (14.0 if big else 7.0), 0.7)
	tw.parallel().tween_property(rm, "albedo_color:a", 0.0, 0.7)
	tw.tween_callback(ring.queue_free)

func _update_debris(dt: float) -> void:
	for i in range(debris.size() - 1, -1, -1):
		var d = debris[i]
		var mi: MeshInstance3D = d[0]
		d[3] -= dt
		if d[3] <= 0 or not is_instance_valid(mi):
			if is_instance_valid(mi): mi.queue_free()
			debris.remove_at(i)
			continue
		mi.position += d[1] * dt
		mi.rotate(d[2].normalized(), d[2].length() * dt)
		if d[3] < 1.0: mi.scale = Vector3.ONE * d[3]

func _streaks(dt: float) -> void:
	_update_debris(dt)
	if int(Game.opt.get("quality", 1)) == 0 or not is_instance_valid(cam) or pl == null: return
	var sp = pl.vel.length()
	var on = sp > 110
	if streaks.is_empty():
		var m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(0.6, 0.8, 1.0, 0.5)
		for i in 70:
			var mi = MeshInstance3D.new()
			var b = BoxMesh.new(); b.size = Vector3(0.03, 0.03, 1.0)
			mi.mesh = b; mi.material_override = m
			mi.visible = false
			add_child(mi)
			streaks.append(mi)
	var f = pl.vel.normalized() if sp > 1 else pl.fwd()
	for st in streaks:
		st.visible = on
		if not on: continue
		var rel = st.position - pl.position
		if not st.has_meta("set") or rel.dot(f) < -20 or rel.length() > 420:
			var side = f.cross(Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT).normalized()
			var up = side.cross(f)
			var a = randf() * TAU
			var r = randf_range(6, 45)
			st.position = pl.position + f * randf_range(30, 400) + (side * cos(a) + up * sin(a)) * r
			st.set_meta("set", true)
		st.look_at(st.position + f, Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT)
		st.scale = Vector3(1, 1, clampf(sp * 0.03, 1, 40))

# ================================================================== developer helpers
func dev_spawn(type: String, n: int) -> void:
	for i in n:
		var p = spawn_ship(type, pl.position + pl.fwd() * 500 + _rand_dir() * 80)
		p.hostile = true; p.provoked = true

func dev_kill_all() -> void:
	for x in ents.duplicate():
		if x.is_ship() and x != pl and x.role != Data.R_WING and not x.dead: _destroy(x, pl)
