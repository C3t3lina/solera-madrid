extends Node
## Presets Bajo/Medio/Alto/Ultra y ajustes sueltos. Se aplican al viewport y al entorno.

var current: Dictionary = {}
var preset_id: String = "alto"
var settings_path: String = "user://solera_graphics.cfg"

func _ready() -> void:
	preset_id = str(GameData.graphics.get("default", "alto"))
	current = resolve(preset_id)
	_load_user_overrides()


func preset_ids() -> Array:
	return ["bajo", "medio", "alto", "ultra"]


func preset_labels() -> PackedStringArray:
	var labels := PackedStringArray()
	for id in preset_ids():
		labels.append(str(resolve(id).get("label", id)))
	return labels


func resolve(id: String) -> Dictionary:
	var presets: Dictionary = GameData.graphics.get("presets", {})
	var base: Dictionary = presets.get(id, presets.get("alto", {})).duplicate(true)
	base["id"] = id
	return base


func apply_preset(id: String) -> void:
	preset_id = id
	current = resolve(id)
	apply_current()
	_save_user_overrides()


func set_override(key: String, value) -> void:
	current[key] = value
	preset_id = "custom"
	apply_current()
	_save_user_overrides()


func apply_current() -> void:
	if not is_inside_tree():
		return
	if DisplayServer.get_name() == "headless":
		return
	var viewport := get_viewport()
	_apply_viewport(viewport)
	var env_node := get_tree().get_first_node_in_group("world_environment")
	if env_node is WorldEnvironment:
		_apply_environment(env_node)
	var sun := get_tree().get_first_node_in_group("sun")
	if sun is DirectionalLight3D:
		_apply_sun(sun)


func _apply_viewport(viewport: Viewport) -> void:
	var scale := clampf(float(current.get("scale", 1.0)), 0.5, 1.0)
	viewport.scaling_3d_scale = scale
	match str(current.get("fsr", "off")):
		"fsr1":
			viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		"fsr2":
			viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		_:
			viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	match str(current.get("aa", "off")):
		"fxaa":
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			viewport.use_taa = false
		"taa":
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			viewport.use_taa = true
		"msaa4":
			viewport.msaa_3d = Viewport.MSAA_4X
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			viewport.use_taa = false
		_:
			viewport.msaa_3d = Viewport.MSAA_DISABLED
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			viewport.use_taa = false


func _apply_environment(env_node: WorldEnvironment) -> void:
	var env := env_node.environment
	if env == null:
		return
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if str(current.get("tonemap", "agx")) == "agx" else Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(current.get("exposure", 1.0))
	env.ssao_enabled = bool(current.get("ssao", false))
	env.ssao_radius = float(current.get("ssao_radius", 1.2))
	env.ssao_intensity = float(current.get("ssao_intensity", 1.4))
	env.ssil_enabled = bool(current.get("ssil", false))
	env.ssr_enabled = bool(current.get("ssr", false))
	env.ssr_max_steps = int(current.get("ssr_steps", 32))
	env.glow_enabled = bool(current.get("glow", false))
	env.volumetric_fog_enabled = bool(current.get("volumetric_fog", false))
	var fog := float(current.get("fog_density", 0.006))
	env.volumetric_fog_density = fog
	env.set_meta("fog_density_base", fog)
	env.sdfgi_enabled = bool(current.get("sdfgi", false))
	env.sdfgi_cascades = int(current.get("sdfgi_cascades", 4))
	env.sdfgi_min_cell_size = 0.45
	env.sdfgi_use_occlusion = true


func _apply_sun(sun: DirectionalLight3D) -> void:
	var quality := str(current.get("shadows", "alto"))
	if quality == "off":
		sun.shadow_enabled = false
		return
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.78
	sun.light_indirect_energy = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = float(current.get("shadow_distance", 120))
	match quality:
		"medio":
			sun.shadow_blur = 1.4
			sun.directional_shadow_blend_splits = true
		"ultra":
			sun.shadow_blur = 0.6
			sun.directional_shadow_blend_splits = true
		_:
			sun.shadow_blur = 1.0
			sun.directional_shadow_blend_splits = true


func _load_user_overrides() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return
	preset_id = str(cfg.get_value("graphics", "preset", preset_id))
	if preset_id == "custom":
		var stored = cfg.get_value("graphics", "current", {})
		if typeof(stored) == TYPE_DICTIONARY:
			current = stored
	elif GameData.graphics.get("presets", {}).has(preset_id):
		current = resolve(preset_id)


func _save_user_overrides() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "preset", preset_id)
	cfg.set_value("graphics", "current", current)
	cfg.save(settings_path)
