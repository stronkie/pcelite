extends Control
## Docked at a station, planet port or base: 1 launch 2 market 3 equipment
## 4 shipyard 5 galaxy map 6 star chart 7 bulletin board 8 the bar
## 9 commander 0 system data, save game, options, quit.

var main
var content: VBoxContainer
var title_l: Label
var info_l: Label
var toast: Label
var toast_t = 0.0
var page = ""
var sel_ship = -1
var bar_sel = -1
var msgs: Array = []

func _ready() -> void:
	var kind = Game.port_kind()
	var bgname = {"station": "station", "port": "port", "outpost": "outpost", "battleship": "battleship", "pirbase": "pirbase"}.get(kind, "station")
	var bg = UI.image("backgrounds/%s.jpg" % bgname)
	bg.name = "bg"
	UI.full(bg); add_child(bg)
	var top = UI.panel()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 30; top.offset_right = -30; top.offset_top = 20; top.offset_bottom = 110
	add_child(top)
	var th = UI.hbox(30)
	top.add_child(th)
	title_l = UI.label("", 38, UI.ORANGE, true)
	th.add_child(UI.expand(title_l))
	info_l = UI.label("", 26, UI.WHITE)
	info_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	th.add_child(info_l)
	var menu = UI.panel()
	menu.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	menu.offset_left = 30; menu.offset_right = 400; menu.offset_top = 130; menu.offset_bottom = -30
	add_child(menu)
	var mv = UI.vbox(8)
	menu.add_child(mv)
	var items = [["1  LAUNCH", _launch], ["2  MARKET", func(): show_page("market")], ["3  EQUIPMENT", func(): show_page("equipment")],
		["4  SHIPYARD", func(): show_page("shipyard")], ["5  GALAXY MAP", func(): main.galaxy_map(false, refresh)],
		["6  STAR CHART", func(): main.galaxy_map(true, refresh)], ["7  BULLETIN BOARD", func(): show_page("bulletin")],
		["8  THE BAR", func(): show_page("bar")], ["9  COMMANDER", func(): show_page("commander")],
		["0  SYSTEM DATA", func(): show_page("sysdata")], ["SAVE GAME", _save], ["OPTIONS", func(): main.options(refresh)],
		["QUIT TO TITLE", _quit]]
	for it in items:
		var b = UI.button(it[0], it[1], 27)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		mv.add_child(b)
	var cp = UI.panel()
	cp.set_anchors_preset(Control.PRESET_FULL_RECT)
	cp.offset_left = 430; cp.offset_right = -30; cp.offset_top = 130; cp.offset_bottom = -30
	add_child(cp)
	var sc = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cp.add_child(sc)
	content = UI.vbox(10)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	toast = UI.label("", 28, UI.YELLOW, true)
	toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.offset_left = -500; toast.offset_right = 800; toast.offset_top = -90; toast.offset_bottom = -50
	add_child(toast)

func arrive() -> void:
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
	var sc = Game.story_scene_at_port()
	if sc != "":
		var port: int = Game.c["port"]
		main.play_scene(sc, main.dock.bind(port, true))
		return
	refresh()
	show_page("home")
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
	info_l.text = "%s     HOLD %d/%dT     FUEL %d%%     DAY %d" % [Data.cr(Game.credits()), Game.cargo_used(), Game.cargo_cap(), Game.c["fuel"], Game.c["day"]]
	if page != "":
		show_page(page)

func _clear() -> void:
	for ch in content.get_children():
		ch.queue_free()

func _h(t: String) -> void:
	content.add_child(UI.label(t, 34, UI.ORANGE, true))

func show_page(p: String) -> void:
	page = p
	var bgname = Game.port_kind()
	if p in ["market", "equipment", "shipyard", "bar", "bulletin", "commander"] and Game.port_kind() in ["station", "port"]:
		bgname = p
	var bgn: TextureRect = get_node("bg")
	bgn.texture = Art.tex("backgrounds/%s.jpg" % bgname)
	_clear()
	call("page_" + p)

