extends Node
## Automatic test run: godot --headless -- --selftest  (add --shots for screenshots)
var main
var shots = false
var out_dir = ""
var step = 0
var log_lines = []

func _ready() -> void:
	shots = "--shots" in OS.get_cmdline_user_args()
	out_dir = OS.get_environment("SHOT_DIR") if OS.get_environment("SHOT_DIR") != "" else "user://"
	if "--extra" in OS.get_cmdline_user_args():
		extra_shots()
		return
	if "--demoflag" in OS.get_cmdline_user_args():
		p("DEMOFLAG %s allow AC %s allow Sirius %s" % [str(Game.DEMO), str(Game.demo_allows(1)), str(Game.demo_allows(5))])
		get_tree().quit(0)
		return
	if "--keyart" in OS.get_cmdline_user_args():
		key_art()
		return
	if "--shipview" in OS.get_cmdline_user_args():
		ship_view()
		return
	if "--interior" in OS.get_cmdline_user_args():
		interior_shots()
		return
	if "--station" in OS.get_cmdline_user_args():
		station_shots()
		return
	get_tree().create_timer(240).timeout.connect(func(): p("TIMEOUT"); get_tree().quit(1))
	run()

func p(s: String) -> void:
	print("[selftest] ", s)

func wait(n := 10) -> void:
	for i in n:
		await get_tree().physics_frame

func shot(name: String) -> void:
	if not shots: return
	await wait(8)
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	img.save_jpg(out_dir.path_join(name + ".jpg"), 0.85)
	p("shot " + name)

