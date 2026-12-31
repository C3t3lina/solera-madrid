extends RefCounted

func run(_tree: SceneTree) -> Array:
	var out: Array = []
	out.append(TestUtil.check("dificultad_es_dura", GameData.num("player.max_health") <= 70.0 and GameData.integer("player.pistol_reserve") <= 18 and GameData.num("economy.death_loss_ratio") >= 0.4, "salud=%s reserva=%s" % [GameData.num("player.max_health"), GameData.integer("player.pistol_reserve")]))
	out.append(TestUtil.check("policia_agresiva_en_config", GameData.integer("wanted.police_spawn_min_level") <= 2 and GameData.num("wanted.police_run_speed") > GameData.num("player.run_speed")))
	var regional: Dictionary = GameData.character("regional_president")
	var national: Dictionary = GameData.character("national_president")
	out.append(TestUtil.check("dos_caricatos", regional.get("title") == "Presidenta de la Meseta" and national.get("title") == "Canciller"))
	out.append(TestUtil.check("nombres_solo_en_fichero", _names_only_in_character_file(), "un nombre propio aparece fuera de characters.json"))
	out.append(TestUtil.check("ciudad_sin_marcas_ajenas", not _banned_in_city()))
	var labels := GraphicsSettings.preset_labels()
	out.append(TestUtil.check("presets_graficos", labels.size() == 5 and labels[0] == "Bajo" and labels[3] == "Ultra" and labels[4] == "Cine"))
	var ultra := GraphicsSettings.resolve("ultra")
	var bajo := GraphicsSettings.resolve("bajo")
	out.append(TestUtil.check("ultra_mas_efectos_que_bajo", bool(ultra.get("ssao")) and bool(ultra.get("ssil")) and bool(ultra.get("ssr")) and bool(ultra.get("sdfgi")) and bool(ultra.get("glow")) and bool(ultra.get("volumetric_fog")) and str(ultra.get("aa")) == "taa" and not bool(bajo.get("ssao")) and not bool(bajo.get("ssil")) and not bool(bajo.get("sdfgi")) and not bool(bajo.get("volumetric_fog")) and str(bajo.get("aa")) == "off" and str(bajo.get("fsr")) == "fsr1"))
	out.append(TestUtil.check("horario_mediodia", ScheduleBook.activity_at(GameData.schedule("peaton_centro"), 12.0) == "work"))
	out.append(TestUtil.check("horario_comida", ScheduleBook.activity_at(GameData.schedule("peaton_centro"), 15.0) == "eat"))
	out.append(TestUtil.check("horario_tarde", ScheduleBook.activity_at(GameData.schedule("peaton_centro"), 16.5) == "wander"))
	out.append(TestUtil.check("horario_noche", ScheduleBook.activity_at(GameData.schedule("peaton_centro"), 23.0) == "idle_home"))
	out.append(TestUtil.check("horario_madrugada", ScheduleBook.activity_at(GameData.schedule("peaton_centro"), 3.0) == "idle_home"))
	out.append(TestUtil.check("input_interactuar", InputMap.has_action("interact") and InputMap.has_action("pause")))
	var marker_ids: Array = []
	for marker in GameData.city.get("markers", []):
		marker_ids.append(str(marker.get("id", "")))
	out.append(TestUtil.check("bucle_tiene_piso_bar_y_archivo", marker_ids.has("piso") and marker_ids.has("bar") and marker_ids.has("turno") and marker_ids.has("enseres"), str(marker_ids)))
	out.append(TestUtil.check("sin_cargos_reales", _no_real_offices(), "vuelve un cargo o una marca retirados"))
	return out


func _no_real_offices() -> bool:
	var banned := [
		"Presidenta de la Comunidad",
		"Presidente del Gobierno",
		"Hispano Meseta",
		"Hispano-Suiza",
		"com.solera.ciudad",
	]
	var files := _files("res://scripts") + _files("res://data")
	files.append("res://README.md")
	files.append("res://export_presets.cfg")
	files.append("res://CREDITS.md")
	for path in files:
		if not FileAccess.file_exists(path):
			continue
		var text := FileAccess.get_file_as_string(path)
		for phrase in banned:
			if phrase in text:
				print("cargo prohibido ", phrase, " en ", path)
				return false
	return true


func _names_only_in_character_file() -> bool:
	var banned := ["Amalia", "Teodoro", "Vesper", "Llanos"]
	var files := _files("res://scripts") + _files("res://data")
	for path in files:
		if path.ends_with("characters.json"):
			continue
		var text := FileAccess.get_file_as_string(path)
		for word in banned:
			if word in text:
				print("nombre fuera de sitio ", word, " en ", path)
				return false
	return true


func _banned_in_city() -> bool:
	var text := FileAccess.get_file_as_string("res://data/city_layout.json")
	for word in ["Gran Vía", "Los Santos", "Rockstar", "Puerta del Sol"]:
		if word in text:
			return true
	return false


func _files(root: String) -> Array:
	var found: Array = []
	_walk(root, found)
	return found


func _walk(dir_path: String, found: Array) -> void:
	var directory := DirAccess.open(dir_path)
	if directory == null:
		return
	directory.list_dir_begin()
	var name := directory.get_next()
	while name != "":
		if name == "." or name == "..":
			name = directory.get_next()
			continue
		var path := dir_path.path_join(name)
		if directory.current_is_dir():
			_walk(path, found)
		elif name.ends_with(".gd") or name.ends_with(".json"):
			found.append(path)
		name = directory.get_next()
