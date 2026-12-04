extends Node
## Stronkie's Space Trader - PC Edition.  Created By Mark Stronks, Stronkie Soft.
## The main controller: the Stronkie Soft banner, the title, the stations,
## flying, the cut scenes, the Hall of Fame.

var ui_layer: CanvasLayer
var over_layer: CanvasLayer
var screen: Node = null
var flight: Node = null
var overlay: Control = null
var test_mode = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ui_layer = CanvasLayer.new(); ui_layer.layer = 5; add_child(ui_layer)
	over_layer = CanvasLayer.new(); over_layer.layer = 20; add_child(over_layer)
	Game.apply_window()
	test_mode = "--selftest" in OS.get_cmdline_user_args()
	if test_mode:
		var t = load("res://scripts/selftest.gd").new()
		t.main = self
		add_child(t)
		return
	show_splash()

func clear_screen() -> void:
	if screen:
		screen.queue_free()
		screen = null
	close_overlay()

func set_screen(n: Control) -> void:
	clear_screen()
	n.theme = UI.theme()
	UI.full(n)
	ui_layer.add_child(n)
	screen = n

func end_flight() -> void:
	if flight:
		flight.queue_free()
		flight = null
	Snd.stop_loops()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false

# ------------------------------------------------------------------ overlays
func open_overlay(n: Control) -> void:
	close_overlay()
	n.theme = UI.theme()
	UI.full(n)
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	over_layer.add_child(n)
	overlay = n
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_overlay() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null

# ------------------------------------------------------------------ screens
func show_splash() -> void:
	var s = Control.new()
	var bg = ColorRect.new(); bg.color = Color.BLACK; UI.full(bg); s.add_child(bg)
	var img = UI.image("ui/stronkie_soft_banner.jpg", Vector2.ZERO, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	UI.full(img)
	img.offset_left = 120; img.offset_right = -120; img.offset_top = 160; img.offset_bottom = -200
	s.add_child(img)
	var l = UI.label("PRESENTS", 34, UI.GREY, true)
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.offset_top = -140; l.offset_left = -300; l.offset_right = 300
	s.add_child(l)
	set_screen(s)
	s.modulate.a = 0.0
	var tw = create_tween()
	tw.tween_property(s, "modulate:a", 1.0, 0.8)
	tw.tween_interval(2.2)
	tw.tween_property(s, "modulate:a", 0.0, 0.6)
	tw.tween_callback(show_loading)
	s.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: tw.kill(); show_loading())
	s.set_meta("skip", func(): tw.kill(); show_loading())

func show_loading() -> void:
	var s = Control.new()
	var img = UI.image("backgrounds/loading.jpg")
	UI.full(img)
	s.add_child(img)
	var l = UI.label("STRONKIE'S SPACE TRADER  -  ENHANCED EDITION FOR PC  -  LOADING...", 26, UI.WHITE, true)
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.offset_top = -70; l.offset_left = -800; l.offset_right = 800
	s.add_child(l)
	set_screen(s)
	var tw = create_tween()
	tw.tween_interval(2.0)
	tw.tween_callback(show_title)
	s.set_meta("skip", func(): tw.kill(); show_title())

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if (e.keycode == KEY_ENTER and e.alt_pressed) or e.keycode == KEY_F11:
			Game.opt["fullscreen"] = not Game.opt["fullscreen"]
			Game.apply_window(); Game.save_options()
			get_viewport().set_input_as_handled()
			return
		if e.keycode == KEY_F12 or (e.keycode == KEY_D and e.ctrl_pressed and e.shift_pressed):
			get_viewport().set_input_as_handled()
			open_dev()
			return
		if screen and screen.has_meta("skip"):
			var cb: Callable = screen.get_meta("skip")
			screen.remove_meta("skip")
			cb.call()

func show_title() -> void:
	end_flight()
	Game.playing = false
	# the live 3D fly-by round Gateway Station behind the title
	if not test_mode or "--shots" in OS.get_cmdline_user_args():
		var keep = Game.c.duplicate(true)
		if Game.c.is_empty(): Game.new_commander()
		Game.playing = false
		var f = load("res://scripts/flight.gd").new()
		f.main = self
		f.demo = true
		flight = f
		add_child(f)
		f.start("port", 0)
	var t = load("res://scripts/title.gd").new()
	t.main = self
	set_screen(t)
	Snd.play_music("title")

func new_game() -> void:
	end_flight()
	Game.new_commander()
	play_scene("scene_intro", func(): dock(0, true))

func load_game() -> bool:
	end_flight()
	if not Game.load_game():
		return false
	dock(0, true)
	return true

func dock(port: int, quiet := false) -> void:
	end_flight()
	Game.c["port"] = port
	Game.c["hull"] = int(Game.c["hull"])
	var st = load("res://scripts/station.gd").new()
	st.main = self
	set_screen(st)
	Snd.play_music("dock")
	st.arrive(not quiet)

