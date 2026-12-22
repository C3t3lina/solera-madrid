extends Camera3D
## Giro breve hacia quien grita. Devuelve la vista al jugador y se borra.

var _player: Node3D
var _witness: Node3D
var _start := Transform3D.IDENTITY
var _shot := Transform3D.IDENTITY
var _age := 0.0
var _hold := 1.5
var _blend := 0.3


func start(player: Node3D, witness: Node3D) -> void:
	_player = player
	_witness = witness
	_hold = GameData.num("witness.camera_seconds", 1.5)
	_blend = maxf(0.05, GameData.num("witness.camera_blend_seconds", 0.3))
	fov = 40.0
	var view := player.call("_active_camera") as Camera3D
	_start = view.global_transform
	_shot = _frame_witness()
	global_transform = _start
	current = true
	# Mientras no ve su entorno, el jugador no puede salir perjudicado.
	player.set("invuln", maxf(float(player.get("invuln")), _hold + _blend * 2.0))


func total_seconds() -> float:
	return _hold + _blend * 2.0


func _process(delta: float) -> void:
	_age += delta
	if _player == null or not is_instance_valid(_player) or not current or str(_player.get("mode")) != "foot" or _age >= total_seconds():
		finish()
		return
	if _age < _blend:
		global_transform = _start.interpolate_with(_shot, smoothstep(0.0, 1.0, _age / _blend))
	elif _age > _blend + _hold:
		var back := (_player.call("_active_camera") as Camera3D).global_transform
		global_transform = _shot.interpolate_with(back, smoothstep(0.0, 1.0, (_age - _blend - _hold) / _blend))
	else:
		global_transform = _shot


func finish() -> void:
	if current and is_instance_valid(_player):
		(_player.call("_active_camera") as Camera3D).make_current()
	queue_free()


## Primer plano desde el lado del jugador; si hay un muro, prueba otros ángulos.
func _frame_witness() -> Transform3D:
	var face := _witness.global_position + Vector3.UP * 1.5
	var side := _start.origin - face
	side.y = 0.0
	side = side.normalized() if side.length() > 0.1 else Vector3.BACK
	var space := get_world_3d().direct_space_state
	for degrees: float in [20.0, -20.0, 60.0, -60.0, 120.0, -120.0, 180.0]:
		var at := face + side.rotated(Vector3.UP, deg_to_rad(degrees)) * 2.3 + Vector3.UP * 0.12
		var query := PhysicsRayQueryParameters3D.create(face, at, Layers.WORLD | Layers.VEHICLE)
		if space.intersect_ray(query).is_empty():
			return Transform3D(Basis.IDENTITY, at).looking_at(face, Vector3.UP)
	return _start.looking_at(face, Vector3.UP)
