extends Node
## Ambiente según la hora y el barrio. Los bucles son audio generado para Solera.

var beds: Dictionary = {}

func _ready() -> void:
	for key in ["traffic", "crowd", "birds", "metro"]:
		var stream: AudioStream = Sound.get(key)
		if stream == null:
			continue
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = -40.0
		player.bus = "Master"
		add_child(player)
		player.play()
		beds[key] = player


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var district := CityLayout.district_at(GameData.city, player.global_position.x, player.global_position.z)
	var mix := _mix(str(district.get("id", "")), GameClock.hour, player.global_position.y, str(player.get("mode")))
	for key in beds:
		var node: AudioStreamPlayer = beds[key]
		var amount := float(mix.get(key, 0.0))
		if Sound.music.has_music():
			amount *= float((GameData.music.get("beds_with_music", {}) as Dictionary).get(key, 1.0))
		node.volume_db = lerpf(-38.0, -8.0, clampf(amount, 0.0, 1.0)) if amount > 0.0 else -80.0


func _mix(district: String, hour: float, height: float, mode: String) -> Dictionary:
	var night := DayCycle.night_amount(hour)
	var traffic := 0.28
	var crowd := 0.22
	var birds := 0.08
	var metro := 0.0
	if district == "avenida" or district == "glorieta" or district == "ronda_norte" or district == "ronda_sur":
		traffic = 0.82
		crowd = 0.38
	elif district == "casco":
		traffic = 0.18
		crowd = 0.7
		birds = 0.12
	elif district == "dehesa" or district == "parque":
		traffic = 0.06
		crowd = 0.12
		birds = 0.9
	elif district == "plaza":
		traffic = 0.3
		crowd = 0.62
	if night > 0.45:
		birds = 0.0
		crowd *= 0.28
		traffic *= 0.4
	if height < -3.0 or (mode == "transit" and height < -2.0):
		metro = 0.92
		traffic = 0.04
		birds = 0.0
		crowd = 0.08
	return {"traffic": traffic, "crowd": crowd, "birds": birds, "metro": metro}
