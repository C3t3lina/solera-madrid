class_name Smoothness
extends Node
## Vigila la fluidez. Si va a tirones, baja los gráficos un paso y lo dice.
## Dentro del editor deja un registro en build/rendimiento.csv: solo tiempos, sin datos personales.

const LOG := "res://build/rendimiento.csv"

## A partir de aquí sobra potencia para pedir más calidad.
const ROOMY := 100.0

var low := 28.0
var _samples: Array[float] = []
var _since := 0.0
var _started := 0.0
var _slow := 0
var _fast := 0
var _told := false
var _line := 0.0
var _idle := 0.0


## Alguien está jugando: con el Mac dormido o el juego de fondo los tirones no cuentan.
func _input(_event: InputEvent) -> void:
	_idle = 0.0


func _process(delta: float) -> void:
	if DisplayServer.get_name() == "headless" or Engine.has_meta("solera_capture") or GameFlow.paused:
		return
	_idle += delta
	_started += delta
	_since += delta
	_line += delta
	if _since < 1.0:
		return
	_since = 0.0
	# Los primeros segundos cargan cosas y no cuentan.
	if _started < 12.0:
		return
	if playing():
		note_second(Engine.get_frames_per_second())
	else:
		_slow = 0
		_samples.clear()
	if _line >= 10.0 and not _samples.is_empty():
		_line = 0.0
		_write()


func playing() -> bool:
	return _idle < 20.0 and not GameClock.frozen


## Diez segundos seguidos por debajo del mínimo: un paso menos de gráficos.
func note_second(fps: float) -> String:
	_samples.append(fps)
	if _samples.size() > 10:
		_samples.pop_front()
	_slow = _slow + 1 if fps < low else 0
	_fast = _fast + 1 if fps >= ROOMY else 0
	if _fast >= 40 and not _told:
		_told = true
		var better := higher_than(GraphicsSettings.preset_id)
		if better != "":
			EventBus.toast_requested.emit("Tu equipo va sobrado: puedes subir los gráficos a %s en Esc." % str(GraphicsSettings.resolve(better).get("label", better)))
	if _slow < 10:
		return ""
	_slow = 0
	_told = true # Si ha habido que bajar, no se propone subir.
	var next := lower_than(GraphicsSettings.preset_id)
	if next == "":
		return ""
	# Solo para esta partida: la calidad que elegiste tú no se toca.
	GraphicsSettings.apply_preset(next, false)
	EventBus.toast_requested.emit("Iba a tirones, así que he bajado los gráficos a %s. Puedes cambiarlo en Esc." % str(GraphicsSettings.resolve(next).get("label", next)))
	return next


static func lower_than(id: String) -> String:
	var ids := GraphicsSettings.preset_ids()
	var at := ids.find(id)
	if at < 0:
		return "bajo" if id == "custom" else ""
	return str(ids[at - 1]) if at > 0 else ""


static func higher_than(id: String) -> String:
	var ids := GraphicsSettings.preset_ids()
	var at := ids.find(id)
	return str(ids[at + 1]) if at >= 0 and at < ids.size() - 1 else ""


func average() -> float:
	return 0.0 if _samples.is_empty() else _samples.reduce(func(sum: float, value: float) -> float: return sum + value, 0.0) / _samples.size()


func _write() -> void:
	if not OS.has_feature("editor"):
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	var fresh := not FileAccess.file_exists(LOG)
	var file := FileAccess.open(LOG, FileAccess.WRITE if fresh else FileAccess.READ_WRITE)
	if file == null:
		return
	file.seek_end()
	if fresh:
		file.store_line("fecha,segundos,fps_medio,fps_minimo,graficos,hora_juego,dia,dibujos,sucesos")
	var town := get_tree().get_first_node_in_group("neighbors") as Neighbors
	file.store_line("%s,%d,%.1f,%.0f,%s,%s,%d,%d,%d" % [Time.get_datetime_string_from_system(), int(_started), average(), _samples.min(), GraphicsSettings.preset_id, GameClock.clock_text(), GameFlow.story.day, int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)), town.feed.size() if town != null else 0])
