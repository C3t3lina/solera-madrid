extends Node
## Pausa, muerte y detención. Las consecuencias de dinero salen de difficulty.json.

var paused: bool = false
var handling_down: bool = false
## Falso hasta que llega la primera tecla o clic: sin él, el HUD pide hacer clic en la ventana.
var got_input: bool = false
## La vida del protagonista. Cuelga de aquí para no tocar project.godot.
var story := Story.new()
## De qué lado está: guardia, caco o vecino.
var career := Career.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.player_died.connect(_on_player_died)
	story.name = "Story"
	add_child(story)
	career.name = "Career"
	career.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(career)


func _notification(what: int) -> void:
	# Al volver a la ventana, el ratón se recupera solo.
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_inside_tree():
		_recapture()


## Un clic en el juego siempre devuelve el control, también dentro del editor de Godot.
func _input(event: InputEvent) -> void:
	var click := event is InputEventMouseButton and event.is_pressed()
	if click or (event is InputEventKey or event is InputEventJoypadButton or event is InputEventScreenTouch) and event.is_pressed():
		got_input = true
	if click and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and _recapture():
		get_viewport().set_input_as_handled()


## Un diálogo o la portada necesitan el ratón y las teclas.
func modal_open() -> bool:
	return get_tree().get_nodes_in_group("modal").any(func(node: Node) -> bool: return bool(node.call("is_open")))


func _recapture() -> bool:
	var panel := get_tree().get_first_node_in_group("director_panel")
	if paused or modal_open() or DisplayServer.get_name() == "headless" or Engine.has_meta("solera_capture") or panel == null or bool(panel.call("is_open")):
		return false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not modal_open():
		toggle_pause()
		get_viewport().set_input_as_handled()


func toggle_pause() -> void:
	set_paused(not paused)


func set_paused(value: bool) -> void:
	paused = value
	get_tree().paused = paused
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	EventBus.pause_changed.emit(paused)


func _on_player_died() -> void:
	if handling_down:
		return
	var threat := get_tree().get_first_node_in_group("threat") as Threat
	if threat != null and threat.game_over():
		return
	handling_down = true
	Economy.loss_on_death()
	Wanted.set_level(0)
	_respawn("hospital", GameData.num("player.respawn_health_ratio", 0.4))
	EventBus.toast_requested.emit(Director.hospital_bill() if Director.sends_to_hospital() else GameData.t("died"))
	handling_down = false


func arrest() -> void:
	if handling_down:
		return
	handling_down = true
	var player := get_tree().get_first_node_in_group("player")
	if player != null and str(player.get("mode")) == "driving" and player.has_method("force_exit"):
		player.force_exit()
	# Con el pueblo en marcha decide el juez; sin él, la multa de siempre.
	var society := get_tree().get_first_node_in_group("society") as Society
	var tried := society != null and story.active and not Director.sends_to_hospital() and society.court.takes_over()
	if tried:
		society.court.pending = true
	else:
		Economy.loss_on_arrest()
	Wanted.set_level(0)
	var note := GameData.t("arrested")
	if Director.sends_to_hospital():
		_respawn("hospital", float(GameData.dig(GameData.director, "chaos.hospital_health")))
		note = Director.hospital_bill()
	else:
		_respawn("comisaria", GameData.num("player.respawn_health_ratio", 0.4))
	EventBus.player_arrested.emit()
	EventBus.toast_requested.emit(GameData.t("arrested_court") if tried else note)
	handling_down = false


func _respawn(marker_id: String, health_ratio: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.has_method("respawn_at"):
		return
	var pos := CityLayout.marker_position(GameData.city, marker_id)
	player.respawn_at(pos, health_ratio)
