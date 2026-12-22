class_name BoneMaps
extends RefCounted
## Correspondencia entre el esqueleto de la biblioteca de clips y los esqueletos de destino.

## Universal Animation Library -> SkeletonProfileHumanoid (modelos .glb con retarget de Godot).
const HUMANOID := {
	"pelvis": "Hips", "spine_01": "Spine", "spine_02": "Chest", "spine_03": "UpperChest",
	"neck_01": "Neck", "Head": "Head",
	"clavicle_l": "LeftShoulder", "upperarm_l": "LeftUpperArm", "lowerarm_l": "LeftLowerArm", "hand_l": "LeftHand",
	"clavicle_r": "RightShoulder", "upperarm_r": "RightUpperArm", "lowerarm_r": "RightLowerArm", "hand_r": "RightHand",
	"thigh_l": "LeftUpperLeg", "calf_l": "LeftLowerLeg", "foot_l": "LeftFoot",
	"thigh_r": "RightUpperLeg", "calf_r": "RightLowerLeg", "foot_r": "RightFoot",
}


## Elige el mapa según los huesos que trae el modelo. Vacío si no es un cuerpo conocido.
static func detect(skeleton: Skeleton3D) -> Dictionary:
	for candidate: Dictionary in [HUMANOID, Humanoid.BONE_MAP]:
		var complete := true
		for source: String in ["pelvis", "Head", "upperarm_l", "upperarm_r", "hand_l", "hand_r", "thigh_l", "thigh_r", "foot_l", "foot_r"]:
			complete = complete and skeleton.find_bone(str(candidate[source])) >= 0
		if complete:
			return candidate
	return {}
