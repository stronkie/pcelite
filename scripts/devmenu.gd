extends Control
## Developer mode: F12 (or CTRL+SHIFT+D) on the title, in a station or in
## flight.  On the Amiga: hold HELP and press D.  All the cheats to test the game.

var main
var back: Callable
var box: VBoxContainer
var msg: Label
var keys = {}
var _jumps = ["SOL", "BARNARDS STAR", "SIRIUS", "WOLF 359", "TAU CETI"]

func _ready() -> void:
	var dim = ColorRect.new(); dim.color = Color(0, 0, 0, 0.75); UI.full(dim); add_child(dim)
	var p = UI.center_panel(self, 1300)
	box = UI.vbox(8)
	p.add_child(box)
	build()

func _items() -> Array:
	var d = Game.dev
	var fl = main.flight
	return [
		["1", "FLIGHT SHORTCUTS F1-F7: " + ("ON" if d["on"] else "OFF"), func(): d["on"] = not d["on"]],
		["2", "GOD MODE (NO DAMAGE): " + ("ON" if d["god"] else "OFF"), func(): d["god"] = not d["god"]],
		["3", "INFINITE FUEL: " + ("ON" if d["fuel"] else "OFF"), func(): d["fuel"] = not d["fuel"]],
		["4", "INFINITE MISSILES AND KIT: " + ("ON" if d.get("ammo", false) else "OFF"), func(): d["ammo"] = not d.get("ammo", false)],
		["5", "ADD 100000 CREDITS", func(): _need(func(): Game.pay(1000000); _say("100000 CR ADDED"))],
		["6", "MAX OUT THE SHIP (VALKYRIE, ALL KIT)", _max],
		["7", "NEXT STORY STAGE", func(): _need(func(): Game.c["story"] = mini(int(Game.c["story"]) + 1, 7); _say("STORY STAGE %d: %s" % [Game.c["story"], Game.objective()]))],
		["8", "PREVIOUS STORY STAGE", func(): _need(func(): Game.c["story"] = maxi(int(Game.c["story"]) - 1, 0); _say("STORY STAGE %d: %s" % [Game.c["story"], Game.objective()]))],
		["9", "RANK UP", _rank],
		["0", "TELEPORT TO THE TARGET STAR" + ("" if fl else " (IN FLIGHT)"), _teleport],
		["A", "KNOW ALL JUMP HOLES", _holes],
		["B", "REFILL: FUEL, HULL, SHIELDS, MISSILES, KIT", _refill],
		["C", "CLEAN RECORD + EVERY FACTION LIKES YOU", func(): _need(func(): Game.c["legal"] = 0; Game.c["rep"] = [80, 80, 60]; _say("CLEAN AND LOVED"))],
		["E", "FREE WINGMAN (FALCON)", func(): _need(func(): Game.c["wing"] = mini(3, Game.wing_count() + 1); _say("WINGMAN HIRED (WITH YOU AFTER THE NEXT JUMP OR LAUNCH)"))],
		["P", "SPAWN PIRATES NEAR YOU" + ("" if fl else " (IN FLIGHT)"), func(): _fl(func(f): f.dev_spawn("talon", 3); _say("PIRATES!"))],
		["K", "SPAWN KHARR FIGHTERS" + ("" if fl else " (IN FLIGHT)"), func(): _fl(func(f): f.dev_spawn("kharr", 2); _say("KHARR!"))],
		["X", "DESTROY ALL SHIPS NEAR YOU" + ("" if fl else " (IN FLIGHT)"), func(): _fl(func(f): f.dev_kill_all(); _say("ALL SHIPS DESTROYED"))],
		["F", "DOCK AT THE STATION NOW" + ("" if fl else " (IN FLIGHT)"), func(): _fl(func(f): back.call(); f._dock(0))],
		["J", "JUMP: SOL, BARNARD, SIRIUS, WOLF 359, TAU CETI (CYCLE)", _cycle_jump],
		["L", "EVERY SHIP AND ITEM SOLD EVERYWHERE: " + ("ON" if d.get("shops", false) else "OFF"), func(): d["shops"] = not d.get("shops", false)],
	]

