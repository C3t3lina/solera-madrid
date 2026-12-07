class_name Humanoid
extends RefCounted
## Cuerpo proporcionado con primitivas. Sin rostros ni parecidos reales.

static func build(palette: Dictionary, height: float) -> Node3D:
	var rigged := _rigged(palette, height)
	if rigged:
		return rigged
	var root := Node3D.new()
	root.name = "Visual"
	var k := height / 1.75
	root.scale = Vector3.ONE * k
	var suit := _color(palette, "suit", _color(palette, "shirt", Color(0.3, 0.35, 0.45)))
	var shirt := _color(palette, "shirt", suit)
	var pants := _color(palette, "pants", Color(0.15, 0.16, 0.2))
	var skin := _color(palette, "skin", Color(0.8, 0.62, 0.48))
	var hair := _color(palette, "hair", Color(0.15, 0.1, 0.08))
	_pivot(root, "LeftLeg", Vector3(-0.1, 0.92, 0), _limb(Vector3(0.16, 0.92, 0.16), pants))
	_pivot(root, "RightLeg", Vector3(0.1, 0.92, 0), _limb(Vector3(0.16, 0.92, 0.16), pants))
	_box(root, Vector3(0.42, 0.22, 0.22), shirt, Vector3(0, 1.02, 0))
	_box(root, Vector3(0.46, 0.48, 0.24), suit, Vector3(0, 1.34, 0))
	_pivot(root, "LeftArm", Vector3(-0.3, 1.52, 0), _limb(Vector3(0.12, 0.62, 0.12), suit))
	_pivot(root, "RightArm", Vector3(0.3, 1.52, 0), _limb(Vector3(0.12, 0.62, 0.12), suit))
	var head := SphereMesh.new()
	head.radius = 0.13
	head.height = 0.26
	var head_node := MeshInstance3D.new()
	head_node.mesh = head
	head_node.position = Vector3(0, 1.7, 0)
	head_node.material_override = _mat(skin, 0.55)
	root.add_child(head_node)
	var hair_mesh := BoxMesh.new()
	hair_mesh.size = Vector3(0.22, 0.08, 0.2)
	var hair_node := MeshInstance3D.new()
	hair_node.mesh = hair_mesh
	hair_node.position = Vector3(0, 1.82, 0)
	hair_node.material_override = _mat(hair, 0.7)
	root.add_child(hair_node)
	return root


static func _pivot(root: Node3D, node_name: String, at: Vector3, mesh: MeshInstance3D) -> void:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = at
	root.add_child(pivot)
	pivot.add_child(mesh)


