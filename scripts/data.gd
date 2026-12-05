extends Node
## The universe of Stronkie's Space Trader: the 33 real stars near Sol, the
## goods, equipment and ships, the jump gate network (41 gates, 10 hidden
## jump holes), the bases and the 3D models.  Made from the Amiga 500
## Enhanced Edition data by tools/make_data.py (data/universe.json).

const SCALE := 1.0 / 50.0          # Amiga world units -> PC units
const VERSION := "1.3"
const ITCH_URL := "https://stronkie.itch.io/"
const DISCORD_URL := "https://discord.gg/agn4aWZum"

var systems: Array = []
var goods: Array = []
var equip: Array = []
var ships: Array = []
var links: Array = []
var models: Dictionary = {}
var scenes: Dictionary = {}
var objectives: Array = []
var speakers: Array = []

# equipment numbers (the Amiga order)
const EQ_FUEL := 0
const EQ_MISSILE := 1
const EQ_CARGOBAY := 2
const EQ_ECM := 3
const EQ_SCOOPS := 4
const EQ_PULSE := 5
const EQ_BEAM := 6
const EQ_MINING := 7
const EQ_MILITARY := 8
const EQ_SHIELD := 9
const EQ_DOCKCOMP := 10
const EQ_BATTERY := 11
const EQ_NANO := 12
const EQ_MINE := 13
const EQ_DISRUPTOR := 14
const EQ_REPAIR := 15

const G_MINERALS := 10
const G_PLATINUM := 11

# NPC ship types (Amiga ShipDefs): model, hull, speed, turn, laser, bounty (CR), role, cargo %, name
const R_PIRATE := 0
const R_POLICE := 1
const R_TRADER := 2
const R_ALIEN := 3
const R_BOSS := 4
const R_MOTHER := 5
const R_WING := 6
const NPC := {
	"talon": {"model": "talon", "hull": 40, "speed": 30, "turn": 800, "laser": 5, "bounty": 60, "role": R_PIRATE, "cargo": 30, "name": "TALON"},
	"corsair": {"model": "corsair", "hull": 90, "speed": 24, "turn": 640, "laser": 8, "bounty": 150, "role": R_PIRATE, "cargo": 60, "name": "CORSAIR"},
	"lancer": {"model": "lancer", "hull": 80, "speed": 36, "turn": 820, "laser": 7, "bounty": 0, "role": R_POLICE, "cargo": 0, "name": "LANCER"},
	"hauler": {"model": "hauler", "hull": 120, "speed": 16, "turn": 300, "laser": 0, "bounty": 0, "role": R_TRADER, "cargo": 80, "name": "HAULER"},
	"kharr": {"model": "kharr", "hull": 60, "speed": 38, "turn": 900, "laser": 8, "bounty": 200, "role": R_ALIEN, "cargo": 0, "name": "KHARR FIGHTER"},
	"nightfall": {"model": "nightfall", "hull": 420, "speed": 26, "turn": 520, "laser": 11, "bounty": 1000, "role": R_BOSS, "cargo": 100, "name": "NIGHTFALL"},
	"mothership": {"model": "mothership", "hull": 1200, "speed": 4, "turn": 80, "laser": 14, "bounty": 0, "role": R_MOTHER, "cargo": 0, "name": "KHARR MOTHERSHIP"},
	"falcon": {"model": "falcon", "hull": 70, "speed": 36, "turn": 720, "laser": 6, "bounty": 80, "role": R_PIRATE, "cargo": 40, "name": "FALCON"},
	"condor": {"model": "condor", "hull": 160, "speed": 20, "turn": 300, "laser": 0, "bounty": 0, "role": R_TRADER, "cargo": 90, "name": "CONDOR"},
}
# how big each model is drawn (model units -> PC units)
const MODEL_SCALE := {
	"sparrow": 0.045, "falcon": 0.045, "condor": 0.045, "mule": 0.045, "valkyrie": 0.045,
	"talon": 0.045, "corsair": 0.045, "lancer": 0.045, "hauler": 0.05, "kharr": 0.05,
	"nightfall": 0.07, "mothership": 0.3, "station": 0.16, "asteroid": 0.08, "fragment": 0.08,
	"canister": 0.06, "missile": 0.035, "gate": 0.1, "ring": 0.09, "hole": 0.1, "outpost": 0.14,
	"battleship": 0.16, "pirbase": 0.16, "mine": 0.06, "crate": 0.06, "lazarus": 0.09,
}
const RANK_KILLS := [0, 4, 10, 20, 40, 80, 150, 300, 600]
const RANK_NAMES := ["HARMLESS", "MOSTLY HARMLESS", "POOR", "AVERAGE", "ABOVE AVERAGE", "COMPETENT", "DANGEROUS", "DEADLY", "- E L I T E -"]
const LEGAL_NAMES := ["CLEAN", "OFFENDER", "FUGITIVE"]
const GOV_NAMES := ["ANARCHY", "FEUDAL", "MULTI-GOVERNMENT", "DICTATORSHIP", "COMMUNIST", "CONFEDERACY", "DEMOCRACY", "CORPORATE STATE"]
const ECON_NAMES := ["RICH INDUSTRIAL", "AVERAGE INDUSTRIAL", "POOR INDUSTRIAL", "MAINLY INDUSTRIAL", "MAINLY AGRICULTURAL", "RICH AGRICULTURAL", "AVERAGE AGRICULTURAL", "POOR AGRICULTURAL"]
const STAR_NAMES := ["YELLOW STAR", "ORANGE STAR", "RED DWARF", "WHITE STAR", "BLUE-WHITE STAR"]
const FAC_NAVY := 0
const FAC_TRADERS := 1
const FAC_NOVA := 2
const FAC_NAMES := ["NAVY", "TRADERS", "BLACK NOVA"]
const NEWS := [
	{"text": "CROPS FAIL - FOOD WANTED", "good": 0, "mul": 1.6},
	{"text": "BUMPER HARVEST - FOOD IS CHEAP", "good": 0, "mul": 0.55},
	{"text": "MINERS ON STRIKE - MINERALS WANTED", "good": 10, "mul": 1.7},
	{"text": "BLACK NOVA RAIDS - FIREARMS WANTED", "good": 9, "mul": 1.6},
	{"text": "FEVER OUTBREAK - MEDICINE WANTED", "good": 5, "mul": 1.7},
	{"text": "NEW FACTORY - COMPUTERS CHEAP", "good": 6, "mul": 0.6},
	{"text": "NAVY SHORE LEAVE - LUXURIES WANTED", "good": 4, "mul": 1.6},
	{"text": "FACTORY FIRE - MACHINERY WANTED", "good": 7, "mul": 1.6},
]
const PATRONS := ["CAPTAIN ROSA VEGA", "THE OLD TRADER", "DOCTOR KENJI TANAKA", "ENSIGN RICKY", "LYRA", "ELDER ZOOMA",
	"LARRY", "CAPTAIN LECHUCKLE", "THE SPACE PARROT", "STATION ROBOT 001", "INSULT-O-TRON 3000", "THE STRONKIE GATE GUARD",
	"LUMI", "A STRONKIE TOURIST", "A STRONKIE COWBOY", "THE GUARD RABBIT", "A STRONKIE MECHANIC", "A STRONKIE EXPLORER"]
