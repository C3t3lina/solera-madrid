class_name NpcRealistic
extends Node3D
## Persona adulta realista: AnimationTree nativo, mirada, expresión y piel.
## La usan jugador, peatones, Guardia y servicios. Acepta cualquier .glb importado con
## SkeletonProfileHumanoid y, mientras no haya uno, los cuerpos CC0 actuales.
## El árbol de estados se comparte: cada personaje solo guarda sus parámetros.

@onready var tree: AnimationTree = $AnimationTree
@onready var pair_marker: Marker3D = $PairMarker

var adult := true
var woman := false
var state := "Move"
## 0 completo, 1 sin blendshapes ni mirada, 2 simplificado. Lo fija CrowdLodManager.
var lod := 0
## Segundos entre decisiones de la IA dueña de este cuerpo.
var ai_interval := 0.0
var attention := NpcAttention.new()
var look: HeadLookModifier
var _turn := 0.0
var _last_yaw := 0.0
var _interval := 0.0
var _skins: Array[Dictionary] = []
var _meshes: Array[MeshInstance3D] = []
var _faces: Array[Dictionary] = []
var _has_blink := false
var _blink_wait := 3.0
var _speed := 0.0
var _target_speed := 0.0
var _debt := 0.0
## Cuánto falta para el próximo gesto espontáneo: mirar alrededor, tocarse la cara, mover una pierna.
var _fidget_wait := randf_range(4.0, 20.0)
## Lo que hace con las manos cuando espera: "Phone", "Drink". Lo fija quien usa el cuerpo.
var habits: Array[String] = []
var _prop: HandProp
var _prop_wait := 0.0
var _started := false
## Boca abierta, sonrisa y cejas de ahora mismo.
var _mouth := Vector3.ZERO
var _voice := randf() * 10.0
var _warmth := randf_range(0.06, 0.26)
var _once_left := 0.0
var _held := false
var _skeleton: Skeleton3D
static var _shared: AnimationNodeStateMachine


## Monta el modelo ya instanciado. Falso si su esqueleto no es compatible.
func mount(model: Node3D, height: float, model_height: float, auto_skin: bool = false, model_id: String = "") -> bool:
	_skeleton = _first_skeleton(model)
	if _skeleton == null:
		return false
	_skeleton.name = "Skeleton3D"
	# El modelo puede venir guardado en otra pose: se parte siempre del reposo.
	_skeleton.reset_bone_poses()
	var library := AnimationBaker.library_for(_skeleton, model_id)
	if library == null:
		return false
	model.name = "Rig"
	model.scale = Vector3.ONE * (height / model_height)
	add_child(model)
	var mixer := get_node("AnimationTree") as AnimationTree
	mixer.root_node = mixer.get_path_to(_skeleton.get_parent())
	mixer.add_animation_library("", library)
	mixer.tree_root = _machine()
	mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	mixer.active = true
	set_meta("skeletons", [_skeleton])
	var map := BoneMaps.detect(_skeleton)
	look = HeadLookModifier.new()
	look.name = "HeadLook"
	look.setup(_skeleton, map, AnimationBaker.frame_of(_skeleton, map))
	_skeleton.add_child(look)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(node as MeshInstance3D)
	_read_faces()
	_skins = SkinMaterials.collect(model, auto_skin)
	_show_skin(true)
	_has_blink = set_expression("blink", 0.0)
	add_to_group(CrowdLodManager.GROUP)
	return true


func skeleton() -> Skeleton3D:
	return _skeleton


func is_ready_to_play() -> bool:
	return tree != null and is_inside_tree()


func locomote(speed: float) -> void:
	_held = false
	_target_speed = speed


## Pose fija para capturas y pruebas: aplica ya ese instante del ciclo.
func pose_at(speed: float, phase: float) -> void:
	if not is_ready_to_play():
		return
	_held = true
	_speed = speed
	_target_speed = speed
	tree.set("parameters/Move/blend_position", Vector2(0.0, speed))
	_playback().start("Move", true)
	tree.advance(0.0)
	tree.advance(phase)


## Cambia de estado con fundido y se queda en él.
func enter(next: String) -> void:
	if state == next or not is_ready_to_play():
		return
	state = next
	_once_left = 0.0
	if _prop != null:
		_prop.queue_free()
		_prop = null
	# El objeto aparece cuando el fundido ya ha puesto la mano en su sitio.
	_prop_wait = 0.3 if next in ["Phone", "Drink"] else 0.0
	_playback().travel(next)


## Estado breve que vuelve solo a la locomoción.
func play_once(next: String, seconds: float) -> void:
	if state == "Death":
		return
	enter(next)
	_once_left = seconds


func release() -> void:
	enter("Move")


## Índice de expresiones por nombre. Algunos programas anteponen el del grupo: "blendShape1.JawOpen".
func _read_faces() -> void:
	for mesh in _meshes:
		var shapes: Dictionary = {}
		var count := (mesh.mesh as ArrayMesh).get_blend_shape_count() if mesh.mesh is ArrayMesh else 0
		for i in count:
			var title := str((mesh.mesh as ArrayMesh).get_blend_shape_name(i))
			shapes[title.get_slice(".", title.get_slice_count(".") - 1)] = i
		if count > 0:
			_faces.append({"mesh": mesh, "shapes": shapes})


