class_name AnimationBaker
extends RefCounted
## Convierte los clips CC0 una sola vez por tipo de esqueleto en animaciones nativas.
## Después las reproduce AnimationTree, sin retarget en GDScript por fotograma.

## Altura del tobillo respecto a la de la cadera en un cuerpo adulto.
const ANKLE_HEIGHT := 0.11
## Súbelo si cambia el cálculo: invalida lo horneado.
const VERSION := 1
const UPPER := ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"]

static var _cache: Dictionary = {}
static var _source: Dictionary = {}


static func config() -> Dictionary:
	return GameData.character_animations


## Biblioteca para este esqueleto. Dos cuerpos con los mismos huesos comparten la misma.
## model_id permite usar la versión ya horneada (tools/bake_characters.gd) y no esperar al arrancar.
static func library_for(skeleton: Skeleton3D, model_id: String = "") -> AnimationLibrary:
	var key: Variant = model_id if model_id != "" else _fingerprint(skeleton)
	if _cache.has(key):
		return _cache[key]
	if model_id != "" and ResourceLoader.exists(baked_path(model_id)):
		var ready := load(baked_path(model_id)) as AnimationLibrary
		if ready != null and str(ready.get_meta("recipe", "")) == recipe():
			_cache[key] = ready
			return ready
	var map := BoneMaps.detect(skeleton)
	if map.is_empty() or not _load_source():
		return null
	var library := AnimationLibrary.new()
	var target := _describe_target(skeleton, map)
	var clips: Dictionary = config().get("clips", {})
	for clip_name: String in clips:
		var animation := _bake(clips[clip_name], target)
		if animation != null:
			library.add_animation(clip_name, animation)
	_cache[key] = library
	return library


static func baked_path(model_id: String) -> String:
	return "res://assets/models/characters/baked/%s.res" % model_id


## Si cambian los clips del JSON, lo horneado deja de valer y se vuelve a calcular.
static func recipe() -> String:
	return JSON.stringify([VERSION, config().get("fps", 30), config().get("clips", {})]).md5_text()


static func _fingerprint(skeleton: Skeleton3D) -> int:
	var parts: Array = []
	for i in skeleton.get_bone_count():
		parts.append([skeleton.get_bone_name(i), skeleton.get_bone_parent(i), skeleton.get_bone_rest(i)])
	return hash(var_to_str(parts))


static func _load_source() -> bool:
	if not _source.is_empty():
		return true
	var path := str(config().get("library", ""))
	if not ResourceLoader.exists(path):
		return false
	var node := (load(path) as PackedScene).instantiate()
	var skeleton := node.find_child("Skeleton3D", true, false) as Skeleton3D
	var player := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if skeleton == null or player == null:
		node.free()
		return false
	# Solo hacen falta los huesos del mapa y sus antepasados, siempre padres antes que hijos.
	var needed: Dictionary = {}
	for bone: String in BoneMaps.HUMANOID:
		var index := skeleton.find_bone(bone)
		while index >= 0:
			needed[index] = true
			index = skeleton.get_bone_parent(index)
	var order: Array = needed.keys()
	order.sort()
	var bones: Array = []
	var rest: Dictionary = {}
	for index: int in order:
		bones.append({"name": skeleton.get_bone_name(index), "parent": skeleton.get_bone_name(skeleton.get_bone_parent(index)) if skeleton.get_bone_parent(index) >= 0 else "", "rest": skeleton.get_bone_rest(index)})
		rest[skeleton.get_bone_name(index)] = skeleton.get_bone_global_rest(index)
	var animations: Dictionary = {}
	for animation_name in player.get_animation_list():
		animations[str(animation_name)] = player.get_animation(animation_name)
	_source = {"bones": bones, "rest": rest, "animations": animations, "frame": _body_frame(rest, {})}
	node.free()
	return true


## Ejes del cuerpo (izquierda, arriba, frente) medidos en la pose de reposo.
## Así da igual que un modelo venga con Z arriba y otro con Y arriba.
static func _body_frame(rest: Dictionary, map: Dictionary) -> Basis:
	var at := func(bone: String) -> Vector3:
		return (rest[map.get(bone, bone)] as Transform3D).origin
	var up: Vector3 = (at.call("Head") - at.call("pelvis")).normalized()
	var left: Vector3 = at.call("upperarm_l") - at.call("upperarm_r")
	left = (left - up * left.dot(up)).normalized()
	# La columna puede venir algo inclinada: se endereza al eje más cercano.
	up = _snap(up)
	left = _snap(left)
	return Basis(left, up, left.cross(up))


