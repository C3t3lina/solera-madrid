extends Node
## Capturas de las aceras y la hierba: avenida, esquina, cruce desde arriba, plaza y glorieta.
## Uso: godot --path . res://tools/capture_fase17.tscn -- <carpeta> <preset>

const VIEWS := {
	"1_avenida": [Vector3(-66, 1.9, 13.4), Vector3(-40, 0.6, 12.6)],
	"2_esquina": [Vector3(30, 2.4, 19), Vector3(38, 0.0, 8)],
	"3_cruce": [Vector3(40, 34, 26), Vector3(40, 0, 0)],
	"4_calle": [Vector3(-70.5, 1.8, -20), Vector3(-73.5, 0.4, -40)],
	"5_cebra": [Vector3(-38, 3.2, 15), Vector3(-29, 0.0, 2)],
	"6_glorieta": [Vector3(118, 9, 22), Vector3(134, 0, 8)],
	"8_parque": [Vector3(-14, 1.7, -96), Vector3(-6, 0.7, -112)],
	"9_dehesa": [Vector3(60, 1.8, 171), Vector3(72, 0.8, 150)],
	"7_plaza": [Vector3(-60, 9, 38), Vector3(-80, 0, 14)],
}

var folder := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	Engine.set_meta("solera_capture", true)
	GraphicsSettings.settings_path = "user://capturas_graficos.cfg"
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	add_child(city)
	await get_tree().process_frame
	GraphicsSettings.apply_preset(args[1])
	GameFlow.story.begin_free()
	GameClock.set_hour(10.5)
	for layer in find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var camera := Camera3D.new()
	camera.fov = 62.0
	add_child(camera)
	for title: String in VIEWS:
		camera.look_at_from_position(VIEWS[title][0], VIEWS[title][1])
		camera.make_current()
		for _i in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, title])
		print("captura ", title)
	get_tree().quit()
