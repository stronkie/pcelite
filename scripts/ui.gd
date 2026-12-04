class_name UI
extends RefCounted
## Small helpers to build the screens in code: theme, labels, buttons, panels.

const ORANGE := Color(1.0, 0.62, 0.18)
const CYAN := Color(0.35, 0.85, 1.0)
const GREEN := Color(0.45, 1.0, 0.55)
const RED := Color(1.0, 0.32, 0.25)
const YELLOW := Color(1.0, 0.9, 0.35)
const WHITE := Color(0.95, 0.96, 1.0)
const GREY := Color(0.62, 0.66, 0.74)
const PANEL := Color(0.03, 0.05, 0.1, 0.62)

static var _theme: Theme
static var font_b: Font
static var font_s: Font
static var font_m: Font

static func theme() -> Theme:
	if _theme:
		return _theme
	font_b = load("res://fonts/FiraSans-Bold.ttf")
	font_s = load("res://fonts/FiraSans-SemiBold.ttf")
	font_m = load("res://fonts/AnonymousPro-Bold.ttf")
	var t = Theme.new()
	t.default_font = font_s
	t.default_font_size = 26
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.16, 0.88)
	sb.border_color = Color(0.25, 0.45, 0.7, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 16; sb.content_margin_right = 16
	sb.content_margin_top = 6; sb.content_margin_bottom = 6
	var sh = sb.duplicate()
	sh.bg_color = Color(0.12, 0.2, 0.34, 0.95)
	sh.border_color = ORANGE
	var sp = sb.duplicate()
	sp.bg_color = Color(0.3, 0.18, 0.05, 0.95)
	sp.border_color = ORANGE
	var sd = sb.duplicate()
	sd.bg_color = Color(0.05, 0.06, 0.08, 0.7)
	sd.border_color = Color(0.2, 0.22, 0.26, 0.8)
	for n in ["normal", "focus"]:
		t.set_stylebox(n, "Button", sb)
	t.set_stylebox("hover", "Button", sh)
	t.set_stylebox("pressed", "Button", sp)
	t.set_stylebox("disabled", "Button", sd)
	t.set_color("font_color", "Button", WHITE)
	t.set_color("font_hover_color", "Button", YELLOW)
	t.set_color("font_focus_color", "Button", WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.47, 0.52))
	var pn = StyleBoxFlat.new()
	pn.bg_color = PANEL
	pn.border_color = Color(0.25, 0.45, 0.7, 0.8)
	pn.set_border_width_all(2)
	pn.set_corner_radius_all(10)
	pn.set_content_margin_all(18)
	t.set_stylebox("panel", "PanelContainer", pn)
	t.set_color("font_color", "Label", WHITE)
	var le = sb.duplicate()
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", sh)
	var sc = StyleBoxFlat.new()
	sc.bg_color = Color(0.1, 0.14, 0.22, 0.8)
	sc.set_corner_radius_all(4)
	t.set_stylebox("scroll", "VScrollBar", sc)
	var gr = StyleBoxFlat.new()
	gr.bg_color = Color(0.35, 0.55, 0.85, 0.9)
	gr.set_corner_radius_all(4)
	t.set_stylebox("grabber", "VScrollBar", gr)
	t.set_stylebox("grabber_highlight", "VScrollBar", gr)
	_theme = t
	return t

static func label(text: String, size := 26, col := WHITE, bold := false) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		theme()
		l.add_theme_font_override("font", font_b)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l

static func wrap_label(text: String, size := 24, col := WHITE) -> Label:
	var l = label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	return l

static func button(text: String, cb: Callable, size := 26, minw := 0) -> Button:
	var b = Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	if minw > 0:
		b.custom_minimum_size.x = minw
	b.pressed.connect(func(): Snd.play("click", -6); cb.call())
	return b

static func panel() -> PanelContainer:
	return PanelContainer.new()

static func vbox(sep := 8) -> VBoxContainer:
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func hbox(sep := 8) -> HBoxContainer:
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func image(path: String, size := Vector2.ZERO, stretch := TextureRect.STRETCH_KEEP_ASPECT_COVERED) -> TextureRect:
	var r = TextureRect.new()
	r.texture = Art.tex(path)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = stretch
	if size != Vector2.ZERO:
		r.custom_minimum_size = size
	return r

static func background(path: String) -> Control:
	var root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var r = image(path)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(r)
	return root

static func full(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c

static func spacer(h := 10, w := 0) -> Control:
	var c = Control.new()
	c.custom_minimum_size = Vector2(w, h)
	return c

static func expand(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func bar(value: float, maxv: float, col: Color, w := 220, h := 16) -> Control:
	var b = ProgressBar.new()
	b.max_value = maxv
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size = Vector2(w, h)
	var bg = StyleBoxFlat.new(); bg.bg_color = Color(0.1, 0.1, 0.14, 0.9); bg.set_corner_radius_all(3)
	var fg = StyleBoxFlat.new(); fg.bg_color = col; fg.set_corner_radius_all(3)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b

## a panel in the middle of the screen that takes the size of what is in it
static func center_panel(parent: Control, minw := 0) -> PanelContainer:
	var p = PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.offset_left = 0; p.offset_right = 0; p.offset_top = 0; p.offset_bottom = 0
	if minw > 0: p.custom_minimum_size.x = minw
	parent.add_child(p)
	return p

## picks a font size so a text of this length fits a box
static func size_for(text: String, big := 32, chars_per_size := 5.0, box_chars := 900.0) -> int:
	var sz = big
	while sz > 18 and text.length() * sz / chars_per_size > box_chars * 32 / chars_per_size:
		sz -= 2
	return sz
