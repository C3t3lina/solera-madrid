extends RefCounted
## Dirección artística: paleta pedida, perfil móvil, posprocesado y tarjeta de HILO.

const HEAVY := ["ssao", "ssil", "ssr", "sdfgi", "volumetric_fog"]


func run(tree: SceneTree) -> Array:
	var out: Array = []
	var palette: Dictionary = GameData.visual.get("palette", {})
	out.append(TestUtil.check("paleta_pedida", palette.get("tech") == "#00F0FF" and palette.get("danger") == "#FF003C" and palette.get("lamp") == "#D4A017" and palette.get("night") == "#0B1020", str(palette)))
	out.append(TestUtil.check("glow_umbral_alto", is_equal_approx(VisualStyle.num("light.glow_threshold"), 1.1)))
	out.append_array(_mobile())
	out.append_array(_heaven())
	out.append_array(_surfaces())
	out.append_array(_post(tree))
	out.append_array(_card(tree))
	out.append_array(_hud(tree))
	return out


## Cielo con nubes, modo Cine y aviso de que sobra potencia.
func _heaven() -> Array:
	var out: Array = []
	var night_script: GDScript = load("res://scripts/world/day_night.gd")
	var covers: Array = range(1, 15).map(func(day: int) -> float: return night_script.cloud_cover(day, 12.0, 0.0))
	out.append(TestUtil.check("cada_dia_sus_nubes", covers.min() >= 0.2 and covers.max() <= 0.65 and covers.max() - covers.min() > 0.1, str(covers)))
	out.append(TestUtil.check("con_lluvia_se_cierra", is_equal_approx(night_script.cloud_cover(3, 12.0, 1.0), 1.0)))
	var cine := GraphicsSettings.resolve("cine")
	var ultra := GraphicsSettings.resolve("ultra")
	out.append(TestUtil.check("cine_supera_a_ultra", int(cine.cloud_steps) > int(ultra.cloud_steps) and int(cine.lamp_shadows) > int(ultra.lamp_shadows) and int(cine.sdfgi_cascades) > int(ultra.sdfgi_cascades) and int(cine.detail) > int(ultra.detail)))
	out.append(TestUtil.check("movil_sin_nubes_caras", int(GraphicsSettings.resolve("mobile").cloud_steps) == 0))
	out.append(TestUtil.check("cine_es_el_tope", Smoothness.higher_than("ultra") == "cine" and Smoothness.higher_than("cine") == "" and Smoothness.lower_than("cine") == "ultra"))
	var told: Array = []
	var listen := func(text: String) -> void: told.append(text)
	EventBus.toast_requested.connect(listen)
	var watch := Smoothness.new()
	var before := GraphicsSettings.preset_id
	GraphicsSettings.preset_id = "alto"
	for _i in 100:
		watch.note_second(120.0)
	EventBus.toast_requested.disconnect(listen)
	out.append(TestUtil.check("avisa_una_vez_si_sobra_potencia", told.size() == 1 and str(told[0]).contains("Ultra") and GraphicsSettings.preset_id == "alto", str(told)))
	GraphicsSettings.preset_id = before
	watch.free()
	return out


## Cantos matados y materiales con desgaste.
func _surfaces() -> Array:
	var out: Array = []
	var size := Vector3(1.0, 2.0, 0.5)
	var block := Mason._block(size)
	var faces := block.get_faces()
	var inward := 0
	for i in range(0, faces.size(), 3):
		var out_way := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i])
		if out_way.length() > 0.0000001 and out_way.dot(faces[i] + faces[i + 1] + faces[i + 2]) > 0.0:
			inward += 1
	out.append(TestUtil.check("canto_matado", block.get_aabb().size.is_equal_approx(size) and faces.size() / 3 == 44 and inward == 0, "%s %d %d" % [str(block.get_aabb().size), faces.size() / 3, inward]))
	out.append(TestUtil.check("lo_fino_sigue_simple", Mason._block(Vector3(1, 1, 0.02)).get_faces().size() / 3 == 12))
	out.append(TestUtil.check("material_con_desgaste", Surface.make("cal", Color.WHITE) == Surface.make("cal", Color.WHITE) and Surface.KINDS.values().all(func(spec: Array) -> bool: return spec.size() == 11 and ResourceLoader.exists("res://assets/textures/%s/normal.jpg" % spec[0]))))
	return out


