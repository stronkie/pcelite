extends Control
## Docked at a station, planet port or base: 1 launch 2 market 3 equipment
## 4 shipyard 5 maps 6 star chart 7 bulletin board 8 the bar 9 commander
## 0 system data, save game, options, quit.  Behind the menus: the live 3D
## inside of the port; every option walks you to its room.

var main
var interior
var content: VBoxContainer
var cpanel: PanelContainer
var title_l: Label
var info_l: Label
var toast: Label
var toast_t = 0.0
var page = ""
var sel_ship = -1
var bar_sel = -1
var msgs: Array = []
var busy = false
var fade: ColorRect

const ROOM_OF = {"home": "hangar", "market": "market", "equipment": "equipment", "shipyard": "shipyard", "bulletin": "bulletin",
	"bar": "bar", "commander": "commander", "sysdata": "sysdata"}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	interior = load("res://scripts/interior.gd").new()
	main.add_child(interior)
	interior.setup(Game.port_kind())
	interior.st = self
	var top = UI.panel()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 24; top.offset_right = -24; top.offset_top = 16; top.offset_bottom = 90
	add_child(top)
	var th = UI.hbox(30)
	top.add_child(th)
	title_l = UI.label("", 32, UI.ORANGE, true)
	title_l.clip_text = true
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(title_l)
	info_l = UI.label("", 22, UI.WHITE)
	info_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	th.add_child(info_l)
	var menu = UI.panel()
	menu.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	menu.offset_left = 24; menu.offset_right = 330; menu.offset_top = 106; menu.offset_bottom = -24
	add_child(menu)
	var msc = ScrollContainer.new()
	msc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu.add_child(msc)
	var mv = UI.vbox(6)
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msc.add_child(mv)
	var items = [["1  LAUNCH", _launch], ["2  MARKET", func(): show_page("market")], ["3  EQUIPMENT", func(): show_page("equipment")],
		["4  SHIPYARD", func(): show_page("shipyard")], ["5  MAPS", func(): main.map_screen(0, refresh)],
		["6  STAR CHART", func(): main.galaxy_map(true, refresh)], ["7  BULLETIN BOARD", func(): show_page("bulletin")],
		["8  THE BAR", func(): show_page("bar")], ["9  COMMANDER", func(): show_page("commander")],
		["0  SYSTEM DATA", func(): show_page("sysdata")], ["W  WALK AROUND", _walk], ["S  SAVE GAME", _save], ["O  OPTIONS", func(): main.options(refresh)],
		["Q  QUIT TO TITLE", _quit]]
	for it in items:
		var b = UI.button(it[0], it[1], 23)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.mouse_entered.connect(func(): Snd.play("hover", -12))
		mv.add_child(b)
	cpanel = UI.panel()
	cpanel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	cpanel.offset_left = -900; cpanel.offset_right = -24; cpanel.offset_top = 106; cpanel.offset_bottom = -24
	add_child(cpanel)
	var sc = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cpanel.add_child(sc)
	content = UI.vbox(8)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	toast = UI.label("", 26, UI.YELLOW, true)
	toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.offset_left = -560; toast.offset_right = 160; toast.offset_top = -130; toast.offset_bottom = -40
	add_child(toast)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.full(fade)
	add_child(fade)

func _exit_tree() -> void:
	if is_instance_valid(interior):
		interior.queue_free()
	Snd.ambience("")

func arrive(with_anim := false) -> void:
	Game.new_market()
	Game.new_offers()
	Game.new_patrons()
	msgs = []
	var m = Game.check_contract_dock()
	if m != "": msgs.append(m)
	m = Game.check_elite()
	if m != "": msgs.append(m)
	if Game.c["legal"] == 1 and Game.rng.randf() < 0.3:
		Game.c["legal"] = 0
		msgs.append("YOUR RECORD IS CLEAN AGAIN")
	if Game.has_method("autosave"): Game.autosave()
	var sc = Game.story_scene_at_port()
	if sc != "":
		var port: int = Game.c["port"]
		main.play_scene(sc, main.dock.bind(port, true))
		return
	interior.update_market_board()
	interior.update_bulletin()
	refresh()
	show_page("home")
	if with_anim:
		busy = true
		cpanel.modulate.a = 0.0
		interior.arrive_anim(func():
			busy = false
			create_tween().tween_property(cpanel, "modulate:a", 1.0, 0.4))
	if msgs.size() > 0:
		say(" / ".join(msgs))

