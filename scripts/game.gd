extends Node
## The commander, the economy, contracts, the story, factions, news,
## saving, options and the Hall of Fame.

const SAVE_PATH := "user://SpaceTraderPC.sav"
const OPT_PATH := "user://SpaceTraderPC.opt"
const HOF_PATH := "user://SpaceTraderPC.hof"
const MAX_FUEL := 100
const FREEPLAY := 7

var c = {}                    # the commander
var opt = {"steer": 0, "invert": false, "music": true, "sfx": 0, "mouse": true, "fullscreen": true, "music_db": 0.0, "cockpit": false, "camera": 0}
var hof: Array = []
var market = {"price": [], "qty": []}
var offers: Array = []
var patrons: Array = []
var dev = {"on": false, "god": false, "fuel": false}
var rng = RandomNumberGenerator.new()
var playing = false

func _ready() -> void:
	rng.randomize()
	load_options()
	load_hof()

# ------------------------------------------------------------------ commander
func new_commander() -> void:
	c = {
		"name": "JACK STRONKS", "credits": 10000, "system": Data.sys_by_key("SOL"), "port": 0,
		"target": Data.sys_by_key("ALPHA CENTAURI"), "fuel": MAX_FUEL, "hull": 100, "ship": 0,
		"laser": Data.EQ_PULSE, "eq": {}, "missiles": 3, "batt": 2, "nano": 1, "mines": 0, "disrupt": 0,
		"cargo": [], "kills": 0, "legal": 0, "story": 0, "jobs": 0, "day": 0, "rep": [10, 10, -20],
		"holes": [], "wing": false, "contract": {}, "news": {}, "elite_award": false, "chapters": 0,
		"bounty_kills": 0, "time": 0.0,
	}
	for i in 13:
		c["cargo"].append(0)
	c["cargo"][12] = 3              # Pete's medicine for Dr Varga
	playing = true

func ship() -> Dictionary:
	return Data.ships[c["ship"]]

func has_eq(e: int) -> bool:
	return c["eq"].get(str(e), false)

func set_eq(e: int, v := true) -> void:
	c["eq"][str(e)] = v

func cargo_cap() -> int:
	return int(ship()["cargo"]) + (15 if has_eq(Data.EQ_CARGOBAY) else 0)

func cargo_used() -> int:
	var t = 0
	for v in c["cargo"]:
		t += int(v)
	return t

func cargo_free() -> int:
	return cargo_cap() - cargo_used()

func max_hull() -> int:
	return int(ship()["hull"])

func max_shield() -> float:
	var s = float(ship()["shield"])
	if has_eq(Data.EQ_SHIELD):
		s *= 1.5
	return s

func max_missiles() -> int:
	return int(ship()["missiles"])

func rank() -> int:
	return Data.rank_of(int(c["kills"]))

func credits() -> int:
	return int(c["credits"])

func pay(t: int) -> void:
	c["credits"] = int(c["credits"]) + t

func score() -> int:
	return int(c["credits"]) / 10 + 50 * int(c["kills"]) + 500 * min(int(c["story"]), 7) + 100 * int(c["jobs"])

func cur_sys() -> Dictionary:
	return Data.systems[c["system"]]

func port_name(port := -1) -> String:
	if port < 0:
		port = int(c["port"])
	var s = cur_sys()
	if port == 0:
		return s["station"]
	if port <= 2:
		return str(s["planets"][port - 1]["port"])
	return str(s["bases"][port - 3]["name"])

func port_kind(port := -1) -> String:
	if port < 0:
		port = int(c["port"])
	if port == 0:
		return "station"
	if port <= 2:
		return "port"
	return str(cur_sys()["bases"][port - 3]["kind"])

func free_play() -> bool:
	return int(c["story"]) >= FREEPLAY

# ------------------------------------------------------------------ factions
func rep(f: int) -> int:
	return int(c["rep"][f])

func rep_add(f: int, d: int) -> void:
	c["rep"][f] = clampi(int(c["rep"][f]) + d, -100, 100)

func rep_word(v: int) -> String:
	if v <= -40: return "AN ENEMY"
	if v < -10: return "TROUBLE"
	if v < 20: return "A NOBODY"
	if v < 60: return "A FRIEND"
	return "A HERO"

