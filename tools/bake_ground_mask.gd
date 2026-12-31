extends SceneTree
## Mapa de dónde puede crecer hierba: un píxel por metro. Repetir si cambia el trazado de la ciudad.
## Uso: godot --headless --path . -s tools/bake_ground_mask.gd
## Rojo: hierba (1) o calle, casa, camino (0). Verde: lo mismo difuminado, para pelar el suelo junto a los bordes.

const OUT := "res://assets/textures/ground/prado.png"


func _initialize() -> void:
	await process_frame
	Engine.set_meta("solera_capture", true)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	root.add_child(city)
	for _i in 6:
		await physics_frame
	# Con -s los autoloads no existen al compilar: se piden por su nombre.
	var plan: Dictionary = root.get_node("GameData").city
	var meadow: GDScript = load("res://scripts/world/meadow.gd")
	var size := Vector2i(int(plan.ground.width), int(plan.ground.depth))
	var free := Image.create(size.x, size.y, false, Image.FORMAT_L8)
	var space := (city as Node3D).get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1 | 16 # Suelo, edificios y aceras.
	var shut: Array = meadow.closed(plan)
	for z in size.y:
		for x in size.x:
			var clear := 0
			for k in 4:
				var at := Vector3(x - size.x * 0.5 + 0.25 + 0.5 * (k % 2), 60.0, z - size.y * 0.5 + 0.25 + 0.5 * int(k / 2))
				ray.from = at
				ray.to = Vector3(at.x, -1.0, at.z)
				var hit := space.intersect_ray(ray)
				if not hit.is_empty() and hit.position.y < 0.02 and not shut.any(func(one: Array) -> bool: return meadow.inside(one, Vector2(at.x, at.z))):
					clear += 1
			free.set_pixel(x, z, Color.WHITE if clear == 4 else Color.BLACK)
	var soft := free.duplicate() as Image
	soft.resize(size.x / 4, size.y / 4, Image.INTERPOLATE_BILINEAR)
	soft.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	var open := 0
	for z in size.y:
		for x in size.x:
			var bare := free.get_pixel(x, z).r
			open += int(bare)
			out.set_pixel(x, z, Color(bare, soft.get_pixel(x, z).r, 0.0))
	out.save_png(ProjectSettings.globalize_path(OUT))
	print("mapa del prado: %.0f %% abierto" % (100.0 * open / (size.x * size.y)))
	quit()