func launch(from_port := -1, arrival := "") -> void:
	clear_screen()
	end_flight()
	var f = load("res://scripts/flight.gd").new()
	f.main = self
	flight = f
	add_child(f)
	if arrival == "":
		arrival = "port"
	f.start(arrival, Game.c["port"] if from_port < 0 else from_port)
	Snd.play_music("space")

func play_scene(name: String, then: Callable) -> void:
	var cs = load("res://scripts/cutscene.gd").new()
	cs.scene_name = name
	cs.done = func():
		var msg = Game.story_after(name)
		close_overlay()
		if flight:
			get_tree().paused = false
			flight.resume_after_scene(msg)
		then.call()
	if flight:
		get_tree().paused = true
		open_overlay(cs)
	else:
		set_screen(cs)
	Snd.play_music("scene")

func game_over() -> void:
	end_flight()
	var s = load("res://scripts/hof.gd").new()
	s.main = self
	s.entry_score = Game.score()
	s.entry_rank = Game.rank()
	s.game_over = true
	set_screen(s)
	Snd.play_music("scene")

func show_hof() -> void:
	end_flight()
	var s = load("res://scripts/hof.gd").new()
	s.main = self
	set_screen(s)

func quit_to_title() -> void:
	var sc = Game.score()
	if Game.playing and Game.hof_place(sc) >= 0:
		end_flight()
		var s = load("res://scripts/hof.gd").new()
		s.main = self
		s.entry_score = sc
		s.entry_rank = Game.rank()
		set_screen(s)
	else:
		show_title()

func options(back: Callable) -> void:
	var o = load("res://scripts/options.gd").new()
	o.back = func(): close_overlay(); back.call()
	open_overlay(o)

func controls(back: Callable) -> void:
	var o = load("res://scripts/options.gd").new()
	o.show_keys = true
	o.back = func(): close_overlay(); back.call()
	open_overlay(o)

func galaxy_map(chart: bool, back: Callable) -> void:
	map_screen(2 if chart else 1, back)

func map_screen(mode: int, back: Callable) -> void:
	var m = load("res://scripts/mapscreen.gd").new()
	m.mode = mode
	m.back = func(): close_overlay(); back.call()
	open_overlay(m)

func open_dev() -> void:
	if Game.DEMO: return
	if overlay and overlay.get_script() and str(overlay.get_script().resource_path).ends_with("devmenu.gd"):
		return
	if flight:
		flight._menu(func(): dev_menu(flight._back))
	else:
		dev_menu(func():
			if screen and screen.has_method("refresh"): screen.refresh())

func dev_menu(back: Callable) -> void:
	var d = load("res://scripts/devmenu.gd").new()
	d.main = self
	d.back = func(): close_overlay(); back.call()
	open_overlay(d)

## a YES / NO question that works while the game is paused (Y / N / ESC, or click)
func confirm(text: String, yes: Callable, no: Callable = Callable()) -> void:
	var c = Control.new()
	var dim = ColorRect.new(); dim.color = Color(0, 0, 0, 0.55); UI.full(dim); c.add_child(dim)
	var p = UI.panel()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -420; p.offset_right = 420; p.offset_top = -120; p.offset_bottom = 120
	c.add_child(p)
	var v = UI.vbox(20)
	p.add_child(v)
	var l = UI.label(text, 32, UI.YELLOW, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	var h = UI.hbox(30)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var do_yes = func(): close_overlay(); yes.call()
	var do_no = func():
		close_overlay()
		if no.is_valid(): no.call()
	h.add_child(UI.button("Y  YES", do_yes, 30, 200))
	h.add_child(UI.button("N  NO", do_no, 30, 200))
	v.add_child(h)
	c.set_meta("keys", {KEY_Y: do_yes, KEY_N: do_no, KEY_ESCAPE: do_no, KEY_ENTER: do_yes})
	open_overlay(c)

## a message box that waits for a key (used for the pause)
func notice(text: String, done: Callable, keys := [KEY_P, KEY_ESCAPE, KEY_ENTER, KEY_SPACE]) -> void:
	var c = Control.new()
	var p = UI.panel()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -360; p.offset_right = 360; p.offset_top = -90; p.offset_bottom = 90
	c.add_child(p)
	var v = UI.vbox(14)
	p.add_child(v)
	var l = UI.label(text, 36, UI.YELLOW, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var fin = func(): close_overlay(); done.call()
	v.add_child(UI.button("CONTINUE", fin, 26))
	var km = {}
	for k in keys: km[k] = fin
	c.set_meta("keys", km)
	open_overlay(c)

func _input(e: InputEvent) -> void:
	if overlay and overlay.has_meta("keys") and e is InputEventKey and e.pressed and not e.echo:
		var km: Dictionary = overlay.get_meta("keys")
		if km.has(e.keycode):
			get_viewport().set_input_as_handled()
			km[e.keycode].call()