func rep_kill(role: int) -> void:
	match role:
		Data.R_POLICE:
			rep_add(Data.FAC_NAVY, -10); rep_add(Data.FAC_NOVA, 3)
			c["legal"] = 2
		Data.R_TRADER:
			rep_add(Data.FAC_TRADERS, -6); rep_add(Data.FAC_NAVY, -3); rep_add(Data.FAC_NOVA, 2)
			c["legal"] = max(int(c["legal"]), 1)
		Data.R_ALIEN, Data.R_MOTHER:
			rep_add(Data.FAC_NAVY, 3)
		_:
			rep_add(Data.FAC_NAVY, 2); rep_add(Data.FAC_TRADERS, 1); rep_add(Data.FAC_NOVA, -3)

func pirates_friendly() -> bool:
	return rep(Data.FAC_NOVA) >= 30

func navy_angry() -> bool:
	return rep(Data.FAC_NAVY) <= -40 or int(c["legal"]) >= 2

# ------------------------------------------------------------------ market and news
func news_for(s: int) -> int:
	var n: Dictionary = c["news"]
	var k = str(s)
	if n.has(k) and int(n[k][1]) > int(c["day"]):
		return int(n[k][0])
	# new news now and then
	var h: int = absi(hash(str(s) + ":" + str(int(c["day"]) / 4)))
	var idx = -1
	if h % 3 == 0:
		idx = (h / 3) % Data.NEWS.size()
	n[k] = [idx, int(c["day"]) + 3 + (h % 4)]
	return idx

func new_market() -> void:
	var s = cur_sys()
	var econ: int = s["econ"]
	market = {"price": [], "qty": []}
	var nw = news_for(int(c["system"]))
	for i in Data.goods.size():
		var g: Dictionary = Data.goods[i]
		var p: int = int(g["base"]) + int(g["grad"]) * econ + rng.randi_range(0, int(g["range"]) - 1)
		if int(c["port"]) != 0:
			p += p / 16
		var q: int = int(-int(g["grad"]) * econ * 20 / (int(g["base"]) / 8 + 8)) + 14 + rng.randi_range(0, 13)
		if i == Data.G_PLATINUM:
			q = rng.randi_range(0, 3)
		if nw >= 0 and int(Data.NEWS[nw]["good"]) == i:
			p = int(p * float(Data.NEWS[nw]["mul"]))
			q = int(q * (0.4 if float(Data.NEWS[nw]["mul"]) > 1.0 else 2.0))
		if port_kind() == "pirbase" and i == 9:
			p = int(p * 0.8)
		market["price"].append(max(p, 1))
		market["qty"].append(clampi(q, 0, 60))

func buy(i: int, n: int) -> int:
	var done = 0
	for k in n:
		if market["qty"][i] <= 0 or cargo_free() <= 0 or credits() < int(market["price"][i]):
			break
		market["qty"][i] -= 1
		c["cargo"][i] += 1
		pay(-int(market["price"][i]))
		done += 1
	return done

func sell(i: int, n: int) -> int:
	var done = 0
	for k in n:
		if c["cargo"][i] <= 0:
			break
		c["cargo"][i] -= 1
		market["qty"][i] += 1
		pay(int(market["price"][i]))
		done += 1
	return done

# ------------------------------------------------------------------ equipment and ships
func eq_price(e: int) -> int:
	## tenths of a credit
	if e == Data.EQ_FUEL:
		return (MAX_FUEL - int(c["fuel"])) * 2 * 10
	if e == Data.EQ_REPAIR:
		return (max_hull() - int(c["hull"])) * 8 * 10
	return int(Data.equip[e]["price"]) * 10

