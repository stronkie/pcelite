extends Node
## Music and sound effects.  Music: Morning Mood (Grieg) on the title,
## Gymnopedie No. 1 (Satie) in the cut scenes, Eine kleine Nachtmusik
## (Mozart) when docking, like on the Amiga, plus a calm space ambience.

var music: AudioStreamPlayer
var music_name = ""
var pool: Array = []
var loops = {}
var streams = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	music = AudioStreamPlayer.new()
	music.bus = "Master"
	add_child(music)
	for i in 16:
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

func vol_sfx() -> float:
	var v: int = Game.opt.get("sfx", 0)
	return [0.0, -9.0, -80.0][v]

func play_music(name: String) -> void:
	if name == music_name and music.playing:
		return
	music_name = name
	if not Game.opt.get("music", true) or name == "":
		music.stop()
		return
	var p = "res://audio/music/" + name + ".ogg"
	if not ResourceLoader.exists(p):
		music.stop()
		return
	var s: AudioStreamOggVorbis = load(p)
	s.loop = true
	music.stream = s
	music.volume_db = -6.0 + Game.opt.get("music_db", 0.0)
	music.play()

func refresh_music() -> void:
	var n = music_name
	music_name = ""
	if Game.opt.get("music", true):
		play_music(n)
	else:
		music.stop()
		music_name = n

func play(name: String, vol := 0.0, pitch := 1.0) -> void:
	if Game.opt.get("sfx", 0) == 2:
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

func loop(name: String, on: bool, vol := 0.0, pitch := 1.0) -> void:
	if not loops.has(name):
		var p = AudioStreamPlayer.new()
		add_child(p)
		var s = _stream(name)
		if s is AudioStreamWAV:
			s = s.duplicate()
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
		p.stream = s
		loops[name] = p
	var pl: AudioStreamPlayer = loops[name]
	if on and Game.opt.get("sfx", 0) != 2:
		pl.volume_db = vol + vol_sfx()
		pl.pitch_scale = pitch
		if not pl.playing:
			pl.play()
	elif pl.playing:
		pl.stop()

func stop_loops() -> void:
	for k in loops:
		loops[k].stop()
