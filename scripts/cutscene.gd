extends Control
## A cut scene of "The Lazarus Signal": picture, the speaker's portrait,
## the text typed out.  SPACE / ENTER / click: next page.  ESC: skip.

var scene_name = ""
var done: Callable
var pages: Array = []
var page = -1
var shown = 0.0
var text: Label
var name_l: Label
var portrait: TextureRect
var full_text = ""
var finished = false
var bgimg: TextureRect
var kt = 0.0

func _ready() -> void:
	var d: Dictionary = Data.scenes[scene_name]
	pages = d["pages"]
	var bg = UI.image("cutscenes/%s.jpg" % Data.SCENE_ART.get(scene_name, "intro"))
	UI.full(bg); add_child(bg)
	bg.pivot_offset = Vector2(960, 540)
	bgimg = bg
	var stars = CPUParticles2D.new()
	stars.amount = 60; stars.lifetime = 8.0; stars.preprocess = 8.0
	stars.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	stars.emission_rect_extents = Vector2(1100, 600); stars.position = Vector2(960, 540)
	stars.gravity = Vector2.ZERO; stars.initial_velocity_min = 4; stars.initial_velocity_max = 14
	stars.direction = Vector2(-1, 0.1); stars.spread = 10
	stars.scale_amount_min = 1.0; stars.scale_amount_max = 2.5
	stars.color = Color(1, 1, 1, 0.5)
	add_child(stars)
	var shade = ColorRect.new(); shade.color = Color(0, 0, 0, 0.15); UI.full(shade); add_child(shade)
	var box = UI.panel()
	box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = 80; box.offset_right = -80; box.offset_top = -50; box.offset_bottom = -50
	box.name = "box"
	add_child(box)
	var h = UI.hbox(30)
	box.add_child(h)
	portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(240, 300)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	h.add_child(portrait)
	var v = UI.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	name_l = UI.label("", 34, UI.ORANGE, true)
	v.add_child(name_l)
	text = UI.wrap_label("", 30)
	text.custom_minimum_size = Vector2(900, 200)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(text)
	var hint = UI.label("SPACE / CLICK: NEXT     ESC: SKIP", 20, UI.GREY)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(hint)
	next_page()

func next_page() -> void:
	if finished: return
	if page >= 0 and shown < full_text.length():
		shown = full_text.length()
		return
	page += 1
	if page >= pages.size():
		finished = true
		done.call()
		return
	var sp: int = int(pages[page][0])
	full_text = str(pages[page][1])
	text.add_theme_font_size_override("font_size", 30 if full_text.length() < 200 else 26)
	text.text = full_text
	shown = 0.0
	name_l.text = Data.speakers[sp] if sp < 6 else ""
	var pk: String = Data.PORTRAITS[sp] if sp < 6 else "narrator"
	portrait.texture = Art.tex("portraits/%s.png" % pk)
	portrait.modulate.a = 0.0
	create_tween().tween_property(portrait, "modulate:a", 1.0, 0.35)
	if page == 0:
		var bx = get_node("box")
		bx.modulate.a = 0.0
		create_tween().tween_property(bx, "modulate:a", 1.0, 0.6)
	portrait.self_modulate = Color(0.7, 1.0, 0.95, 0.9) if sp == 1 else Color.WHITE

func _process(d: float) -> void:
	kt += d
	if bgimg:
		bgimg.scale = Vector2.ONE * (1.04 + 0.06 * sin(kt * 0.05))
		bgimg.position = Vector2(sin(kt * 0.07) * 30, cos(kt * 0.05) * 18)
	if portrait:
		portrait.scale = Vector2.ONE * (1.0 + 0.012 * sin(kt * 1.6))
		portrait.pivot_offset = portrait.size * 0.5
	if finished: return
	if shown < full_text.length():
		var before = int(shown)
		shown += d * 55.0
		if int(shown) != before and int(shown) % 3 == 0:
			Snd.play("type", -14)
	text.text = full_text.substr(0, int(shown))

func _input(e: InputEvent) -> void:
	if finished: return
	if (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventJoypadButton and e.pressed):
		get_viewport().set_input_as_handled()
		if e is InputEventKey and e.keycode == KEY_ESCAPE:
			finished = true
			done.call()
			return
		next_page()
