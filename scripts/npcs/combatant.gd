class_name Combatant
extends CharacterBody3D
## Guardia de barrio o atacante. Anda, apunta y dispara; a quién y cuándo lo decide Threat.

signal fell(who: Combatant, by_player: bool)

var side := "guard"
var health := 70.0
var display := ""
## calma, ir, lucha, huye, rendido, caido
var mode := "calma"
var foe: Node3D
var post := Vector3.ZERO
var ward: Threat
var _stats: Dictionary = {}
var _way := PackedVector3Array()
var _goal := Vector3.INF
var _repath := 0.0
var _cool := 0.6
var _aim: ArmAim
var _gun: Node3D
var _flash: OmniLight3D
var _left := 0.0


func _ready() -> void:
	_stats = GameData.threat[("guard" if side == "guard" else "attacker")]
	health = float(_stats.health)
	add_to_group("character")
	add_to_group("combatant")
	if side == "guard":
		add_to_group("npc")
		add_to_group("witness")
	collision_layer = Layers.CHARACTER
	collision_mask = Layers.WORLD | Layers.WALKWAY | Layers.VEHICLE
	floor_snap_length = 0.2
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.72
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position = Vector3(0, 0.86, 0)
	add_child(shape)
	if get_node_or_null("Visual") == null:
		add_child(Humanoid.build(CharacterModels.dress({"suit": "#1d3558"}, "police"), 1.8))


func rig() -> NpcRealistic:
	return get_node_or_null("Visual") as NpcRealistic


func alive() -> bool:
	return health > 0.0 and mode != "rendido"


func hurt(amount: float, from: Vector3, by_player: bool = true) -> void:
	if health <= 0.0:
		return
	health -= amount
	if health > 0.0:
		if rig() != null:
			rig().play_once("Hit", 0.35)
		if ward != null:
			ward.provoked(self, by_player, from)
		return
	mode = "caido"
	_hold_gun(false)
	collision_layer = 0
	for title: String in ["npc", "witness", "character"]:
		remove_from_group(title)
	if rig() != null:
		rig().enter("Death")
	_left = 45.0
	fell.emit(self, by_player)
	if side == "guard":
		EventBus.casualty.emit(self, by_player)


func surrender() -> void:
	mode = "rendido"
	foe = null
	_hold_gun(false)
	if rig() != null:
		rig().enter("Attend")


func walk_to(at: Vector3, next_mode: String = "ir") -> void:
	mode = next_mode
	_goal = at
	_repath = 0.0


func arrived() -> bool:
	return _goal == Vector3.INF or Vector2(global_position.x - _goal.x, global_position.z - _goal.z).length() < 1.1


func _physics_process(delta: float) -> void:
	if mode == "caido":
		_left -= delta
		if _left <= 0.0:
			queue_free()
		return
	_cool = maxf(0.0, _cool - delta)
	if _flash != null:
		_flash.light_energy = move_toward(_flash.light_energy, 0.0, delta * 60.0)
	var wish := Vector3.ZERO
	match mode:
		"ir", "huye":
			wish = _along(delta, float(_stats.run if mode == "huye" else _stats.walk))
		"calma":
			if side == "guard":
				wish = _patrol(delta)
		"lucha":
			wish = _fight(delta)
	velocity.x = wish.x
	velocity.z = wish.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()
	var body := rig()
	if body == null:
		return
	body.locomote(wish.length())
	if wish.length() > 0.2:
		_face(wish, delta)


func _face(toward: Vector3, delta: float) -> void:
	if rig() != null:
		rig().rotation.y = lerp_angle(rig().rotation.y, atan2(toward.x, toward.z), minf(1.0, delta * 9.0))


func _along(delta: float, speed: float) -> Vector3:
	if arrived():
		return Vector3.ZERO
	_repath -= delta
	if _repath <= 0.0 and ward != null and ward.town().map.ready:
		_repath = 1.2
		_way = ward.town().map.path(global_position, _goal)
	while not _way.is_empty() and Vector2(_way[0].x - global_position.x, _way[0].z - global_position.z).length() < 0.7:
		_way.remove_at(0)
	var next := (_way[0] if not _way.is_empty() else _goal) - global_position
	next.y = 0.0
	return next.normalized() * speed


## Ronda tranquila alrededor de su puesto.
func _patrol(delta: float) -> Vector3:
	_left -= delta
	if arrived() and _left <= 0.0:
		_left = randf_range(6.0, 16.0)
		_goal = post + Vector3(randf_range(-9, 9), 0, randf_range(-1.2, 1.2))
	return _along(delta, float(_stats.walk))


func _fight(delta: float) -> Vector3:
	if foe == null or not is_instance_valid(foe):
		_hold_gun(false)
		return Vector3.ZERO
	var to := foe.global_position - global_position
	to.y = 0.0
	if to.length() > float(_stats.range) or not sees(foe):
		_goal = foe.global_position
		_hold_gun(to.length() < float(_stats.range) * 1.6)
		return _along(delta, float(_stats.run))
	_hold_gun(true)
	_face(to, delta)
	if _cool <= 0.0:
		_fire(to.length())
	return Vector3.ZERO


func sees(who: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.45, who.global_position + Vector3.UP * 1.1, Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _fire(distance: float) -> void:
	_cool = float(_stats.interval) * randf_range(0.8, 1.35)
	Sound.play_gun(global_position)
	if _flash != null:
		_flash.light_energy = 5.0
	EventBus.gunshot.emit(global_position)
	# De lejos se falla más.
	if randf() > float(_stats.accuracy) * clampf(1.35 - distance / 32.0, 0.45, 1.2):
		return
	if foe.is_in_group("player"):
		foe.call("apply_damage", float(_stats.get("player_damage", 8.0)))
	elif foe is Combatant:
		foe.call("hurt", float(_stats.damage), global_position, false)
	elif foe.has_method("hurt"):
		foe.call("hurt", float(_stats.get("civil_damage", 30.0)), global_position, false)


func _hold_gun(on: bool) -> void:
	if on == (_aim != null) or rig() == null:
		return
	if not on:
		_aim.lower()
		_aim = null
		if _gun != null:
			_gun.queue_free()
			_gun = null
			_flash = null
		return
	_aim = ArmAim.hold(rig())
	var skeleton := rig().skeleton()
	if _aim == null or skeleton == null:
		return
	var hand := BoneAttachment3D.new()
	hand.bone_name = str(BoneMaps.detect(skeleton).get("hand_r", ""))
	skeleton.add_child(hand)
	_gun = hand
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.8, 0.45)
	_flash.light_energy = 0.0
	_flash.omni_range = 5.0
	hand.add_child(_flash)
	# Pieza oscura sin marca, en metros reales sea cual sea la escala del esqueleto.
	var piece := HomeKit.box(hand, Vector3.ZERO, Vector3(0.035, 0.12, 0.17), HomeKit.paint(Color(0.07, 0.07, 0.08), 0.4, 0.6))
	piece.scale = Vector3.ONE / maxf(0.0001, skeleton.global_basis.get_scale().x)