## Los mismos ejes para un esqueleto suelto; los usa la mirada.
static func frame_of(skeleton: Skeleton3D, map: Dictionary) -> Basis:
	var rest: Dictionary = {}
	for bone: String in map.values():
		var index := skeleton.find_bone(bone)
		if index >= 0:
			rest[bone] = skeleton.get_bone_global_rest(index)
	return _body_frame(rest, map)


static func _snap(axis: Vector3) -> Vector3:
	var out := Vector3.ZERO
	var index := axis.abs().max_axis_index()
	out[index] = signf(axis[index])
	return out


static func _describe_target(skeleton: Skeleton3D, map: Dictionary) -> Dictionary:
	var rest: Dictionary = {}
	var bones: Array = []
	var back: Dictionary = {}
	for source: String in map:
		back[map[source]] = source
	for i in skeleton.get_bone_count():
		var bone := skeleton.get_bone_name(i)
		rest[bone] = skeleton.get_bone_global_rest(i)
		var parent := skeleton.get_bone_parent(i)
		bones.append({"name": bone, "parent": skeleton.get_bone_name(parent) if parent >= 0 else "", "rest": skeleton.get_bone_rest(i), "source": back.get(bone, "")})
	var frame := _body_frame(rest, map)
	var up := frame.y
	var hips: Vector3 = (rest[map["pelvis"]] as Transform3D).origin
	var foot: Vector3 = (rest[map["foot_l"]] as Transform3D).origin
	# Los cuerpos de Quaternius tienen el hueso del pie en el suelo, no en el tobillo.
	# Se nota porque el pie es el hueso más bajo; si hay dedos por debajo, ya es un tobillo.
	var lowest := INF
	for bone: Dictionary in bones:
		lowest = minf(lowest, (rest[bone.name] as Transform3D).origin.dot(up))
	var lift := (hips - foot).dot(up) * ANKLE_HEIGHT if foot.dot(up) - lowest < 0.004 * (hips - foot).dot(up) else 0.0
	foot += up * lift
	var source_hips: Vector3 = (_source.rest["pelvis"] as Transform3D).origin
	var source_foot: Vector3 = (_source.rest["foot_l"] as Transform3D).origin
	var ratio := (hips - foot).dot(up) / (source_hips - source_foot).dot((_source.frame as Basis).y)
	var head: Vector3 = (rest[map["Head"]] as Transform3D).origin
	var source_head: Vector3 = (_source.rest["Head"] as Transform3D).origin
	var metre := (head - foot).dot(up) / (source_head - source_foot).dot((_source.frame as Basis).y)
	# Un modelo puede reposar con los brazos caídos (pose en A). Se mide cuánto le falta para la T.
	var straighten: Dictionary = {}
	var change := frame * (_source.frame as Basis).inverse()
	for side: String in ["_l", "_r"]:
		for link: Array in [["upperarm", "lowerarm"], ["lowerarm", "hand"]]:
			var a: String = link[0] + side
			var b: String = link[1] + side
			var mine := ((rest[map[b]] as Transform3D).origin - (rest[map[a]] as Transform3D).origin).normalized()
			var theirs := (change * ((_source.rest[b] as Transform3D).origin - (_source.rest[a] as Transform3D).origin)).normalized()
			if mine.angle_to(theirs) > deg_to_rad(8.0):
				straighten[map[a]] = Quaternion(mine, theirs)
				if link[1] == "hand":
					straighten[map[b]] = straighten[map[a]]
	return {
		"straighten": straighten,
		"skeleton": skeleton.name, "bones": bones, "rest": rest, "map": map, "frame": frame, "ratio": ratio,
		# Unidad de las manos de los datos: metros de un cuerpo de 1,75 m.
		"metre": metre, "lift": lift, "hips": map["pelvis"],
	}


static func _bake(spec: Dictionary, target: Dictionary) -> Animation:
	var clip := _source.animations.get(str(spec.get("source", "")), null) as Animation
	if clip == null:
		return null
	var rate := maxf(float(spec.get("rate", 1.0)), 0.05)
	var steps := maxi(2, roundi(clip.length * float(config().get("fps", 30))))
	var out := Animation.new()
	out.length = clip.length / rate
	out.loop_mode = Animation.LOOP_LINEAR if bool(spec.get("loop", false)) else Animation.LOOP_NONE
	var tracks: Dictionary = {}
	for i in clip.get_track_count():
		var bone := str(clip.track_get_path(i)).get_slice(":", 1)
		tracks["%s/%d" % [bone, clip.track_get_type(i)]] = i
	var writers: Dictionary = {}
	for step in steps + 1:
		var ratio := float(step) / float(steps)
		# En los bucles la última clave repite la primera para que no haya salto.
		var time := 0.0 if step == steps and out.loop_mode != Animation.LOOP_NONE else ratio * clip.length
		var pose := _source_pose(clip, tracks, time)
		_write_pose(out, writers, ratio * out.length, _target_pose(pose, target, spec, ratio), target)
	return out