func eq_state(e: int) -> String:
	## "" can buy, else why not
	if int(Data.equip[e]["tech"]) > int(cur_sys()["tech"]):
		return "NOT SOLD HERE"
	match e:
		Data.EQ_FUEL:
			if int(c["fuel"]) >= MAX_FUEL: return "THE TANK IS FULL"
		Data.EQ_REPAIR:
			if int(c["hull"]) >= max_hull(): return "NO REPAIR NEEDED"
		Data.EQ_MISSILE:
			if int(c["missiles"]) >= max_missiles(): return "NO ROOM"
		Data.EQ_PULSE, Data.EQ_BEAM, Data.EQ_MINING, Data.EQ_MILITARY:
			if int(c["laser"]) == e: return "FITTED"
		Data.EQ_BATTERY:
			if int(c["batt"]) >= 9: return "NO ROOM"
		Data.EQ_NANO:
			if int(c["nano"]) >= 9: return "NO ROOM"
		Data.EQ_MINE:
			if int(c["mines"]) >= 9: return "NO ROOM"
		Data.EQ_DISRUPTOR:
			if int(c["disrupt"]) >= 9: return "NO ROOM"
		_:
			if has_eq(e): return "FITTED"
	if credits() < eq_price(e):
		return "NOT ENOUGH CREDITS"
	return ""

func buy_eq(e: int) -> String:
	var why = eq_state(e)
	if why != "":
		return why
	pay(-eq_price(e))
	match e:
		Data.EQ_FUEL: c["fuel"] = MAX_FUEL
		Data.EQ_REPAIR: c["hull"] = max_hull()
		Data.EQ_MISSILE: c["missiles"] += 1
		Data.EQ_PULSE, Data.EQ_BEAM, Data.EQ_MINING, Data.EQ_MILITARY: c["laser"] = e
		Data.EQ_BATTERY: c["batt"] += 1
		Data.EQ_NANO: c["nano"] += 1
		Data.EQ_MINE: c["mines"] += 1
		Data.EQ_DISRUPTOR: c["disrupt"] += 1
		_: set_eq(e)
	return ""

func trade_in() -> int:
	return int(ship()["price"]) * 10 * 6 / 10

func ship_cost(i: int) -> int:
	return int(Data.ships[i]["price"]) * 10 - trade_in()

func buy_ship(i: int) -> String:
	if i == int(c["ship"]): return "THIS IS YOUR SHIP"
	if int(Data.ships[i]["tech"]) > int(cur_sys()["tech"]): return "NOT SOLD HERE"
	if credits() < ship_cost(i): return "NOT ENOUGH CREDITS"
	var old_cap = cargo_cap()
	var cap_new = int(Data.ships[i]["cargo"]) + (15 if has_eq(Data.EQ_CARGOBAY) else 0)
	if cargo_used() > cap_new: return "TOO MUCH CARGO FOR THAT SHIP"
	pay(-ship_cost(i))
	c["ship"] = i
	c["hull"] = int(Data.ships[i]["hull"])
	c["missiles"] = min(int(c["missiles"]), int(Data.ships[i]["missiles"]))
	return ""

func laser_name() -> String:
	return str(Data.equip[int(c["laser"])]["name"])

# ------------------------------------------------------------------ contracts
func _reward_scale() -> int:
	return 2 if free_play() else 1

func pick_dest(maxj := 3) -> int:
	var here: int = c["system"]
	var cands = []
	for s in Data.systems.size():
		if s == here: continue
		var j = Data.jumps(here, s, c["holes"])
		if j >= 1 and j <= maxj:
			cands.append(s)
	if cands.is_empty():
		return -1
	return cands[rng.randi_range(0, cands.size() - 1)]

func make_offer(bonus := 1.0) -> Dictionary:
	var here: int = c["system"]
	var types = [1, 2, 3, 4]
	if free_play(): types.append(5)
	var t: int = types[rng.randi_range(0, types.size() - 1)]
	var o = {"type": t}
	var dest = pick_dest()
	if t == 4:
		dest = here
	if dest < 0:
		t = 4; o["type"] = 4; dest = here
	o["dest"] = dest
	var j = maxi(1, Data.jumps(here, dest, c["holes"]))
	match t:
		1:
			o["good"] = rng.randi_range(0, 9)
			o["amt"] = rng.randi_range(3, 12)
			o["reward"] = (300 + j * 450 + int(o["amt"]) * 40) * 10
		2:
			o["good"] = rng.randi_range(0, Data.PASSENGERS.size() - 1)
			o["amt"] = 1
			o["reward"] = (400 + j * 550) * 10
		3:
			o["amt"] = rng.randi_range(2, 4)
			o["reward"] = (500 + int(o["amt"]) * 350 + j * 200) * 10
		4:
			o["good"] = Data.G_PLATINUM if rng.randf() < 0.25 else Data.G_MINERALS
			o["amt"] = rng.randi_range(2, 4) if int(o["good"]) == Data.G_PLATINUM else rng.randi_range(5, 14)
			o["reward"] = int(o["amt"]) * (2600 if int(o["good"]) == Data.G_PLATINUM else 260) * 10
			o["jumps"] = 6
		5:
			o["amt"] = rng.randi_range(2, 4)
			o["reward"] = (900 + int(o["amt"]) * 500 + j * 250) * 10
	if not o.has("jumps"):
		o["jumps"] = j * 2 + 2
	o["reward"] = int(int(o["reward"]) * _reward_scale() * bonus)
	o["taken"] = false
	return o

