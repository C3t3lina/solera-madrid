extends StaticBody3D

@export var character_id := ""

func _ready() -> void:
	add_to_group("politician")
	add_to_group("character")
	add_to_group("witness")
	collision_layer = Layers.CHARACTER
	collision_mask = 0
	var data := GameData.character(character_id)
	var height := float(data.get("height", 1.75))
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.1
	shape.shape = capsule
	shape.position = Vector3(0, height * 0.5, 0)
	add_child(shape)
	add_child(Humanoid.build(CharacterModels.dress(data.get("palette", {}), character_id), height))
	var label := Label3D.new()
	var name := str(data.get("display_name", ""))
	var title := str(data.get("title", ""))
	label.text = title if name == "" else "%s\n%s" % [name, title]
	label.position = Vector3(0, height + 0.42, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.pixel_size = 0.005
	label.modulate = Color(0.98, 0.94, 0.86)
	label.outline_size = 10
	label.outline_modulate = Color(0.1, 0.07, 0.05)
	add_child(label)
	set_meta("solera_ready", true)


func hurt(_amount: float, from: Vector3, _by_player: bool = true) -> void:
	# Los caricatos no mueren en esta versión: se apartan un paso y el delito ya lo cuenta el jugador.
	global_position += (global_position - from).normalized() * 0.4


func talk() -> void:
	if GameFlow.story.talk_to(character_id, self):
		return
	var reaction := Bonds.react(character_id, Wanted.level)
	if reaction == "refuse":
		EventBus.toast_requested.emit("No quiere tratar contigo.")
		return
	if reaction == "down":
		EventBus.toast_requested.emit("Se aparta. El trato baja.")
		return
	if reaction == "wait":
		EventBus.toast_requested.emit("Ahora no tiene más que decir.")
		return
	if reaction == "mend" and Bonds.refuses(character_id):
		EventBus.toast_requested.emit("El trato es demasiado bajo.")
		return
	var started := MissionManager.offer_from_giver(character_id)
	if started == "":
		var any_done := false
		for mission in GameData.missions:
			if str(mission.get("giver", "")) == character_id and MissionManager.status_of(str(mission.get("id", ""))) == "completed":
				any_done = true
		EventBus.toast_requested.emit(GameData.t("talk_done") if any_done else "El trato es demasiado bajo.")
		return
	var mission := GameData.mission(started)
	EventBus.toast_requested.emit(str(mission.get("briefing", mission.get("objective", ""))))
