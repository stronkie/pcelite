extends Control
## The title screen: 1 NEW  2 LOAD  3 KEYS  4 OPTIONS  5 SCORES

var main
var msg: Label
var t = 0.0
var logo: TextureRect

func _ready() -> void:
	if main.flight == null:
		var bg = UI.image("backgrounds/title.jpg")
		UI.full(bg)
		add_child(bg)
	var shade = ColorRect.new()
	shade.color = Color(0, 0, 0.03, 0.12)
	UI.full(shade)
	add_child(shade)
	logo = UI.image("ui/logo.png", Vector2.ZERO, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.offset_left = -620; logo.offset_right = 620; logo.offset_top = 50; logo.offset_bottom = 370
	add_child(logo)
	var p = UI.panel()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.offset_left = -300; p.offset_right = 300; p.offset_top = -20; p.offset_bottom = -20
	add_child(p)
	p.modulate.a = 0.0
	create_tween().tween_property(p, "modulate:a", 1.0, 1.0).set_delay(0.6)
	var v = UI.vbox(10)
	p.add_child(v)
	v.add_child(UI.button("1  NEW GAME", main.new_game, 30))
	var lb = UI.button("2  LOAD GAME", _load, 30)
	lb.disabled = not Game.has_save()
	v.add_child(lb)
	v.add_child(UI.button("3  CONTROLS", func(): main.controls(func(): pass), 30))
	v.add_child(UI.button("4  OPTIONS", func(): main.options(func(): pass), 30))
	v.add_child(UI.button("5  HALL OF FAME", main.show_hof, 30))
	var h = UI.hbox(10)
	h.add_child(UI.expand(UI.button("ITCH.IO", func(): OS.shell_open(Data.ITCH_URL), 22)))
	h.add_child(UI.expand(UI.button("DISCORD", func(): OS.shell_open(Data.DISCORD_URL), 22)))
	v.add_child(h)
	v.add_child(UI.button("QUIT", func(): get_tree().quit(), 24))
	msg = UI.label("", 24, UI.YELLOW)
	msg.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.offset_left = -700; msg.offset_right = 700; msg.offset_top = -150; msg.offset_bottom = -110
	add_child(msg)
	if Game.DEMO:
		var dl = UI.label("FREE DEMO", 44, UI.YELLOW, true)
		dl.set_anchors_preset(Control.PRESET_CENTER_TOP)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.offset_left = -400; dl.offset_right = 400; dl.offset_top = 360; dl.offset_bottom = 420
		add_child(dl)
	var foot = UI.label("CREATED BY MARK STRONKS, STRONKIE SOFT  -  ENHANCED EDITION V%s FOR PC%s  -  THE REAL STARS NEAR SOL AWAIT YOU" % [Data.VERSION, "  -  DEMO: 3 STAR SYSTEMS, THE FIRST TWO CHAPTERS" if Game.DEMO else ""], 22, UI.GREY)
	foot.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.offset_left = -900; foot.offset_right = 900; foot.offset_top = -60; foot.offset_bottom = -24
	add_child(foot)

func _process(d: float) -> void:
	t += d
	logo.modulate = Color(1, 1, 1, 0.9 + 0.1 * sin(t * 2.0))

func _load() -> void:
	if not Game.has_save():
		msg.text = "NO SAVED GAME FOUND"; return
	Game.slot_menu(main, false, _loaded)

func _loaded(ok: bool, slot) -> void:
	if ok:
		main.dock(0, true)
	elif str(slot) != "-1":
		msg.text = "THAT SAVED GAME COULD NOT BE LOADED"

func _unhandled_input(e: InputEvent) -> void:
	if main.overlay: return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1, KEY_KP_1: main.new_game()
			KEY_2, KEY_KP_2: _load()
			KEY_3, KEY_KP_3: main.controls(func(): pass)
			KEY_4, KEY_KP_4: main.options(func(): pass)
			KEY_5, KEY_KP_5: main.show_hof()