# ------------------------------------------------------------------ pages
func page_home() -> void:
	var s = Game.cur_sys()
	_h("WELCOME, COMMANDER STRONKS")
	var kind = Game.port_kind()
	var greet = {"station": "DOCKING COMPLETE. THE STATION IS AT YOUR SERVICE.", "port": "YOU HAVE LANDED. THE SPACEPORT IS AT YOUR SERVICE.",
		"outpost": "WELCOME TO THE OUTPOST. NO QUESTIONS ASKED.", "battleship": "WELCOME ABOARD, CIVILIAN. KEEP YOUR RECORD CLEAN.",
		"pirbase": "BLACK NOVA ROCK. KEEP YOUR HANDS WHERE WE CAN SEE THEM."}.get(kind, "")
	content.add_child(UI.wrap_label(greet, 28, UI.CYAN))
	content.add_child(UI.spacer(10))
	content.add_child(UI.label("MISSION", 26, UI.ORANGE, true))
	content.add_child(UI.wrap_label(Game.objective(), 28))
	content.add_child(UI.spacer(10))
	content.add_child(UI.label("CONTRACT", 26, UI.ORANGE, true))
	content.add_child(UI.wrap_label(Game.contract_text(), 26))
	var nw = Game.news_for(int(Game.c["system"]))
	if nw >= 0:
		content.add_child(UI.spacer(10))
		content.add_child(UI.label("NEWS", 26, UI.ORANGE, true))
		content.add_child(UI.wrap_label(str(Data.NEWS[nw]["text"]), 26, UI.YELLOW))
	content.add_child(UI.spacer(10))
	content.add_child(UI.wrap_label("%s  -  %s  -  %s  -  TECH LEVEL %d" % [s["name"], Data.GOV_NAMES[int(s["gov"])], Data.ECON_NAMES[int(s["econ"])], s["tech"]], 24, UI.GREY))
	var tgt: Dictionary = Data.systems[int(Game.c["target"])]
	var j = Data.jumps(int(Game.c["system"]), int(Game.c["target"]), Game.c["holes"])
	content.add_child(UI.wrap_label("TARGET STAR: %s (%s)" % [tgt["name"], ("%d GATE JUMPS" % j) if j >= 0 else "NO KNOWN ROUTE"], 24, UI.GREY))

func page_market() -> void:
	_h("MARKET")
	var nw = Game.news_for(int(Game.c["system"]))
	if nw >= 0:
		content.add_child(UI.label("NEWS: " + str(Data.NEWS[nw]["text"]), 24, UI.YELLOW))
	var g = GridContainer.new()
	g.columns = 9
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 6)
	content.add_child(g)
	for t in ["", "GOODS", "PRICE", "FOR SALE", "HOLD", "", "", "", ""]:
		g.add_child(UI.label(t, 22, UI.GREY, true))
	for i in Data.goods.size():
		var gd: Dictionary = Data.goods[i]
		g.add_child(UI.image("goods/%s.png" % Data.slug(gd["name"]), Vector2(46, 46), TextureRect.STRETCH_KEEP_ASPECT))
		g.add_child(UI.label(gd["name"], 24))
		g.add_child(UI.label(Data.cr(int(Game.market["price"][i])), 24, UI.CYAN))
		g.add_child(UI.label("%dT" % Game.market["qty"][i], 24))
		g.add_child(UI.label("%dT" % Game.c["cargo"][i], 24, UI.GREEN if Game.c["cargo"][i] > 0 else UI.GREY))
		var ii: int = i
		g.add_child(UI.button("BUY 1", func(): _trade(ii, 1), 20))
		g.add_child(UI.button("BUY MAX", func(): _trade(ii, 999), 20))
		g.add_child(UI.button("SELL 1", func(): _trade(ii, -1), 20))
		g.add_child(UI.button("SELL ALL", func(): _trade(ii, -999), 20))
	content.add_child(UI.label("HOLD: %dT USED OF %dT    MISSION CARGO: %dT    CREDITS: %s" % [Game.cargo_used(), Game.cargo_cap(), Game.c["cargo"][12], Data.cr(Game.credits())], 24, UI.GREY))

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
	refresh()