## Expresión facial, si el modelo trae blendshapes. Los cuerpos actuales no los tienen.
func set_expression(kind: String, weight: float) -> bool:
	# De lejos no se ven: solo se admite devolverlas a cero.
	if lod > 0 and weight > 0.0:
		return false
	var names: Array = (AnimationBaker.config().get("expressions", {}) as Dictionary).get(kind, [])
	var found := false
	for face: Dictionary in _faces:
		for shape: String in names:
			if face.shapes.has(shape):
				(face.mesh as MeshInstance3D).set_blend_shape_value(face.shapes[shape], clampf(weight, 0.0, 1.0))
				found = true
	return found


## Uniforme por color: tiñe la ropa y respeta piel, pelo y ojos.
func tint_clothes(torso: Color, legs: Color) -> void:
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var part := str(mesh.name)
		if not (part.ends_with("_Body") or part.ends_with("_Legs")):
			continue
		for surface in mesh.mesh.get_surface_count():
			var base := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if base == null or base.resource_name.contains("Skin"):
				continue
			var cloth := base.duplicate() as BaseMaterial3D
			cloth.albedo_color = torso if part.ends_with("_Body") else legs
			mesh.set_surface_override_material(surface, cloth)


## Quien pasa por la calle no repite ropa ni tono de piel aunque comparta modelo. La semilla decide y no cambia.
func vary(key: int) -> void:
	var dice := RandomNumberGenerator.new()
	# Semillas seguidas dan primeras tiradas casi iguales: se revuelven antes.
	dice.seed = hash("persona %d" % key)
	var shade := dice.randf_range(0.62, 1.18)
	var hue := dice.randf_range(-0.3, 0.38)
	# De color vivo a casi gris: giros grandes de color daban vaqueros verdes.
	var vivid := dice.randf_range(0.2, 1.15)
	var tan := dice.randf_range(0.0, 0.55)
	for mesh in _meshes:
		mesh.set_instance_shader_parameter("person", Vector4(shade, hue, tan, vivid))


## Aplica un nivel de detalle. Solo trabaja cuando cambia.
func set_lod(level: int) -> void:
	if level == lod and has_meta("lod_set"):
		return
	set_meta("lod_set", true)
	var profile := CrowdLodManager.profile()
	lod = level
	_interval = _period(profile, "animation_hz")
	ai_interval = _period(profile, "ai_hz")
	look.active = level == 0
	if level > 0:
		look.target = Vector3.INF
		attention.forget()
		for kind: String in AnimationBaker.config().get("expressions", {}):
			set_expression(kind, 0.0)
	var casts: bool = (profile.get("shadows", [true, true, false]) as Array)[level]
	var bias := float((profile.get("lod_bias", [1.0, 0.8, 0.4]) as Array)[level])
	for mesh in _meshes:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.lod_bias = bias
	_show_skin(level < 2)


## Un cadáver no mira; el resto dirige la cabeza a lo más llamativo.
func update_attention(now: float) -> void:
	look.target = Vector3.INF if state == "Death" else attention.pick(now, global_position)


func _period(profile: Dictionary, key: String) -> float:
	var hz := float((profile.get(key, [0, 20, 6]) as Array)[lod])
	return 0.0 if hz <= 0.0 else 1.0 / hz


func _show_skin(on: bool) -> void:
	for item in _skins:
		(item.mesh as MeshInstance3D).set_surface_override_material(item.surface, item.material if on else null)


func _process(delta: float) -> void:
	if _held or _skeleton == null:
		return
	if _once_left > 0.0:
		_once_left -= delta
		if _once_left <= 0.0:
			release()
	_debt += delta
	if _debt < _interval:
		return
	var settings := AnimationBaker.config()
	if not _started:
		# Cada cual empieza en un punto distinto de su reposo.
		_started = true
		tree.advance(randf() * 9.0)
	_fidget(settings.get("fidget", {}))
	_speed = move_toward(_speed, _target_speed, _debt * float(settings.get("speed_response", 14.0)))
	_update_turn(settings.get("turn", {}))
	tree.set("parameters/Move/blend_position", Vector2(_turn, _speed))
	tree.advance(_debt)
	if _prop_wait > 0.0:
		_prop_wait -= _debt
		if _prop_wait <= 0.0:
			_prop = HandProp.give(self, "phone" if state == "Phone" else "cup")
	if _has_blink and lod == 0:
		_blink(settings.get("blink", {}))
	if lod == 0 and not _faces.is_empty():
		_speak()
	_debt = 0.0


