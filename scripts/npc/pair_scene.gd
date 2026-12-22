class_name PairScene
extends Node
## Escena sincronizada entre dos adultos ficticios: beso, o abrazo con fundido a negro.
## Tras el negro no se representa nada: la señal blackout sirve para mover el reloj del juego.

signal blackout
signal finished(completed: bool)

const KISS := "kiss"
const INTIMATE := "intimate"

var running := false
var fade := FadeLayer.new()
var _actors: Array[Node3D] = []
var _physics: Array[bool] = []
var _tween: Tween
var _camera: Camera3D
var _previous: Camera3D


func _ready() -> void:
	add_child(fade)


static func body_of(actor: Node3D) -> NpcRealistic:
	return actor.get_node_or_null("Visual") as NpcRealistic if actor != null else null


## Solo adultos, de pie y libres.
static func can_pair(a: Node3D, b: Node3D) -> bool:
	if a == null or b == null or a == b:
		return false
	for actor: Node3D in [a, b]:
		var body := body_of(actor)
		if body == null or not body.adult or body.state != "Move":
			return false
		if actor.get("health") != null and float(actor.get("health")) <= 0.0:
			return false
	return true


## time_scale acorta la escena en las pruebas.
func start(a: Node3D, b: Node3D, kind: String = KISS, time_scale: float = 1.0) -> bool:
	if running or not is_inside_tree() or not can_pair(a, b):
		return false
	running = true
	_actors = [a, b]
	_physics = []
	for actor in _actors:
		_physics.append(actor.is_physics_processing())
		actor.set_physics_process(false)
		body_of(actor).locomote(0.0)
	var times: Dictionary = AnimationBaker.config().get("pair", {})
	var at := func(key: String) -> float:
		return maxf(0.01, float(times.get(key, 1.0)) * time_scale)
	_tween = create_tween()
	_align(at.call("align_seconds"))
	_tween.tween_callback(_place_camera.bind(times))
	_tween.tween_callback(_pose.bind("PairA", "PairB"))
	_tween.tween_interval(at.call("embrace_seconds"))
	_tween.tween_callback(_pose.bind("KissA", "KissB"))
	if kind == INTIMATE:
		_tween.tween_interval(at.call("kiss_seconds") * 0.4)
		fade.queue(_tween, 1.0, at.call("fade_seconds"))
		_tween.tween_callback(_go_dark)
		_tween.tween_interval(at.call("black_seconds"))
		_tween.tween_callback(_restore)
		fade.queue(_tween, 0.0, at.call("fade_seconds"))
	else:
		_tween.tween_interval(at.call("kiss_seconds"))
	_tween.tween_callback(_end.bind(true))
	return true


## Un disparo, una detención o el propio jugador pueden cortar la escena en cualquier momento.
func cancel() -> void:
	if running:
		_end(false)


## Gira a los dos cara a cara y lleva a B hasta el Marker3D de A.
func _align(seconds: float) -> void:
	var a := _actors[0]
	var b := _actors[1]
	var toward := b.global_position - a.global_position
	toward.y = 0.0
	if toward.length() < 0.05:
		toward = Vector3.BACK
	var yaw := atan2(toward.x, toward.z)
	var body_a := body_of(a)
	var body_b := body_of(b)
	var spot := a.global_position + Basis(Vector3.UP, yaw) * body_a.pair_marker.position
	var turn_a := body_a.rotation.y + angle_difference(body_a.global_rotation.y, yaw)
	var turn_b := body_b.rotation.y + angle_difference(body_b.global_rotation.y, yaw + PI)
	_tween.set_parallel(true)
	_tween.tween_property(body_a, "rotation:y", turn_a, seconds).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(body_b, "rotation:y", turn_b, seconds).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(b, "global_position", spot, seconds).set_trans(Tween.TRANS_SINE)
	_tween.set_parallel(false)


func _pose(state_a: String, state_b: String) -> void:
	for i in 2:
		var body := body_of(_actors[i])
		body.enter(state_a if i == 0 else state_b)
		body.set_expression("kiss", 1.0 if state_a == "KissA" else 0.0)


func _place_camera(times: Dictionary) -> void:
	_previous = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.fov = float(times.get("camera_fov", 38.0))
	add_child(_camera)
	var middle := (_actors[0].global_position + _actors[1].global_position) * 0.5 + Vector3.UP * float(times.get("camera_height", 1.5))
	var side := body_of(_actors[0]).global_basis.x.normalized()
	_camera.global_position = middle + side * float(times.get("camera_distance", 1.9)) + Vector3.UP * 0.08
	_camera.look_at(middle, Vector3.UP)
	_camera.current = true


func _go_dark() -> void:
	blackout.emit()


## Devuelve cuerpos, control y cámara. Se puede llamar dos veces sin efecto extra.
func _restore() -> void:
	for i in _actors.size():
		var actor := _actors[i]
		if not is_instance_valid(actor):
			continue
		var body := body_of(actor)
		if body != null and body.state != "Death":
			body.set_expression("kiss", 0.0)
			body.release()
		if actor.get("health") == null or float(actor.get("health")) > 0.0:
			actor.set_physics_process(_physics[i])
	_actors.clear()
	if _camera != null:
		if _camera.current and is_instance_valid(_previous):
			_previous.make_current()
		_camera.queue_free()
		_camera = null


func _end(completed: bool) -> void:
	if _tween != null:
		_tween.kill()
	_restore()
	fade.clear()
	running = false
	finished.emit(completed)