func page_equipment() -> void:
	_h("EQUIPMENT  -  TECH LEVEL %d" % Game.cur_sys()["tech"])
	content.add_child(UI.label("LASER: %s   MISSILES %d/%d   BATTERIES %d   NANOBOTS %d   MINES %d   DISRUPTORS %d" % [Game.laser_name(), Game.c["missiles"], Game.max_missiles(), Game.c["batt"], Game.c["nano"], Game.c["mines"], Game.c["disrupt"]], 22, UI.GREY))
	var g = GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 6)
	content.add_child(g)
	for e in Data.equip.size():
		var ed: Dictionary = Data.equip[e]
		g.add_child(UI.image("equipment/eq_%02d.png" % e, Vector2(46, 46), TextureRect.STRETCH_KEEP_ASPECT))
		g.add_child(UI.label(str(ed["name"]).strip_edges(), 24))
		g.add_child(UI.label(Data.cr(Game.eq_price(e)), 24, UI.CYAN))
		var st = Game.eq_state(e)
		g.add_child(UI.label(st if st != "" else "", 20, UI.GREEN if st == "FITTED" else UI.RED))
		var ee: int = e
		var b = UI.button("BUY", func(): _buy_eq(ee), 20)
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
	var kind = Game.port_kind()
	if kind in ["outpost", "pirbase"]:
		content.add_child(UI.label("THERE IS NO SHIPYARD HERE.", 28, UI.GREY))
		return
	if sel_ship < 0: sel_ship = int(Game.c["ship"])
	var h = UI.hbox(20)
	content.add_child(h)
	var lv = UI.vbox(6)
	h.add_child(lv)
	for i in Data.ships.size():
		var sd: Dictionary = Data.ships[i]
		var ii: int = i
		var t = str(sd["name"]).replace("  ", " - ")
		if i == int(Game.c["ship"]): t += "  (YOURS)"
		var b = UI.button(t, func(): sel_ship = ii; show_page("shipyard"), 22, 440)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if i == sel_ship: b.modulate = UI.YELLOW
		lv.add_child(b)
	var rv = UI.vbox(8)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(rv)
	var sd: Dictionary = Data.ships[sel_ship]
	rv.add_child(UI.image("shipyard/%s.jpg" % sd["model"], Vector2(640, 360)))
	rv.add_child(UI.label(str(sd["name"]).replace("  ", " - "), 30, UI.ORANGE, true))
	var stats = "PRICE %s\nCARGO %dT    SPEED %d    HULL %d    SHIELDS %d\nMISSILES %d    GUNS %d    TURRETS %d    TECH LEVEL %d" % [
		Data.cr(int(sd["price"]) * 10), sd["cargo"], sd["speed"], sd["hull"], sd["shield"], sd["missiles"], sd["guns"], sd["turret"], sd["tech"]]
	rv.add_child(UI.label(stats, 24))
	if sel_ship != int(Game.c["ship"]):
		rv.add_child(UI.label("TRADE-IN FOR YOUR %s: %s     YOU PAY: %s" % [Game.ship()["model"].to_upper(), Data.cr(Game.trade_in()), Data.cr(Game.ship_cost(sel_ship))], 24, UI.CYAN))
		rv.add_child(UI.button("BUY THIS SHIP", _buy_ship, 26, 300))

func _buy_ship() -> void:
	var why = Game.buy_ship(sel_ship)
	if why == "":
		say("ENJOY YOUR NEW SHIP!")
		Snd.play("cash")
	else:
		say(why); Snd.play("error")
	refresh()

