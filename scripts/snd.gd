extends Node
## Music and sound.  The music is the classical music of Frontier: Elite II
## in new FM arrangements: the Promenade / Great Gate of Kiev (title), the
## Blue Danube (docking and docked), Ride of the Valkyries and the Hall of the
## Mountain King (combat), the Promenade (cut scenes), plus a space ambience.

var mus: Array = []           # two players for cross fades
var cur = 0
var music_name = ""
var pool: Array = []
var loops = {}
var streams = {}
var amb: AudioStreamPlayer
var amb_name = ""
var combat_flip = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var m = AudioStreamPlayer.new()
		add_child(m)
		mus.append(m)
	amb = AudioStreamPlayer.new()
	add_child(amb)
	for i in 24:
		var p = AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)

func _stream(name: String) -> AudioStream:
	if streams.has(name):
		return streams[name]
	var s: AudioStream = null
	var p = "res://audio/sfx/" + name + ".wav"
	if ResourceLoader.exists(p):
		s = load(p)
	streams[name] = s
	return s

func _looped(name: String) -> AudioStream:
	var key = name + "#loop"
	if streams.has(key): return streams[key]
	var s = _stream(name)
	if s is AudioStreamWAV:
		s = s.duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	streams[key] = s
	return s

func vol_sfx() -> float:
	var v: int = int(Game.opt.get("sfx", 0))
	return [0.0, -9.0, -80.0][v]

func music_db() -> float:
	return -5.0 + float(Game.opt.get("music_db", 0.0))

## "combat" picks the Valkyries or the Mountain King in turn
func play_music(name: String, fade := 1.5) -> void:
	if name == "combat":
		if music_name.begins_with("combat"): return
		combat_flip = not combat_flip
		name = "combat1" if combat_flip else "combat2"
	if name == music_name and mus[cur].playing:
		return
	music_name = name
	var old: AudioStreamPlayer = mus[cur]
	cur = 1 - cur
	var nw: AudioStreamPlayer = mus[cur]
	var tw = create_tween()
	tw.tween_property(old, "volume_db", -60.0, fade)
	tw.tween_callback(old.stop)
	if not Game.opt.get("music", true) or name == "":
		return
	var p = "res://audio/music/" + name + ".ogg"
	if not ResourceLoader.exists(p):
		return
	var s: AudioStreamOggVorbis = load(p)
	s.loop = true
	nw.stream = s
	nw.volume_db = -40.0
	nw.play()
	var tw2 = create_tween()
	tw2.tween_property(nw, "volume_db", music_db() - (6.0 if name == "space" else 0.0), fade)

func refresh_music() -> void:
	var n = music_name
	music_name = ""
	if Game.opt.get("music", true):
		play_music(n, 0.3)
	else:
		for m in mus: m.stop()
		music_name = n

func play(name: String, vol := 0.0, pitch := 1.0) -> void:
	if int(Game.opt.get("sfx", 0)) == 2:
		return
	var s = _stream(name)
	if s == null:
		return
	for p in pool:
		if not p.playing:
			p.stream = s
			p.volume_db = vol + vol_sfx()
			p.pitch_scale = pitch
			p.play()
			return

## a sound at a place in 3D space (the camera hears it)
func play3d(parent: Node, name: String, pos: Vector3, vol := 0.0, pitch := 1.0, size := 1.0) -> void:
	if int(Game.opt.get("sfx", 0)) == 2 or parent == null:
		return
	var s = _stream(name)
	if s == null:
		return
	var p = AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = vol + vol_sfx()
	p.pitch_scale = pitch
	p.unit_size = 60.0 * size
	p.max_distance = 6000.0 * size
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

func loop(name: String, on: bool, vol := 0.0, pitch := 1.0) -> void:
	if not loops.has(name):
		var p = AudioStreamPlayer.new()
		add_child(p)
		p.stream = _looped(name)
		loops[name] = p
	var pl: AudioStreamPlayer = loops[name]
	if on and int(Game.opt.get("sfx", 0)) != 2:
		pl.volume_db = vol + vol_sfx()
		pl.pitch_scale = pitch
		if not pl.playing:
			pl.play()
	elif pl.playing:
		pl.stop()

func ambience(name: String, vol := -10.0) -> void:
	if name == amb_name and amb.playing: return
	amb_name = name
	if name == "" or int(Game.opt.get("sfx", 0)) == 2:
		amb.stop(); return
	amb.stream = _looped(name)
	amb.volume_db = vol + vol_sfx()
	amb.play()

func stop_loops() -> void:
	for k in loops:
		loops[k].stop()
	ambience("")
