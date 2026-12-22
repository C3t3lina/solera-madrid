class_name CrowdLodManager
extends Node
## Reparte el coste de las personas según la distancia a la cámara y les cuenta qué ocurre cerca.
## Niveles: 0 completo, 1 sin blendshapes ni mirada, 2 simplificado.

const GROUP := "npc_realistic"

var now := 0.0
var _wait := 0.0


func _ready() -> void:
	add_to_group("crowd_lod")
	CharacterModels.warm_up()
	EventBus.gunshot.connect(func(at: Vector3) -> void: broadcast("noise", at + Vector3.UP))
	EventBus.casualty.connect(func(victim: Node3D, _by_player: bool) -> void: broadcast("victim", victim.global_position + Vector3.UP * 0.4))


static func settings() -> Dictionary:
	return AnimationBaker.config().get("crowd", {})


static func profile() -> Dictionary:
	return settings().get("mobile" if OS.has_feature("mobile") else "desktop", {})


## Nivel por distancia. El margen evita parpadeos cuando alguien camina por el límite.
static func level_for(distance: float, current: int) -> int:
	var near := float(settings().get("near_m", 15.0))
	var mid := float(settings().get("mid_m", 40.0))
	var slack := float(settings().get("hysteresis_m", 1.5))
	var near_edge := near + (slack if current == 0 else 0.0)
	var mid_edge := mid + (slack if current <= 1 else 0.0)
	if distance <= near_edge:
		return 0
	return 1 if distance <= mid_edge else 2


func _process(delta: float) -> void:
	now += delta
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = float(settings().get("refresh_seconds", 0.2))
	if CharacterModels.warming():
		CharacterModels.collect_warm()
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		refresh(camera.global_position)


func refresh(eye: Vector3) -> void:
	var people: Array[Dictionary] = []
	for node in get_tree().get_nodes_in_group(GROUP):
		var npc := node as NpcRealistic
		people.append({"npc": npc, "distance": npc.global_position.distance_to(eye)})
	people.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	var full_left := int(profile().get("max_full", 24))
	for item in people:
		var npc: NpcRealistic = item.npc
		var level := level_for(item.distance, npc.lod)
		if level == 0:
			# En una multitud apretada solo los más cercanos van a detalle completo.
			full_left -= 1
			if full_left < 0:
				level = 1
		npc.set_lod(level)
		if level == 0:
			_ambient(npc)
			npc.update_attention(now)


## Avisa de un suceso a quien esté a su alcance.
func broadcast(kind: String, at: Vector3) -> void:
	var rule := _rule(kind)
	for node in get_tree().get_nodes_in_group(GROUP):
		var npc := node as NpcRealistic
		if npc.global_position.distance_to(at) <= float(rule.get("radius", 20.0)):
			npc.attention.notice(kind, at, float(rule.get("priority", 1.0)), now + float(rule.get("seconds", 2.0)))


## Curiosidad de calle: el jugador que pasa al lado y los coches rápidos.
func _ambient(npc: NpcRealistic) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var near_player := _rule("player")
	if player != null and not player.is_ancestor_of(npc) and player.visible and player.global_position.distance_to(npc.global_position) <= float(near_player.get("radius", 5.0)):
		npc.attention.notice("player", player.global_position + Vector3.UP * 1.55, float(near_player.get("priority", 1.0)), now + float(near_player.get("seconds", 1.0)))
	var near_car := _rule("vehicle")
	for node in get_tree().get_nodes_in_group("vehicle"):
		var car := node as RigidBody3D
		if car == null or car.linear_velocity.length() < float(near_car.get("min_speed", 6.0)):
			continue
		if car.global_position.distance_to(npc.global_position) <= float(near_car.get("radius", 11.0)):
			npc.attention.notice("vehicle", car.global_position + Vector3.UP * 0.8, float(near_car.get("priority", 1.5)), now + float(near_car.get("seconds", 0.8)))
			break


func _rule(kind: String) -> Dictionary:
	return (AnimationBaker.config().get("attention", {}) as Dictionary).get(kind, {})
