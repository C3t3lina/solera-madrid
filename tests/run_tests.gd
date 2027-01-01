extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var passed := 0
	var failed := 0
	var suites := [
		"res://tests/test_data.gd",
		"res://tests/test_wanted.gd",
		"res://tests/test_economy.gd",
		"res://tests/test_missions.gd",
		"res://tests/test_save.gd",
		"res://tests/test_traffic.gd",
		"res://tests/test_actors.gd",
		"res://tests/test_vehicle.gd",
		"res://tests/test_day_night.gd",
		"res://tests/test_assets.gd",
		"res://tests/test_hilo.gd",
		"res://tests/test_needs.gd",
		"res://tests/test_transit.gd",
		"res://tests/test_visual.gd",
	]
	for path in suites:
		var packed = load(path)
		if packed == null or not packed.can_instantiate():
			failed += 1
			print("FAIL cargar_%s :: no instancia" % path.get_file())
			continue
		var suite = packed.new()
		var results = suite.run(self)
		for item in results:
			if item.ok:
				passed += 1
				print("PASS %s" % item.name)
			else:
				failed += 1
				print("FAIL %s :: %s" % [item.name, item.detail])
	var scene_script = load("res://tests/test_scenes.gd")
	var scene_results: Array = []
	if scene_script == null or not scene_script.can_instantiate():
		failed += 1
		print("FAIL cargar_test_scenes.gd :: no instancia")
	else:
		scene_results = await scene_script.new().run(self)
	for item in scene_results:
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	var npc_results: Array = await load("res://tests/test_npc.gd").new().run(self)
	for item in npc_results:
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	var city_results: Array = await load("res://tests/test_city.gd").new().run(self)
	for item in city_results:
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	var weather_results: Array = await load("res://tests/test_weather.gd").new().run(self)
	for item in weather_results:
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	for item in await load("res://tests/test_moto.gd").new().run(self):
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	for item in await load("res://tests/test_pursuit.gd").new().run(self):
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	for item in await load("res://tests/test_damage.gd").new().run(self):
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	for item in await load("res://tests/test_madrid.gd").new().run(self):
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	for item in await load("res://tests/test_spain.gd").new().run(self):
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	for item in await load("res://tests/test_newcomers.gd").new().run(self):
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	for item in await load("res://tests/test_society.gd").new().run(self):
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	for item in await load("res://tests/test_morocco.gd").new().run(self):
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	var life_results: Array = await load("res://tests/test_life.gd").new().run(self)
	for item in life_results:
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	var story_results: Array = await load("res://tests/test_story.gd").new().run(self)
	for item in story_results:
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	var neighbor_results: Array = await load("res://tests/test_neighbors.gd").new().run(self)
	for item in neighbor_results:
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	var threat_results: Array = await load("res://tests/test_threat.gd").new().run(self)
	for item in threat_results:
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	var crime_results: Array = await load("res://tests/test_crimes.gd").new().run(self)
	for item in crime_results:
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	var director_results: Array = await load("res://tests/test_director.gd").new().run(self)
	for item in director_results:
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	var career_results: Array = await load("res://tests/test_career.gd").new().run(self)
	for item in career_results:
		if item.ok:
			passed += 1
			print("PASS %s" % item.name)
		else:
			failed += 1
			print("FAIL %s :: %s" % [item.name, item.detail])
	print("SUMMARY passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)
