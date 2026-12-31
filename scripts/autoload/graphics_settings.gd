extends Node
## Presets Bajo/Medio/Alto/Ultra/Cine y ajustes sueltos. Se aplican al viewport y al entorno.

var current: Dictionary = {}
var preset_id: String = "alto"
## Brillo a gusto de quien juega. No cambia el perfil de gráficos.
var brightness := 1.0
var settings_path: String = "user://solera_graphics.cfg"

func _ready() -> void:
	preset_id = str(GameData.graphics.get("default", "alto"))
	if OS.has_feature("mobile"):
		preset_id = "mobile"
	current = resolve(preset_id)
	_load_user_overrides()


func preset_ids() -> Array:
	return ["bajo", "medio", "alto", "ultra", "cine"]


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


## El renderizador Mobile no tiene estos efectos: se apagan aunque el ajuste guardado los pida.
static func adapt(settings: Dictionary, mobile_renderer: bool) -> Dictionary:
	if not mobile_renderer:
		return settings
	var safe := settings.duplicate(true)
	for key: String in ["ssao", "ssil", "ssr", "sdfgi", "volumetric_fog"]:
		safe[key] = false
	if str(safe.get("aa", "off")) == "taa":
		safe["aa"] = "fxaa"
	if str(safe.get("fsr", "off")) != "off":
		safe["fsr"] = "off" # Ni FSR ni MetalFX temporal: escalado bilineal.
	return safe


func _effective() -> Dictionary:
	return adapt(current, RenderingServer.get_current_rendering_method() == "mobile")


func apply_preset(id: String, keep: bool = true) -> void:
	preset_id = id
	current = resolve(id)
	apply_current()
	if keep:
		_save_user_overrides()


func set_override(key: String, value) -> void:
	current[key] = value
	preset_id = "custom"
	apply_current()
	_save_user_overrides()


func set_brightness(value: float) -> void:
	brightness = value
	_save_user_overrides()


func apply_current() -> void:
	if not is_inside_tree():
		return
	if DisplayServer.get_name() == "headless":
		return
	var viewport := get_viewport()
	_apply_viewport(viewport)
	_apply_detail(int(_effective().get("detail", 2)), viewport)
	var env_node := get_tree().get_first_node_in_group("world_environment")
	if env_node is WorldEnvironment:
		_apply_environment(env_node)
	var sun := get_tree().get_first_node_in_group("sun")
	if sun is DirectionalLight3D:
		_apply_sun(sun)


func _apply_viewport(viewport: Viewport) -> void:
	var active := _effective()
	var scale := clampf(float(active.get("scale", 1.0)), 0.5, 1.0)
	viewport.scaling_3d_scale = scale
	viewport.scaling_3d_mode = _scaling_mode(str(active.get("fsr", "off")))
	viewport.use_debanding = bool(active.get("ssao", false))
	match str(active.get("aa", "off")):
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


## Finura de sombras, luz indirecta y mallas. 0 es Bajo y 4 es Cine.
func _apply_detail(detail: int, viewport: Viewport) -> void:
	var soft := clampi(detail + 1, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(soft)
	RenderingServer.directional_shadow_atlas_set_size(8192 if detail >= 4 else 4096, true)
	viewport.positional_shadow_atlas_size = 0 if detail < 3 else (8192 if detail >= 4 else 4096)
	viewport.mesh_lod_threshold = [4.0, 2.0, 1.0, 1.0, 0.5][clampi(detail, 0, 4)]
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	var best := detail >= 4
	RenderingServer.gi_set_use_half_resolution(not best)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if best else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, not best, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_HIGH if best else RenderingServer.ENV_SSIL_QUALITY_MEDIUM, not best, 0.5, 4, 50.0, 300.0)
	RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_64 if best else RenderingServer.ENV_SDFGI_RAY_COUNT_16)
	RenderingServer.environment_set_volumetric_fog_volume_size(128 if best else 64, 96 if best else 64)
	RenderingServer.sub_surface_scattering_set_quality(RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_HIGH if best else RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM)


