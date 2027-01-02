class_name MusicPlayer
extends Node
## Música de fondo: pone las canciones que haya en assets/audio/music, sin tocar código.

const SETTINGS := "user://solera_musica.cfg"
const KINDS: Array[String] = ["mp3", "ogg", "wav"]

var tracks: Array[String] = []
var volume := 0.6
var player: AudioStreamPlayer
var _order: Array[String] = []
var _wait := 0.0
var _level := 0.0
## Apagada a mano con la tecla de la radio. No se guarda: al volver a entrar suena otra vez.
var off := false
## Las que ya han sonado, para poder volver atrás.
var _played: Array[String] = []
var _place := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	volume = float(GameData.music.get("volume", 0.6))
	var file := ConfigFile.new()
	if file.load(SETTINGS) == OK:
		volume = clampf(float(file.get_value("musica", "volume", volume)), 0.0, 1.0)
	player = AudioStreamPlayer.new()
	player.finished.connect(func() -> void: _wait = float(GameData.music.get("pause_between_seconds", 4.0)))
	add_child(player)
	tracks = find_tracks(str(GameData.music.get("folder", "")))


## ResourceLoader también las encuentra en el juego exportado, donde ya no existe el archivo original.
static func find_tracks(folder: String) -> Array[String]:
	var found: Array[String] = []
	if folder == "" or not DirAccess.dir_exists_absolute(folder):
		return found
	for title in ResourceLoader.list_directory(folder):
		if title.get_extension().to_lower() in KINDS:
			found.append(folder.path_join(title))
	found.sort()
	return found


func has_music() -> bool:
	return not tracks.is_empty() and volume > 0.0 and not off


## El nombre del archivo, sin carpeta ni extensión.
static func title_of(path: String) -> String:
	return path.get_file().get_basename().replace("_", " ").strip_edges()


func current_title() -> String:
	return title_of(player.stream.resource_path) if player.stream != null and player.playing else ""


## Pasa a la siguiente canción ahora mismo.
func skip() -> String:
	if tracks.is_empty():
		return ""
	off = false
	_start(next_track())
	return current_title()


## Vuelve a la anterior. Si no hay, empieza otra vez la que suena.
func back() -> String:
	if tracks.is_empty():
		return ""
	off = false
	if _played.size() >= 2:
		var now: String = _played.pop_back()
		_order.push_front(now)
		_start(_played.pop_back())
	elif player.stream != null:
		player.play()
	return current_title()


## Enciende o apaga la radio. Devuelve si queda encendida.
func toggle() -> bool:
	off = not off
	if off:
		player.stop()
		_wait = 0.0
	return not off


func _start(path: String) -> void:
	_level = 0.0
	player.stream = load(path) as AudioStream
	player.play()
	_played.append(path)
	if _played.size() > 30:
		_played.pop_front()
	if get_tree().get_first_node_in_group("city") != null:
		EventBus.toast_requested.emit(str(GameData.music.text.playing).format({"titulo": title_of(path)}))


func _keys() -> void:
	var text: Dictionary = GameData.music.text
	if Input.is_action_just_pressed("music_toggle"):
		EventBus.toast_requested.emit(str(text.none) if tracks.is_empty() else str(text.on if toggle() else text.off))
	elif tracks.is_empty():
		return
	elif Input.is_action_just_pressed("music_next"):
		skip()
	elif Input.is_action_just_pressed("music_back"):
		back()


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	var file := ConfigFile.new()
	file.set_value("musica", "volume", volume)
	file.save(SETTINGS)


## Baraja sin repetir hasta que suenan todas.
func next_track() -> String:
	if tracks.is_empty():
		return ""
	if _order.is_empty():
		var last := player.stream.resource_path if player.stream != null else ""
		_order = tracks.duplicate()
		_order.shuffle()
		if _order.size() > 1 and _order[0] == last:
			_order.push_back(_order.pop_front())
	return _order.pop_front()


func _process(delta: float) -> void:
	if get_tree().get_first_node_in_group("city") == null:
		return
	# Mientras se escribe (a HILO, por ejemplo) el punto y la coma son letras, no botones.
	var panel := get_tree().get_first_node_in_group("director_panel")
	var typing := get_viewport().gui_get_focus_owner() is LineEdit or (panel != null and bool(panel.call("is_open")))
	if not get_tree().paused and not GameFlow.modal_open() and not typing:
		_keys()
	if tracks.is_empty() or off:
		return
	if not player.playing:
		_wait -= delta
		if _wait <= 0.0:
			_start(next_track())
	# En el coche es la radio y suena entera; a pie se queda de fondo.
	var rider := get_tree().get_first_node_in_group("player")
	var goal := float(GameData.music.in_car) if rider != null and str(rider.get("mode")) == "driving" else float(GameData.music.on_foot)
	_place = move_toward(_place, goal, delta * 0.8)
	_level = minf(1.0, _level + delta / maxf(0.1, float(GameData.music.get("fade_seconds", 2.5))))
	var quiet := float(GameData.music.get("muffled_db", -10.0)) if get_tree().paused else 0.0
	player.volume_db = move_toward(player.volume_db, linear_to_db(maxf(volume * _level * _place, 0.0001)) + quiet, delta * 60.0)
