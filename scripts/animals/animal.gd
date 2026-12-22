class_name Animal
extends CharacterBody3D
## Base de la fauna urbana. Se comporta sin modelo; solo se coloca en la ciudad con uno válido.

enum State { IDLE, FORAGE, WALK, FLEE, MOB, PET }

@export var species := "paloma"

var state := State.IDLE
var home := Vector3.ZERO
var _data: Dictionary = {}
var _left := 1.0
var _goal := Vector3.ZERO
var _threat := Vector3.ZERO
var _player_anim: AnimationPlayer
var _origin := Vector3.INF
var _bite_wait := 0.0
## Invitado por HILO: no se asusta del jugador mientras dure la calma y se marcha al cumplir su tiempo.
var _calm := 0.0
var _stay := INF
var _friend: Node3D
var _mood_at := -INF


static func data_for(id: String) -> Dictionary:
	return (GameData.animals.get("species", {}) as Dictionary).get(id, {})


## Mismo criterio que las personas: sin licencia, autor y fuente no hay modelo.
static func can_spawn(id: String) -> bool:
	var data := data_for(id)
	for key: String in ["license", "author", "source"]:
		if str(data.get(key, "")) == "":
			return false
	return str(data.license) in (GameData.character_models.get("allowed_licenses", []) as Array) and ResourceLoader.exists(str(data.get("model", "")))


func _ready() -> void:
	add_to_group("animal")
	_data = data_for(species)
	home = global_position
	collision_layer = 0
	collision_mask = Layers.WORLD | Layers.WALKWAY
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.12
	shape.shape = ball
	shape.position = Vector3.UP * 0.12
	add_child(shape)
	if can_spawn(species):
		var model := (load(str(_data.model)) as PackedScene).instantiate()
		add_child(model)
		_paint(model)
		_player_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _player_anim == null and str(_data.get("gait", "")) != "":
			_player_anim = AnimalGait.attach(model, str(_data.model), str(_data.gait))
		if _player_anim != null:
			for clip: String in (_data.get("clips", {}) as Dictionary).values():
				if _player_anim.has_animation(clip):
					_player_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	EventBus.gunshot.connect(startle)
	_enter(State.IDLE)


## Susto por ruido. En una bandada se contagia una sola vez, sin eco.
func startle(at: Vector3) -> void:
	if state != State.MOB and global_position.distance_to(at) <= float(_data.get("noise_radius", 20.0)):
		_flee(at, true)


## El importador no siempre activa el color por vértice, y sin él el pelaje sale blanco.
static func _paint(model: Node) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh as ArrayMesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var material := mesh.surface_get_material(i) as BaseMaterial3D
			if material != null and mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
				material.vertex_color_use_as_albedo = true


## HILO los lanza contra el jugador. Al acabar huyen y vuelven a su sitio.
func mob(from: Vector3) -> void:
	if _origin == Vector3.INF:
		_origin = home
	if from != Vector3.INF:
		global_position = from
	_enter(State.MOB)


## Llamado por HILO: pasea cerca sin espantarse.
func gather(at: Vector3) -> void:
	global_position = at
	home = at
	_calm = float(GameData.dig(GameData.director, "effects.gather_calm_seconds"))
	_enter(State.FORAGE)


## Los que HILO añade son de paso. Se van solos para no llenar la ciudad.
func visit(at: Vector3) -> void:
	gather(at)
	add_to_group("animal_guest")
	_stay = float(GameData.dig(GameData.director, "effects.gather_stay_seconds")) * randf_range(0.8, 1.2)


static func pet_rule(key: String) -> float:
	return float(GameData.dig(GameData.animals, "pet." + key))


## Se deja tocar si es de los que se acarician y no está huyendo.
func can_pet() -> bool:
	return not (_data.get("pet", {}) as Dictionary).is_empty() and state != State.FLEE and state != State.MOB


## Se queda quieto, mira a quien lo acaricia y agradece. Devuelve el ánimo que da: el mimo seguido no suma.
func pet(friend: Node3D) -> float:
	var likes: Dictionary = _data.get("pet", {})
	_friend = friend
	_calm = pet_rule("seconds") + 6.0
	_enter(State.PET)
	if _player_anim != null:
		_player_anim.speed_scale = float(likes.get("clip_rate", 1.0))
	if str(likes.get("sound", "")) == "purr":
		Sound.play_purr(global_position)
	var now := float(Time.get_ticks_msec()) / 1000.0
	if now - _mood_at < pet_rule("rest_seconds"):
		return 0.0
	_mood_at = now
	return pet_rule("mood")


