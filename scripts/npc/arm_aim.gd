class_name ArmAim
extends ArmRaise
## Apunta al frente con el brazo derecho. Solo postura: el disparo lo decide quien lleva el cuerpo.


static func hold(body: NpcRealistic) -> ArmAim:
	var skeleton := body.skeleton()
	if skeleton == null:
		return null
	var map := BoneMaps.detect(skeleton)
	var arm := ArmAim.new()
	arm._upper = skeleton.find_bone(str(map.get("upperarm_r", "")))
	arm._lower = skeleton.find_bone(str(map.get("lowerarm_r", "")))
	arm._hand = skeleton.find_bone(str(map.get("hand_r", "")))
	arm._frame = AnimationBaker.frame_of(skeleton, map)
	skeleton.add_child(arm)
	return arm


## Golpe rápido al frente.
static func jab(body: NpcRealistic) -> void:
	if body == null:
		return
	var arm := hold(body)
	if arm == null:
		return
	arm.weight = 0.35
	body.get_tree().create_timer(0.17, false).timeout.connect(func() -> void:
		if is_instance_valid(arm):
			arm.lower())


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _upper < 0 or _lower < 0 or _hand < 0:
		return
	weight = move_toward(weight, _goal, delta * 5.0)
	if weight <= 0.0 and _goal <= 0.0:
		queue_free()
		return
	var amount := smoothstep(0.0, 1.0, weight)
	_aim(skeleton, _upper, _lower, Vector3(0.1, -0.08, 1.0), amount)
	_aim(skeleton, _lower, _hand, Vector3(0.12, 0.05, 1.0), amount)
