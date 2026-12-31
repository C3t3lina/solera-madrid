class_name RidePose
extends SkeletonModifier3D
## Coloca a quien conduce la moto: cadera en el asiento, manos en los puños, pies en las estriberas y casco.
## Va encima de la animación, como ArmRaise, sin hornear un clip nuevo.

var moto: MotoModel
var body: Node3D
var _bones: Dictionary = {}
var _frame := Basis.IDENTITY
var _helmet: Node3D


static func attach(rider: NpcRealistic, on: MotoModel) -> RidePose:
	var skeleton := rider.skeleton()
	if skeleton == null:
		return null
	var map := BoneMaps.detect(skeleton)
	var pose := RidePose.new()
	pose.moto = on
	pose.body = rider
	pose._frame = AnimationBaker.frame_of(skeleton, map)
	for key: String in map:
		pose._bones[key] = skeleton.find_bone(str(map[key]))
	rider.enter("Sit")
	skeleton.add_child(pose)
	pose._helmet = MotoModel.helmet()
	rider.add_child(pose._helmet)
	return pose


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or not is_instance_valid(moto):
		return
	# La cadera manda: se mueve el cuerpo entero hasta que cae en el asiento.
	var hip := _global(skeleton, "pelvis")
	var off := moto.lean.to_local(skeleton.global_transform * hip.origin)
	body.position += moto.seat - off
	_aim(skeleton, "spine_01", "neck_01", _frame * Vector3(0, 0.93, 0.36))
	_aim(skeleton, "neck_01", "Head", _frame * Vector3(0, 1.0, 0.12))
	for side: String in ["l", "r"]:
		var way := 1.0 if side == "l" else -1.0
		_reach(skeleton, "upperarm_" + side, "lowerarm_" + side, "hand_" + side, moto.wrist(way), _frame * Vector3(way * 0.8, -0.35, -0.2))
		_reach(skeleton, "thigh_" + side, "calf_" + side, "foot_" + side, moto.peg(way), _frame * Vector3(way * 0.25, 0.5, 1.0))
	for side: String in ["l", "r"]:
		_hold(skeleton, side)
	var head := _global(skeleton, "Head")
	var turn := head.basis.orthonormalized() * skeleton.get_bone_global_rest(_bones["Head"]).basis.orthonormalized().inverse() * _frame.orthonormalized()
	# En ejes del cuerpo, para que no vaya un fotograma por detrás de la moto.
	var place := body.global_transform.affine_inverse() * skeleton.global_transform * Transform3D(turn, head.origin)
	_helmet.transform = Transform3D(place.basis.orthonormalized(), place.origin)


func _global(skeleton: Skeleton3D, key: String) -> Transform3D:
	return skeleton.get_bone_global_pose(_bones[key])


## Palma sobre el puño y dedos cerrados alrededor.
func _hold(skeleton: Skeleton3D, side: String) -> void:
	var hand: int = _bones["hand_" + side]
	var fingers := skeleton.get_bone_children(hand)
	if fingers.is_empty():
		return
	var pose := skeleton.get_bone_global_pose(hand)
	var knuckles := Vector3.ZERO
	var count := 0
	for bone in fingers:
		if not skeleton.get_bone_name(bone).to_lower().contains("thumb"):
			knuckles += skeleton.get_bone_global_pose(bone).origin
			count += 1
	if count == 0:
		return
	var now := (knuckles / count - pose.origin).normalized()
	var ahead := (_frame * Vector3(0, -0.25, 1.0)).normalized()
	skeleton.set_bone_global_pose(hand, Transform3D(Basis(Quaternion(now, ahead)) * pose.basis, pose.origin))
	var axis := (_frame * Vector3.RIGHT).normalized()
	for bone in fingers:
		if skeleton.get_bone_name(bone).to_lower().contains("thumb"):
			continue
		var next: int = bone
		for joint in 3:
			var curl := Basis(axis, 0.45 if joint == 0 else 1.15)
			var bent := skeleton.get_bone_global_pose(next)
			skeleton.set_bone_global_pose(next, Transform3D(curl * bent.basis, bent.origin))
			var tips := skeleton.get_bone_children(next)
			if tips.is_empty():
				break
			next = tips[0]


## Gira un hueso para que su punta mire hacia `toward`, en ejes del esqueleto.
func _aim(skeleton: Skeleton3D, bone: String, tip: String, toward: Vector3) -> void:
	var pose := _global(skeleton, bone)
	var now := _global(skeleton, tip).origin - pose.origin
	if now.length() < 0.0001 or toward.length() < 0.0001:
		return
	var turn := Basis(Quaternion(now.normalized(), toward.normalized()))
	skeleton.set_bone_global_pose(_bones[bone], Transform3D(turn * pose.basis, pose.origin))


## Dos huesos hasta un punto del mundo. `bend` dice hacia dónde sale el codo o la rodilla.
func _reach(skeleton: Skeleton3D, upper: String, lower: String, tip: String, target: Vector3, bend: Vector3) -> void:
	var goal := skeleton.global_transform.affine_inverse() * target
	var root := _global(skeleton, upper).origin
	var a := root.distance_to(_global(skeleton, lower).origin)
	var b := _global(skeleton, lower).origin.distance_to(_global(skeleton, tip).origin)
	var to := goal - root
	var far := clampf(to.length(), absf(a - b) + 0.001, (a + b) * 0.999)
	var line := to.normalized()
	var side := (bend - line * bend.dot(line)).normalized()
	var along := (a * a - b * b + far * far) / (2.0 * far)
	var joint := root + line * along + side * sqrt(maxf(a * a - along * along, 0.0))
	_aim(skeleton, upper, lower, joint - root)
	_aim(skeleton, lower, tip, root + line * far - joint)
