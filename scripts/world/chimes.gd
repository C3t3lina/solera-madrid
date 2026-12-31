class_name Chimes
extends Node3D
## El reloj de la plaza: esferas con la hora del juego, campana que la da y campanadas de Nochevieja.
## Se piden a HILO («que suenen las campanadas») y, si de verdad es 31 de diciembre o 1 de enero, salen solas a medianoche.

signal struck(count: int)

const FACE := 1.12

var windows: StandardMaterial3D
var strokes_left := 0
var count := 0
var party := false
var _gap := 0.0
var _last_hour := -1.0
var _hands: Array[Node3D] = []
var _faces: StandardMaterial3D
var _ball: Node3D
var _drop := 0.0
var _rockets := 0
var _rocket_wait := 0.0

static var _bell: AudioStreamWAV
static var _boom: AudioStreamWAV


func _ready() -> void:
	add_to_group("chimes")
	_faces = StandardMaterial3D.new()
	_faces.albedo_color = Color(0.95, 0.93, 0.86)
	_faces.roughness = 0.5
	_faces.emission_enabled = true
	_faces.emission = Color(1.0, 0.9, 0.7)
	var black := HomeKit.paint(Color(0.05, 0.05, 0.05), 0.5)
	for i in 4:
		var face := Node3D.new()
		face.rotation.y = PI * 0.5 * i
		add_child(face)
		var plate := Node3D.new()
		plate.position.z = 1.63
		face.add_child(plate)
		HomeKit.tube(plate, Vector3.ZERO, FACE + 0.12, FACE + 0.12, 0.08, black, Vector3(PI * 0.5, 0, 0))
		HomeKit.tube(plate, Vector3(0, 0, 0.03), FACE, FACE, 0.08, _faces, Vector3(PI * 0.5, 0, 0))
		for h in 12:
			var a := TAU * h / 12.0
			HomeKit.box(plate, Vector3(sin(a), cos(a), 0) * FACE * 0.86 + Vector3(0, 0, 0.075), Vector3(0.05, 0.2 if h % 3 == 0 else 0.12, 0.02), black, Vector3(0, 0, -a))
		for long: bool in [false, true]:
			var pivot := Node3D.new()
			pivot.position.z = 0.1 if long else 0.085
			plate.add_child(pivot)
			var reach := 0.92 if long else 0.6
			HomeKit.box(pivot, Vector3(0, reach * 0.42, 0), Vector3(0.05 if long else 0.08, reach, 0.015), black)
			pivot.set_meta("long", long)
			_hands.append(pivot)
	_ball = Node3D.new()
	_ball.position.y = 5.6
	add_child(_ball)
	var gold := HomeKit.paint(Color(0.9, 0.66, 0.25), 0.2, 0.9)
	var globe := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.34
	sphere.height = 0.68
	globe.mesh = sphere
	globe.material_override = gold
	_ball.add_child(globe)
	HomeKit.tube(self, Vector3(0, 5.0, 0), 0.04, 0.04, 2.2, gold)
	# Campana dentro del templete.
	HomeKit.tube(self, Vector3(0, 2.35, 0), 0.5, 0.26, 0.7, gold)


func _process(delta: float) -> void:
	var hour := GameClock.hour
	for hand in _hands:
		hand.rotation.z = -TAU * (fposmod(hour, 1.0) if bool(hand.get_meta("long")) else fposmod(hour, 12.0) / 12.0)
	_faces.emission_energy_multiplier = DayCycle.night_amount(hour) * 1.3
	if windows != null:
		windows.emission_energy_multiplier = DayCycle.night_amount(hour) * 0.9
	if _last_hour >= 0.0 and int(hour) != int(_last_hour) and absf(hour - _last_hour) < 0.5 or _last_hour > 23.5 and hour < 0.5:
		if strokes_left == 0:
			if int(hour) == 0 and is_new_year():
				begin()
			else:
				strokes_left = 12 if int(hour) % 12 == 0 else int(hour) % 12
				party = false
				count = 0
				_gap = 0.0
	_last_hour = hour
	_ring(delta)
	_drop = move_toward(_drop, 1.0 if party and strokes_left > 0 else 0.0, delta * (0.4 if party else 0.1))
	_ball.position.y = lerpf(5.6, 4.55, _drop)
	_fire(delta)


## Noche de verdad: 31 de diciembre o 1 de enero en el ordenador de quien juega.
static func is_new_year() -> bool:
	var today := Time.get_date_dict_from_system()
	return int(today.month) == 12 and int(today.day) == 31 or int(today.month) == 1 and int(today.day) == 1


## Las doce campanadas con cuenta en pantalla y fuegos al terminar.
func begin() -> void:
	party = true
	count = 0
	strokes_left = 12
	_gap = 3.5
	EventBus.toast_requested.emit(GameData.t("campanadas_ya"))