func run() -> void:
	p("art dir %s, title texture %s" % [Art.ext_dir, Art.tex("backgrounds/title.jpg").get_class()])
	main.show_title()
	await wait(120)
	await shot("01_title")
	await wait(500)
	await shot("01b_title_later")
	Game.new_commander()
	main.dock(0, false)
	await wait(60)
	await shot("02_station_arrive")
	await wait(200)
	await shot("02_station")
	var st = main.screen
	for pg in ["market", "equipment", "shipyard", "bulletin", "bar", "commander", "sysdata", "home"]:
		st.show_page(pg)
		await wait(4)
		if shots:
			await wait(150)
			await shot("03_" + pg)
	p("credits before %d" % Game.credits())
	var b = Game.buy(0, 5)
	p("bought food %d, credits %d" % [b, Game.credits()])
	Game.sell(0, 5)
	p("equip scoops: '%s'" % Game.buy_eq(Data.EQ_SCOOPS))
	Game.pay(2000000)
	p("dock comp: '%s'" % Game.buy_eq(Data.EQ_DOCKCOMP))
	p("offer: " + Game.offer_text(Game.offers[0]))
	p("take: '%s'" % Game.take_offer(Game.offers[0]))
	p(Game.contract_text())
	main.galaxy_map(false, func(): pass)
	await wait(10)
	await shot("04_galaxymap")
	main.close_overlay()
	main.galaxy_map(true, func(): pass)
	await wait(10)
	await shot("05_starchart")
	main.close_overlay()
	if "--quick" in OS.get_cmdline_user_args():
		main.play_scene("scene_intro", func(): pass)
		await wait(200)
		await shot("q_cutscene")
		main.options(func(): pass)
		await wait(10)
		await shot("q_options")
		main.close_overlay()
		main.controls(func(): pass)
		await wait(10)
		await shot("q_controls")
		get_tree().quit(0)
		return
	p("route Sol->Tau Ceti: %s" % str(Data.route(0, Data.sys_by_key("TAU CETI"), [])))
	# fly
	main.launch()
	await wait(30)
	var f = main.flight
	await shot("06a_launch_cine")
	await wait(260)
	p("flight: %d ents, nav %d" % [f.ents.size(), f.nav.size()])
	await shot("06_flight_station")
	Game.opt["camera"] = 1
	f._set_camera()
	f.pl.look_at(f.station.position, Vector3.UP)
	await shot("07_flight_chase")
	Game.opt["camera"] = 0
	f._set_camera()
	# planet view
	f.pl.position = Vector3(0, 0, 1500)
	f.pl.look_at(Vector3.ZERO, Vector3.UP)
	await shot("08_planet")
	# combat
	var pir = f.spawn_ship("talon", f.pl.position + f.pl.fwd() * 120)
	pir.hostile = true
	await wait(5)
	await shot("09_pirate")
	main.map_screen(0, func(): pass)
	await wait(10)
	await shot("09b_systemmap")
	main.close_overlay()
	main.open_dev()
	await wait(5)
	await shot("09c_devmenu")
	main.close_overlay()
	get_tree().paused = false
	for i in 30:
		f._hit(pir, 10, f.pl)
		if pir.dead: break
	p("pirate dead: %s kills %d" % [pir.dead, Game.c["kills"]])
	await wait(30)
	# missiles, ecm, mines
	var p2 = f.spawn_ship("corsair", f.pl.position + f.pl.fwd() * 400)
	p2.hostile = true
	f.lock = p2
	f._fire_missile()
	await wait(300)
	p("missile result: corsair gone %s" % str(not is_instance_valid(p2) or p2.dead))
	# gate jump
	for e in f.ents:
		if e.kind == "gate":
			f.pl.position = e.position + (-e.global_transform.basis.z) * -20
			f.pl.set_meta("prev", f.pl.position)
			f.pl.look_at(e.position, Vector3.UP)
			p("gate: " + e.label)
			await shot("10_gate")
			f.pl.position = e.position + (-e.global_transform.basis.z) * 5
			break
	await wait(400)
	await wait(150)
	p("after jump: system %s" % Game.cur_sys()["name"])
	f = main.flight
	await shot("11_new_system")
	# lane
	for e in f.ents:
		if e.kind == "ring":
			f._enter_lane(e)
			break
	await wait(20)
	await shot("12_lane")
	await wait(500)
	p("lane done: %s %s  flight valid %s same %s" % [str(f.lane.is_empty()), str(f.lane.get("t", -1)), str(is_instance_valid(f)), str(f == main.flight)])
	# autopilot + dock with computer
	f.lane = {}
	f.nav_i = 0
	f.pl.position = f.station.position + f.station.data["away"] * 600
	f._start_autopilot()
	for i in 14:
		await wait(100)
		if main.flight: p("ap %s dc %s dist %.0f speed %.1f" % [str(f.autopilot), str(f.dock_comp), f.pl.position.distance_to(f.station.position), f.pl.speed])
	p("docked by computer: %s" % str(main.flight == null))
	if main.flight != null:
		main.dock(0, true)
	await wait(10)
	# save / load
	p("save %s" % str(Game.save_game()))
	p("load %s" % str(Game.load_game()))
	# story scenes
	Game.c["story"] = 0
	Game.c["system"] = 0
	main.dock(2, true)
	await wait(20)
	await shot("13_cutscene")
	for i in 30:
		var cs = main.screen
		if cs and cs.has_method("next_page"):
			cs.shown = 9999
			cs.next_page()
		await wait(2)
	p("story now %d: %s" % [Game.c["story"], Game.objective()])
	# Lazarus in flight
	Game.c["story"] = 2
	Game.c["system"] = Data.sys_by_key("BARNARDS STAR")
	main.launch(0, "port")
	await wait(280)
	f = main.flight
	for e in f.ents:
		if e.kind == "derelict":
			f.pl.position = e.position + Vector3(0, 0, 30)
	await wait(20)
	p("overlay scene: %s" % str(main.overlay != null))
	await shot("14_lazarus_scene")
	if main.overlay:
		main.overlay.finished = true
		main.overlay.done.call()
	await wait(30)
	p("story %d, ships %d" % [Game.c["story"], f.ents.filter(func(x): return x.is_ship()).size()])
	await shot("15_fight")
	# Tau Ceti mothership
	Game.c["story"] = 6
	Game.c["system"] = Data.sys_by_key("TAU CETI")
	main.launch(0, "port")
	await wait(280)
	f = main.flight
	for e in f.ents:
		if e.is_ship() and e.role == Data.R_MOTHER:
			f.pl.look_at(e.position, Vector3.UP)
	await shot("16_mothership")
	var k = InputEventKey.new(); k.keycode = KEY_ESCAPE; k.pressed = true
	f._unhandled_input(k)
	await wait(5)
	p("esc: paused %s overlay %s" % [str(get_tree().paused), str(main.overlay != null)])
	await shot("16b_quit_dialog")
	var y = InputEventKey.new(); y.keycode = KEY_Y; y.pressed = true
	main._input(y)
	await wait(10)
	p("after Y: flight %s paused %s screen %s" % [str(main.flight != null), str(get_tree().paused), main.screen.get_script().resource_path if main.screen else "none"])
	await shot("17_hof")
	p("DONE OK")
	get_tree().quit(0)

