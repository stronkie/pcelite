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

func _ready() -> void:
	var d: Dictionary = Data.scenes[scene_name]
	pages = d["pages"]
	var bg = UI.image("cutscenes/%s.jpg" % Data.SCENE_ART.get(scene_name, "intro"))
	UI.full(bg); add_child(bg)
	var shade = ColorRect.new(); shade.color = Color(0, 0, 0, 0.15); UI.full(shade); add_child(shade)
	var box = UI.panel()
	box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_left = 80; box.offset_right = -80; box.offset_top = -380; box.offset_bottom = -50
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
	text = UI.wrap_label("", 32)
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
	shown = 0.0
	name_l.text = Data.speakers[sp] if sp < 6 else ""
	var pk: String = Data.PORTRAITS[sp] if sp < 6 else "narrator"
	portrait.texture = Art.tex("portraits/%s.png" % pk)
	if sp == 1:
		portrait.modulate = Color(0.7, 1.0, 0.95, 0.9)
	else:
		portrait.modulate = Color.WHITE

func _process(d: float) -> void:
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
