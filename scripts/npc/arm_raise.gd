class_name ArmRaise
extends SkeletonModifier3D
## Levanta el brazo derecho para parar un taxi. Va encima de la animación, sin hornear un clip nuevo.

var weight := 0.0
var _goal := 1.0
var _time := 0.0
var _upper := -1
var _lower := -1
var _hand := -1
var _frame := Basis.IDENTITY


static func attach(body: NpcRealistic) -> ArmRaise:
	var skeleton := body.skeleton()
	if skeleton == null:
		return null
	var map := BoneMaps.detect(skeleton)
	var arm := ArmRaise.new()
	arm._upper = skeleton.find_bone(str(map.get("upperarm_r", "")))
	arm._lower = skeleton.find_bone(str(map.get("lowerarm_r", "")))
	arm._hand = skeleton.find_bone(str(map.get("hand_r", "")))
	arm._frame = AnimationBaker.frame_of(skeleton, map)
	skeleton.add_child(arm)
	return arm


## Lo baja con suavidad y se retira solo.
func lower() -> void:
	_goal = 0.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _upper < 0 or _lower < 0 or _hand < 0:
		return
	_time += delta
	weight = move_toward(weight, _goal, delta * 2.6)
	if weight <= 0.0 and _goal <= 0.0:
		queue_free()
		return
	var amount := smoothstep(0.0, 1.0, weight)
	# En los ejes del cuerpo: X izquierda, Y arriba, Z frente. La mano saluda un poco.
	_aim(skeleton, _upper, _lower, Vector3(-0.42, 0.8, 0.42), amount)
	_aim(skeleton, _lower, _hand, Vector3(-0.08 + sin(_time * 5.0) * 0.22, 1.0, 0.16), amount)


func _aim(skeleton: Skeleton3D, bone: int, tip: int, toward: Vector3, amount: float) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	var now := (skeleton.get_bone_global_pose(tip).origin - pose.origin).normalized()
	var turn := Quaternion(now, (_frame * toward).normalized())
	var spin := Basis(Quaternion.IDENTITY.slerp(turn, amount))
	skeleton.set_bone_global_pose(bone, Transform3D(spin * pose.basis, pose.origin))
