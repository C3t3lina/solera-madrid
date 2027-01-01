extends CharacterBody3D

var mode := "foot"
var car: SoleraCar = null
var carrier: Node = null
var health := 55.0
var max_health := 55.0
var stamina := 7.5
var max_stamina := 7.5
var weapon := "fists"
var ammo_mag := 0
var ammo_reserve := 0
var invuln := 0.0
var yaw := PI
var pitch := -0.25
var cam_distance := 5.6
var _reload := 0.0
var _shot_cd := 0.0
var _melee_cd := 0.0
var _bob := 0.0
var _step_wait := 0.0
## Segundos que quedan de ir más rápido de lo normal.
var boost := 0.0
var _run_tap := 9.0
var _run_locked := false
var _winded := false
var _wearing := "player"
var _pet: Animal
var _pet_left := 0.0
var cam: Camera3D
var arm: SpringArm3D
var rig: Node3D

func _ready() -> void:
	add_to_group("player")
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.WALKWAY | Layers.VEHICLE | Layers.CHARACTER | Layers.TRUNK
	max_health = GameData.num("player.max_health", 55.0)
	health = max_health
	max_stamina = GameData.num("player.stamina_seconds", 7.5)
	stamina = max_stamina
	ammo_mag = GameData.integer("player.pistol_magazine", 6)
	ammo_reserve = GameData.integer("player.pistol_reserve", 12)
	floor_snap_length = 0.25
	# Nadie viaja encima de otra persona: al amontonarse, uno salía disparado hacia arriba.
	platform_floor_layers = Layers.WORLD | Layers.WALKWAY
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	_build_body()
	_build_camera()
	if DisplayServer.get_name() != "headless" and not Engine.has_meta("solera_capture"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	set_meta("solera_ready", true)


func _unhandled_input(event: InputEvent) -> void:
	if GameFlow.paused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.003
		pitch = clampf(pitch - event.relative.y * 0.0026, -0.85, 0.45)
	if event.is_action_pressed("zoom_in"):
		cam_distance = clampf(cam_distance - 0.4, 2.4, 8.5)
	if event.is_action_pressed("zoom_out"):
		cam_distance = clampf(cam_distance + 0.4, 2.4, 8.5)


func _physics_process(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	_shot_cd = maxf(0.0, _shot_cd - delta)
	_melee_cd = maxf(0.0, _melee_cd - delta)
	_reload = maxf(0.0, _reload - delta)
	_look_pad(delta)
	if GameFlow.paused:
		return
	if GameFlow.story.busy():
		if mode == "foot":
			velocity = Vector3(0.0, 0.0 if is_on_floor() else velocity.y - 9.8 * delta, 0.0)
			move_and_slide()
			_animate(0.0)
		_update_camera()
		return
	_weapons(delta)
	if Input.is_action_just_pressed("hilo"):
		Hilo.toggle()
	if Hilo.open:
		Hilo.refresh_aim(self)
		if Input.is_action_just_pressed("interact"):
			var hack: Dictionary = Hilo.confirm_aimed(self)
			if bool(hack.get("ok", false)):
				EventBus.toast_requested.emit(Hilo.status_line)
			elif str(hack.get("reason", "")) != "":
				EventBus.toast_requested.emit(str(hack.get("reason", "")))
			return
	if mode == "driving":
		if car == null or not is_instance_valid(car):
			force_exit()
		if car != null:
			# Tu sitio es el del coche: la Guardia, los testigos y el mapa te buscan donde vas.
			global_position = car.global_position
			velocity = car.linear_velocity
		if Input.is_action_just_pressed("interact"):
			_exit_car(false)
		return
	if mode == "transit":
		_update_camera()
		if Input.is_action_just_pressed("interact"):
			_leave_transit()
		return
	if _pet_left > 0.0 and _petting(delta):
		return
	_on_foot(delta)
	if Input.is_action_just_pressed("call_taxi"):
		call_taxi()
	if Input.is_action_just_pressed("steal"):
		GameFlow.career.steal()
	if Input.is_action_just_pressed("call_guard"):
		get_tree().call_group("crimes", "call_guard")
	if Input.is_action_just_pressed("interact"):
		var crimes := _crimes()
		if crimes != null and crimes.can_detain(self):
			crimes.detain()
			return
		var barrio := get_tree().get_first_node_in_group("neighbors") as Neighbors
		if barrio != null and barrio.can_separate(self):
			barrio.separate()
			return
		var duty := get_tree().get_first_node_in_group("duty") as Duty
		if duty != null and not duty.can_help(self).is_empty():
			duty.help(duty.can_help(self))
			return
		var heist := get_tree().get_first_node_in_group("heist") as Heist
		if heist != null and heist.force():
			return
		if crimes != null and crimes.near_clue(global_position) >= 0:
			crimes.take_clue(crimes.near_clue(global_position))
			return
		var taxi := _my_taxi()
		if taxi != null and taxi.can_board(self):
			taxi.board(self)
			return
		# El coche que te ha traído HILO o el del encargo va antes que cualquier charla.
		var mine := _car_beside()
		if mine != null and _is_mine(mine):
			_enter_car(mine)
			return
		if try_pet():
			return
		var close := _nearest_talk(2.4)
		if close != null and not GameFlow.story.pending_talk(str(close.get("character_id"))).is_empty():
			close.call("talk")
			return
		# Quien ha venido a hablarte va antes que el lavabo o la cama.
		if _someone_waits() and _nearest_stranger(2.6) != null:
			GameFlow.story.talk_to_stranger(_nearest_stranger(2.6))
			return
		if _try_needs():
			return
		if _try_transit():
			return
		_try_enter_or_talk()


## Mayús mantenido corre. Un toque corto lo deja puesto hasta que te pares, para jugar con una mano.
func _wants_to_run(delta: float) -> bool:
	if _winded:
		# Sin aire se recupera andando unos segundos, aunque sigas apretando.
		_winded = stamina < max_stamina * 0.3
		return false
	if Input.is_action_just_pressed("run"):
		_run_tap = 0.0
	_run_tap += delta
	if Input.is_action_just_released("run") and not Input.is_action_pressed("run") and _run_tap < 0.28:
		_run_locked = not _run_locked
	if Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() < 0.1:
		_run_locked = false
	if stamina <= 0.0:
		_winded = true
		_run_locked = false
	return Input.is_action_pressed("run") or _run_locked


func _on_foot(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := Basis(Vector3.UP, yaw) * Vector3(input.x, 0.0, input.y)
	if Needs.is_down():
		velocity = Vector3.ZERO
		move_and_slide()
		return
	var running := _wants_to_run(delta) and wish.length() > 0.1 and stamina > 0.0
	var speed := GameData.num("player.run_speed", 6.25) if running else GameData.num("player.walk_speed", 3.05)
	speed *= Needs.move_factor() * (1.6 if boost > 0.0 else 1.0)
	boost = maxf(0.0, boost - delta)
	if running:
		stamina = maxf(0.0, stamina - delta)
		Needs.note_run(delta)
	else:
		stamina = minf(max_stamina, stamina + delta * GameData.num("player.stamina_regen_per_second", 1.6))
	if wish.length() > 0.05:
		wish = wish.normalized()
	velocity.x = wish.x * speed
	velocity.z = wish.z * speed
	if not is_on_floor():
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = GameData.num("player.jump_velocity", 4.6)
	else:
		velocity.y = 0.0
	move_and_slide()
	_face_move(wish)
	_animate(wish.length() * speed)
	_steps(wish.length() * speed, delta)
	_update_camera()


func _weapons(_delta: float) -> void:
	if Input.is_action_just_pressed("weapon_fists"):
		weapon = "fists"
	if Input.is_action_just_pressed("weapon_pistol") or Input.is_action_just_pressed("weapon_toggle"):
		weapon = "pistol" if weapon == "fists" else "fists"
	if Input.is_action_just_pressed("reload"):
		_begin_reload()
	if _reload > 0.0:
		return
	if Input.is_action_pressed("shoot") and weapon == "pistol":
		_shoot()
	# Con los puños, el clic izquierdo también golpea.
	var click := weapon == "fists" and Input.is_action_just_pressed("shoot")
	if (Input.is_action_just_pressed("melee") or click) and mode == "foot":
		_melee()


func _shoot() -> void:
	if _shot_cd > 0.0:
		return
	if ammo_mag <= 0:
		if ammo_reserve > 0:
			_begin_reload()
		else:
			EventBus.toast_requested.emit(GameData.t("empty_gun"))
		return
	ammo_mag -= 1
	_shot_cd = GameData.num("player.pistol_interval", 0.42)
	Sound.play_gun(global_position)
	var camera := _active_camera()
	var from := camera.global_position
	var to := from + (-camera.global_transform.basis.z) * GameData.num("player.pistol_range", 42.0)
	EventBus.gunshot.emit(global_position)
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = Layers.WORLD | Layers.CHARACTER
	query.exclude = [self]
	if car != null:
		query.exclude.append(car)
	var hit := space.intersect_ray(query)
	var witnessed := _witnessed(global_position)
	if not _excused():
		Wanted.commit_crime("shooting", witnessed)
	if hit.is_empty():
		return
	var body = hit.collider
	if body != null and body.has_method("hurt"):
		body.hurt(GameData.num("player.pistol_damage", 24.0), global_position)


func _melee() -> void:
	if _melee_cd > 0.0:
		return
	_melee_cd = GameData.num("player.melee_cooldown", 0.48)
	var origin := global_position + Vector3(0, 1.1, 0)
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	var hit_any := false
	ArmAim.jab(get_node_or_null("Visual") as NpcRealistic)
	for node in get_tree().get_nodes_in_group("character"):
		if not node is Node3D:
			continue
		var to: Vector3 = node.global_position - global_position
		to.y = 0.0
		if to.length() > GameData.num("player.melee_range", 1.55):
			continue
		if forward.dot(to.normalized()) < GameData.num("player.melee_arc_dot", 0.35):
			continue
		if node.has_method("hurt"):
			node.hurt(GameData.num("player.melee_damage", 14.0), global_position)
			hit_any = true
			Sound.play_punch(global_position)
	if hit_any and not _excused():
		Wanted.commit_crime("assault", _witnessed(origin))


func _excused() -> bool:
	var threat := get_tree().get_first_node_in_group("threat") as Threat
	var crimes := _crimes()
	return threat != null and threat.excuses() or crimes != null and crimes.excuses()


func _crimes() -> Crimes:
	return get_tree().get_first_node_in_group("crimes") as Crimes


func _begin_reload() -> void:
	if weapon != "pistol" or _reload > 0.0:
		return
	var mag := GameData.integer("player.pistol_magazine", 6)
	if ammo_mag >= mag or ammo_reserve <= 0:
		return
	_reload = GameData.num("player.reload_seconds", 1.25)
	var need := mag - ammo_mag
	var take := mini(need, ammo_reserve)
	ammo_reserve -= take
	ammo_mag += take
	EventBus.toast_requested.emit(GameData.t("reloading"))


func _try_transit() -> bool:
	var best: Node = null
	var best_d := 6.5
	for node in get_tree().get_nodes_in_group("transit"):
		if not node.has_method("can_board") or not node.can_board(self):
			continue
		var dist := global_position.distance_to(node.global_position)
		if dist < best_d:
			best = node
			best_d = dist
	if best == null:
		return false
	if not best.board(self):
		return false
	var note := "Subes a %s." % str(best.line_name)
	if Wanted.level > 0:
		note += " La búsqueda sigue a bordo."
	EventBus.toast_requested.emit(note)
	GameFlow.story.note("viaje")
	return true


func _leave_transit() -> void:
	if carrier == null or not is_instance_valid(carrier):
		mode = "foot"
		carrier = null
		return
	if not carrier.can_alight():
		EventBus.toast_requested.emit("Las puertas están cerradas.")
		return
	var spot: Vector3 = carrier.alight_spot()
	var city := get_tree().get_first_node_in_group("city")
	if city == null:
		city = get_tree().current_scene
	reparent(city)
	global_position = spot
	velocity = Vector3.ZERO
	mode = "foot"
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.WALKWAY | Layers.VEHICLE | Layers.CHARACTER | Layers.TRUNK
	var where := ""
	if carrier.has_method("current_stop_name"):
		where = str(carrier.current_stop_name())
	carrier.rider = null
	carrier = null
	EventBus.toast_requested.emit("Bajas en %s." % where)


## El coche que tienes al lado. Si hay varios, primero el tuyo.
func _car_beside() -> SoleraCar:
	var best: SoleraCar = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("vehicle"):
		var near := node as SoleraCar
		if near == null or not near.can_enter(self):
			continue
		var dist := near.gap_to(global_position) - (10.0 if _is_mine(near) else 0.0)
		if dist < best_d:
			best = near
			best_d = dist
	return best


func _is_mine(which: SoleraCar) -> bool:
	return not WitnessQuery.theft_is_illegal(which.role, MissionManager.mission_vehicle_is_legal(which.model_id))


## Alguien se ha parado a hablar contigo: no es momento de llevarte el coche de otro.
func _someone_waits() -> bool:
	var town := get_tree().get_first_node_in_group("neighbors") as Neighbors
	return town != null and town.waiting_for(self)


func _try_enter_or_talk() -> void:
	var best := _car_beside()
	if best != null and not _someone_waits():
		_enter_car(best)
		return
	var person := _nearest_talk(2.4)
	if person != null and person.has_method("talk"):
		person.talk()
		return
	var stranger := _nearest_stranger(2.2)
	if stranger != null:
		GameFlow.story.talk_to_stranger(stranger)


func interact_hint() -> String:
	if _pet_left > 0.0:
		return ""
	var crimes := _crimes()
	if crimes != null and crimes.can_detain(self):
		return "E  Detener"
	var barrio := get_tree().get_first_node_in_group("neighbors") as Neighbors
	if barrio != null and barrio.can_separate(self):
		return "E  Separarlos"
	var duty := get_tree().get_first_node_in_group("duty") as Duty
	if duty != null and not duty.can_help(self).is_empty():
		return "E  Acompañar a su casa"
	var heist := get_tree().get_first_node_in_group("heist") as Heist
	if heist != null and heist.hint() != "":
		return heist.hint()
	if crimes != null and crimes.near_clue(global_position) >= 0:
		return "E  Buscar pistas"
	var taxi := _my_taxi()
	if taxi != null and taxi.can_board(self):
		return "E  Subir al taxi"
	var beside := _car_beside()
	if beside != null and _is_mine(beside):
		return "E  Subir a la moto" if _car_beside() is SoleraMoto else "E  Subir al coche"
	if _nearest_pet() != null:
		return "E  " + GameData.t("pet")
	var waiting := _nearest_talk(2.4)
	if waiting != null and not GameFlow.story.pending_talk(str(waiting.get("character_id"))).is_empty():
		return "E  Hablar"
	if _someone_waits() and _nearest_stranger(2.6) != null:
		return _talk_hint(_nearest_stranger(2.6))
	var piece := _nearest_home_use(2.15)
	if piece != null:
		match str(piece.get_meta("accion", "")):
			"puerta":
				return "E  Canon"
			"cama":
				return "E  Cama"
			"mesa":
				return "E  Mesa"
			"lampara":
				return "E  Lámpara"
			"aseo":
				return "E  Lavabo"
	var souk := get_tree().get_first_node_in_group("souk") as Souk
	if souk != null and souk.hint(global_position) != "":
		return souk.hint(global_position)
	if _near_marker("bar", 3.4):
		return "E  Bar"
	if _near_marker("churros", 3.0):
		return "E  Chocolate con churros"
	if _near_marker("te", 3.0):
		return "E  Té con hierbabuena"
	if _near_marker("enseres", 3.2):
		return "E  Enseres"
	if _near_marker("turno", 3.2):
		return "E  Archivo"
	if _near_marker("favor", 3.2):
		return "E  Favor"
	if _near_marker("piso", 3.4):
		return "E  Descansar"
	if beside != null and not _someone_waits():
		return "E  Robar la moto" if _car_beside() is SoleraMoto else "E  Robar el coche"
	var person := _nearest_talk(2.4)
	if person != null:
		Bonds.focus_id = str(person.get("character_id"))
		return "E  Hablar"
	var passer := _nearest_stranger(2.2)
	if passer != null:
		return _talk_hint(passer)
	return ""


func _talk_hint(passer: Node3D) -> String:
	var town := get_tree().get_first_node_in_group("neighbors") as Neighbors
	var one := town.of(passer) if town != null else null
	return "E  Hablar" if one == null else "E  Hablar con %s" % one.name


func _nearest_stranger(reach: float) -> Node3D:
	var best: Node3D = null
	for node in get_tree().get_nodes_in_group("npc"):
		if not node.has_method("is_free") or not bool(node.call("is_free")) or Wanted.level > 0:
			continue
		var distance := global_position.distance_to((node as Node3D).global_position)
		if distance < reach:
			best = node
			reach = distance
	return best


func _my_taxi() -> PlayerTaxi:
	return get_tree().get_first_node_in_group("player_taxi") as PlayerTaxi


func call_taxi() -> void:
	if _my_taxi() != null:
		EventBus.toast_requested.emit("Ya viene uno. Mira a la calle.")
		return
	if Wanted.level > 0:
		EventBus.toast_requested.emit("Con la Guardia detrás no te para nadie.")
		return
	var taxi := PlayerTaxi.new()
	get_parent().add_child(taxi)
	if taxi.call_from(self):
		taxi.add_to_group("player_taxi")
		EventBus.toast_requested.emit("Has pedido un taxi. Espéralo junto a la calle.")
	else:
		taxi.free()
		EventBus.toast_requested.emit("Aquí no llega ningún taxi. Acércate a una avenida.")


func _nearest_talk(reach: float) -> Node3D:
	var best: Node3D = null
	var best_d := reach
	for node in get_tree().get_nodes_in_group("politician"):
		if not node is Node3D:
			continue
		var distance := global_position.distance_to((node as Node3D).global_position)
		if distance < best_d:
			best = node
			best_d = distance
	return best


## El perro o gato más cercano que se deja tocar.
func _nearest_pet() -> Animal:
	var best: Animal = null
	var best_d := Animal.pet_rule("reach")
	for node in get_tree().get_nodes_in_group("animal"):
		var animal := node as Animal
		if animal == null or not animal.can_pet():
			continue
		var distance := global_position.distance_to(animal.global_position)
		if distance < best_d:
			best = animal
			best_d = distance
	return best


func try_pet() -> bool:
	var animal := _nearest_pet()
	if animal == null:
		return false
	_pet = animal
	_pet_left = Animal.pet_rule("seconds")
	Needs.mood = minf(100.0, Needs.mood + animal.pet(self))
	EventBus.toast_requested.emit(GameData.t(animal.pet_toast()))
	GameFlow.story.note("caricia")
	get_tree().call_group("neighbors", "witness", "caricia", global_position)
	return true


## Se acerca, se agacha y acaricia. Moverse lo interrumpe. Falso cuando ya ha terminado.
func _petting(delta: float) -> bool:
	_pet_left -= delta
	var body := get_node_or_null("Visual") as NpcRealistic
	var wants_out := Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.3 and _pet_left < Animal.pet_rule("seconds") - 0.6
	if _pet_left <= 0.0 or wants_out or not is_instance_valid(_pet) or _pet.state != Animal.State.PET or Needs.is_down():
		_pet_left = 0.0
		_pet = null
		if body != null:
			body.release()
		return false
	var to := _pet.global_position - global_position
	to.y = 0.0
	var gap := to.length() - Animal.pet_rule("stand_off")
	var step := to.normalized() * clampf(gap * 4.0, -1.2, 1.6) if absf(gap) > 0.06 else Vector3.ZERO
	velocity = Vector3(step.x, 0.0 if is_on_floor() else velocity.y - 9.8 * delta, step.z)
	move_and_slide()
	if body != null:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 9.0))
		body.locomote(0.0)
		if absf(gap) < 0.2:
			body.enter("Attend")
	_update_camera()
	return true


func _enter_car(next: SoleraCar) -> void:
	var illegal := WitnessQuery.theft_is_illegal(next.role, MissionManager.mission_vehicle_is_legal(next.model_id))
	if not next.enter(self):
		return
	if illegal:
		Wanted.commit_crime(WitnessQuery.crime_for_vehicle(next.role), _witnessed(global_position))
	car = next
	mode = "driving"
	visible = false
	collision_layer = 0
	collision_mask = 0
	cam.current = false


func _exit_car(bailed: bool) -> void:
	if car == null:
		mode = "foot"
		return
	var speed := car.linear_velocity.length()
	var door := car.leave()
	global_position = door
	velocity = Vector3.ZERO
	car = null
	mode = "foot"
	visible = true
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.WALKWAY | Layers.VEHICLE | Layers.CHARACTER | Layers.TRUNK
	cam.current = true
	if bailed or speed > GameData.num("vehicle.bail_speed", 6.5):
		apply_damage(speed * GameData.num("vehicle.bail_damage_factor", 3.2))


func force_exit() -> void:
	_exit_car(false)


func report_vehicle_hit(at: Vector3) -> void:
	Wanted.commit_crime("vehicle_hit", _witnessed(at))


func apply_damage(amount: float) -> void:
	if invuln > 0.0 or amount <= 0.0 or GameFlow.handling_down:
		return
	health -= amount
	EventBus.player_damaged.emit(amount)
	if health <= 0.0:
		health = 0.0
		EventBus.player_died.emit()


func respawn_at(pos: Vector3, ratio: float) -> void:
	if mode == "driving":
		force_exit()
	global_position = pos + Vector3(0, 0.3, 0)
	velocity = Vector3.ZERO
	health = max_health * clampf(ratio, 0.15, 1.0)
	invuln = GameData.num("player.invuln_seconds", 2.0)
	visible = true
	mode = "foot"
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.WALKWAY | Layers.VEHICLE | Layers.CHARACTER | Layers.TRUNK


func export_save() -> Dictionary:
	return {
		"position": [global_position.x, global_position.y, global_position.z],
		"yaw": yaw,
		"health": health,
		"ammo_mag": ammo_mag,
		"ammo_reserve": ammo_reserve,
		"weapon": weapon,
		"stamina": stamina,
	}


func apply_save_state(state: Dictionary) -> void:
	var pos: Array = state.get("position", [global_position.x, global_position.y, global_position.z])
	global_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	yaw = float(state.get("yaw", yaw))
	health = float(state.get("health", health))
	ammo_mag = int(state.get("ammo_mag", ammo_mag))
	ammo_reserve = int(state.get("ammo_reserve", ammo_reserve))
	weapon = str(state.get("weapon", weapon))
	stamina = float(state.get("stamina", stamina))


func _try_needs() -> bool:
	var piece := _nearest_home_use(2.15)
	if piece != null:
		return _use_home(str(piece.get_meta("accion", "")))
	var souk := get_tree().get_first_node_in_group("souk") as Souk
	if souk != null and souk.use(global_position):
		return true
	if _near_marker("churros", 3.0):
		if Needs.eat():
			EventBus.toast_requested.emit("Chocolate con churros. Te cambia la cara.")
			GameFlow.story.note("comer")
		else:
			EventBus.toast_requested.emit("No te llega ni para media docena.")
		return true
	if _near_marker("te", 3.0):
		if Needs.eat():
			EventBus.toast_requested.emit("Atay con hierbabuena, bien dulce, y un dulce de almendra. ¡Bssaha!")
			GameFlow.story.note("comer")
		else:
			EventBus.toast_requested.emit("No te llega ni para un vaso. Te lo guardan.")
		return true
	if _near_marker("bar", 3.4):
		if Heist.turns_away("bar"):
			return true
		if Needs.eat():
			EventBus.toast_requested.emit("Comes en el bar. El hambre baja.")
			GameFlow.story.note("comer")
		else:
			EventBus.toast_requested.emit("No te llega para el menú.")
		return true
	if _near_marker("enseres", 3.2):
		if Heist.turns_away("enseres"):
			return true
		var bought := Needs.buy_next()
		if bought != "":
			EventBus.toast_requested.emit("El piso gana: %s." % bought)
			GameFlow.story.note("comprar")
		else:
			EventBus.toast_requested.emit("No hay más enseres o no llega el dinero.")
		return true
	if _near_marker("turno", 3.2):
		if Heist.turns_away("turno"):
			return true
		if Needs.work_shift():
			EventBus.toast_requested.emit("Turno de archivo. Cobras %s." % Economy.format_money(40))
			GameFlow.story.note("trabajar")
		else:
			EventBus.toast_requested.emit("El turno todavía no se abre, o no te queda aire.")
		return true
	if _near_marker("favor", 3.2):
		if Needs.work_favor(_witnessed(global_position)):
			EventBus.toast_requested.emit("Favor cerrado. Paga mejor y mancha.")
		else:
			EventBus.toast_requested.emit("Ese favor tiene que esperar.")
		return true
	if _near_marker("piso", 3.4):
		return _use_home("suelo")
	return false


func _nearest_home_use(reach: float) -> Node3D:
	var best: Node3D = null
	var best_d := reach
	for node in get_tree().get_nodes_in_group("piso_uso"):
		if not node is Node3D:
			continue
		var use := str(node.get_meta("accion", ""))
		if use == "puerta" and not Needs.flat_locked:
			continue
		# Lo que aún no has comprado no se ve, así que tampoco se ofrece.
		if use in ["mesa", "lampara"] and not Needs.owned.has(use):
			continue
		var spot := (node as Node3D).global_position
		var distance := global_position.distance_to(spot)
		if distance < best_d:
			best = node
			best_d = distance
	return best


func _use_home(action: String) -> bool:
	if action == "puerta":
		if Needs.pay_arrears():
			EventBus.toast_requested.emit("Pagas el canon. El piso se abre.")
		else:
			EventBus.toast_requested.emit("El canon pendiente es %s." % Economy.format_money(Needs.arrears))
		return true
	if not Needs.can_use_flat():
		EventBus.toast_requested.emit("El piso está cerrado hasta pagar el canon (%s)." % Economy.format_money(Needs.arrears))
		return true
	if action in ["cama", "suelo"] and _sleep_night():
		return true
	match action:
		"cama":
			if Needs.owned.has("cama"):
				Needs.sleep()
				EventBus.toast_requested.emit("Duermes en la cama. Energía y aseo suben.")
			else:
				Needs.sleep_floor()
				EventBus.toast_requested.emit("Duermes en el suelo. La cama aún no es tuya.")
		"mesa":
			if not Needs.owned.has("mesa"):
				EventBus.toast_requested.emit("La mesa aún no es tuya.")
			elif Needs.home_meal():
				EventBus.toast_requested.emit("Comes en la mesa. Sale más barato que el bar.")
			else:
				EventBus.toast_requested.emit("No te llega ni para lo de casa.")
		"lampara":
			if Needs.use_lamp():
				EventBus.toast_requested.emit("Enciendes la lámpara. El ánimo sube.")
			else:
				EventBus.toast_requested.emit("La lámpara aún no es tuya.")
		"aseo":
			if Needs.wash():
				EventBus.toast_requested.emit("Te lavas. El aseo sube.")
				GameFlow.story.note("lavarse")
		"suelo":
			Needs.sleep_floor()
			EventBus.toast_requested.emit("Descansas en el piso. La cama recupera más.")
		_:
			return false
	return true


## De noche, acostarse cierra el día. La cama descansa más que el suelo.
func _sleep_night() -> bool:
	if not GameFlow.story.go_to_bed():
		return false
	if Needs.owned.has("cama"):
		Needs.sleep()
	Needs.sleep()
	return true


func _near_marker(marker_id: String, reach: float) -> bool:
	var at := CityLayout.marker_position(GameData.city, marker_id)
	if at == Vector3.ZERO:
		return false
	return global_position.distance_to(at) < reach


func _witnessed(at: Vector3) -> bool:
	var radius := GameData.num("wanted.witness_radius", 22.0)
	var distances: Array = []
	for node in get_tree().get_nodes_in_group("witness"):
		if node == self:
			continue
		distances.append(node.global_position.distance_to(at))
	return WitnessQuery.any_within(distances, radius)


func _look_pad(delta: float) -> void:
	var look_x := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var look_y := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(look_x) < 0.15:
		look_x = 0.0
	if absf(look_y) < 0.15:
		look_y = 0.0
	yaw -= look_x * 2.2 * delta
	pitch = clampf(pitch - look_y * 1.6 * delta, -0.85, 0.45)
	if mode == "foot" or mode == "transit":
		_update_camera()
	elif car != null and is_instance_valid(car) and car.has_node("DriveCam"):
		car.get_node("DriveCam").rotation.x = -0.22 + pitch * 0.35


func _update_camera() -> void:
	rig.rotation.y = yaw
	arm.rotation.x = pitch
	arm.spring_length = cam_distance


func _active_camera() -> Camera3D:
	if mode == "driving" and car != null and car.has_node("DriveCam/Camera3D"):
		return car.get_node("DriveCam/Camera3D")
	return cam


func _face_move(wish: Vector3) -> void:
	if wish.length() < 0.2:
		return
	var visual := get_node_or_null("Visual")
	if visual == null:
		return
	visual.rotation.y = atan2(wish.x, wish.z)


func _steps(speed: float, delta: float) -> void:
	if not is_on_floor() or speed < 0.4:
		return
	_step_wait -= delta
	if _step_wait > 0.0:
		return
	_step_wait = 0.42 if speed < 4.5 else 0.3
	Sound.play_footstep(global_position)


func _animate(speed: float) -> void:
	Humanoid.play_locomotion(get_node_or_null("Visual"), speed, Input.is_action_pressed("run"))
	_bob += get_physics_process_delta_time() * speed * 1.6
	var swing := sin(_bob) * clampf(speed / 5.0, 0.0, 0.55)
	for side in ["Left", "Right"]:
		var leg := get_node_or_null("Visual/%sLeg" % side)
		var arm_node := get_node_or_null("Visual/%sArm" % side)
		var sign := 1.0 if side == "Left" else -1.0
		if leg:
			leg.rotation.x = swing * sign
		if arm_node:
			arm_node.rotation.x = -swing * sign


func _build_body() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	# De los pies a la cabeza: antes acababa a 37 cm del suelo y el cuerpo se hundía.
	capsule.height = 1.7
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position = Vector3(0, 0.85, 0)
	add_child(shape)
	var body := build_double()
	add_child(body)
	Humanoid.play_locomotion(body, 0.0, false)


## Un cuerpo igual que el tuyo, con la ropa que lleves. Lo usa la moto para que se te vea encima.
func build_double() -> Node3D:
	var palette := {"suit": "#1d3558"} if _wearing == "police" else {"outfit": "men_casual2", "shirt": "#c46b4a", "pants": "#2a2e38", "suit": "#c46b4a", "skin": "#d7a27a", "hair": "#241810"}
	return Humanoid.build(CharacterModels.dress(palette, _wearing), 1.78)


## Cambia de ropa: el uniforme de la Guardia o la de calle.
func wear(cast_role: String) -> void:
	if cast_role == _wearing:
		return
	_wearing = cast_role
	var old := get_node_or_null("Visual") as Node3D
	var turn := old.rotation.y if old != null else 0.0
	if old != null:
		remove_child(old)
		old.queue_free()
	var body := build_double()
	add_child(body)
	body.rotation.y = turn
	Humanoid.play_locomotion(body, 0.0, false)


func _build_camera() -> void:
	rig = Node3D.new()
	rig.name = "CameraRig"
	rig.position = Vector3(0, 1.5, 0)
	arm = SpringArm3D.new()
	arm.spring_length = cam_distance
	arm.collision_mask = Layers.WORLD
	arm.margin = 0.05
	# Con volumen propio la cámara no se pega a la pared ni se mete en los muebles.
	var bubble := SphereShape3D.new()
	bubble.radius = 0.28
	arm.shape = bubble
	cam = Camera3D.new()
	cam.current = true
	cam.fov = 68.0
	arm.add_child(cam)
	rig.add_child(arm)
	add_child(rig)
	_update_camera()
