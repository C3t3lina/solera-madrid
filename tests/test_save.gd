extends RefCounted

func run(tree: SceneTree) -> Array:
	var out: Array = []
	var migrated := SaveGame.migrate({"money": 77})
	out.append(TestUtil.check("migra_version_0", int(migrated.get("save_version")) == 3 and int(migrated.get("money")) == 77 and typeof(migrated.get("missions")) == TYPE_DICTIONARY and typeof(migrated.get("jornada")) == TYPE_DICTIONARY and typeof(migrated.get("bonds")) == TYPE_DICTIONARY))
	Economy.reset()
	MissionManager.reset()
	Wanted.reset()
	Economy.credit(25, "test_save")
	Needs.reset()
	Needs.owned = ["cama"]
	Needs.arrears = 25
	Needs.flat_locked = true
	Needs.hunger = 41.0
	Bonds.reset()
	Bonds.add("vecina_teja", 10)
	MissionManager.start("cronometro_arco")
	Wanted.set_level(2)
	var player = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(12, 3, -4)
	tree.root.add_child(player)
	player.health = 21
	player.ammo_mag = 2
	player.yaw = 0.4
	var path := "user://solera_test_save.json"
	out.append(TestUtil.check("guarda", SaveGame.save_to(path)))
	player.position = Vector3(-50, 1, 50)
	player.health = 5
	Economy.balance = 1
	Wanted.set_level(0)
	MissionManager.reset()
	out.append(TestUtil.check("carga", SaveGame.load_from(path)))
	out.append(TestUtil.check("carga_dinero", Economy.balance == int(GameData.num("economy.start_cash")) + 25, str(Economy.balance)))
	out.append(TestUtil.check("carga_busqueda", Wanted.level == 2, str(Wanted.level)))
	out.append(TestUtil.check("carga_mision", MissionManager.status_of("cronometro_arco") == "active"))
	out.append(TestUtil.check("carga_posicion", player.global_position.distance_to(Vector3(12, 3, -4)) < 0.2, str(player.global_position)))
	out.append(TestUtil.check("carga_salud", absf(player.health - 21.0) < 0.01, str(player.health)))
	out.append(TestUtil.check("carga_jornada", Needs.owned.has("cama") and Needs.arrears == 25 and Needs.flat_locked and absf(Needs.hunger - 41.0) < 0.1, str(Needs.export_state())))
	out.append(TestUtil.check("carga_trato", Bonds.score_of("vecina_teja") == 46, str(Bonds.score_of("vecina_teja"))))
	player.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return out
