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
	var points := PackedVector3Array([Vector3(0, 0.4, -30), Vector3(0, 0.4, -60)])
	car.activate_ai(points, 0)
	var z0 := car.global_position.z
	for _i in 90:
		await tree.physics_frame
	var speed := car.linear_velocity.length()
	var forward := car.linear_velocity.dot(-car.global_transform.basis.z)
	var z1 := car.global_position.z
	var toward_target := z1 < z0 - 1.0
	tree.root.remove_child(car)
	car.free()
	tree.root.remove_child(ground)
	ground.free()
	var vel := car.linear_velocity
	return [TestUtil.check("coche_acelera", speed > 0.8 and (forward > 0.2 or toward_target), "vel=%s avance=%s z0=%s z1=%s v=%s" % [speed, forward, z0, z1, vel])]