func page_bulletin() -> void:
	_h("BULLETIN BOARD")
	var nw = Game.news_for(int(Game.c["system"]))
	content.add_child(UI.label("NEWS: " + (str(Data.NEWS[nw]["text"]) if nw >= 0 else "QUIET TIMES IN %s" % Game.cur_sys()["name"]), 24, UI.YELLOW))
	content.add_child(UI.spacer(6))
	content.add_child(UI.label("CONTRACTS", 26, UI.ORANGE, true))
	for i in Game.offers.size():
		var o: Dictionary = Game.offers[i]
		var h = UI.hbox(14)
		var t = "%d  %s\n    %s, %d JUMPS%s" % [i + 1, Game.offer_text(o), Data.cr(int(o["reward"])), o["jumps"], "   (TAKEN)" if o.get("taken", false) else ""]
		h.add_child(UI.expand(UI.wrap_label(t, 24)))
		var ii: int = i
		var b = UI.button("TAKE", func(): _take(ii), 22)
		b.disabled = o.get("taken", false)
		h.add_child(b)
		content.add_child(h)
	content.add_child(UI.spacer(10))
	content.add_child(UI.label("YOUR CONTRACT", 26, UI.ORANGE, true))
	content.add_child(UI.wrap_label(Game.contract_text(), 24))
	if not Game.c["contract"].is_empty():
		content.add_child(UI.button("C  CANCEL THE CONTRACT", _cancel, 22, 360))
	content.add_child(UI.spacer(10))
	content.add_child(UI.wrap_label("FOR SALE: FUEL AND CARGO SCOOPS. MINE THE BELTS, SCOOP THE ORE, SELL IT!\nWANTED: PIRATES OF THE BLACK NOVA GANG. BOUNTIES PAID AT EVERY STATION.\nNEW: DOCKING COMPUTERS. LET IT DOCK WHILE YOU ENJOY THE MUSIC.", 22, UI.GREY))

func _take(i: int) -> void:
	var why = Game.take_offer(Game.offers[i])
	if why == "":
		say("ACCEPTED - THE TARGET STAR IS SET")
		Snd.play("beep")
	else:
		say(why); Snd.play("error")
	refresh()

func _cancel() -> void:
	Game.cancel_contract()
	say("CONTRACT CANCELLED")
	refresh()

func page_bar() -> void:
	_h("THE BAR")
	if Game.port_kind() == "battleship":
		content.add_child(UI.label("THE NAVY MESS: ONLY OFFICERS ALLOWED. BUT THE COFFEE IS GOOD.", 26, UI.GREY))
	var h = UI.hbox(24)
	content.add_child(h)
	for i in Game.patrons.size():
		var p: Dictionary = Game.patrons[i]
		var v = UI.vbox(6)
		var img = UI.image("portraits/patron_%d.png" % p["who"], Vector2(240, 300))
		v.add_child(img)
		var ii: int = i
		var b = UI.button(Data.PATRONS[int(p["who"])], func(): bar_sel = ii; show_page("bar"), 20, 240)
		if bar_sel == i: b.modulate = UI.YELLOW
		v.add_child(b)
		h.add_child(v)
	if bar_sel < 0 or bar_sel >= Game.patrons.size():
		content.add_child(UI.label("CHOOSE SOMEONE TO TALK TO.", 24, UI.GREY))
		return
	var p: Dictionary = Game.patrons[bar_sel]
	var nm: String = Data.PATRONS[int(p["who"])]
	content.add_child(UI.label(nm + ":", 26, UI.ORANGE, true))
	match str(p["kind"]):
		"job":
			var o: Dictionary = p["offer"]
			content.add_child(UI.wrap_label("\"I HAVE A JOB FOR A GOOD PILOT:\n%s\nIT PAYS %s, %d JUMPS.\"" % [Game.offer_text(o), Data.cr(int(o["reward"])), o["jumps"]], 26))
			if not o.get("taken", false):
				content.add_child(UI.button("TAKE THE JOB", func(): _bar_job(p), 24, 300))
			else:
				content.add_child(UI.label("\"GOOD LUCK OUT THERE, PILOT.\"", 24, UI.CYAN))
		"rumour":
			var l: Dictionary = Data.links[int(p["hole"])]
			Game.learn_hole(int(p["hole"]))
			content.add_child(UI.wrap_label("\"THEY SAY THERE IS A JUMP HOLE FROM %s TO %s.\nIT IS ON YOUR STAR CHART NOW.\"" % [Data.systems[int(l["src"])]["name"], Data.systems[int(l["dst"])]["name"]], 26))
		"tip":
			if int(p.get("sys", -1)) >= 0:
				var s: int = p["sys"]
				content.add_child(UI.wrap_label("\"WORD FROM %s: %s.\nGOOD MONEY FOR A FAST TRADER.\"" % [Data.systems[s]["name"], Data.NEWS[Game.news_for(s)]["text"]], 26))
			else:
				content.add_child(UI.wrap_label("\"QUIET TIMES. NOTHING TO TELL.\"", 26))
		"faction":
			content.add_child(UI.wrap_label("\"THE NAVY THINKS YOU ARE %s.\nTHE TRADERS SAY: %s.\nBLACK NOVA CALLS YOU %s.\"" % [Game.rep_word(Game.rep(0)), Game.rep_word(Game.rep(1)), Game.rep_word(Game.rep(2))], 26))
		"wing":
			if Game.c["wing"]:
				content.add_child(UI.wrap_label("\"YOU HAVE A WINGMAN ALREADY.\"", 26))
			else:
				content.add_child(UI.wrap_label("\"I FLY A FALCON AND I NEED WORK.\n2000 CR AND I FLY WITH YOU.\"", 26))
				content.add_child(UI.button("HIRE ME  (2000.0 CR)", _hire, 24, 340))

