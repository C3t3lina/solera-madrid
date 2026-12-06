extends RefCounted

const SCENES := [
	"res://scenes/main/city.tscn",
	"res://scenes/player/player.tscn",
	"res://scenes/vehicles/car.tscn",
	"res://scenes/npcs/pedestrian.tscn",
	"res://scenes/npcs/police.tscn",
	"res://scenes/npcs/politician.tscn",
	"res://scenes/ui/hud.tscn",
	"res://scenes/ui/pause_menu.tscn",
]

func run(tree: SceneTree) -> Array:
	var out: Array = []
	for path in SCENES:
		var packed = load(path)
		if packed == null:
			out.append(TestUtil.check("carga_" + path.get_file(), false, "load null"))
			continue
		var node = packed.instantiate()
		tree.root.add_child(node)
		await tree.process_frame
		await tree.process_frame
		var ready: bool = bool(node.is_inside_tree())
		if path.ends_with("city.tscn"):
			ready = bool(node.has_meta("solera_ready")) and node.get_node_or_null("WorldEnvironment") != null
		out.append(TestUtil.check("carga_" + path.get_file(), ready, "ready=%s" % ready))
		tree.root.remove_child(node)
		node.free()
		await tree.process_frame
	out.append_array(await _car_moves(tree))
	return out


func _car_moves(tree: SceneTree) -> Array:
	var ground := StaticBody3D.new()
	ground.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 2, 80)
	shape.shape = box
	shape.position = Vector3(0, -1, 0)
	ground.add_child(shape)
	tree.root.add_child(ground)
	var car: SoleraCar = load("res://scenes/vehicles/car.tscn").instantiate()
	car.position = Vector3(0, 1.4, 0)
	car.role = "traffic"
	tree.root.add_child(car)
	for _i in 30:
		await tree.physics_frame
	car.can_sleep = false
	car.sleeping = false
	# Motor negativo: el morro mira a -Z. Sin piloto, para no depender del giro.
	car.set_meta("forced_engine", -2200.0)
	var z0 := car.global_position.z
	for _i in 60:
		await tree.physics_frame
	var speed := car.linear_velocity.length()
	var vel := car.linear_velocity
	var end := car.global_position
	tree.root.remove_child(car)
	car.free()
	tree.root.remove_child(ground)
	ground.free()
	return [TestUtil.check("coche_acelera", speed > 0.8 and end.z < z0 - 1.0, "vel=%s v=%s pos=%s" % [speed, vel, end])]
