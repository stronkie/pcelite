extends Control
## Developer mode (CTRL+SHIFT+D; on the Amiga: hold HELP and press D).

var main
var back: Callable
var box: VBoxContainer
var msg: Label

func _ready() -> void:
	var dim = ColorRect.new(); dim.color = Color(0, 0, 0, 0.75); UI.full(dim); add_child(dim)
	var p = UI.panel()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -560; p.offset_right = 560; p.offset_top = -420; p.offset_bottom = 420
	add_child(p)
	box = UI.vbox(8)
	p.add_child(box)
	build()

func build() -> void:
	for ch in box.get_children(): ch.queue_free()
	box.add_child(UI.label("DEVELOPER MODE", 36, UI.ORANGE, true))
	var d = Game.dev
	var items = [
		["1 FLIGHT SHORTCUTS F1-F5: " + ("ON" if d["on"] else "OFF"), func(): d["on"] = not d["on"]],
		["2 GOD MODE (NO DAMAGE): " + ("ON" if d["god"] else "OFF"), func(): d["god"] = not d["god"]],
		["3 INFINITE FUEL: " + ("ON" if d["fuel"] else "OFF"), func(): d["fuel"] = not d["fuel"]],
		["4 KNOW ALL JUMP HOLES", _holes],
		["5 ADD 100000 CREDITS", func(): _need(func(): Game.pay(1000000); _say("100000 CR ADDED"))],
		["6 MAX OUT THE SHIP", _max],
		["7 NEXT STORY STAGE", func(): _need(func(): Game.c["story"] = mini(int(Game.c["story"]) + 1, 7); _say("STORY STAGE %d: %s" % [Game.c["story"], Game.objective()]))],
		["8 RANK UP", _rank],
		["9 TELEPORT TO THE TARGET STAR", _teleport],
	]
	for it in items:
		var b = UI.button(it[0], func(): it[1].call(); build(), 24)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(b)
	box.add_child(UI.label("F1 DOCK NOW   F2 REPAIR AND REFUEL   F3 DESTROY ALL SHIPS\nF4 PIRATES   F5 JUMP TO THE TARGET STAR NOW", 22, UI.GREY))
	msg = UI.label("", 24, UI.YELLOW)
	box.add_child(msg)
	box.add_child(UI.button("BACK  (ESC)", func(): back.call(), 24))

func _say(t: String) -> void:
	await get_tree().process_frame
	if msg: msg.text = t

func _need(cb: Callable) -> void:
	if not Game.playing:
		_say("START OR LOAD A GAME FIRST"); return
	cb.call()

func _holes() -> void:
	_need(func():
		for li in Data.links.size():
			if int(Data.links[li]["kind"]) == 2: Game.learn_hole(li)
		_say("ALL JUMP HOLES ARE ON YOUR CHART"))

func _max() -> void:
	_need(func():
		Game.c["ship"] = 2
		Game.c["laser"] = Data.EQ_MILITARY
		for e in [Data.EQ_CARGOBAY, Data.EQ_ECM, Data.EQ_SCOOPS, Data.EQ_SHIELD, Data.EQ_DOCKCOMP]: Game.set_eq(e)
		Game.c["missiles"] = Game.max_missiles(); Game.c["hull"] = Game.max_hull(); Game.c["fuel"] = Game.MAX_FUEL
		Game.c["batt"] = 9; Game.c["nano"] = 9; Game.c["mines"] = 9; Game.c["disrupt"] = 9
		_say("CONDOR, MILITARY LASER, ALL KIT"))

func _rank() -> void:
	_need(func():
		var r = Game.rank()
		if r >= 8: _say("ALREADY ELITE"); return
		Game.c["kills"] = Data.RANK_KILLS[r + 1]
		_say("RANK UP: " + Data.RANK_NAMES[r + 1]))

func _teleport() -> void:
	_need(func():
		if main.flight == null: _say("ONLY IN FLIGHT (OR USE F5)"); return
		back.call()
		main.flight.dev_jump())

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		get_viewport().set_input_as_handled()
		if e.keycode == KEY_ESCAPE:
			back.call(); return
		var n: int = e.keycode - KEY_1
		var btns = []
		for b in box.get_children():
			if b is Button: btns.append(b)
		if n >= 0 and n < 9 and n < btns.size():
			btns[n].emit_signal("pressed")
