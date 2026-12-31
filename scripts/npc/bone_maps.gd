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


## Biblioteca VALID (MIT): nombres de captura de movimiento.
const VALID := {
	"pelvis": "Hips", "spine_01": "Spine", "spine_02": "Spine1", "spine_03": "Spine2",
	"neck_01": "Neck", "Head": "Head",
	"clavicle_l": "LeftShoulder", "upperarm_l": "LeftArm", "lowerarm_l": "LeftForeArm", "hand_l": "LeftHand",
	"clavicle_r": "RightShoulder", "upperarm_r": "RightArm", "lowerarm_r": "RightForeArm", "hand_r": "RightHand",
	"thigh_l": "LeftUpLeg", "calf_l": "LeftLeg", "foot_l": "LeftFoot",
	"thigh_r": "RightUpLeg", "calf_r": "RightLeg", "foot_r": "RightFoot",
}

## Microsoft Rocketbox (MIT): esqueleto Biped de 3ds Max.
const ROCKETBOX := {
	"pelvis": "Bip01 Pelvis", "spine_01": "Bip01 Spine", "spine_02": "Bip01 Spine1", "spine_03": "Bip01 Spine2",
	"neck_01": "Bip01 Neck", "Head": "Bip01 Head",
	"clavicle_l": "Bip01 L Clavicle", "upperarm_l": "Bip01 L UpperArm", "lowerarm_l": "Bip01 L Forearm", "hand_l": "Bip01 L Hand",
	"clavicle_r": "Bip01 R Clavicle", "upperarm_r": "Bip01 R UpperArm", "lowerarm_r": "Bip01 R Forearm", "hand_r": "Bip01 R Hand",
	"thigh_l": "Bip01 L Thigh", "calf_l": "Bip01 L Calf", "foot_l": "Bip01 L Foot",
	"thigh_r": "Bip01 R Thigh", "calf_r": "Bip01 R Calf", "foot_r": "Bip01 R Foot",
}


## Dedos y puntera, para los movimientos capturados. Solo los que tenga el modelo.
static func extras(map: Dictionary, skeleton: Skeleton3D) -> Dictionary:
	var out: Dictionary = {}
	for tail: String in ["_l", "_r"]:
		var left := tail == "_l"
		var fingers := ["thumb", "index", "middle", "ring", "pinky"]
		for i in fingers.size():
			for joint in 3:
				var bone := ""
				if map == ROCKETBOX:
					bone = "Bip01 %s Finger%d%s" % ["L" if left else "R", i, "" if joint == 0 else str(joint)]
				elif map == VALID:
					bone = "%sHand%s%d" % ["Left" if left else "Right", str(fingers[i]).capitalize(), joint + 1]
				if skeleton.find_bone(bone) >= 0:
					out["%s_0%d%s" % [fingers[i], joint + 1, tail]] = bone
		var toe := "Bip01 %s Toe0" % ("L" if left else "R") if map == ROCKETBOX else ("Left" if left else "Right") + "ToeBase"
		if map in [ROCKETBOX, VALID] and skeleton.find_bone(toe) >= 0:
			out["ball" + tail] = toe
	return out


## Elige el mapa según los huesos que trae el modelo. Vacío si no es un cuerpo conocido.
static func detect(skeleton: Skeleton3D) -> Dictionary:
	for candidate: Dictionary in [HUMANOID, Humanoid.BONE_MAP, VALID, ROCKETBOX]:
		var complete := true
		for source: String in ["pelvis", "Head", "upperarm_l", "upperarm_r", "hand_l", "hand_r", "thigh_l", "thigh_r", "foot_l", "foot_r"]:
			complete = complete and skeleton.find_bone(str(candidate[source])) >= 0
		if complete:
			return candidate
	return {}
