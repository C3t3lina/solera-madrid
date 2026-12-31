class_name HeadLookModifier
extends SkeletonModifier3D
## Gira cuello y cabeza hacia un punto, por encima de la animación y sin guardarse en ella.
## Trabaja en los ejes del cuerpo: sirve igual con esqueletos de Y arriba o de Z arriba.

var target := Vector3.INF
var yaw := 0.0
var pitch := 0.0
var _neck := -1
var _head := -1
var _frame := Basis.IDENTITY
var _eyes: Array[int] = []
var _gaze := Vector2.ZERO
var _drift := Vector2.ZERO
var _drift_left := 0.0


func setup(skeleton: Skeleton3D, map: Dictionary, frame: Basis) -> void:
	_neck = skeleton.find_bone(str(map.get("neck_01", "")))
	_head = skeleton.find_bone(str(map.get("Head", "")))
	_frame = frame
	for title: String in ["Bip01 LEye", "Bip01 REye", "LeftEye", "RightEye"]:
		if skeleton.find_bone(title) >= 0:
			_eyes.append(skeleton.find_bone(title))


## Ángulos hacia el punto, ya limitados. Lo que queda a la espalda no se persigue.
static func solve(direction: Vector3, limits: Dictionary) -> Vector2:
	if direction.length() < 0.05:
		return Vector2.ZERO
	var side := atan2(direction.x, direction.z)
	var rise := atan2(direction.y, Vector2(direction.x, direction.z).length())
	if absf(side) > deg_to_rad(float(limits.get("give_up_deg", 115.0))):
		return Vector2.ZERO
	var yaw_max := deg_to_rad(float(limits.get("yaw_deg", 68.0)))
	var pitch_max := deg_to_rad(float(limits.get("pitch_deg", 32.0)))
	return Vector2(clampf(side, -yaw_max, yaw_max), clampf(rise, -pitch_max, pitch_max))


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _head < 0:
		return
	var limits: Dictionary = AnimationBaker.config().get("look", {})
	var goal := Vector2.ZERO
	if target != Vector3.INF:
		var local := skeleton.global_transform.affine_inverse() * target
		goal = solve((_frame.inverse() * (local - skeleton.get_bone_global_pose(_head).origin)) * skeleton.global_basis.get_scale().x, limits)
	var follow := 1.0 - exp(-delta * float(limits.get("speed", 5.0)))
	yaw = lerpf(yaw, goal.x, follow)
	pitch = lerpf(pitch, goal.y, follow)
	if absf(yaw) >= 0.002 or absf(pitch) >= 0.002:
		_aim_head(skeleton, limits)
	if not _eyes.is_empty():
		_aim_eyes(skeleton, delta, goal - Vector2(yaw, pitch))


func _aim_head(skeleton: Skeleton3D, limits: Dictionary) -> void:
	var share := float(limits.get("neck_share", 0.4)) if _neck >= 0 else 0.0
	if share > 0.0:
		_turn(skeleton, _neck, share)
	_turn(skeleton, _head, 1.0 - share)


func _turn(skeleton: Skeleton3D, bone: int, share: float) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	var spin := Basis(_frame.y, yaw * share) * Basis(_frame.x, -pitch * share)
	skeleton.set_bone_global_pose(bone, Transform3D(spin * pose.basis, pose.origin))


## Los ojos llegan antes que la cabeza y nunca se quedan clavados: saltan un poco cada medio segundo o dos.
func _aim_eyes(skeleton: Skeleton3D, delta: float, rest: Vector2) -> void:
	var rules: Dictionary = AnimationBaker.config().get("eyes", {})
	var wander := deg_to_rad(float(rules.get("wander_deg", 7.0)))
	_drift_left -= delta
	if _drift_left <= 0.0:
		# Con alguien delante, los saltos son cortos: de un ojo a otro y a la boca.
		var wide := wander if target == Vector3.INF else wander * 0.3
		_drift = Vector2(randf_range(-wide, wide), randf_range(-wide * 0.5, wide * 0.35))
		_drift_left = randf_range(0.35, 2.2)
	var most := Vector2(deg_to_rad(float(rules.get("yaw_deg", 24.0))), deg_to_rad(float(rules.get("pitch_deg", 14.0))))
	var goal := (rest + _drift).clamp(-most, most)
	_gaze = _gaze.lerp(goal, 1.0 - exp(-delta * float(rules.get("speed", 26.0))))
	var axes := skeleton.get_bone_global_pose(_head).basis.orthonormalized() * skeleton.get_bone_global_rest(_head).basis.orthonormalized().inverse() * _frame
	var spin := Basis(axes.y.normalized(), _gaze.x) * Basis(axes.x.normalized(), -_gaze.y)
	for eye in _eyes:
		var pose := skeleton.get_bone_global_pose(eye)
		skeleton.set_bone_global_pose(eye, Transform3D(spin * pose.basis, pose.origin))