func station_shots() -> void:
	Game.new_commander()
	main.launch()
	await wait(20)
	var f = main.flight
	var st = f.station
	var away: Vector3 = st.data["away"]
	var views = [[away * 150 + Vector3(40, 30, 0), "a_front"], [Vector3(140, 50, 20), "b_side"], [Vector3(0, 190, 1), "c_top"],
		[-away * 130 + Vector3(-50, -20, 0), "d_rear"], [away * 150 + Vector3(0, 2, 0), "e_mouth"], [Vector3(-100, -40, 70), "f_low"]]
	f.set_physics_process(false)
	Game.opt["camera"] = 0
	f._set_camera()
	for v in views:
		f.pl.position = st.position + v[0]
		f.pl.look_at(st.position + (away * float(st.data["mouth"]) if v[1] == "e_mouth" else Vector3.ZERO), Vector3.UP)
		await shot("st_" + v[1])
	get_tree().quit(0)

func extra_shots() -> void:
	Game.new_commander()
	main.dock(0, false)
	await wait(70)
	await shot("x_arrive1")
	await wait(80)
	await shot("x_arrive2")
	Game.c["story"] = 6
	Game.c["system"] = Data.sys_by_key("TAU CETI")
	main.launch(0, "port")
	await wait(60)
	await shot("x_launch_tau")
	await wait(240)
	var f = main.flight
	for e in f.ents:
		if e.is_ship() and e.role == Data.R_MOTHER:
			f.pl.position = e.position + Vector3(150, 60, 200)
			f.pl.look_at(e.position, Vector3.UP)
	f.set_physics_process(false)
	await shot("x_mother")
	f.set_physics_process(true)
	Game.c["system"] = Data.sys_by_key("SOL")
	Game.c["story"] = 1
	main.launch(1, "port")
	await wait(90)
	await shot("x_takeoff_earth")
	await wait(300)
	f = main.flight
	f._land()
	await wait(120)
	await shot("x_landing")
	get_tree().quit(0)

