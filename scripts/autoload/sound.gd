extends Node
## Sonido corto. Los loops originales y los impactos CC0 de Kenney.

var footsteps: Array = []
var gun: AudioStream
var punch: AudioStream
var engine: AudioStream
var siren: AudioStream
var city: AudioStream
var traffic: AudioStream
var crowd: AudioStream
var birds: AudioStream
var metro: AudioStream
var door: AudioStream
var menu: AudioStream
var menu_player: AudioStreamPlayer
var music := MusicPlayer.new()
var _step := 0
var _screams: Dictionary = {}
var _purr: AudioStreamWAV

var _crash: AudioStreamWAV


func _ready() -> void:
	music.name = "Music"
	add_child(music)
	footsteps = _load_many([
		"res://assets/audio/kenney/footstep_concrete_000.ogg",
		"res://assets/audio/kenney/footstep_concrete_001.ogg",
		"res://assets/audio/kenney/footstep_concrete_002.ogg",
	])
	gun = _load_one("res://assets/audio/kenney/laser_large_000.ogg")
	punch = _load_one("res://assets/audio/kenney/impact_punch_medium_000.ogg")
	engine = _loop("res://assets/audio/kenney/engine_circular_000.ogg")
	siren = _loop("res://assets/audio/kenney/force_field_000.ogg")
	city = _loop("res://assets/audio/kenney/computer_noise_000.ogg")
	traffic = _loop("res://assets/audio/kenney/space_engine_low_000.ogg")
	crowd = _loop("res://assets/audio/kenney/computer_noise_002.ogg")
	birds = _loop("res://assets/audio/kenney/confirmation_002.ogg")
	metro = _loop("res://assets/audio/kenney/space_engine_small_000.ogg")
	door = _load_one("res://assets/audio/kenney/door_open_1.ogg")
	menu = _loop("res://assets/audio/kenney/jingles_nes00.ogg")
	menu_player = AudioStreamPlayer.new()
	menu_player.stream = menu
	menu_player.volume_db = -10.0
	add_child(menu_player)


func play_footstep(at: Vector3) -> void:
	if footsteps.is_empty():
		return
	_step = (_step + 1) % footsteps.size()
	_play_3d(footsteps[_step], at, -4.0)


func play_gun(at: Vector3) -> void:
	_play_3d(gun, at, 0.0)


func play_punch(at: Vector3) -> void:
	_play_3d(punch, at, -2.0)


func play_door(at: Vector3) -> void:
	_play_3d(door, at, -6.0)


## Rugido lejano para las anomalías: el mismo sintetizador, mucho más grave.
func play_roar(at: Vector3, pitch: float) -> void:
	if not _screams.has("roar"):
		_screams["roar"] = ScreamSynth.build(pitch)
	_play_3d(_screams["roar"], at, 10.0)


## Grito sintetizado por el propio juego: sin grabaciones ni licencias de terceros.
func play_scream(at: Vector3, woman: bool) -> void:
	if not _screams.has(woman):
		_screams[woman] = ScreamSynth.build(1.0 if woman else 0.62)
	_play_3d(_screams[woman], at, 4.0)


## Ronroneo sintetizado: ruido grave que late 25 veces por segundo, más flojo al tomar aire.
## Chapa y cristal, hecho por código. `force` de 0 a 1.
func play_crash(at: Vector3, force: float) -> void:
	if _crash == null:
		_crash = _make_crash()
	_play_3d(_crash, at, lerpf(-16.0, 2.0, force))


func _make_crash() -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	data.resize(rate * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 7
	var low := 0.0
	for i in rate:
		var t := float(i) / rate
		var hiss := noise.randf_range(-1.0, 1.0)
		low = lerpf(low, hiss, 0.12)
		var thump := low * 2.6 * exp(-t * 13.0) + sin(TAU * 62.0 * t) * exp(-t * 16.0)
		var ring := 0.0
		for tone: float in [410.0, 683.0, 1130.0, 1874.0]:
			ring += sin(TAU * tone * t) * exp(-t * (7.0 + tone * 0.006))
		var glass := hiss * 0.5 * exp(-absf(t - 0.09) * 22.0) if noise.randf() < 0.35 else 0.0
		data.encode_s16(i * 2, int(clampf(thump * 0.62 + ring * 0.09 + glass, -1.0, 1.0) * 30000.0))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = rate
	wave.data = data
	return wave


func play_purr(at: Vector3) -> void:
	if _purr == null:
		var rate := 22050
		var data := PackedByteArray()
		data.resize(rate * 3 * 2)
		var low := 0.0
		for i in rate * 3:
			var t := float(i) / rate
			low = lerpf(low, randf_range(-1.0, 1.0), 0.09)
			var beat := pow(maxf(0.0, sin(t * TAU * 25.0)), 2.0)
			var breath := 0.55 + 0.45 * sin(t * TAU / 1.5)
			var edge := minf(1.0, minf(t, 3.0 - t) * 4.0)
			data.encode_s16(i * 2, int(clampf(low * beat * breath * edge * 2.6, -1.0, 1.0) * 32000.0))
		var wave := AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = rate
		wave.data = data
		_purr = wave
	_play_3d(_purr, at, 0.0)


func set_menu(playing: bool) -> void:
	if menu_player == null or menu == null:
		return
	if playing and music.has_music():
		return
	if playing and not menu_player.playing:
		menu_player.play()
	elif not playing and menu_player.playing:
		menu_player.stop()


func make_loop(stream: AudioStream, parent: Node, volume_db: float) -> AudioStreamPlayer3D:
	if stream == null or parent == null:
		return null
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.max_distance = 40.0
	parent.add_child(player)
	player.play()
	return player


func engine_stream() -> AudioStream:
	return engine


func siren_stream() -> AudioStream:
	return siren


func city_stream() -> AudioStream:
	return city


func _play_3d(stream: AudioStream, at: Vector3, volume_db: float) -> void:
	if stream == null:
		return
	var host := get_tree().get_first_node_in_group("city")
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.max_distance = 36.0
	if host:
		host.add_child(player)
		player.global_position = at
	else:
		add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _load_many(paths: Array) -> Array:
	var out: Array = []
	for path in paths:
		var stream := _load_one(str(path))
		if stream:
			out.append(stream)
	return out


func _load_one(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream


func _loop(path: String) -> AudioStream:
	var stream := _load_one(path)
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	elif stream is AudioStreamOggVorbis:
		stream.loop = true
	return stream
