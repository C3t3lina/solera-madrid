class_name AnimalGait
extends RefCounted
## Crea los movimientos de un animal que trae esqueleto pero no animaciones.
## Cada pista es [hueso, eje, amplitud, fase, desplazamiento, onda] y vive en animals.json.

const STEPS := 16

static var _cache: Dictionary = {}


static func attach(model: Node, key: String, gait: String) -> AnimationPlayer:
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return null
	var skeleton := found[0] as Skeleton3D
	if not _cache.has(key):
		_cache[key] = _library(model, skeleton, GameData.dig(GameData.animals, "gaits." + gait))
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	model.add_child(player)
	player.root_node = player.get_path_to(skeleton.get_parent())
	player.add_animation_library("", _cache[key])
	return player


static func _library(model: Node, skeleton: Skeleton3D, clips: Dictionary) -> AnimationLibrary:
	# De los ejes del modelo (X izquierda, Y arriba, Z frente) a los del esqueleto.
	var world := Transform3D.IDENTITY
	var node: Node = skeleton
	while node is Node3D and node != model.get_parent():
		world = (node as Node3D).transform * world
		node = node.get_parent()
	var to_skeleton := world.basis.orthonormalized().inverse()
	var library := AnimationLibrary.new()
	for title: String in clips:
		library.add_animation(title, _clip(skeleton, clips[title], to_skeleton, world.basis.get_scale().x))
	return library


static func _clip(skeleton: Skeleton3D, spec: Dictionary, to_skeleton: Basis, scale: float) -> Animation:
	var out := Animation.new()
	out.length = float(spec.get("length", 1.0))
	out.loop_mode = Animation.LOOP_LINEAR
	for track: Array in spec.get("tracks", []):
		var bone := _find(skeleton, str(track[0]))
		if bone < 0:
			continue
		var axis: Vector3 = to_skeleton * {"x": Vector3.RIGHT, "y": Vector3.UP, "z": Vector3.BACK}[str(track[1])]
		var parent := skeleton.get_bone_parent(bone)
		var above := skeleton.get_bone_global_rest(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
		var local_axis := (above.inverse() * axis).normalized()
		var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		var index := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(index, NodePath("%s:%s" % [skeleton.name, skeleton.get_bone_name(bone)]))
		for step in STEPS + 1:
			var ratio := float(step) / STEPS
			var wave := sin((ratio + float(track[3])) * TAU)
			if str(track[5]) == "pos":
				wave = maxf(wave, 0.0)
			var angle := deg_to_rad(float(track[4]) + float(track[2]) * wave)
			out.rotation_track_insert_key(index, ratio * out.length, Quaternion(local_axis, angle) * rest)
	var bob := float(spec.get("bob", 0.0)) / maxf(scale, 0.0001)
	if bob > 0.0:
		var rest_at := skeleton.get_bone_rest(0).origin
		var lift := out.add_track(Animation.TYPE_POSITION_3D)
		out.track_set_path(lift, NodePath("%s:%s" % [skeleton.name, skeleton.get_bone_name(0)]))
		for step in STEPS + 1:
			var ratio := float(step) / STEPS
			out.position_track_insert_key(lift, ratio * out.length, rest_at + to_skeleton * Vector3.UP * bob * absf(sin(ratio * PI)))
	return out


## Los nombres llevan delante el de la especie: se busca por el final.
static func _find(skeleton: Skeleton3D, suffix: String) -> int:
	for i in skeleton.get_bone_count():
		var title := skeleton.get_bone_name(i)
		if title == suffix or title.ends_with(" " + suffix):
			return i
	return -1
