extends Node
## Autoload "Sfx": sound effects, music and their volumes.

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _music := AudioStreamPlayer.new()
var _playing := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for row in Sounds.EVENTS.values():
		_streams[row[0]] = load("res://assets/audio/%s.wav" % row[0])
	for n in Sounds.OTHERS:
		_streams[n] = load("res://assets/audio/%s.wav" % n)
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_music.bus = "Music"
	add_child(_music)
	set_volumes(Game.settings.music, Game.settings.sfx)

## Both from 0 (off) to 10.
func set_volumes(music_level: int, sfx_level: int) -> void:
	for row in [["Music", music_level], ["SFX", sfx_level]]:
		var i := AudioServer.get_bus_index(row[0])
		AudioServer.set_bus_mute(i, row[1] == 0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.01, pow(row[1] / 10.0, 1.6))))

func play(sound: String, db := 0.0, vary := 0.06) -> void:
	if db < -28.0:
		return
	var p: AudioStreamPlayer = _pool.pop_front()       # oldest first, so a full pool cuts the oldest sound
	_pool.push_back(p)
	p.stream = _streams[sound]
	p.volume_db = db
	p.pitch_scale = 1.0 + randf_range(-vary, vary)
	p.play()

func music(track: String) -> void:
	_music.pitch_scale = 1.0
	if track == _playing:
		return
	_playing = track
	var s: AudioStreamWAV = load("res://assets/audio/music_%s.wav" % track).duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	_music.stream = s
	_music.volume_db = -9.0
	_music.play()

## Sudden death plays the same tune faster.
func hurry() -> void:
	_music.pitch_scale = 1.12