static func _limb(size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = MeshFactory.box(size, 1.0)
	node.position = Vector3(0, -size.y, 0)
	node.material_override = _mat(color, 0.72)
	return node


static func _box(root: Node3D, size: Vector3, color: Color, center: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = MeshFactory.box(size, 1.0)
	node.position = center - Vector3(0, size.y * 0.5, 0)
	node.material_override = _mat(color, 0.68)
	root.add_child(node)


static func _mat(color: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat


static func play_locomotion(visual: Node, speed: float, running: bool) -> void:
	if visual == null:
		return
	var clip := "Armature|Idle"
	if running or speed > 5.2:
		clip = "Armature|Sprint"
	elif speed > 3.2:
		clip = "Armature|Jog_Fwd"
	elif speed > 0.35:
		clip = "Armature|Walk"
	if visual.has_meta("outfit"):
		_advance_outfit(visual, clip, speed)
		return
	if not visual.has_meta("anim"):
		return
	var anim: AnimationPlayer = visual.get_meta("anim")
	if anim.current_animation == clip:
		return
	if anim.has_animation(clip):
		anim.play(clip)


const OUTFITS := [
	"men_casual",
	"men_casual2",
	"men_suit",
	"men_worker",
	"women_casual",
	"women_suit",
	"women_worker",
]
const BONE_MAP := {
	"pelvis": "Hips",
	"spine_01": "Abdomen",
	"spine_02": "Torso",
	"spine_03": "Chest",
	"neck_01": "Neck",
	"Head": "Head",
	"clavicle_l": "Shoulder.L",
	"upperarm_l": "UpperArm.L",
	"lowerarm_l": "LowerArm.L",
	"hand_l": "Hand.L",
	"clavicle_r": "Shoulder.R",
	"upperarm_r": "UpperArm.R",
	"lowerarm_r": "LowerArm.R",
	"hand_r": "Hand.R",
	"thigh_l": "UpperLeg.L",
	"calf_l": "LowerLeg.L",
	"foot_l": "Foot.L",
	"thigh_r": "UpperLeg.R",
	"calf_r": "LowerLeg.R",
	"foot_r": "Foot.R",
}

static var _clips: Dictionary = {}
static var _tracks: Dictionary = {}
static var _src_rest: Dictionary = {}
static var _lib_ready := false
static var _source: Node
static var _src_skel: Skeleton3D
static var _mount_queued := false


static func _rigged(palette: Dictionary, height: float) -> Node3D:
	var dressed := _outfit(palette, height)
	if dressed:
		return dressed
	var path := "res://assets/models/characters/UAL1_Standard.fbx"
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var root := Node3D.new()
	root.name = "Visual"
	var rig := packed.instantiate()
	rig.name = "Rig"
	rig.scale = Vector3.ONE * (height / 1.8)
	root.add_child(rig)
	var anim := rig.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		root.set_meta("anim", anim)
		if anim.has_animation("Armature|Idle"):
			anim.play("Armature|Idle")
	return root


static func _outfit(palette: Dictionary, height: float) -> Node3D:
	var file_name := str(palette.get("outfit", ""))
	if file_name == "":
		var key := str(palette.get("shirt", "")) + str(palette.get("suit", ""))
		file_name = OUTFITS[absi(key.hash()) % OUTFITS.size()]
	var path := "res://assets/models/characters/outfits/%s.glb" % file_name
	if not ResourceLoader.exists(path):
		return null
	if not _ensure_library():
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var root := Node3D.new()
	root.name = "Visual"
	var rig := packed.instantiate()
	rig.name = "Rig"
	rig.scale = Vector3.ONE * (height / 1.75)
	root.add_child(rig)
	var skeletons: Array = []
	_collect_skeletons(rig, skeletons)
	if skeletons.is_empty():
		rig.queue_free()
		return null
	root.set_meta("outfit", file_name)
	root.set_meta("skeletons", skeletons)
	root.set_meta("phase", 0.0)
	root.set_meta("last_ms", Time.get_ticks_msec())
	root.set_meta("clip", "Armature|Idle")
	_apply_pose(root, "Armature|Idle", 0.4)
	return root


static func _collect_skeletons(node: Node, into: Array) -> void:
	if node is Skeleton3D:
		into.append(node)
	for child in node.get_children():
		_collect_skeletons(child, into)


static func _ensure_library() -> bool:
	if _lib_ready:
		return not _clips.is_empty()
	_lib_ready = true
	var path := "res://assets/models/characters/UAL1_Standard.fbx"
	if not ResourceLoader.exists(path):
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		return false
	var node := packed.instantiate()
	var skel := node.find_child("Skeleton3D", true, false) as Skeleton3D
	var player := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if skel == null or player == null:
		node.free()
		return false
	node.name = "AnimSource"
	node.visible = false
	_source = node
	_src_skel = skel
	for src_name in BONE_MAP.keys():
		var idx := skel.find_bone(str(src_name))
		if idx >= 0:
			_src_rest[str(src_name)] = skel.get_bone_rest(idx).basis.get_rotation_quaternion()
	for clip in ["Armature|Idle", "Armature|Walk", "Armature|Jog_Fwd", "Armature|Sprint"]:
		if not player.has_animation(clip):
			continue
		var anim := player.get_animation(clip).duplicate() as Animation
		_clips[clip] = anim
		var tracks := {}
		for i in anim.get_track_count():
			if anim.track_get_type(i) != Animation.TYPE_ROTATION_3D:
				continue
			var track_path := str(anim.track_get_path(i))
			var bone := track_path
			if track_path.contains(":"):
				bone = track_path.split(":")[1]
			if BONE_MAP.has(bone):
				tracks[bone] = i
		_tracks[clip] = tracks
	return not _clips.is_empty()


static func _advance_outfit(visual: Node, clip: String, speed: float) -> void:
	if _src_skel == null or not _clips.has(clip):
		return
	var now := Time.get_ticks_msec()
	var last := int(visual.get_meta("last_ms", now))
	var delta := clampf(float(now - last) / 1000.0, 0.0, 0.1)
	visual.set_meta("last_ms", now)
	var rate := 1.0
	if clip == "Armature|Sprint":
		rate = 1.45
	elif clip == "Armature|Jog_Fwd":
		rate = 1.25
	elif clip == "Armature|Walk":
		rate = 1.05
	elif speed < 0.2:
		rate = 0.85
	var phase := float(visual.get_meta("phase", 0.0)) + delta * rate
	visual.set_meta("phase", phase)
	visual.set_meta("clip", clip)
	_apply_pose(visual, clip, phase)


static func _mount_source() -> void:
	if _source == null or _source.is_inside_tree() or _mount_queued:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_mount_queued = true
	tree.root.add_child.call_deferred(_source)


static func _apply_pose(visual: Node, clip: String, phase: float) -> void:
	if _src_skel == null or not _clips.has(clip):
		return
	_mount_source()
	var anim: Animation = _clips[clip]
	var length := maxf(anim.length, 0.05)
	var time := fposmod(phase, length)
	_pose_source(anim, time)
	var skeletons: Array = visual.get_meta("skeletons", [])
	for skel_ref in skeletons:
		var skel := skel_ref as Skeleton3D
		if skel:
			_retarget(skel)


static func _pose_source(anim: Animation, time: float) -> void:
	_src_skel.reset_bone_poses()
	for i in anim.get_track_count():
		var track_path := str(anim.track_get_path(i))
		var bone := track_path
		if track_path.contains(":"):
			bone = track_path.split(":")[1]
		var idx := _src_skel.find_bone(bone)
		if idx < 0:
			continue
		var kind := anim.track_get_type(i)
		if kind == Animation.TYPE_ROTATION_3D:
			_src_skel.set_bone_pose_rotation(idx, anim.rotation_track_interpolate(i, time))
	_src_skel.force_update_all_bone_transforms()


static func _retarget(dst: Skeleton3D) -> void:
	dst.reset_bone_poses()
	for src_name in BONE_MAP.keys():
		var src_i := _src_skel.find_bone(str(src_name))
		var dst_i := dst.find_bone(str(BONE_MAP[src_name]))
		if src_i < 0 or dst_i < 0:
			continue
		var src_rest := _src_skel.get_bone_global_rest(src_i)
		var src_pose := _src_skel.get_bone_global_pose(src_i)
		var dst_rest := dst.get_bone_global_rest(dst_i)
		var src_rest_q := src_rest.basis.get_rotation_quaternion()
		var src_pose_q := src_pose.basis.get_rotation_quaternion()
		var delta := src_pose_q * src_rest_q.inverse()
		var posed := Basis(delta) * dst_rest.basis.orthonormalized()
		dst.set_bone_global_pose(dst_i, Transform3D(posed.orthonormalized(), dst_rest.origin))


static func _color(palette: Dictionary, key: String, fallback: Color) -> Color:
	if not palette.has(key):
		return fallback
	return Color(str(palette[key]))