func say(t: String) -> void:
	toast.text = t
	toast_t = 5.0

func _process(d: float) -> void:
	if toast_t > 0:
		toast_t -= d
		toast.modulate.a = clampf(toast_t, 0, 1)

func refresh() -> void:
	var s = Game.cur_sys()
	title_l.text = "%s  -  %s" % [Game.port_name(), s["name"]]
	info_l.text = "%s    HOLD %d/%dT    FUEL %d%%    DAY %d" % [Data.cr(Game.credits()), Game.cargo_used(), Game.cargo_cap(), Game.c["fuel"], Game.c["day"]]
	if page != "":
		_build(page)

func _clear() -> void:
	for ch in content.get_children():
		ch.queue_free()

func _h(t: String) -> void:
	content.add_child(UI.label(t, 30, UI.ORANGE, true))

func _w(t: String, size := 22, col := UI.WHITE) -> Label:
	var l = UI.wrap_label(t, size, col)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(l)
	return l

func show_page(p: String) -> void:
	if busy: return
	page = p
	interior.goto(ROOM_OF.get(p, "hangar"))
	cpanel.modulate.a = 0.0
	cpanel.position.x += 40
	var tw = create_tween()
	tw.tween_property(cpanel, "modulate:a", 1.0, 0.35).set_delay(0.25)
	tw.parallel().tween_property(cpanel, "position:x", cpanel.position.x - 40, 0.35).set_delay(0.25)
	_build(p)

func _build(p: String) -> void:
	_clear()
	call("page_" + p)

# ------------------------------------------------------------------ pages
func page_home() -> void:
	var s = Game.cur_sys()
	_h("WELCOME, COMMANDER STRONKS")
	var greet = {"station": "DOCKING COMPLETE. THE STATION IS AT YOUR SERVICE.", "port": "YOU HAVE LANDED. THE SPACEPORT IS AT YOUR SERVICE.",
		"outpost": "WELCOME TO THE OUTPOST. NO QUESTIONS ASKED.", "battleship": "WELCOME ABOARD, CIVILIAN. KEEP YOUR RECORD CLEAN.",
		"pirbase": "BLACK NOVA ROCK. KEEP YOUR HANDS WHERE WE CAN SEE THEM."}.get(Game.port_kind(), "")
	_w(greet, 24, UI.CYAN)
	content.add_child(UI.label("MISSION", 22, UI.ORANGE, true))
	_w(Game.objective(), 24)
	content.add_child(UI.label("CONTRACT", 22, UI.ORANGE, true))
	_w(Game.contract_text(), 22)
	var nw = Game.news_for(int(Game.c["system"]))
	if nw >= 0:
		content.add_child(UI.label("NEWS", 22, UI.ORANGE, true))
		_w(str(Data.NEWS[nw]["text"]), 22, UI.YELLOW)
	_w("%s  -  %s  -  %s  -  TECH LEVEL %d" % [s["name"], Data.GOV_NAMES[int(s["gov"])], Data.ECON_NAMES[int(s["econ"])], s["tech"]], 20, UI.GREY)
	var tgt: Dictionary = Data.systems[int(Game.c["target"])]
	var j = Data.jumps(int(Game.c["system"]), int(Game.c["target"]), Game.c["holes"])
	_w("TARGET STAR: %s (%s)" % [tgt["name"], ("%d GATE JUMPS" % j) if j >= 0 else "NO KNOWN ROUTE"], 20, UI.GREY)