func build() -> void:
	for ch in box.get_children(): ch.queue_free()
	keys.clear()
	box.add_child(UI.label("DEVELOPER MODE  (F12)", 36, UI.ORANGE, true))
	var g = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 6)
	box.add_child(g)
	for it in _items():
		var cb: Callable = it[2]
		var b = UI.button(it[0] + "  " + it[1], func(): cb.call(); build(), 21, 620)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		g.add_child(b)
		keys[OS.find_keycode_from_string(it[0])] = b
	box.add_child(UI.wrap_label("IN FLIGHT WITH SHORTCUTS ON:  F1 DOCK NOW   F2 REPAIR + REFUEL   F5 PIRATES   F6 JUMP TO THE TARGET STAR   F7 DESTROY ALL SHIPS.   ON THE MAP (DEV ON): TELEPORT TO ANY STAR.", 20, UI.GREY))
	if Game.playing:
		box.add_child(UI.label("CREDITS %s   RANK %s   STORY %d: %s" % [Data.cr(Game.credits()), Data.RANK_NAMES[Game.rank()], Game.c["story"], Game.objective()], 20, UI.CYAN))
	msg = UI.label("", 24, UI.YELLOW)
	box.add_child(msg)
	box.add_child(UI.button("BACK  (ESC)", func(): back.call(), 24))

func _say(t: String) -> void:
	await get_tree().process_frame
	if is_instance_valid(msg): msg.text = t

func _need(cb: Callable) -> void:
	if not Game.playing:
		_say("START OR LOAD A GAME FIRST"); return
	cb.call()

func _fl(cb: Callable) -> void:
	if main.flight == null:
		_say("ONLY IN FLIGHT"); return
	cb.call(main.flight)

func _holes() -> void:
	_need(func():
		for li in Data.links.size():
			if int(Data.links[li]["kind"]) == 2: Game.learn_hole(li)
		_say("ALL JUMP HOLES ARE ON YOUR CHART"))

func _refill() -> void:
	_need(func():
		Game.c["missiles"] = Game.max_missiles(); Game.c["hull"] = Game.max_hull(); Game.c["fuel"] = Game.MAX_FUEL
		Game.c["batt"] = 9; Game.c["nano"] = 9; Game.c["mines"] = 9; Game.c["disrupt"] = 9
		if main.flight: main.flight.shield = Game.max_shield()
		_say("ALL FULL"))

func _max() -> void:
	_need(func():
		Game.c["ship"] = 4
		Game.c["laser"] = Data.EQ_MILITARY
		for e in [Data.EQ_CARGOBAY, Data.EQ_ECM, Data.EQ_SCOOPS, Data.EQ_SHIELD, Data.EQ_DOCKCOMP]: Game.set_eq(e)
		Game.c["missiles"] = Game.max_missiles(); Game.c["hull"] = Game.max_hull(); Game.c["fuel"] = Game.MAX_FUEL
		Game.c["batt"] = 9; Game.c["nano"] = 9; Game.c["mines"] = 9; Game.c["disrupt"] = 9
		_say("VALKYRIE, MILITARY LASER, ALL KIT (THE NEW SHIP SHOWS AFTER YOUR NEXT LAUNCH)"))

func _rank() -> void:
	_need(func():
		var r = Game.rank()
		if r >= 8: _say("ALREADY ELITE"); return
		Game.c["kills"] = Data.RANK_KILLS[r + 1]
		_say("RANK UP: " + Data.RANK_NAMES[r + 1]))

func _teleport() -> void:
	_fl(func(f):
		back.call()
		f.dev_jump())

func _cycle_jump() -> void:
	_fl(func(f):
		var cur = _jumps.find(str(Game.cur_sys()["key"]))
		Game.c["target"] = Data.sys_by_key(_jumps[(cur + 1) % _jumps.size()])
		back.call()
		f.dev_jump())

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		get_viewport().set_input_as_handled()
		if e.keycode in [KEY_ESCAPE, KEY_F12]:
			back.call(); return
		var k = e.keycode
		if k >= KEY_KP_0 and k <= KEY_KP_9: k = KEY_0 + (k - KEY_KP_0)
		if keys.has(k):
			keys[k].emit_signal("pressed")