static func _source_pose(clip: Animation, tracks: Dictionary, time: float) -> Dictionary:
	var pose: Dictionary = {}
	for bone: Dictionary in _source.bones:
		var local: Transform3D = bone.rest
		var turn: int = tracks.get("%s/%d" % [bone.name, Animation.TYPE_ROTATION_3D], -1)
		var move: int = tracks.get("%s/%d" % [bone.name, Animation.TYPE_POSITION_3D], -1)
		if turn >= 0:
			local.basis = Basis(clip.rotation_track_interpolate(turn, time))
		if move >= 0:
			local.origin = clip.position_track_interpolate(move, time)
		pose[bone.name] = pose[bone.parent] * local if bone.parent != "" else local
	return pose


## Pose global del destino: giros por hueso y, después, posiciones por la cadena real.
static func _target_pose(source: Dictionary, target: Dictionary, spec: Dictionary, ratio: float) -> Dictionary:
	var change: Basis = (target.frame as Basis) * (_source.frame as Basis).inverse()
	var turns: Dictionary = {}
	for source_bone: String in target.map:
		var bone: String = target.map[source_bone]
		if not target.rest.has(bone):
			continue
		var delta: Basis = (source[source_bone] as Transform3D).basis.orthonormalized() * (_source.rest[source_bone] as Transform3D).basis.orthonormalized().inverse()
		var rest_basis: Basis = (target.rest[bone] as Transform3D).basis.orthonormalized()
		var fix: Quaternion = target.straighten.get(bone, Quaternion.IDENTITY)
		turns[bone] = (change * delta * change.inverse()).orthonormalized().get_rotation_quaternion() * fix * rest_basis.get_rotation_quaternion()
	_lean(turns, target, spec)
	var hips_shift: Vector3 = (source["pelvis"] as Transform3D).origin - (_source.rest["pelvis"] as Transform3D).origin
	var hips_at: Vector3 = (target.rest[target.hips] as Transform3D).origin + change * hips_shift * float(target.ratio)
	var pose := _chain(turns, hips_at, target)
	if spec.has("hands"):
		_reach(turns, pose, target, spec, ratio)
		pose = _chain(turns, hips_at, target)
	return pose


static func _lean(turns: Dictionary, target: Dictionary, spec: Dictionary) -> void:
	var frame: Basis = target.frame
	var lean := Quaternion(frame.x, deg_to_rad(float(spec.get("lean", 0.0))))
	for source_bone: String in UPPER:
		var bone := str(target.map.get(source_bone, ""))
		if turns.has(bone):
			turns[bone] = lean * (turns[bone] as Quaternion)
	# Cierra un poco las piernas: la pose de origen es de guardia, no de calle.
	for side: String in ["_l", "_r"]:
		var close := Quaternion(frame.z, deg_to_rad(float(spec.get("stance", 0.0))) * (-1.0 if side == "_l" else 1.0))
		for part: String in ["thigh", "calf"]:
			var leg := str(target.map.get(part + side, ""))
			if turns.has(leg):
				turns[leg] = close * (turns[leg] as Quaternion)
	# Inclinación hacia dentro de la curva. Positivo = giro a la izquierda.
	var bank := Quaternion(frame.z, deg_to_rad(-float(spec.get("bank", 0.0))))
	for source_bone: String in UPPER:
		var part := str(target.map.get(source_bone, ""))
		if turns.has(part):
			turns[part] = bank * (turns[part] as Quaternion)
	var head := str(target.map.get("Head", ""))
	if spec.has("head_roll") and turns.has(head):
		turns[head] = Quaternion(frame.z, deg_to_rad(float(spec.head_roll))) * (turns[head] as Quaternion)