func busy() -> bool:
	return party and strokes_left > 0 or _rockets > 0


func _ring(delta: float) -> void:
	if strokes_left <= 0:
		return
	_gap -= delta
	if _gap > 0.0:
		return
	strokes_left -= 1
	count += 1
	_gap = 2.4 if party else 1.6
	_play(bell(), 6.0 if party else -8.0, 1.0, 190.0 if party else 70.0)
	struck.emit(count)
	if not party:
		return
	EventBus.toast_requested.emit(GameData.t("campanada") % count)
	if strokes_left == 0:
		_rockets = 26
		_rocket_wait = 2.2
		Needs.mood = minf(100.0, Needs.mood + 15.0)
		EventBus.toast_requested.emit(GameData.t("feliz_ano"))


func _fire(delta: float) -> void:
	if _rockets <= 0:
		return
	_rocket_wait -= delta
	if _rocket_wait > 0.0:
		return
	_rockets -= 1
	_rocket_wait = randf_range(0.35, 1.1)
	burst(global_position + Vector3(randf_range(-24, 24), randf_range(18, 34), randf_range(-20, 20)))


## Un cohete: esfera de chispas que caen, destello de color y estampido.
func burst(at: Vector3) -> void:
	var tint: Color = [Color(1.0, 0.25, 0.2), Color(1.0, 0.8, 0.3), Color(0.35, 0.8, 1.0), Color(0.5, 1.0, 0.45), Color(1.0, 0.45, 0.85)].pick_random()
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.98
	sparks.amount = 230
	sparks.lifetime = 2.3
	sparks.direction = Vector3.UP
	sparks.spread = 180.0
	sparks.initial_velocity_min = 11.0
	sparks.initial_velocity_max = 17.0
	sparks.damping_min = 4.0
	sparks.damping_max = 5.0
	sparks.gravity = Vector3(0, -3.0, 0)
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1.0))
	shrink.add_point(Vector2(0.6, 0.7))
	shrink.add_point(Vector2(1, 0.0))
	sparks.scale_amount_curve = shrink
	# Cada chispa es un trazo que apunta hacia donde vuela.
	sparks.particle_flag_align_y = true
	var dot := BoxMesh.new()
	dot.size = Vector3(0.09, 1.15, 0.09)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.disable_fog = true
	glow.albedo_color = Color(tint.r * 3.2, tint.g * 3.2, tint.b * 3.2)
	dot.material = glow
	sparks.mesh = dot
	add_child(sparks)
	sparks.global_position = at
	sparks.emitting = true
	sparks.finished.connect(sparks.queue_free)
	var flash := OmniLight3D.new()
	flash.light_color = tint
	flash.omni_range = 70.0
	flash.light_energy = 9.0
	add_child(flash)
	flash.global_position = at
	var fade := flash.create_tween()
	fade.tween_property(flash, "light_energy", 0.0, 1.3)
	fade.tween_callback(flash.queue_free)
	_play(boom(), 0.0, randf_range(0.85, 1.2), 220.0)


func _play(stream: AudioStream, volume: float, pitch: float, reach: float) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume
	player.pitch_scale = pitch
	player.max_distance = reach
	player.unit_size = 18.0
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


## Campana de bronce sintetizada: parciales inarmónicos que se apagan a distinto ritmo.
static func bell() -> AudioStreamWAV:
	if _bell == null:
		_bell = _bake(3.4, func(t: float) -> float:
			var out := 0.0
			for part: Array in [[0.5, 0.5, 0.9], [1.0, 0.8, 1.2], [1.19, 0.55, 1.7], [1.5, 0.35, 2.1], [2.0, 0.6, 2.4], [2.66, 0.3, 3.4], [4.1, 0.16, 6.0]]:
				out += sin(TAU * 294.0 * float(part[0]) * t) * float(part[1]) * exp(-t * float(part[2]))
			return out * 0.26 * minf(1.0, t * 400.0))
	return _bell


static func boom() -> AudioStreamWAV:
	if _boom == null:
		var noise := RandomNumberGenerator.new()
		noise.seed = 3
		var low := [0.0]
		_boom = _bake(1.6, func(t: float) -> float:
			low[0] = lerpf(low[0], noise.randf_range(-1.0, 1.0), 0.07)
			var crackle := noise.randf_range(-0.5, 0.5) * exp(-t * 2.5) if t > 0.35 and noise.randf() < 0.02 else 0.0
			return low[0] * 3.0 * exp(-t * 6.0) + crackle)
	return _boom


static func _bake(seconds: float, wave: Callable) -> AudioStreamWAV:
	var rate := 22050
	var total := int(rate * seconds)
	var data := PackedByteArray()
	data.resize(total * 2)
	for i in total:
		data.encode_s16(i * 2, int(clampf(wave.call(float(i) / rate), -1.0, 1.0) * 30000.0))
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = rate
	out.data = data
	return out