func _mobile() -> Array:
	var out: Array = []
	for id: String in ["mobile", "alto", "ultra"]:
		var safe: Dictionary = GraphicsSettings.adapt(GraphicsSettings.resolve(id), true)
		var clean := true
		for key: String in HEAVY:
			clean = clean and not bool(safe.get(key, true))
		clean = clean and str(safe.get("aa")) != "taa" and str(safe.get("fsr")) == "off"
		out.append(TestUtil.check("movil_sin_efectos_pesados_" + id, clean, str(safe)))
	var ultra: Dictionary = GraphicsSettings.adapt(GraphicsSettings.resolve("ultra"), false)
	out.append(TestUtil.check("escritorio_conserva_efectos", bool(ultra.get("ssao")) and bool(ultra.get("ssr")) and bool(ultra.get("volumetric_fog"))))
	return out


func _post(tree: SceneTree) -> Array:
	var out: Array = []
	var post: CanvasLayer = load("res://scripts/world/post_process.gd").new()
	tree.root.add_child(post)
	var veil := post.get_node("Velo") as ColorRect
	var material := veil.material as ShaderMaterial
	post.step(0.01, false)
	out.append(TestUtil.check("post_apagado_sin_hilo", float(material.get_shader_parameter("hilo_active")) == 0.0))
	post.step(0.05, true)
	var middle := float(material.get_shader_parameter("hilo_active"))
	post.step(5.0, true)
	out.append(TestUtil.check("post_sube_con_hilo", middle > 0.0 and middle < 1.0 and float(material.get_shader_parameter("hilo_active")) == 1.0, str(middle)))
	post.step(5.0, false)
	out.append(TestUtil.check("post_vuelve_a_cero", float(material.get_shader_parameter("hilo_active")) == 0.0))
	out.append(TestUtil.check("post_no_tapa_clics_ni_hud", veil.mouse_filter == Control.MOUSE_FILTER_IGNORE and post.layer < 10))
	post.free()
	return out


func _card(tree: SceneTree) -> Array:
	var out: Array = []
	Hilo.reset()
	var actor := Node3D.new()
	tree.root.add_child(actor)
	var node := Node3D.new()
	node.add_to_group("hack_node")
	node.set_meta("kind", "cruce")
	node.set_meta("label", "Semáforo")
	tree.root.add_child(node)
	node.global_position = Vector3(0, 0, -8)
	Hilo.refresh_aim(actor)
	out.append(TestUtil.check("tarjeta_sabe_donde_esta_el_nudo", Hilo.aim_kind == "cruce" and Hilo.aim_at.is_equal_approx(node.global_position), str(Hilo.aim_at)))
	var card: GDScript = load("res://scripts/ui/hilo_link.gd")
	out.append(TestUtil.check("tarjeta_lista", str(card.body_text()).contains("E  Ejecutar"), card.body_text()))
	Hilo.charge = 0.0
	out.append(TestUtil.check("tarjeta_sin_carga", card.block_reason("cruce") == "Sin carga"))
	Hilo.aim_kind = "ficha"
	Hilo.aim_id = 7
	Hilo.profile_id = 9
	Hilo.profile_text = "Otra persona"
	Hilo.profile_until = Hilo.now + 5.0
	out.append(TestUtil.check("tarjeta_no_mezcla_fichas", card.body_text() != "Otra persona"))
	Hilo.profile_id = 7
	out.append(TestUtil.check("tarjeta_ensena_su_ficha", card.body_text() == "Otra persona"))
	node.free()
	Hilo.refresh_aim(actor)
	out.append(TestUtil.check("sin_objeto_no_hay_tarjeta", Hilo.aim_kind == "" and Hilo.aim_id == 0))
	actor.free()
	Hilo.reset()
	return out


func _hud(tree: SceneTree) -> Array:
	var hud: CanvasLayer = load("res://scenes/ui/hud.tscn").instantiate()
	tree.root.add_child(hud)
	var map: Control = hud.minimap
	var wide := map.offset_right - map.offset_left > map.offset_bottom - map.offset_top
	var out: Array = [
		TestUtil.check("minimapa_rectangular_y_recortado", wide and map.clip_contents),
		TestUtil.check("enlace_hilo_ocupa_la_pantalla", hud.hilo_link.size.x > 0.0 and hud.hilo_link.size.y > 0.0, str(hud.hilo_link.size)),
		TestUtil.check("cuatro_barras_de_jornada", hud.needs_bars.size() == 4),
	]
	hud.free()
	return out
