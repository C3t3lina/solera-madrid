extends SceneTree

func _init() -> void:
	var ual = load("res://assets/models/characters/UAL1_Standard.fbx").instantiate()
	var cas = load("res://assets/models/characters/outfits/men_casual.glb").instantiate()
	var a := ual.find_child("Skeleton3D", true, false) as Skeleton3D
	var skeletons: Array = []
	_collect(cas, skeletons)
	print("dest skeletons ", skeletons.size())
	var b := skeletons[0] as Skeleton3D
	a.force_update_all_bone_transforms()
	b.force_update_all_bone_transforms()
	_pair(a, b, "thigh_l", "UpperLeg.L")
	_pair(a, b, "calf_l", "LowerLeg.L")
	_pair(a, b, "upperarm_l", "UpperArm.L")
	_pair(a, b, "lowerarm_l", "LowerArm.L")
	_pair(a, b, "pelvis", "Hips")
	_pair(a, b, "spine_01", "Abdomen")
	quit()


func _collect(node: Node, into: Array) -> void:
	if node is Skeleton3D:
		into.append(node)
	for child in node.get_children():
		_collect(child, into)


func _pair(a: Skeleton3D, b: Skeleton3D, an: String, bn: String) -> void:
	var ia := a.find_bone(an)
	var ib := b.find_bone(bn)
	var ga := a.get_bone_global_rest(ia)
	var gb := b.get_bone_global_rest(ib)
	print(an, " src_y ", ga.basis.y.normalized(), " dst_y ", gb.basis.y.normalized(), " src_o ", ga.origin, " dst_o ", gb.origin)