func _bar_job(p: Dictionary) -> void:
	var why = Game.take_offer(p["offer"])
	say("ACCEPTED - THE TARGET STAR IS SET" if why == "" else why)
	Snd.play("beep" if why == "" else "error")
	refresh()

func _hire() -> void:
	if Game.credits() < 20000:
		say("NOT ENOUGH CREDITS"); Snd.play("error"); return
	Game.pay(-20000)
	Game.c["wing"] = true
	say("HIRED - YOUR WINGMAN WAITS OUTSIDE")
	Snd.play("cash")
	refresh()

func page_commander() -> void:
	_h("COMMANDER JACK STRONKS")
	var h = UI.hbox(30)
	content.add_child(h)
	h.add_child(UI.image("portraits/jack.png", Vector2(240, 300)))
	var v = UI.vbox(4)
	h.add_child(v)
	var rk = Game.rank()
	var lines = [
		["RANK", Data.RANK_NAMES[rk]], ["LEGAL", Data.LEGAL_NAMES[int(Game.c["legal"])]], ["KILLS", str(Game.c["kills"])],
		["JOBS", str(Game.c["jobs"])], ["JUMPS", str(Game.c["day"])], ["CREDITS", Data.cr(Game.credits())],
		["SHIP", str(Game.ship()["name"]).replace("  ", " - ")], ["HULL", "%d / %d" % [Game.c["hull"], Game.max_hull()]],
		["FUEL", "%d%%" % Game.c["fuel"]], ["LASER", Game.laser_name()], ["SCORE", str(Game.score())]]
	for l in lines:
		var r = UI.hbox(10)
		var a = UI.label(l[0], 24, UI.GREY); a.custom_minimum_size.x = 160
		r.add_child(a); r.add_child(UI.label(l[1], 24))
		v.add_child(r)
	var v2 = UI.vbox(4)
	h.add_child(v2)
	v2.add_child(UI.label("REPUTATION", 24, UI.ORANGE, true))
	for f in 3:
		var r = UI.hbox(10)
		var a = UI.label(Data.FAC_NAMES[f], 22, UI.GREY); a.custom_minimum_size.x = 160
		r.add_child(a)
		r.add_child(UI.bar(Game.rep(f) + 100, 200, UI.GREEN if Game.rep(f) >= 0 else UI.RED, 200, 16))
		r.add_child(UI.label(Game.rep_word(Game.rep(f)), 20))
		v2.add_child(r)
	v2.add_child(UI.spacer(8))
	v2.add_child(UI.label("EQUIPMENT", 24, UI.ORANGE, true))
	var eqs = []
	for e in [Data.EQ_CARGOBAY, Data.EQ_ECM, Data.EQ_SCOOPS, Data.EQ_SHIELD, Data.EQ_DOCKCOMP]:
		if Game.has_eq(e): eqs.append(str(Data.equip[e]["name"]).split("  ")[0])
	eqs.append("%d MISSILES, %d BATTERIES, %d NANOBOTS, %d MINES, %d DISRUPTORS" % [Game.c["missiles"], Game.c["batt"], Game.c["nano"], Game.c["mines"], Game.c["disrupt"]])
	if Game.c["wing"]: eqs.append("A HIRED WINGMAN (FALCON)")
	v2.add_child(UI.wrap_label("\n".join(eqs), 20))
	v2.add_child(UI.spacer(8))
	v2.add_child(UI.label("CARGO", 24, UI.ORANGE, true))
	var cg = []
	for i in 12:
		if Game.c["cargo"][i] > 0: cg.append("%dT %s" % [Game.c["cargo"][i], Data.goods[i]["name"]])
	if Game.c["cargo"][12] > 0: cg.append("%dT MISSION CARGO" % Game.c["cargo"][12])
	v2.add_child(UI.wrap_label(", ".join(cg) if cg.size() > 0 else "EMPTY", 20))
	content.add_child(UI.label("MISSION: " + Game.objective(), 24, UI.CYAN))