func page_market() -> void:
	_h("MARKET")
	var nw = Game.news_for(int(Game.c["system"]))
	if nw >= 0: _w("NEWS: " + str(Data.NEWS[nw]["text"]), 20, UI.YELLOW)
	var pv = _preview("goods/%s.png" % Data.slug(Data.goods[0]["name"]))
	var g = GridContainer.new()
	g.columns = 9
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 4)
	content.add_child(g)
	for t in ["", "GOODS", "PRICE", "STOCK", "HOLD", "", "", "", ""]:
		g.add_child(UI.label(t, 18, UI.GREY, true))
	for i in Data.goods.size():
		var gd: Dictionary = Data.goods[i]
		var gp = "goods/%s.png" % Data.slug(gd["name"])
		var ic = UI.image(gp, Vector2(54, 36), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		g.add_child(ic)
		var nl = UI.label(gd["name"], 20); nl.custom_minimum_size.x = 170
		g.add_child(nl)
		for hv in [ic, nl]:
			hv.mouse_filter = Control.MOUSE_FILTER_STOP
			hv.mouse_entered.connect(_show_pic.bind(pv, gp))
		g.add_child(UI.label(Data.cr(int(Game.market["price"][i])), 20, UI.CYAN))
		g.add_child(UI.label("%dT" % Game.market["qty"][i], 20))
		g.add_child(UI.label("%dT" % Game.c["cargo"][i], 20, UI.GREEN if Game.c["cargo"][i] > 0 else UI.GREY))
		var ii: int = i
		var bb = UI.button("BUY", func(): _trade(ii, 1), 17)
		bb.mouse_entered.connect(_show_pic.bind(pv, gp))
		g.add_child(bb)
		g.add_child(UI.button("MAX", func(): _trade(ii, 999), 17))
		g.add_child(UI.button("SELL", func(): _trade(ii, -1), 17))
		g.add_child(UI.button("ALL", func(): _trade(ii, -999), 17))
	_w("HOLD %dT OF %dT    MISSION CARGO %dT    %s" % [Game.cargo_used(), Game.cargo_cap(), Game.c["cargo"][12], Data.cr(Game.credits())], 20, UI.GREY)
	if Game.has_method("trade_tips_here"):
		var tips = Game.trade_tips_here()
		if tips != "":
			content.add_child(UI.label("TRADE COMPUTER", 22, UI.ORANGE, true))
			_w(tips, 18, UI.CYAN)

## a big picture at the top of the market and equipment pages: whatever the mouse is on
var last_pic = {}

func _preview(path: String) -> TextureRect:
	var pv = UI.image(last_pic.get(page, path), Vector2(0, 230), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(pv)
	return pv

func _show_pic(pv: TextureRect, path: String) -> void:
	if is_instance_valid(pv): pv.texture = Art.tex(path)
	last_pic[page] = path

func _trade(i: int, n: int) -> void:
	var done = 0
	if n > 0:
		done = Game.buy(i, n)
		if done == 0:
			say("NOT ENOUGH CREDITS" if Game.credits() < int(Game.market["price"][i]) else ("CARGO HOLD FULL" if Game.cargo_free() <= 0 else "NONE FOR SALE"))
			Snd.play("error")
	else:
		done = Game.sell(i, -n)
	if done > 0:
		Snd.play("cash", -6)
	interior.update_market_board()
	refresh()

func page_equipment() -> void:
	_h("EQUIPMENT  -  TECH LEVEL %d" % Game.cur_sys()["tech"])
	_w("LASER: %s   MISSILES %d/%d   BATTERIES %d   NANOBOTS %d   MINES %d   DISRUPTORS %d" % [Game.laser_name(), Game.c["missiles"], Game.max_missiles(), Game.c["batt"], Game.c["nano"], Game.c["mines"], Game.c["disrupt"]], 18, UI.GREY)
	var pv = _preview("equipment/eq_01.png")
	var g = GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 4)
	content.add_child(g)
	for e in Data.equip.size():
		var ed: Dictionary = Data.equip[e]
		var ep = "equipment/eq_%02d.png" % e
		var ic = UI.image(ep, Vector2(54, 36), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		g.add_child(ic)
		var nl = UI.wrap_label(str(ed["name"]).strip_edges(), 19); nl.custom_minimum_size.x = 300
		g.add_child(nl)
		for hv in [ic, nl]:
			hv.mouse_filter = Control.MOUSE_FILTER_STOP
			hv.mouse_entered.connect(_show_pic.bind(pv, ep))
		g.add_child(UI.label(Data.cr(Game.eq_price(e)), 19, UI.CYAN))
		var st = Game.eq_state(e)
		var sl = UI.label(st, 16, UI.GREEN if st == "FITTED" else UI.RED); sl.custom_minimum_size.x = 150
		g.add_child(sl)
		var ee: int = e
		var b = UI.button("BUY", func(): _buy_eq(ee), 17)
		b.mouse_entered.connect(_show_pic.bind(pv, ep))
		b.disabled = st != ""
		g.add_child(b)

func _buy_eq(e: int) -> void:
	var why = Game.buy_eq(e)
	if why == "":
		say("DONE. THANK YOU, COMMANDER")
		Snd.play("cash", -6)
	else:
		say(why)
		Snd.play("error")
	refresh()

func page_shipyard() -> void:
	_h("SHIPYARD")
	if Game.port_kind() in ["outpost", "pirbase"] and not Game.dev.get("shops", false):
		_w("THERE IS NO SHIPYARD HERE.", 24, UI.GREY)
		return
	if sel_ship < 0: sel_ship = int(Game.c["ship"])
	interior.show_ship(sel_ship)
	for i in Data.ships.size():
		var sd: Dictionary = Data.ships[i]
		var ii: int = i
		var t = str(sd["name"]).replace("  ", " - ")
		if i == int(Game.c["ship"]): t += "  (YOURS)"
		var b = UI.button(t, func(): sel_ship = ii; interior.show_ship(ii); _build("shipyard"), 20)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if i == sel_ship: b.modulate = UI.YELLOW
		content.add_child(b)
	var sd: Dictionary = Data.ships[sel_ship]
	content.add_child(UI.label(str(sd["name"]).replace("  ", " - "), 26, UI.ORANGE, true))
	_w("PRICE %s\nCARGO %dT    SPEED %d    HULL %d    SHIELDS %d\nMISSILES %d    GUNS %d    TURRETS %d    TECH LEVEL %d" % [
		Data.cr(int(sd["price"]) * 10), sd["cargo"], sd["speed"], sd["hull"], sd["shield"], sd["missiles"], sd["guns"], sd["turret"], sd["tech"]], 21)
	if sel_ship != int(Game.c["ship"]):
		_w("TRADE-IN FOR YOUR %s: %s     YOU PAY: %s" % [str(Game.ship()["model"]).to_upper(), Data.cr(Game.trade_in()), Data.cr(Game.ship_cost(sel_ship))], 21, UI.CYAN)
		content.add_child(UI.button("BUY THIS SHIP", _buy_ship, 24))

func _buy_ship() -> void:
	var why = Game.buy_ship(sel_ship)
	if why == "":
		say("ENJOY YOUR NEW SHIP!")
		Snd.play("cash")
		interior.set_ship(Game.ship()["model"])
	else:
		say(why); Snd.play("error")
	refresh()

func page_bulletin() -> void:
	_h("BULLETIN BOARD")
	var nw = Game.news_for(int(Game.c["system"]))
	_w("NEWS: " + (str(Data.NEWS[nw]["text"]) if nw >= 0 else "QUIET TIMES IN %s" % Game.cur_sys()["name"]), 20, UI.YELLOW)
	content.add_child(UI.label("CONTRACTS", 22, UI.ORANGE, true))
	for i in Game.offers.size():
		var o: Dictionary = Game.offers[i]
		var h = UI.hbox(10)
		var l = UI.wrap_label("%d  %s\n    %s, %d JUMPS%s" % [i + 1, Game.offer_text(o), Data.cr(int(o["reward"])), o["jumps"], "   (TAKEN)" if o.get("taken", false) else ""], 20)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var ii: int = i
		var b = UI.button("TAKE", func(): _take(ii), 20)
		b.disabled = o.get("taken", false)
		h.add_child(b)
		content.add_child(h)
	content.add_child(UI.label("YOUR CONTRACT", 22, UI.ORANGE, true))
	_w(Game.contract_text(), 20)
	if not Game.c["contract"].is_empty():
		content.add_child(UI.button("C  CANCEL THE CONTRACT", _cancel, 20))
	_w("FOR SALE: FUEL AND CARGO SCOOPS. MINE THE BELTS, SCOOP THE ORE, SELL IT!\nWANTED: PIRATES OF THE BLACK NOVA GANG. BOUNTIES PAID AT EVERY STATION.\nNEW: DOCKING COMPUTERS. LET IT DOCK WHILE YOU ENJOY THE MUSIC.", 18, UI.GREY)

func _take(i: int) -> void:
	var why = Game.take_offer(Game.offers[i])
	if why == "":
		say("ACCEPTED - THE TARGET STAR IS SET")
		Snd.play("beep")
	else:
		say(why); Snd.play("error")
	interior.update_bulletin()
	refresh()

func _cancel() -> void:
	Game.cancel_contract()
	say("CONTRACT CANCELLED")
	refresh()

func page_bar() -> void:
	_h("THE BAR")
	if Game.port_kind() == "battleship":
		_w("THE NAVY MESS. THE COFFEE IS GOOD.", 20, UI.GREY)
	var h = UI.hbox(14)
	content.add_child(h)
	for i in Game.patrons.size():
		var p: Dictionary = Game.patrons[i]
		var v = UI.vbox(4)
		var img = UI.image("portraits/patron_%d.png" % p["who"], Vector2(150, 188))
		v.add_child(img)
		var ii: int = i
		var b = UI.button(Data.PATRONS[int(p["who"])], func(): bar_sel = ii; Snd.play("radio", -10); _build("bar"), 15, 150)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(150, 48)
		if bar_sel == i: b.modulate = UI.YELLOW
		v.add_child(b)
		h.add_child(v)
	if bar_sel < 0 or bar_sel >= Game.patrons.size():
		_w("CHOOSE SOMEONE TO TALK TO.", 20, UI.GREY)
		return
	var p: Dictionary = Game.patrons[bar_sel]
	content.add_child(UI.label(Data.PATRONS[int(p["who"])] + ":", 22, UI.ORANGE, true))
	match str(p["kind"]):
		"job":
			var o: Dictionary = p["offer"]
			_w("\"I HAVE A JOB FOR A GOOD PILOT:\n%s\nIT PAYS %s, %d JUMPS.\"" % [Game.offer_text(o), Data.cr(int(o["reward"])), o["jumps"]], 22)
			if not o.get("taken", false):
				content.add_child(UI.button("TAKE THE JOB", func(): _bar_job(p), 22))
			else:
				_w("\"GOOD LUCK OUT THERE, PILOT.\"", 20, UI.CYAN)
		"rumour":
			var l: Dictionary = Data.links[int(p["hole"])]
			Game.learn_hole(int(p["hole"]))
			_w("\"THEY SAY THERE IS A JUMP HOLE FROM %s TO %s.\nIT IS ON YOUR STAR CHART NOW.\"" % [Data.systems[int(l["src"])]["name"], Data.systems[int(l["dst"])]["name"]], 22)
		"tip":
			if int(p.get("sys", -1)) >= 0:
				var s: int = p["sys"]
				_w("\"WORD FROM %s: %s.\nGOOD MONEY FOR A FAST TRADER.\"" % [Data.systems[s]["name"], Data.NEWS[Game.news_for(s)]["text"]], 22)
			else:
				_w("\"QUIET TIMES. NOTHING TO TELL.\"", 22)
		"faction":
			_w("\"THE NAVY THINKS YOU ARE %s.\nTHE TRADERS SAY: %s.\nBLACK NOVA CALLS YOU %s.\"" % [Game.rep_word(Game.rep(0)), Game.rep_word(Game.rep(1)), Game.rep_word(Game.rep(2))], 22)
		"wing":
			if Game.wing_count() >= 3:
				_w("\"YOU HAVE ENOUGH WINGMEN ALREADY.\"", 22)
			else:
				_w("\"I FLY A FALCON AND I NEED WORK.\n2000 CR AND I FLY WITH YOU.\"  (YOU HAVE %d OF 3 WINGMEN)" % Game.wing_count(), 22)
				content.add_child(UI.button("HIRE ME  (2000.0 CR)", _hire, 22))

func _bar_job(p: Dictionary) -> void:
	var why = Game.take_offer(p["offer"])
	say("ACCEPTED - THE TARGET STAR IS SET" if why == "" else why)
	Snd.play("beep" if why == "" else "error")
	refresh()

func _hire() -> void:
	if Game.credits() < 20000:
		say("NOT ENOUGH CREDITS"); Snd.play("error"); return
	Game.pay(-20000)
	Game.c["wing"] = Game.wing_count() + 1
	say("HIRED - YOUR WINGMAN WAITS OUTSIDE")
	Snd.play("cash")
	refresh()

func page_commander() -> void:
	_h("COMMANDER JACK STRONKS")
	var h = UI.hbox(20)
	content.add_child(h)
	h.add_child(UI.image("portraits/jack.png", Vector2(170, 212)))
	var v = UI.vbox(2)
	h.add_child(v)
	var rk = Game.rank()
	var lines = [["RANK", Data.RANK_NAMES[rk]], ["LEGAL", Data.LEGAL_NAMES[int(Game.c["legal"])]], ["KILLS", str(Game.c["kills"])],
		["JOBS", str(Game.c["jobs"])], ["JUMPS", str(Game.c["day"])], ["CREDITS", Data.cr(Game.credits())],
		["SHIP", str(Game.ship()["name"]).replace("  ", " - ")], ["HULL", "%d / %d" % [Game.c["hull"], Game.max_hull()]],
		["FUEL", "%d%%" % Game.c["fuel"]], ["LASER", Game.laser_name()], ["SCORE", str(Game.score())]]
	for l in lines:
		var r = UI.hbox(8)
		var a = UI.label(l[0], 19, UI.GREY); a.custom_minimum_size.x = 110
		r.add_child(a); r.add_child(UI.label(l[1], 19))
		v.add_child(r)
	content.add_child(UI.label("REPUTATION", 22, UI.ORANGE, true))
	for f in 3:
		var r = UI.hbox(10)
		var a = UI.label(Data.FAC_NAMES[f], 19, UI.GREY); a.custom_minimum_size.x = 150
		r.add_child(a)
		r.add_child(UI.bar(Game.rep(f) + 100, 200, UI.GREEN if Game.rep(f) >= 0 else UI.RED, 220, 14))
		r.add_child(UI.label(Game.rep_word(Game.rep(f)), 18))
		content.add_child(r)
	content.add_child(UI.label("EQUIPMENT", 22, UI.ORANGE, true))
	var eqs = []
	for e in [Data.EQ_CARGOBAY, Data.EQ_ECM, Data.EQ_SCOOPS, Data.EQ_SHIELD, Data.EQ_DOCKCOMP]:
		if Game.has_eq(e): eqs.append(str(Data.equip[e]["name"]).split("  ")[0])
	eqs.append("%d MISSILES, %d BATTERIES, %d NANOBOTS, %d MINES, %d DISRUPTORS" % [Game.c["missiles"], Game.c["batt"], Game.c["nano"], Game.c["mines"], Game.c["disrupt"]])
	if Game.wing_count() > 0: eqs.append("%d HIRED WINGMEN (FALCON)" % Game.wing_count())
	_w(", ".join(eqs), 18)
	content.add_child(UI.label("CARGO", 22, UI.ORANGE, true))
	var cg = []
	for i in 12:
		if Game.c["cargo"][i] > 0: cg.append("%dT %s" % [Game.c["cargo"][i], Data.goods[i]["name"]])
	if Game.c["cargo"][12] > 0: cg.append("%dT MISSION CARGO" % Game.c["cargo"][12])
	_w(", ".join(cg) if cg.size() > 0 else "EMPTY", 18)
	_w("MISSION: " + Game.objective(), 20, UI.CYAN)

func page_sysdata() -> void:
	var s = Game.cur_sys()
	_h("SYSTEM DATA  -  " + s["name"])
	_w(str(s["desc"]), 22, UI.CYAN)
	_w("\n".join(["STAR: " + Data.STAR_NAMES[int(s["star"])], "GOVERNMENT: " + Data.GOV_NAMES[int(s["gov"])],
		"ECONOMY: " + Data.ECON_NAMES[int(s["econ"])], "TECH LEVEL: %d" % s["tech"], "POPULATION: %.1f BILLION" % (float(s["pop"]) / 10.0),
		"DISTANCE FROM SOL: %.2f LY" % Vector3(s["x"], s["y"], s["z"]).length()]), 20)
	content.add_child(UI.label("PLANETS AND PORTS", 22, UI.ORANGE, true))
	for p in s["planets"]:
		_w("%s  -  %s" % [p["name"], p["port"] if p["port"] else "GAS GIANT - NO PORT"], 20)
	_w("STATION: " + str(s["station"]), 20)
	if s["belt"]: _w("ASTEROID BELT: " + str(s["belt"]), 20)
	for b in s["bases"]:
		_w("BASE: " + str(b["name"]), 20)
	content.add_child(UI.label("JUMP GATES", 22, UI.ORANGE, true))
	for li in Data.usable_links(int(Game.c["system"]), Game.c["holes"]):
		var l: Dictionary = Data.links[li]
		_w(("GATE TO " if int(l["kind"]) == 1 else "JUMP HOLE TO ") + str(Data.systems[int(l["dst"])]["name"]), 20, UI.CYAN if int(l["kind"]) == 1 else UI.RED)

# ------------------------------------------------------------------ actions
func _launch() -> void:
	if busy: return
	busy = true
	page = "home"
	_clear()
	var tw = create_tween()
	tw.tween_property(cpanel, "modulate:a", 0.0, 0.3)
	interior.launch_anim(func():
		var t2 = create_tween()
		t2.tween_property(fade, "color:a", 1.0, 0.5)
		t2.tween_callback(func(): main.launch()))

func _save() -> void:
	if Game.has_method("save_menu"):
		Game.save_menu(main, self)
	elif Game.save_game():
		say("GAME SAVED")
	else:
		say("SAVE FAILED")

func _quit() -> void:
	main.confirm("QUIT TO THE TITLE?\n(UNSAVED PROGRESS IS LOST)", func(): main.quit_to_title())

## walk around the station yourself (the menus hide until you are back)
func _walk() -> void:
	if busy: return
	visible = false
	interior.start_free_walk()

func walk_done(p: String) -> void:
	visible = true
	page = p
	cpanel.modulate.a = 0.0
	var tw = create_tween()
	tw.tween_property(cpanel, "modulate:a", 1.0, 0.35).set_delay(0.2)
	_build(p)

func _unhandled_input(e: InputEvent) -> void:
	if main.overlay or busy or interior.free_walk: return
	if e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.keycode
		if e.ctrl_pressed: return
		if k >= KEY_KP_0 and k <= KEY_KP_9: k = KEY_0 + (k - KEY_KP_0)
		match k:
			KEY_1: _launch()
			KEY_2: show_page("market")
			KEY_3: show_page("equipment")
			KEY_4: show_page("shipyard")
			KEY_5: main.map_screen(0, refresh)
			KEY_6: main.galaxy_map(true, refresh)
			KEY_7: show_page("bulletin")
			KEY_8: show_page("bar")
			KEY_9: show_page("commander")
			KEY_0: show_page("sysdata")
			KEY_W: _walk()
			KEY_S: _save()
			KEY_O: main.options(refresh)
			KEY_Q: _quit()
			KEY_C:
				if page == "bulletin": _cancel()
			KEY_ESCAPE: show_page("home")
