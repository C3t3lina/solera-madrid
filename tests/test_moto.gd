extends RefCounted
## La moto: se mantiene en pie, se tumba en las curvas, lleva conductor y te tira si chocas.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	Weather.clear()
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Layers.WORLD
	var ground := CollisionShape3D.new()
	ground.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(ground)
	tree.root.add_child(floor_body)
	var moto := (load("res://scenes/vehicles/moto.tscn") as PackedScene).instantiate() as SoleraMoto
	moto.position = Vector3(0, 0.4, 0)
	tree.root.add_child(moto)
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	player.position = Vector3(1.1, 0.1, 0)
	tree.root.add_child(player)
	await _wait(tree, 90)
	_check(out, "aparcada_en_pie", moto.global_basis.y.y > 0.99 and absf(moto.global_position.y) < 0.15, str(moto.global_position))
	_check(out, "ligera", moto.mass < 300.0, str(moto.mass))
	player._enter_car(moto)
	await _wait(tree, 5)
	_check(out, "se_ve_a_quien_conduce", moto.rider != null and player.mode == "driving")
	Input.action_press("move_forward")
	await _wait(tree, 240)
	var speed := moto.linear_velocity.length()
	_check(out, "acelera_recta", speed > 17.0 and absf(moto.global_position.x) < 1.5 and moto.global_basis.y.y > 0.98, "%s m/s %s" % [speed, moto.global_position])
	_check(out, "tu_sitio_es_el_de_la_moto", player.global_position.distance_to(moto.global_position) < 2.0)
	Input.action_press("move_left")
	var steady := true
	for _i in 100:
		await tree.physics_frame
		steady = steady and moto.global_basis.y.y > 0.9
	_check(out, "gira_sin_caerse", steady and moto.angular_velocity.y > 0.15, "%s %s" % [moto.global_basis.y.y, moto.angular_velocity.y])
	_check(out, "se_tumba_hacia_dentro", moto._lean > 0.2, str(moto._lean))
	Input.action_release("move_left")
	Input.action_release("move_forward")
	Input.action_press("move_back")
	await _wait(tree, 200)
	Input.action_release("move_back")
	_check(out, "frena", moto.linear_velocity.length() < speed * 0.5, str(moto.linear_velocity.length()))
	player.health = player.max_health
	moto._crash(12.0)
	_check(out, "un_choque_te_tira", player.mode == "foot" and player.visible and moto.driver == null and player.health < player.max_health)
	var slow := DriveFeel.bike_steer(1.0, 3.0, 1.4, 0.6, 8.5)
	var fast := DriveFeel.bike_steer(1.0, 25.0, 1.4, 0.6, 8.5)
	_check(out, "manillar_menos_a_mas_velocidad", slow > 0.5 and fast < 0.03, "%s %s" % [slow, fast])
	player.free()
	moto.free()
	floor_body.free()
	return out


func _wait(tree: SceneTree, frames: int) -> void:
	for _i in frames:
		await tree.physics_frame


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("moto_" + name, ok, detail))