func offer_text(o: Dictionary) -> String:
	var dn: String = Data.systems[int(o["dest"])]["name"]
	match int(o["type"]):
		1: return "CARGO: %dT %s TO %s" % [o["amt"], Data.goods[int(o["good"])]["name"], dn]
		2: return "PASSENGER: %s TO %s" % [Data.PASSENGERS[int(o["good"])], dn]
		3: return "BOUNTY: %d PIRATES AT %s" % [o["amt"], dn]
		4: return "MINING: %dT %s TO %s" % [o["amt"], Data.goods[int(o["good"])]["name"], port_name()]
		5: return "HUNT: %d KHARR SCOUTS AT %s" % [o["amt"], dn]
	return ""

func new_offers() -> void:
	offers = []
	for i in 3:
		offers.append(make_offer())

func take_offer(o: Dictionary) -> String:
	if not c["contract"].is_empty(): return "FINISH YOUR CONTRACT FIRST"
	if o.get("taken", false): return "SOMEONE ELSE TOOK THAT ONE"
	if int(o["type"]) == 1 and cargo_free() < int(o["amt"]): return "NOT ENOUGH ROOM IN THE HOLD"
	o["taken"] = true
	var k = o.duplicate()
	k["deadline"] = int(c["day"]) + int(o["jumps"])
	k["done"] = 0
	k["port"] = port_name()
	k["home"] = int(c["system"])
	c["contract"] = k
	if int(k["type"]) == 1:
		c["cargo"][12] += int(k["amt"])
	if int(k["dest"]) != int(c["system"]):
		c["target"] = int(k["dest"])
	return ""

func cancel_contract() -> void:
	var k: Dictionary = c["contract"]
	if k.is_empty(): return
	if int(k["type"]) == 1:
		c["cargo"][12] = max(0, int(c["cargo"][12]) - int(k["amt"]))
	c["contract"] = {}

func contract_text() -> String:
	var k: Dictionary = c["contract"]
	if k.is_empty(): return "NONE"
	var t = offer_text(k)
	if int(k["type"]) in [3, 5]:
		t += "  (%d OF %d)" % [k["done"], k["amt"]]
	var left = int(k["deadline"]) - int(c["day"])
	return t + "\n%d JUMPS LEFT, PAYS %s" % [left, Data.cr(int(k["reward"]))]

## at docking: is the contract complete?  returns a message or ""
func check_contract_dock() -> String:
	var k: Dictionary = c["contract"]
	if k.is_empty(): return ""
	var t = int(k["type"])
	var ok = false
	if t in [1, 2] and int(k["dest"]) == int(c["system"]):
		ok = true
		if t == 1: c["cargo"][12] = max(0, int(c["cargo"][12]) - int(k["amt"]))
	elif t in [3, 5] and int(k["done"]) >= int(k["amt"]):
		ok = true
	elif t == 4 and int(k["home"]) == int(c["system"]) and str(k["port"]) == port_name():
		if int(c["cargo"][int(k["good"])]) >= int(k["amt"]):
			c["cargo"][int(k["good"])] -= int(k["amt"])
			ok = true
	if ok:
		pay(int(k["reward"]))
		c["jobs"] += 1
		rep_add(Data.FAC_TRADERS, 3)
		c["contract"] = {}
		return "CONTRACT COMPLETE! YOU ARE PAID " + Data.cr(int(k["reward"]))
	return ""

