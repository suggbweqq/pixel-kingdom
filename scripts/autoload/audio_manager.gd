extends Node
## Original chiptune AudioManager with looping music & pooled SFX.

var music_player: AudioStreamPlayer
var sfx_pool: Array[AudioStreamPlayer] = []
var sfx_cache: Dictionary = {}
var music_cache: Dictionary = {}
var current_music_key: String = ""

const POOL_SIZE := 10


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Master"
	add_child(music_player)

	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		sfx_pool.append(p)

	apply_volumes()


func apply_volumes() -> void:
	var mvol := float(SaveSystem.get_setting("music_vol", 0.7))
	if music_player:
		music_player.volume_db = -80.0 if mvol <= 0.01 else linear_to_db(mvol * 0.55)


func _load_wav(path: String, loop: bool) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var st := load(path)
	if st is AudioStreamWAV and loop:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_begin = 0
		# Approximate end safely from data size (16-bit mono)
		var samples_cnt: int = int(st.data.size() / 2)
		if samples_cnt > 0:
			st.loop_end = samples_cnt
	return st


func play_music(key: String, loop: bool = true) -> void:
	if current_music_key == key and music_player.playing:
		return
	current_music_key = key
	var path := "res://assets/audio/music/%s.wav" % key
	if not music_cache.has(key):
		var st := _load_wav(path, loop)
		if st != null:
			music_cache[key] = st
	var stream: AudioStream = music_cache.get(key, null)
	if stream == null:
		return
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	music_player.stream = stream
	apply_volumes()
	music_player.play()


func stop_music() -> void:
	music_player.stop()
	current_music_key = ""


func play_sfx(key: String, pitch_jitter: float = 0.03) -> void:
	var svol := float(SaveSystem.get_setting("sfx_vol", 0.85))
	if svol <= 0.01:
		return
	if not sfx_cache.has(key):
		var path := "res://assets/audio/sfx/%s.wav" % key
		var st := _load_wav(path, false)
		if st != null:
			sfx_cache[key] = st
	var stream: AudioStream = sfx_cache.get(key, null)
	if stream == null:
		return
	for p in sfx_pool:
		if not p.playing:
			p.stream = stream
			p.volume_db = linear_to_db(svol * 0.72)
			p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
			p.play()
			return
	# Fallback reuse slot 0
	var f := sfx_pool[0]
	f.stream = stream
	f.volume_db = linear_to_db(svol * 0.72)
	f.play()


func vibrate(ms: int = 20) -> void:
	if bool(SaveSystem.get_setting("haptics", true)) and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
