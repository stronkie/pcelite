extends Control
## Options (steering, pitch, music, sound, mouse or joystick flying, screen)
## and the controls page.

var back: Callable
var show_keys = false
var box: VBoxContainer

const KEYS := """MOUSE                      STEER (THE SHIP TURNS TOWARD THE POINTER)
LEFT / RIGHT BUTTON        LASER / AFTERBURNER
CURSOR KEYS / JOYSTICK     ROLL AND PITCH (I INVERTS THE PITCH)
Q / E                      ROLL LEFT / ROLL RIGHT
SPACE / FIRE               LASER          W / S   FASTER / SLOWER
J OR TAB                   CRUISE ENGINE  Z       ENGINE KILL (DRIFT)
N                          NEXT NAV TARGET (STATION, PLANETS, GATES, LANES, BASES)
D                          AUTOPILOT / DOCK AT A BASE / DOCKING COMPUTER
H                          COURSE TO THE TARGET STAR (OVER THE GATES)
G / C                      GALAXY MAP / STAR CHART
T / M / U                  MISSILE: LOCK TARGET / FIRE / UNARM
4 / V                      ECM / CRUISE DISRUPTOR
B / R                      SHIELD BATTERY / NANOBOTS
K / X                      DROP A MINE / TRACTOR BEAM
F                          HAIL THE NAV TARGET
L                          LAND ON THE NEAREST PLANET (SLOWLY!)
F3 / F4                    CHASE CAMERA / COCKPIT FRAME ON-OFF
P / O / ESC                PAUSE / OPTIONS / QUIT TO THE TITLE
F11 OR ALT+ENTER           FULL SCREEN / WINDOW
Y                          SYSTEM MAP (CLICK A PLACE TO FLY THERE)
1 / 2 / 3                  WINGMEN: ATTACK MY TARGET / FORM UP / FREE FIGHT
MOUSE WHEEL / TAB+N        NEXT NAV TARGET     R-CLICK HOLD = AFTERBURNER
F12                        DEVELOPER MODE (CHEATS FOR TESTING)

FLY THROUGH A JUMP GATE TO THE NEXT STAR, OR INTO A TRADE LANE RING TO RACE
ALONG.  BASES: D ASKS TO DOCK.  THE BAR HAS JOBS, RUMOURS AND WINGMEN.
STATIONS: FLY SLOWLY INTO THE LIT DOCKING SLOT, OR USE A DOCKING COMPUTER (D).
SCANNER: RED HOSTILE, GREEN STATIONS AND BASES, YELLOW ROCKS AND CARGO,
BLUE POLICE AND NAVY, CYAN WINGMEN AND GATES."""

func _ready() -> void:
	var bgi = UI.image("backgrounds/options.jpg"); UI.full(bgi); bgi.modulate = Color(1, 1, 1, 0.9); add_child(bgi)
	var dim = ColorRect.new(); dim.color = Color(0, 0, 0, 0.35); UI.full(dim); add_child(dim)
	var p = UI.center_panel(self, 900)
	box = UI.vbox(12)
	p.add_child(box)
	build()

func build() -> void:
	for ch in box.get_children(): ch.queue_free()
	if show_keys:
		box.add_child(UI.label("CONTROLS", 36, UI.ORANGE, true))
		var l = UI.label(KEYS, 22)
		UI.theme()
		l.add_theme_font_override("font", UI.font_m)
		box.add_child(l)
		box.add_child(UI.button("BACK  (ESC)", func(): back.call(), 26))
		return
	box.add_child(UI.label("OPTIONS", 36, UI.ORANGE, true))
	var o = Game.opt
	var rows = [
		["1  STEERING", ["NORMAL", "SLOW", "FAST"][int(o["steer"])], func(): o["steer"] = (int(o["steer"]) + 1) % 3],
		["2  PITCH (STICK DOWN)", "INVERTED" if o["invert"] else "NORMAL", func(): o["invert"] = not o["invert"]],
		["3  MUSIC", "ON" if o["music"] else "OFF", func(): o["music"] = not o["music"]; Snd.refresh_music()],
		["4  SOUND EFFECTS", ["LOUD", "SOFT", "OFF"][int(o["sfx"])], func(): o["sfx"] = (int(o["sfx"]) + 1) % 3],
		["5  FLYING WITH", "MOUSE" if o["mouse"] else "JOYSTICK / KEYS", func(): o["mouse"] = not o["mouse"]],
		["6  SCREEN", "FULL SCREEN" if o["fullscreen"] else "WINDOW", func(): o["fullscreen"] = not o["fullscreen"]; Game.apply_window()],
		["7  COCKPIT FRAME", "ON" if o["cockpit"] else "OFF", func(): o["cockpit"] = not o["cockpit"]],
		["8  CAMERA", "CHASE" if int(o["camera"]) == 1 else "COCKPIT", func(): o["camera"] = 1 - int(o["camera"])],
		["9  TEXT SIZE", ["NORMAL", "SMALL", "LARGE"][int(o.get("ui_scale", 0))], func(): o["ui_scale"] = (int(o.get("ui_scale", 0)) + 1) % 3; Game.apply_window()],
		["0  DIFFICULTY", ["EASY", "NORMAL", "HARD"][int(o.get("difficulty", 1))], func(): o["difficulty"] = (int(o.get("difficulty", 1)) + 1) % 3],
		["-  GRAPHICS", ["FAST", "BEAUTIFUL"][int(o.get("quality", 1))], func(): o["quality"] = 1 - int(o.get("quality", 1))],
	]
	for r in rows:
		var h = UI.hbox(20)
		var a = UI.label(r[0], 28); a.custom_minimum_size.x = 420
		h.add_child(a)
		var cb: Callable = r[2]
		h.add_child(UI.expand(UI.button(r[1], func(): cb.call(); Game.save_options(); build(), 26)))
		box.add_child(h)
	box.add_child(UI.label("SAVED ON THIS PC.  CHANGE IT ANY TIME WITH O IN FLIGHT.  F12: DEVELOPER MODE", 20, UI.GREY))
	box.add_child(UI.button("BACK  (ESC)", func(): back.call(), 26))

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		get_viewport().set_input_as_handled()
		if e.keycode == KEY_ESCAPE or e.keycode == KEY_O:
			back.call()
			return
		if show_keys: return
		var n: int = e.keycode - KEY_1
		if e.keycode >= KEY_KP_1 and e.keycode <= KEY_KP_9: n = e.keycode - KEY_KP_1
		if e.keycode == KEY_0 or e.keycode == KEY_KP_0: n = 9
		if e.keycode == KEY_MINUS: n = 10
		var btns = []
		for h in box.get_children():
			if h is HBoxContainer: btns.append(h.get_child(1))
		if n >= 0 and n < btns.size():
			btns[n].emit_signal("pressed")
