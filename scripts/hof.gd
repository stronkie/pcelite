extends Control
## The Hall of Fame: the 8 best commanders.  Score: credits, +50 a kill,
## +500 a story chapter, +100 a contract.

var main
var entry_score = -1
var entry_rank = 0
var game_over = false
var edit: LineEdit

func _ready() -> void:
	var bg = UI.image("backgrounds/gameover.jpg" if game_over else "backgrounds/hof.jpg")
	UI.full(bg); add_child(bg)
	var p = UI.panel()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -620; p.offset_right = 620; p.offset_top = -420; p.offset_bottom = 420
	add_child(p)
	var v = UI.vbox(10)
	p.add_child(v)
	if game_over:
		v.add_child(UI.label("YOUR SHIP IS DESTROYED - GAME OVER", 38, UI.RED, true))
	v.add_child(UI.label("HALL OF FAME", 40, UI.ORANGE, true))
	var g = GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 40)
	v.add_child(g)
	for t in ["", "COMMANDER", "RANK", "SCORE"]:
		g.add_child(UI.label(t, 22, UI.GREY, true))
	for i in Game.hof.size():
		var h: Dictionary = Game.hof[i]
		g.add_child(UI.label("%d." % (i + 1), 28, UI.ORANGE))
		g.add_child(UI.label(str(h["name"]), 28))
		g.add_child(UI.label(Data.RANK_NAMES[clampi(int(h["rank"]), 0, 8)], 26, UI.CYAN))
		g.add_child(UI.label(str(h["score"]), 28, UI.YELLOW))
	if entry_score >= 0 and Game.hof_place(entry_score) >= 0:
		v.add_child(UI.spacer(10))
		v.add_child(UI.label("YOUR SCORE: %d - TYPE YOUR NAME AND PRESS RETURN" % entry_score, 26, UI.GREEN))
		edit = LineEdit.new()
		edit.text = "JACK STRONKS"
		edit.max_length = 16
		edit.add_theme_font_size_override("font_size", 30)
		edit.text_submitted.connect(func(t): _enter(t))
		v.add_child(edit)
		edit.call_deferred("grab_focus")
		edit.call_deferred("select_all")
	else:
		if entry_score >= 0:
			v.add_child(UI.label("YOUR SCORE: %d" % entry_score, 26, UI.GREEN))
		v.add_child(UI.button("BACK TO THE TITLE", main.show_title, 26))

func _enter(t: String) -> void:
	var n = t.strip_edges().to_upper()
	if n == "": n = "JACK STRONKS"
	Game.hof_add(n, entry_score, entry_rank)
	Game.playing = false
	main.show_title()

func _unhandled_input(e: InputEvent) -> void:
	if edit == null and e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE]:
		main.show_title()