func check_contract_time() -> String:
	var k: Dictionary = c["contract"]
	if k.is_empty(): return ""
	if int(c["day"]) > int(k["deadline"]):
		cancel_contract()
		return "CONTRACT FAILED - TOO LATE, NOBODY PAYS FOR THAT"
	return ""

func contract_kill(role: int) -> String:
	var k: Dictionary = c["contract"]
	if k.is_empty(): return ""
	if int(k["dest"]) != int(c["system"]): return ""
	var t = int(k["type"])
	if (t == 3 and role == Data.R_PIRATE) or (t == 5 and role == Data.R_ALIEN):
		k["done"] = int(k["done"]) + 1
		if int(k["done"]) >= int(k["amt"]):
			return "CONTRACT DONE - DOCK TO GET PAID"
		return "CONTRACT: %d OF %d DESTROYED" % [k["done"], k["amt"]]
	return ""

## after the jump into a new system
func arrived(s: int) -> Array:
	var msgs = []
	c["system"] = s
	c["day"] = int(c["day"]) + 1
	var m = check_contract_time()
	if m != "": msgs.append(m)
	var nw = news_for(s)
	if nw >= 0:
		msgs.append("NEWS: " + str(Data.NEWS[nw]["text"]))
	if int(c["target"]) == s:
		pass
	return msgs

# ------------------------------------------------------------------ the bar
func new_patrons() -> void:
	patrons = []
	var used = []
	for i in 3:
		var who = rng.randi_range(0, 7)
		while used.has(who):
			who = (who + 1) % 8
		used.append(who)
		var kinds = ["job", "rumour", "tip", "faction", "wing"]
		var k: String = kinds[rng.randi_range(0, kinds.size() - 1)]
		var p = {"who": who, "kind": k, "done": false}
		match k:
			"job":
				p["offer"] = make_offer(1.25)
			"rumour":
				var h = unknown_hole()
				if h < 0:
					p["kind"] = "tip"
				else:
					p["hole"] = h
			"wing":
				if c["wing"]:
					p["kind"] = "faction"
		if p["kind"] == "tip":
			var cands = []
			for s in Data.systems.size():
				var j = Data.jumps(int(c["system"]), s, c["holes"])
				if j >= 1 and j <= 3 and news_for(s) >= 0:
					cands.append(s)
			p["sys"] = cands[rng.randi_range(0, cands.size() - 1)] if cands.size() > 0 else -1
		patrons.append(p)

func unknown_hole() -> int:
	## a hidden jump hole not far away
	var here: int = c["system"]
	var best = []
	for li in Data.links.size():
		var l: Dictionary = Data.links[li]
		if int(l["kind"]) != 2: continue
		if c["holes"].has(li) or c["holes"].has(int(l["rev"])): continue
		var j = Data.jumps(here, int(l["src"]), c["holes"])
		if j >= 0 and j <= 2:
			best.append(li)
	if best.is_empty():
		return -1
	return best[rng.randi_range(0, best.size() - 1)]

func learn_hole(li: int) -> bool:
	if c["holes"].has(li): return false
	c["holes"].append(li)
	var r = int(Data.links[li]["rev"])
	if not c["holes"].has(r): c["holes"].append(r)
	return true

# ------------------------------------------------------------------ story
func story_scene_at_port() -> String:
	var st = int(c["story"])
	var s = int(c["system"])
	var p = int(c["port"])
	if st == 0 and s == Data.sys_by_key("SOL") and p == 2:
		return "scene_mars"
	if st == 1 and s == Data.sys_by_key("SOL") and p == 2 and int(c["cargo"][Data.G_MINERALS]) >= 6:
		return "scene_crystals"
	if st == 3 and s == Data.sys_by_key("SIRIUS") and p == 0:
		return "scene_admiral"
	if st == 5 and s == Data.sys_by_key("SIRIUS") and p == 0:
		return "scene_report"
	return ""

