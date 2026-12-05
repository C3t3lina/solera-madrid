extends RefCounted

func run(tree: SceneTree) -> Array:
	var out: Array = []
	var car: SoleraCar = load("res://scenes/vehicles/car.tscn").instantiate()
	car.position = Vector3(0, 1.2, 0)
	car.role = "parked"
	tree.root.add_child(car)
	var player = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(0, 0.2, 12)
	tree.root.add_child(player)
	out.append(TestUtil.check("lejos_no_entra", not car.can_enter(player)))
	player.global_position = Vector3(1.4, 0.2, 0)
	out.append(TestUtil.check("cerca_puede_entrar", car.can_enter(player)))
	player._enter_car(car)
	out.append(TestUtil.check("entra_al_coche", player.mode == "driving" and car.driver == player))
	var other = load("res://scenes/player/player.tscn").instantiate()
	other.position = Vector3(1.2, 0.2, 0.4)
	tree.root.add_child(other)
	out.append(TestUtil.check("ocupado_no_entra", not car.can_enter(other)))
	player._exit_car(false)
	out.append(TestUtil.check("sale_del_coche", player.mode == "foot" and car.driver == null and player.visible))
	other.free()
	player.free()
	car.free()
	return out