func interior_shots() -> void:
	Game.new_commander()
	main.dock(0, false)
	await wait(420)
	var st = main.screen
	var it = st.interior
	await shot("i_home_ui")
	st.visible = false
	await shot("i_hangar")
	for r in ["market", "equipment", "bar", "shipyard", "bulletin", "commander", "sysdata"]:
		it.goto(r)
		await wait(90)
		await shot("i_walk_" + r)
		await wait(900)
		await shot("i_" + r)
	# views along the map
	var views = [[Vector3(4.5, 1.7, 0), Vector3(20, 1.7, 0), "i_spine_a"], [Vector3(14, 1.7, 0), Vector3(22, 2.4, 0), "i_junction2"],
		[Vector3(26.5, 1.7, 0.5), Vector3(40, 1.6, -1.0), "i_spine_b"], [Vector3(22, 1.7, 1.5), Vector3(22, 1.6, 8), "i_tunnel_market"],
		[Vector3(30, 1.7, 0.6), Vector3(30, 1.5, -6), "i_window"]]
	for v in views:
		it.walk = {}
		it.cam.global_position = v[0]
		it.cam.look_at(v[1], Vector3.UP)
		await wait(10)
		await shot(v[2])
	# you can't walk through walls: push the walker into a module wall and into the market crates
	it.goto("hangar")
	await wait(900)
	it.start_free_walk()
	it.body.global_position = Vector3(10, 0.02, 0)
	for k in 60:
		it.body.velocity = Vector3(0, 0, -4)
		it.body.move_and_slide()
	p("WALL TEST z=%.2f (wall at -1.3)" % it.body.global_position.z)
	if it.body.global_position.z < -1.31: p("SCRIPT ERROR: walked through the module wall")
	it.body.global_position = Vector3(22, 0.02, 0)
	for k in 200:
		it.body.velocity = Vector3(0, 0, 4)
		it.body.move_and_slide()
	p("MARKET WALK z=%.2f room=%s" % [it.body.global_position.z, it._room_at(it.body.global_position + Vector3(0, 1.7, 0))])
	await wait(5)
	await shot("i_freewalk")
	it._end_free_walk(true)
	await wait(400)
	await shot("i_after_walk")
	it.goto("hangar")
	await wait(900)
	st.visible = true
	st.show_page("market")
	await wait(500)
	await shot("i_market_ui")
	st.show_page("home")
	await wait(900)
	st._launch()
	await wait(110)
	await shot("i_launch")
	await wait(200)
	p("DONE OK")
	get_tree().quit(0)

func ship_view() -> void:
	var w = Node3D.new()
	main.add_child(w)
	var we = WorldEnvironment.new(); var e = Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.15, 0.16, 0.2)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.5, 0.5, 0.55)
	we.environment = e; w.add_child(we)
	var l = DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 0.5, 0); l.light_energy = 1.4; w.add_child(l)
	var m = Models.make("sparrow"); w.add_child(m)
	var c = Camera3D.new(); w.add_child(c); c.current = true
	var views = [[Vector3(5, 4, 6), "a"], [Vector3(0, 8, 0.01), "top"], [Vector3(-3, 1, -7), "front"], [Vector3(2, 1.5, 7.5), "rear"], [Vector3(-7, 0.6, 0.5), "side"], [Vector3(4, -3, -4), "under"]]
	for v in views:
		c.position = v[0]
		c.look_at(Vector3.ZERO, Vector3.UP if v[1] != "top" else Vector3.FORWARD)
		await shot("ship_" + v[1])
	get_tree().quit(0)

func key_art() -> void:
	Game.new_commander()
	main.launch()
	await wait(400)
	var f = main.flight
	Game.opt["camera"] = 1
	f._set_camera()
	await wait(5)
	f.set_physics_process(false)
	if f.hud: f.hud.visible = false
	var st = f.station
	var away: Vector3 = st.data["away"]
	var side = away.cross(Vector3.UP).normalized()
	var c = Camera3D.new(); c.fov = 50; c.far = 200000
	f.add_child(c); c.current = true
	var sets = [[away * 230 + side * 110 + Vector3(0, 40, 0), Vector3(2.6, 0.9, -5.0), "k1"],
		[away * 180 - side * 120 + Vector3(0, -20, 0), Vector3(-3.0, 1.2, -4.2), "k2"],
		[away * 260 + side * 60 + Vector3(0, 70, 0), Vector3(1.2, 2.0, -5.5), "k3"],
		[away * 150 + side * 160, Vector3(3.5, -0.6, -3.6), "k4"]]
	for v in sets:
		f.pl.position = st.position + v[0]
		f.pl.look_at(f.pl.position + (f.pl.position - st.position).normalized() * 100 + side * 30, Vector3.UP)
		f.pl.rotate_object_local(Vector3.FORWARD, 0.35)
		c.global_position = f.pl.global_position + f.pl.global_transform.basis * v[1]
		c.look_at(f.pl.global_position.lerp(st.global_position, 0.004), Vector3.UP)
		await shot("key_" + v[2])
	get_tree().quit(0)
