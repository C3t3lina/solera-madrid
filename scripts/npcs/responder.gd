extends CharacterBody3D
## Persona que acude a un aviso: sanitario, conductor o civil. Llega, ayuda y se marcha.

const LOOKS := {
	"medic": {"outfits": ["men_worker", "women_worker"], "torso": "#E4E8EA", "legs": "#B3202C"},
	"driver": {"outfits": ["men_suit", "women_suit"]},
	"civilian": {"outfits": ["women_casual", "men_casual", "men_casual2"]},
}

var kind := "civilian"
var incident := Vector3.ZERO
var home := Vector3.ZERO
var slot := 0
var health := 36.0
var phase := "go"
var _left := 0.0
var _path := PackedVector3Array()
var _path_index := 0
var _shock_left := 0.0
var _checked_at := Vector3.ZERO
var _check_wait := 0.7
var _dodge_left := 0.0
var _dodge_side := 1.0


func _ready() -> void:
	for title: String in ["npc", "character", "witness", "responder"]:
		add_to_group(title)
	collision_layer = Layers.CHARACTER
	# Entre personas se dejan pasar: en un corro nadie se queda bloqueado.
	collision_mask = Layers.WORLD | Layers.WALKWAY | Layers.VEHICLE
	health = GameData.num("npc.health", 36.0)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	# De los pies a la cabeza: antes acababa a 37 cm del suelo y el cuerpo se hundía.
	capsule.height = 1.65
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position = Vector3(0, 0.825, 0)
	add_child(shape)
	var look: Dictionary = LOOKS.get(kind, LOOKS.civilian)
	var outfits: Array = look.outfits
	var body := Humanoid.build(CharacterModels.dress({"outfit": str(outfits[slot % outfits.size()])}, kind), 1.74)
	add_child(body)
	if body is NpcRealistic and look.has("torso"):
		(body as NpcRealistic).tint_clothes(Color(str(look.torso)), Color(str(look.legs)))
	EventBus.gunshot.connect(_on_gunshot)
	_plan(_spot())


func rig() -> NpcRealistic:
	return get_node_or_null("Visual") as NpcRealistic


func witness_scream(_at: Vector3, seconds: float) -> void:
	_shock_left = seconds
	if rig() != null:
		rig().play_once("Scream", seconds)


func hurt(amount: float, from: Vector3, by_player: bool = true) -> void:
	if health <= 0.0:
		return
	health -= amount
	if health > 0.0:
		_flee(from)
		return
	for title: String in ["npc", "character", "witness"]:
		remove_from_group(title)
	collision_layer = 0
	phase = "down"
	_left = GameData.num("response.corpse_seconds", 40.0)
	if rig() != null:
		rig().enter("Death")
	EventBus.casualty.emit(self, by_player)


func _physics_process(delta: float) -> void:
	if phase == "down":
		_left -= delta
		if _left <= 0.0:
			queue_free()
		return
	var wish := Vector3.ZERO
	if _shock_left > 0.0:
		_shock_left -= delta
	elif phase == "attend":
		_left -= delta
		_face(incident - global_position, delta)
		if _left <= 0.0:
			_leave()
	else:
		wish = _follow()
		if wish == Vector3.ZERO:
			if phase == "go":
				_attend()
			else:
				queue_free()
				return
	velocity.x = wish.x
	velocity.z = wish.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
	move_and_slide()
	if wish.length() > 0.2:
		_face(wish, delta)
	Humanoid.play_locomotion(rig(), wish.length(), true)


func _attend() -> void:
	phase = "attend"
	_left = GameData.num("witness.attend_seconds", 14.0)
	if rig() != null:
		rig().enter("Attend" if kind == "medic" else "Talk")


func _leave() -> void:
	phase = "leave"
	if rig() != null:
		rig().release()
	_plan(home)


func _flee(from: Vector3) -> void:
	if phase == "down":
		return
	phase = "leave"
	if rig() != null:
		rig().release()
	var away := global_position - from
	away.y = 0.0
	_plan(global_position + (away.normalized() if away.length() > 0.1 else Vector3.RIGHT) * 45.0)


func _on_gunshot(origin: Vector3) -> void:
	if global_position.distance_to(origin) <= GameData.num("npc.hear_gunshot_radius", 28.0):
		_flee(origin)


## El sanitario se arrodilla al lado; los demás se quedan en corro.
func _spot() -> Vector3:
	var radius := 0.95 if kind == "medic" else 4.2
	var turn := float(slot) * (PI if kind == "medic" else 2.1) + (0.0 if kind == "medic" else (1.0 if kind == "driver" else 2.2))
	return incident + Vector3(cos(turn), 0, sin(turn)) * radius


func _plan(goal: Vector3) -> void:
	_path = PackedVector3Array()
	_path_index = 0
	var city := get_tree().get_first_node_in_group("city")
	if city != null and city.has_meta("road_graph") and global_position.distance_to(goal) > 16.0:
		_path = (city.get_meta("road_graph") as RoadGraph).path(global_position, goal)
	_path.append(goal)
	_left = 0.0


## Cero cuando ha llegado. Un tramo atascado se salta para no quedarse contra un muro.
func _follow() -> Vector3:
	while _path_index < _path.size():
		var to := _path[_path_index] - global_position
		to.y = 0.0
		var last := _path_index == _path.size() - 1
		_left += get_physics_process_delta_time()
		if to.length() > (0.5 if last else 1.8) and _left < 12.0:
			return _around(to.normalized()) * GameData.num("npc.flee_speed", 4.6)
		_path_index += 1
		_left = 0.0
	return Vector3.ZERO


## Si lleva un rato sin avanzar, rodea el obstáculo por un lado y luego por el otro.
func _around(direction: Vector3) -> Vector3:
	var delta := get_physics_process_delta_time()
	_check_wait -= delta
	if _check_wait <= 0.0:
		_check_wait = 0.7
		if _dodge_left <= 0.0 and global_position.distance_to(_checked_at) < 0.6:
			_dodge_left = 1.1
			_dodge_side = -_dodge_side
		_checked_at = global_position
	if _dodge_left <= 0.0:
		return direction
	_dodge_left -= delta
	return (direction * 0.15 + direction.rotated(Vector3.UP, PI * 0.5) * _dodge_side).normalized()


func _face(direction: Vector3, delta: float) -> void:
	if rig() != null and Vector2(direction.x, direction.z).length() > 0.05:
		rig().rotation.y = lerp_angle(rig().rotation.y, atan2(direction.x, direction.z), minf(1.0, delta * 9.0))
