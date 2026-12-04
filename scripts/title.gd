extends Control
## The title screen: 1 NEW  2 LOAD  3 KEYS  4 OPTIONS  5 SCORES

var main
var msg: Label
var t = 0.0
var logo: TextureRect

func _ready() -> void:
	var bg = UI.image("backgrounds/title.jpg")
	UI.full(bg)
	add_child(bg)
	var shade = ColorRect.new()
	shade.color = Color(0, 0, 0.03, 0.25)
	UI.full(shade)
	add_child(shade)
	logo = UI.image("ui/logo.png", Vector2.ZERO, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.offset_left = -620; logo.offset_right = 620; logo.offset_top = 50; logo.offset_bottom = 370
	add_child(logo)
	var p = UI.panel()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -300; p.offset_right = 300; p.offset_top = -40; p.offset_bottom = 400
	add_child(p)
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
	var foot = UI.label("CREATED BY MARK STRONKS, STRONKIE SOFT  -  ENHANCED EDITION V%s FOR PC  -  THE REAL STARS NEAR SOL AWAIT YOU" % Data.VERSION, 22, UI.GREY)
	foot.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.offset_left = -900; foot.offset_right = 900; foot.offset_top = -60; foot.offset_bottom = -24
	add_child(foot)

func _process(d: float) -> void:
	t += d
	logo.modulate = Color(1, 1, 1, 0.9 + 0.1 * sin(t * 2.0))

func _load() -> void:
	if not main.load_game():
		msg.text = "NO SAVED GAME FOUND"

func _unhandled_input(e: InputEvent) -> void:
	if main.overlay: return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1, KEY_KP_1: main.new_game()
			KEY_2, KEY_KP_2: _load()
			KEY_3, KEY_KP_3: main.controls(func(): pass)
			KEY_4, KEY_KP_4: main.options(func(): pass)
			KEY_5, KEY_KP_5: main.show_hof()
			KEY_D:
				if e.ctrl_pressed and e.shift_pressed:
					main.dev_menu(func(): pass)