func _apply_environment(env_node: WorldEnvironment) -> void:
	var env := env_node.environment
	if env == null:
		return
	var active := _effective()
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if str(active.get("tonemap", "agx")) == "agx" else Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(active.get("exposure", 1.0))
	env.ssao_enabled = bool(active.get("ssao", false))
	env.ssao_radius = float(active.get("ssao_radius", 1.2))
	env.ssao_intensity = float(active.get("ssao_intensity", 1.0))
	env.ssao_power = 1.4
	env.ssao_light_affect = 0.35
	env.ssil_enabled = bool(active.get("ssil", false))
	env.ssil_radius = float(active.get("ssil_radius", 3.5))
	env.ssil_intensity = float(active.get("ssil_intensity", 0.35))
	env.ssr_enabled = bool(active.get("ssr", false))
	env.ssr_max_steps = int(active.get("ssr_steps", 32))
	env.ssr_fade_in = 0.08
	env.ssr_fade_out = 1.6
	env.glow_enabled = bool(active.get("glow", false))
	env.glow_intensity = float(active.get("glow_intensity", 0.3))
	env.glow_bloom = float(active.get("glow_bloom", 0.08))
	env.glow_hdr_threshold = VisualStyle.num("light.glow_threshold", 1.1)
	env.glow_hdr_scale = 1.1
	env.volumetric_fog_enabled = bool(active.get("volumetric_fog", false))
	var fog := float(active.get("fog_density", 0.004))
	env.volumetric_fog_density = fog
	env.volumetric_fog_albedo = Color(0.74, 0.68, 0.58)
	env.volumetric_fog_length = 128.0
	env.volumetric_fog_ambient_inject = 0.28
	env.volumetric_fog_gi_inject = 0.55 if bool(active.get("sdfgi", false)) else 0.0
	env.set_meta("fog_density_base", fog)
	env.sdfgi_enabled = bool(active.get("sdfgi", false))
	env.sdfgi_cascades = int(active.get("sdfgi_cascades", 4))
	# Con celdas de medio metro la luz no entraba al pie de los muros y las caras en sombra salían negras.
	env.sdfgi_min_cell_size = 0.2
	env.sdfgi_use_occlusion = true
	env.sdfgi_energy = float(active.get("sdfgi_energy", 1.0))
	env.sdfgi_bounce_feedback = 0.45
	env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY


func _scaling_mode(requested: String) -> int:
	# MetalFX solo existe como escalado real en macOS. En el resto, FSR2.
	if requested == "fsr2" and OS.get_name() == "macOS":
		return Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	match requested:
		"fsr1":
			return Viewport.SCALING_3D_MODE_FSR
		"fsr2":
			return Viewport.SCALING_3D_MODE_FSR2
		"metalfx":
			return Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
		_:
			return Viewport.SCALING_3D_MODE_BILINEAR


func _apply_sun(sun: DirectionalLight3D) -> void:
	var quality := str(current.get("shadows", "alto"))
	if quality == "off":
		sun.shadow_enabled = false
		return
	sun.shadow_enabled = true
	sun.shadow_opacity = VisualStyle.num("light.shadow_opacity", 0.78)
	sun.light_indirect_energy = 1.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = float(current.get("shadow_distance", 120))
	# En Cine la sombra es nítida junto al objeto y se difumina al alejarse, como la del sol.
	sun.light_angular_distance = 0.6 if quality == "cine" else 0.0
	match quality:
		"medio":
			sun.shadow_blur = 1.4
			sun.directional_shadow_blend_splits = true
		"ultra", "cine":
			sun.shadow_blur = 0.6
			sun.directional_shadow_blend_splits = true
		_:
			sun.shadow_blur = 1.0
			sun.directional_shadow_blend_splits = true


func _load_user_overrides() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return
	brightness = clampf(float(cfg.get_value("graphics", "brightness", 1.0)), 0.5, 1.4)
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
	cfg.set_value("graphics", "brightness", brightness)
	cfg.save(settings_path)