func page_sysdata() -> void:
	var s = Game.cur_sys()
	_h("SYSTEM DATA  -  " + s["name"])
	content.add_child(UI.wrap_label(str(s["desc"]), 28, UI.CYAN))
	var lines = ["STAR: " + Data.STAR_NAMES[int(s["star"])], "GOVERNMENT: " + Data.GOV_NAMES[int(s["gov"])],
		"ECONOMY: " + Data.ECON_NAMES[int(s["econ"])], "TECH LEVEL: %d" % s["tech"], "POPULATION: %.1f BILLION" % (float(s["pop"]) / 10.0),
		"DISTANCE FROM SOL: %.2f LY" % Vector3(s["x"], s["y"], s["z"]).length()]
	content.add_child(UI.label("\n".join(lines), 24))
	content.add_child(UI.label("PLANETS AND PORTS", 26, UI.ORANGE, true))
	for p in s["planets"]:
		content.add_child(UI.label("%s  -  %s" % [p["name"], p["port"] if p["port"] else "GAS GIANT - NO PORT"], 24))
	content.add_child(UI.label("STATION: " + str(s["station"]), 24))
	if s["belt"]: content.add_child(UI.label("ASTEROID BELT: " + str(s["belt"]), 24))
	for b in s["bases"]:
		content.add_child(UI.label("BASE: " + str(b["name"]), 24))
	content.add_child(UI.label("JUMP GATES", 26, UI.ORANGE, true))
	for li in Data.usable_links(int(Game.c["system"]), Game.c["holes"]):
		var l: Dictionary = Data.links[li]
		content.add_child(UI.label(("GATE TO " if int(l["kind"]) == 1 else "JUMP HOLE TO ") + str(Data.systems[int(l["dst"])]["name"]), 24, UI.CYAN if int(l["kind"]) == 1 else UI.RED))

# ------------------------------------------------------------------ actions
func _launch() -> void:
	Snd.play("dock")
	main.launch()

func _save() -> void:
	if Game.save_game():
		say("GAME SAVED")
	else:
		say("SAVE FAILED")

func _quit() -> void:
	var cd = ConfirmationDialog.new()
	cd.dialog_text = "QUIT TO THE TITLE?  (UNSAVED PROGRESS IS LOST)"
	cd.confirmed.connect(func(): main.quit_to_title())
	add_child(cd)
	cd.popup_centered()

func _unhandled_input(e: InputEvent) -> void:
	if main.overlay: return
	if e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.keycode
		if k >= KEY_KP_0 and k <= KEY_KP_9: k = KEY_0 + (k - KEY_KP_0)
		match k:
			KEY_1: _launch()
			KEY_2: show_page("market")
			KEY_3: show_page("equipment")
			KEY_4: show_page("shipyard")
			KEY_5: main.galaxy_map(false, refresh)
			KEY_6: main.galaxy_map(true, refresh)
			KEY_7: show_page("bulletin")
			KEY_8: show_page("bar")
			KEY_9: show_page("commander")
			KEY_0: show_page("sysdata")
			KEY_C:
				if page == "bulletin": _cancel()
			KEY_ESCAPE: show_page("home")
			KEY_D:
				if e.ctrl_pressed and e.shift_pressed: main.dev_menu(refresh)
