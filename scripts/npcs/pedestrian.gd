extends CharacterBody3D

var route_id := ""
var schedule_id := "peaton_centro"
var palette: Dictionary = {}
var brain := PedestrianBrain.new()
var health := 36.0
var places: Dictionary = {}

func _ready() -> void:
	add_to_group("npc")
	add_to_group("character")
	add_to_group("witness")
	collision_layer = Layers.CHARACTER
	collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.CHARACTER
	health = GameData.num("npc.health", 36.0)
	brain.walk_speed = GameData.num("npc.walk_speed", 1.35)
	brain.flee_speed = GameData.num("npc.flee_speed", 4.6)
	floor_snap_length = 0.2
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.05
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)
	var body := Humanoid.build(palette, 1.72)
	add_child(body)
	Humanoid.play_locomotion(body, 0.0, false)
	if not EventBus.gunshot.is_connected(_on_gunshot):
		EventBus.gunshot.connect(_on_gunshot)
	set_meta("solera_ready", true)


func set_route(points: PackedVector3Array) -> void:
	brain.set_route(points)


func set_places(home: Vector3, work: Vector3, eat: Vector3) -> void:
	places = {"home": home, "work": work, "eat": eat}


func hurt(amount: float, from: Vector3) -> void:
	health -= amount
	brain.flee_from(from, GameData.num("npc.flee_seconds", 5.5))
	if health <= 0.0:
		_collapse()


func _physics_process(delta: float) -> void:
	var activity := GameClock.activity(schedule_id)
	var step: Dictionary = brain.update(global_position, delta, activity, places)
	var wish: Vector3 = step.get("velocity", Vector3.ZERO)
	velocity.x = wish.x
	velocity.z = wish.z
	if not is_on_floor():
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	var visual := get_node_or_null("Visual")
	Humanoid.play_locomotion(visual, wish.length(), false)
	if wish.length() > 0.2 and visual:
		visual.rotation.y = atan2(wish.x, wish.z)
		var swing := sin(Time.get_ticks_msec() * 0.01) * 0.45
		for side in ["Left", "Right"]:
			var leg := get_node_or_null("Visual/%sLeg" % side)
			if leg:
				leg.rotation.x = swing if side == "Left" else -swing


func _on_gunshot(origin: Vector3) -> void:
	if global_position.distance_to(origin) <= GameData.num("npc.hear_gunshot_radius", 28.0):
		brain.flee_from(origin, GameData.num("npc.flee_seconds", 5.5))


func _collapse() -> void:
	remove_from_group("witness")
	remove_from_group("character")
	collision_layer = 0
	set_physics_process(false)
	rotation.z = 1.25