## Solo de cerca y parado. En cuanto echa a andar o algo le llama la atención, lo deja.
func _fidget(settings: Dictionary) -> void:
	var still := _target_speed < 0.05 and _speed < 0.05
	if state.begins_with("Gesture") or state in ["Phone", "Drink"]:
		if not still or lod > 0:
			release()
		return
	if state != "Move" or not still or lod > 0 or _once_left > 0.0:
		return
	_fidget_wait -= _debt
	if _fidget_wait > 0.0:
		return
	_fidget_wait = randf_range(float(settings.get("min_seconds", 9.0)), float(settings.get("max_seconds", 26.0)))
	if not habits.is_empty() and randf() < float(settings.get("habit_chance", 0.4)):
		var span: Array = settings.get("habit_seconds", [14, 34])
		play_once(habits.pick_random(), randf_range(float(span[0]), float(span[1])))
		return
	var next := "GestureA"
	var chances: Dictionary = settings.get("chances", {"GestureA": 1.0})
	var draw := randf()
	for title: String in chances:
		next = title
		draw -= float(chances[title])
		if draw <= 0.0:
			break
	var clip := str((AnimationBaker.config().states as Dictionary).get(next, ""))
	if clip != "" and tree.has_animation(clip):
		play_once(next, tree.get_animation(clip).length - 0.35)


## El giro se mide en el propio cuerpo: quien lo mueve no tiene que informar de nada.
func _update_turn(settings: Dictionary) -> void:
	var yaw := global_rotation.y
	var rate := angle_difference(_last_yaw, yaw) / maxf(_debt, 0.001)
	_last_yaw = yaw
	var goal := clampf(rate / float(settings.get("full_rad_per_second", 2.4)), -1.0, 1.0)
	_turn = lerpf(_turn, goal, 1.0 - exp(-_debt * float(settings.get("speed_response", 5.0))))


## Labios y cejas al hablar, y una media sonrisa en reposo distinta en cada cual.
func _speak() -> void:
	if not state in ["Move", "Talk", "Listen", "Phone", "Drink", "GestureA", "GestureB", "GestureC"]:
		if _mouth != Vector3.ZERO and state != "Scream":
			_mouth = Vector3.ZERO
			for kind: String in ["scream", "smile", "brow"]:
				set_expression(kind, 0.0)
		return
	var goal := Vector3(0.0, _warmth, 0.0)
	if state == "Talk":
		_voice += _debt
		# Sílabas de cuatro a seis por segundo, con pausas entre frases.
		var phrase := smoothstep(-0.25, 0.15, sin(_voice * 1.9 + _warmth * 20.0) + 0.45)
		var syllable := absf(sin(_voice * 14.0)) * (0.55 + 0.45 * sin(_voice * 5.3 + 1.0))
		goal = Vector3(clampf(syllable, 0.0, 1.0) * 0.34 * phrase, _warmth + 0.12, clampf(sin(_voice * 1.3) * 0.5, 0.0, 0.5))
	_mouth = _mouth.lerp(goal, 1.0 - exp(-_debt * 22.0))
	set_expression("scream", _mouth.x)
	set_expression("smile", _mouth.y)
	set_expression("brow", _mouth.z)


func _blink(settings: Dictionary) -> void:
	_blink_wait -= _debt
	var span := float(settings.get("close_seconds", 0.14))
	if _blink_wait <= 0.0:
		_blink_wait = randf_range(float(settings.get("min_seconds", 2.2)), float(settings.get("max_seconds", 5.5))) + span
		set_expression("blink", 0.0)
	elif _blink_wait < span:
		set_expression("blink", sin(_blink_wait / span * PI))


func _playback() -> AnimationNodeStateMachinePlayback:
	return tree.get("parameters/playback")


static func _first_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var found := _first_skeleton(child)
		if found != null:
			return found
	return null


static func _machine() -> AnimationNodeStateMachine:
	if _shared != null:
		return _shared
	var settings := AnimationBaker.config()
	_shared = AnimationNodeStateMachine.new()
	var move := AnimationNodeBlendSpace2D.new()
	# Eje X: giro (izquierda = 1). Eje Y: velocidad en m/s.
	move.min_space = Vector2(-1.0, 0.0)
	move.max_space = Vector2(1.0, 8.0)
	move.x_label = "giro"
	move.y_label = "velocidad"
	move.sync = true
	for point: Array in settings.get("locomotion", []):
		move.add_blend_point(_clip(str(point[2])), Vector2(float(point[0]), float(point[1])), -1, StringName("%s_%s" % [point[2], point[0]]))
	_shared.add_node("Move", move)
	var states: Dictionary = settings.get("states", {})
	for title: String in states:
		_shared.add_node(title, _clip(str(states[title])))
	var names: Array = ["Move"] + states.keys()
	for from: String in names:
		for to: String in names:
			if from != to:
				_shared.add_transition(from, to, _link(AnimationNodeStateMachineTransition.ADVANCE_MODE_ENABLED))
	_shared.add_transition("Start", "Move", _link(AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO))
	return _shared


static func _clip(clip_name: String) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip_name
	return node


static func _link(mode: AnimationNodeStateMachineTransition.AdvanceMode) -> AnimationNodeStateMachineTransition:
	var link := AnimationNodeStateMachineTransition.new()
	link.advance_mode = mode
	link.xfade_time = float(AnimationBaker.config().get("crossfade_seconds", 0.2))
	link.reset = true
	return link