func story_after(scene: String) -> String:
	## the effects of a finished scene; returns a message
	match scene:
		"scene_mars":
			c["cargo"][12] = max(0, int(c["cargo"][12]) - 3)
			pay(5000); c["story"] = 1
			return "500.0 CR PAID BY DR VARGA"
		"scene_crystals":
			c["cargo"][Data.G_MINERALS] -= 6
			pay(8000); c["story"] = 2
			c["target"] = Data.sys_by_key("BARNARDS STAR")
			return "800.0 CR PAID"
		"scene_lazarus":
			c["story"] = 3
			c["cargo"][12] += 1 if cargo_free() > 0 else 0
			c["target"] = Data.sys_by_key("SIRIUS")
		"scene_admiral":
			pay(15000); c["story"] = 4
			c["cargo"][12] = max(0, int(c["cargo"][12]) - 1)
			c["target"] = Data.sys_by_key("WOLF 359")
			return "THE NAVY PAYS 1500.0 CR"
		"scene_vex":
			c["story"] = 5
			c["target"] = Data.sys_by_key("SIRIUS")
		"scene_report":
			pay(40000); c["story"] = 6
			c["target"] = Data.sys_by_key("TAU CETI")
			return "THE NAVY PAYS 4000.0 CR"
		"scene_end":
			pay(200000); c["story"] = 7
			return "20000.0 CR AND THE THANKS OF THE NAVY"
	return ""

func objective() -> String:
	var st = clampi(int(c["story"]), 0, Data.objectives.size() - 1)
	return Data.objectives[st]

func check_elite() -> String:
	if rank() >= 8 and not c["elite_award"]:
		c["elite_award"] = true
		pay(500000)
		return "YOUR RANK IS ELITE! THE NAVY SENDS 50000 CR. LEGEND!"
	return ""

# ------------------------------------------------------------------ saving
func save_game() -> bool:
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify({"version": Data.VERSION, "c": c}))
	return true

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func load_game() -> bool:
	if not has_save(): return false
	var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or not d.has("c"): return false
	new_commander()
	var lc: Dictionary = d["c"]
	for k in lc:
		c[k] = lc[k]
	# JSON gives floats: make the numbers whole again
	for k in ["credits", "system", "port", "target", "fuel", "hull", "ship", "laser", "missiles", "batt", "nano", "mines", "disrupt", "kills", "legal", "story", "jobs", "day", "chapters"]:
		c[k] = int(c[k])
	var cg = []
	for v in c["cargo"]: cg.append(int(v))
	c["cargo"] = cg
	var rp = []
	for v in c["rep"]: rp.append(int(v))
	c["rep"] = rp
	var hl = []
	for v in c["holes"]: hl.append(int(v))
	c["holes"] = hl
	c["port"] = 0
	playing = true
	return true

func save_options() -> void:
	var f = FileAccess.open(OPT_PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(opt))

func load_options() -> void:
	if not FileAccess.file_exists(OPT_PATH): return
	var d = JSON.parse_string(FileAccess.open(OPT_PATH, FileAccess.READ).get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		for k in d: opt[k] = d[k]
		for k in ["steer", "sfx", "camera"]:
			opt[k] = int(opt[k])

func apply_window() -> void:
	if OS.has_feature("headless"): return
	if opt["fullscreen"]:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

# ------------------------------------------------------------------ hall of fame
func load_hof() -> void:
	hof = []
	if FileAccess.file_exists(HOF_PATH):
		var d = JSON.parse_string(FileAccess.open(HOF_PATH, FileAccess.READ).get_as_text())
		if typeof(d) == TYPE_ARRAY: hof = d
	if hof.is_empty():
		var names = ["PETE STRONKS", "ADMIRAL HALE", "ILSA VARGA", "ROSA VEGA", "JEB HARLAN", "LENA KOVAC", "THE DUTCHMAN", "BROTHER AMOS"]
		for i in 8:
			hof.append({"name": names[i], "rank": max(0, 7 - i), "score": 20000 - i * 2500})
	for h in hof:
		h["score"] = int(h["score"]); h["rank"] = int(h["rank"])

func hof_place(sc: int) -> int:
	for i in hof.size():
		if sc > int(hof[i]["score"]): return i
	return -1 if hof.size() >= 8 else hof.size()

func hof_add(name: String, sc: int, rk: int) -> void:
	var p = hof_place(sc)
	if p < 0: return
	hof.insert(p, {"name": name, "rank": rk, "score": sc})
	while hof.size() > 8: hof.pop_back()
	var f = FileAccess.open(HOF_PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(hof))