func pet_toast() -> String:
	return str((_data.get("pet", {}) as Dictionary).get("toast", ""))


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	_left -= delta
	_calm = maxf(0.0, _calm - delta)
	_stay -= delta
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if _stay <= 0.0 and state != State.MOB and (player == null or player.global_position.distance_to(global_position) > 18.0):
		queue_free()
		return
	var shy := float(_data.get("startle_radius", 0.0))
	if state != State.FLEE and state != State.MOB and player != null and shy > 0.0 and _calm <= 0.0 and player.global_position.distance_to(global_position) < shy and not _trusts(player):
		_flee(player.global_position, true)
	var wish := Vector3.ZERO
	match state:
		State.WALK:
			var to := _goal - global_position
			to.y = 0.0
			if to.length() < 0.25:
				_left = 0.0
			else:
				wish = to.normalized() * float(_data.get("walk_speed", 1.0))
		State.FLEE:
			var away := global_position - _threat
			away.y = 0.0
			wish = (away.normalized() if away.length() > 0.05 else Vector3.RIGHT) * float(_data.get("flee_speed", 6.0))
		State.MOB:
			wish = _chase(player, delta)
		State.PET:
			if is_instance_valid(_friend):
				var toward := _friend.global_position - global_position
				rotation.y = lerp_angle(rotation.y, atan2(toward.x, toward.z), minf(1.0, delta * 5.0))
	var flying := bool(_data.get("flies", false)) and state == State.FLEE
	velocity.x = wish.x
	velocity.z = wish.z
	if flying:
		velocity.y = float(_data.get("climb_speed", 3.0))
	elif state == State.MOB and bool(_data.get("flies", false)) and player != null:
		velocity.y = (player.global_position.y + 1.3 - global_position.y) * 3.0
	elif is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
	move_and_slide()
	if wish.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(wish.x, wish.z), minf(1.0, delta * 8.0))
	if _left <= 0.0:
		_next()


## A un gato se llega andando. Si corres hacia él, se va.
func _trusts(player: Node3D) -> bool:
	var pace: Variant = player.get("velocity")
	return can_pet() and pace is Vector3 and Vector2(pace.x, pace.z).length() < pet_rule("trust_speed")


func _chase(player: Node3D, delta: float) -> Vector3:
	if player == null:
		return Vector3.ZERO
	var rules: Dictionary = GameData.director.get("effects", {})
	var to := player.global_position - global_position
	to.y = 0.0
	_bite_wait -= delta
	if to.length() > float(rules.get("mob_bite_reach", 1.3)):
		return to.normalized() * float(rules.get("mob_speed", 5.0))
	# Es una anomalía cómica: araña, pero nunca remata.
	if _bite_wait <= 0.0 and float(player.get("health")) > float(rules.get("mob_floor_health", 8.0)):
		_bite_wait = float(rules.get("mob_bite_seconds", 1.0))
		player.call("apply_damage", float(rules.get("mob_bite", 1.0)))
	return Vector3.ZERO


func _next() -> void:
	if state == State.MOB:
		var player := get_tree().get_first_node_in_group("player") as Node3D
		_flee(player.global_position if player != null else global_position, false)
		return
	if state == State.FLEE and _origin != Vector3.INF:
		global_position = _origin
		home = _origin
		_origin = Vector3.INF
		_enter(State.IDLE)
		return
	if state == State.FLEE:
		# Donde se posa pasa a ser su sitio: no vuelve corriendo al peligro.
		home = Vector3(global_position.x, home.y, global_position.z)
		_enter(State.IDLE)
		return
	_enter([State.IDLE, State.FORAGE, State.WALK].pick_random())


func _flee(at: Vector3, spread: bool) -> void:
	var fresh := state != State.FLEE
	_threat = at
	_enter(State.FLEE)
	var radius := float(_data.get("flock_radius", 0.0))
	if not spread or not fresh or radius <= 0.0:
		return
	for node in get_tree().get_nodes_in_group("animal"):
		var other := node as Animal
		if other != self and other.species == species and other.state != State.FLEE and other.state != State.MOB and other._calm <= 0.0 and other.global_position.distance_to(global_position) <= radius:
			other._flee(at, false)


func _enter(next: State) -> void:
	state = next
	if _player_anim != null:
		_player_anim.speed_scale = 1.0
	match next:
		State.IDLE:
			_left = _span("idle_seconds")
		State.FORAGE:
			_left = _span("forage_seconds")
		State.WALK:
			_left = _span("walk_seconds")
			var turn := randf() * TAU
			_goal = home + Vector3(cos(turn), 0, sin(turn)) * randf() * float(_data.get("roam_radius", 4.0))
		State.FLEE:
			_left = float(_data.get("flee_seconds", 4.0))
		State.PET:
			_left = pet_rule("seconds")
		State.MOB:
			_left = float(GameData.dig(GameData.director, "effects.mob_seconds"))
	var clip := str((_data.get("clips", {}) as Dictionary).get({State.MOB: "FLEE", State.PET: "IDLE"}.get(next, State.keys()[next]), ""))
	if _player_anim != null and _player_anim.has_animation(clip):
		_player_anim.play(clip, 0.2)


func _span(key: String) -> float:
	var range_data: Array = _data.get(key, [1.0, 3.0])
	return randf_range(float(range_data[0]), float(range_data[1]))