const PASSENGERS := ["DR NILS ROO", "SISTER MAE OKAFOR", "THE TWINS VALE", "PROFESSOR IKARI", "BARON KESSLER", "A NERVOUS SPY", "CAPTAIN LUNA REYES", "A MINER AND HIS DOG"]
const PORTRAITS := ["jack", "pete", "varga", "hale", "vex", "kharr", "narrator"]
const SCENE_ART := {"scene_intro": "intro", "scene_mars": "mars", "scene_crystals": "crystals", "scene_lazarus": "lazarus",
	"scene_admiral": "admiral", "scene_vex": "vex", "scene_report": "report", "scene_end": "end"}

func _ready() -> void:
	var f = FileAccess.open("res://data/universe.json", FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	systems = d["systems"]
	goods = d["goods"]
	equip = d["equip"]
	ships = d["ships"]
	links = d["links"]
	models = d["models"]
	scenes = d["scenes"]
	objectives = d["objectives"]
	speakers = d["speakers"]
	for s in systems:
		s["id"] = int(s["id"])

func sys(i: int) -> Dictionary:
	return systems[i]

func sys_by_key(key: String) -> int:
	for s in systems:
		if s["key"] == key:
			return int(s["id"])
	return 0

func ly(a: int, b: int) -> float:
	var sa: Dictionary = systems[a]
	var sb: Dictionary = systems[b]
	return Vector3(sa["x"], sa["y"], sa["z"]).distance_to(Vector3(sb["x"], sb["y"], sb["z"]))

func v3(a) -> Vector3:
	# Amiga canonical system coordinates -> PC world (z is flipped: Godot looks down -z)
	return Vector3(float(a[0]), float(a[1]), -float(a[2])) * SCALE

func slug(n: String) -> String:
	var out = ""
	for c in n.to_lower():
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
		else:
			out += "_"
	while out.find("__") >= 0:
		out = out.replace("__", "_")
	return out.strip_edges().trim_prefix("_").trim_suffix("_")

## links usable from system s (gates, and the holes the commander knows)
func usable_links(s: int, known_holes: Array) -> Array:
	var out = []
	for li in systems[s]["links"]:
		var l: Dictionary = links[int(li)]
		if int(l["kind"]) == 1 or known_holes.has(int(li)) or known_holes.has(int(l["rev"])):
			out.append(int(li))
	return out

## breadth first search over the known network: list of link ids from a to b
func route(a: int, b: int, known_holes: Array) -> Array:
	if a == b:
		return []
	var prev = {}
	var q = [a]
	prev[a] = -1
	while q.size() > 0:
		var s: int = q.pop_front()
		for li in usable_links(s, known_holes):
			var d: int = int(links[li]["dst"])
			if not prev.has(d):
				prev[d] = li
				if d == b:
					var path = []
					var cur = b
					while cur != a:
						var l: int = prev[cur]
						path.push_front(l)
						cur = int(links[l]["src"])
					return path
				q.append(d)
	return [-1]

func jumps(a: int, b: int, known_holes: Array) -> int:
	var r = route(a, b, known_holes)
	if r.size() == 1 and r[0] == -1:
		return -1
	return r.size()

func rank_of(kills: int) -> int:
	var r = 0
	for i in RANK_KILLS.size():
		if kills >= RANK_KILLS[i]:
			r = i
	return r

func cr(tenths: int) -> String:
	## credits are kept in tenths, like on the Amiga
	var neg = tenths < 0
	var t: int = abs(tenths)
	var whole = str(t / 10)
	var s = ""
	while whole.length() > 3:
		s = "," + whole.substr(whole.length() - 3) + s
		whole = whole.substr(0, whole.length() - 3)
	s = whole + s + "." + str(t % 10)
	return ("-" if neg else "") + s + " CR"

func planet_slug(p: Dictionary) -> String:
	return slug(p["name"])