static func _chain(turns: Dictionary, hips_at: Vector3, target: Dictionary) -> Dictionary:
	var pose: Dictionary = {}
	for bone: Dictionary in target.bones:
		var local: Transform3D = bone.rest
		var world: Transform3D = pose[bone.parent] * local if bone.parent != "" else local
		if turns.has(bone.name):
			# Hay modelos con escala dentro del hueso (centímetros a metros): se conserva.
			var turned := Basis(turns[bone.name] as Quaternion)
			world.basis = turned.scaled_local((target.rest[bone.name] as Transform3D).basis.get_scale())
			if bone.name == target.hips:
				world.origin = hips_at
			elif _loose(bone, target):
				# Hay modelos con las piernas colgando de la raíz: deben seguir a la cadera.
				var hips_rest: Transform3D = target.rest[target.hips]
				world.origin = pose[target.hips] * (hips_rest.affine_inverse() * (target.rest[bone.name] as Transform3D).origin)
			elif _low_foot(bone, target):
				# Gira alrededor del tobillo real para que el zapato no se separe de la pierna.
				var up: Vector3 = (target.frame as Basis).y * float(target.lift)
				var foot_rest: Transform3D = target.rest[bone.name]
				var knee_rest: Transform3D = target.rest[bone.parent]
				var ankle: Vector3 = pose[bone.parent] * (knee_rest.affine_inverse() * (foot_rest.origin + up))
				world.origin = ankle + turned * (foot_rest.basis.orthonormalized().inverse() * -up)
		pose[bone.name] = world
	return pose


static func _low_foot(bone: Dictionary, target: Dictionary) -> bool:
	return float(target.lift) > 0.0 and str(bone.source) in ["foot_l", "foot_r"]


static func _loose(bone: Dictionary, target: Dictionary) -> bool:
	return str(bone.source) in ["thigh_l", "thigh_r"] and bone.parent != target.hips


## Cinemática inversa de dos huesos para llevar cada mano a su punto.
static func _reach(turns: Dictionary, pose: Dictionary, target: Dictionary, spec: Dictionary, ratio: float) -> void:
	var frame: Basis = target.frame
	var foot: Vector3 = (target.rest[target.map["foot_l"]] as Transform3D).origin
	var ground := frame.y * (foot.dot(frame.y) + float(target.lift) - 0.1 * float(target.metre))
	var shake := sin(ratio * TAU * 9.0) * float(spec.get("tremble", 0.0))
	for side: String in ["left", "right"]:
		var goal_data: Array = (spec.hands as Dictionary).get(side, [])
		if goal_data.size() < 3:
			continue
		var tail := "_l" if side == "left" else "_r"
		var upper := str(target.map["upperarm" + tail])
		var lower := str(target.map["lowerarm" + tail])
		var hand := str(target.map["hand" + tail])
		var goal := ground + frame * Vector3(float(goal_data[0]), float(goal_data[1]) + shake, float(goal_data[2])) * float(target.metre)
		var shoulder: Vector3 = (pose[upper] as Transform3D).origin
		var elbow: Vector3 = (pose[lower] as Transform3D).origin
		var wrist: Vector3 = (pose[hand] as Transform3D).origin
		var a := shoulder.distance_to(elbow)
		var b := elbow.distance_to(wrist)
		var span := clampf(shoulder.distance_to(goal), absf(a - b) * 1.02, (a + b) * 0.995)
		var aim := (goal - shoulder).normalized()
		# Codos hacia abajo y un poco hacia fuera, como en una postura natural.
		var pole := (-frame.y + frame.x * (0.55 if side == "left" else -0.55)).normalized()
		pole = (pole - aim * pole.dot(aim)).normalized()
		var along := (a * a - b * b + span * span) / (2.0 * span)
		var new_elbow := shoulder + aim * along + pole * sqrt(maxf(a * a - along * along, 0.0))
		var new_wrist := shoulder + aim * span
		turns[upper] = Quaternion((elbow - shoulder).normalized(), (new_elbow - shoulder).normalized()) * (turns[upper] as Quaternion)
		var bend := Quaternion((wrist - elbow).normalized(), (new_wrist - new_elbow).normalized())
		turns[lower] = bend * (turns[lower] as Quaternion)
		turns[hand] = bend * (turns[hand] as Quaternion)


static func _write_pose(out: Animation, writers: Dictionary, time: float, pose: Dictionary, target: Dictionary) -> void:
	for bone: Dictionary in target.bones:
		if str(bone.source) == "":
			continue
		var parent: Transform3D = pose[bone.parent] if bone.parent != "" else Transform3D.IDENTITY
		var local: Transform3D = parent.affine_inverse() * (pose[bone.name] as Transform3D)
		out.rotation_track_insert_key(_writer(out, writers, bone.name, Animation.TYPE_ROTATION_3D), time, local.basis.get_rotation_quaternion())
		if bone.name == target.hips or _loose(bone, target) or _low_foot(bone, target):
			out.position_track_insert_key(_writer(out, writers, bone.name, Animation.TYPE_POSITION_3D), time, local.origin)


static func _writer(out: Animation, writers: Dictionary, bone: String, kind: Animation.TrackType) -> int:
	var key := "%s/%d" % [bone, kind]
	if not writers.has(key):
		var index := out.add_track(kind)
		out.track_set_path(index, NodePath("Skeleton3D:" + bone))
		writers[key] = index
	return writers[key]
