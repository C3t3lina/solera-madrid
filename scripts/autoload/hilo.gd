extends Node
## Móvil HILO: intervenir nudos de la ciudad. Nombres y reglas propios de Solera.

var open := false
var charge := 100.0
var charge_max := 100.0
var regen_per_second := 7.0
var now := 0.0
var cooldowns: Dictionary = {}
var cruce_until := 0.0
var cruce_at := Vector3.ZERO
var cruce_radius := 26.0
var cover_until := 0.0
var blackout_until := 0.0
var bollards_raised := false
var borrowed: Camera3D = null
var borrowed_until := 0.0
var profile_text := ""
var profile_until := 0.0
var status_line := ""
var aim_kind := ""
var aim_label := ""
# Solo para la interfaz: dónde está el objeto apuntado y de quién es la ficha leída.
var aim_at := Vector3.ZERO
var aim_id := 0
var profile_id := 0
var last_kind := ""
var last_stamp := -1.0

const COSTS := {
	"cruce": 28.0,
	"ojo": 22.0,
	"manzana": 40.0,
	"pilon": 30.0,
	"ficha": 8.0,
}
const COOLDOWNS := {
	"cruce": 6.0,
	"ojo": 8.0,
	"manzana": 12.0,
	"pilon": 7.0,
	"ficha": 1.2,
}
const NAMES := [
	"Nuria Belmonte", "Oscar Pedraza", "Lia Cembranos", "Hugo Vallejo",
	"Maite Ordóñez", "Rubén Callejo", "Elsa Montoro", "Iván Requejo",
]
const JOBS := ["reparto", "archivo", "obra", "cocina", "taller", "clínica"]
const BARRIOS := ["Los Olivos", "La Teja", "Mediodía", "Duero", "La Alberca"]


func _ready() -> void:
	reset()


func reset() -> void:
	open = false
	charge = charge_max
	now = 0.0
	cooldowns = {}
	cruce_until = 0.0
	cover_until = 0.0
	blackout_until = 0.0
	bollards_raised = false
	borrowed = null
	borrowed_until = 0.0
	profile_text = ""
	profile_until = 0.0
	status_line = ""
	aim_kind = ""
	aim_label = ""
	aim_at = Vector3.ZERO
	aim_id = 0
	profile_id = 0
	last_kind = ""
	last_stamp = -1.0


func _process(delta: float) -> void:
	advance(delta)
	if borrowed != null and now >= borrowed_until:
		release_view()


func advance(delta: float) -> void:
	now += delta
	charge = minf(charge_max, charge + regen_per_second * delta)


func toggle() -> void:
	open = not open
	if not open:
		release_view()


func blackout_active() -> bool:
	return now < blackout_until


func covers_player() -> bool:
	return now < cover_until


func order_for(at: Vector3, role: String) -> String:
	if now >= cruce_until:
		return ""
	if at.distance_to(cruce_at) > cruce_radius:
		return ""
	if role == "police":
		return "brake"
	if role == "traffic":
		return "rush"
	return ""


func recent_kind() -> String:
	if last_kind == "" or now - last_stamp > 0.4:
		return ""
	return last_kind


func profile_for(seed: int) -> Dictionary:
	var roll := absi(seed)
	return {
		"name": NAMES[roll % NAMES.size()],
		"job": JOBS[int(roll / 3) % JOBS.size()],
		"barrio": BARRIOS[int(roll / 5) % BARRIOS.size()],
		"nota": "Pasa por aquí entre las %d y las %d." % [7 + (roll % 4), 18 + (roll % 3)],
	}


func try_action(kind: String, witnessed: bool, at: Vector3) -> Dictionary:
	var cost := float(COSTS.get(kind, -1))
	if cost < 0.0:
		return _fail("nudo desconocido")
	if charge < cost:
		return _fail("sin carga")
	if float(cooldowns.get(kind, 0.0)) > now:
		return _fail("enfriamiento")
	charge -= cost
	cooldowns[kind] = now + float(COOLDOWNS.get(kind, 4.0))
	_effect(kind, at)
	last_kind = kind
	last_stamp = now
	if witnessed:
		Wanted.commit_crime("hack_visto", true)
	status_line = _label(kind)
	return {"ok": true, "kind": kind, "witnessed": witnessed}


func _effect(kind: String, at: Vector3) -> void:
	if kind == "cruce":
		cruce_until = now + 8.0
		cruce_at = at
		cover_until = maxf(cover_until, now + 5.0)
	elif kind == "ojo":
		cover_until = maxf(cover_until, now + 7.0)
	elif kind == "manzana":
		blackout_until = maxf(blackout_until, now + 9.0)
		cover_until = maxf(cover_until, now + 6.0)
	elif kind == "pilon":
		bollards_raised = true
	elif kind == "ficha":
		var card: Dictionary = profile_for(int(at.x * 10.0) + int(at.z * 3.0))
		profile_text = "%s · %s · %s\n%s" % [card["name"], card["job"], card["barrio"], card["nota"]]
		profile_until = now + 8.0


func confirm_aimed(actor: Node3D) -> Dictionary:
	var target := _pick(actor)
	if target.is_empty():
		return _fail("sin nudo")
	var kind := str(target.get("kind", ""))
	var at: Vector3 = target.get("at", Vector3.ZERO)
	var result: Dictionary = try_action(kind, _seen(actor), at)
	if not bool(result.get("ok", false)):
		return result
	var node = target.get("node", null)
	if kind == "ficha" and node != null:
		profile_id = node.get_instance_id()
	if node != null and node.has_method("activate"):
		node.activate()
	if kind == "ojo" and node != null:
		var view := node.get_node_or_null("View") as Camera3D
		if view:
			borrow_view(view, 6.0)
	return result


func borrow_view(cam: Camera3D, seconds: float) -> void:
	release_view()
	borrowed = cam
	borrowed.current = true
	borrowed_until = now + seconds


func release_view() -> void:
	if borrowed != null and is_instance_valid(borrowed):
		borrowed.current = false
	borrowed = null
	borrowed_until = 0.0


func hud_text() -> String:
	if not open and profile_text == "":
		return ""
	var lines := "HILO  %d" % int(charge)
	if aim_label != "":
		lines += "\n%s  (%d)" % [aim_label, int(COSTS.get(aim_kind, 0))]
	if profile_text != "" and now < profile_until:
		lines += "\n" + profile_text
	elif status_line != "":
		lines += "\n" + status_line
	return lines


func refresh_aim(actor: Node3D) -> void:
	var target := _pick(actor)
	aim_kind = str(target.get("kind", ""))
	aim_label = str(target.get("label", ""))
	aim_at = target.get("at", Vector3.ZERO)
	var node: Node = target.get("node", null)
	aim_id = node.get_instance_id() if node != null else 0


func _pick(actor: Node3D) -> Dictionary:
	if actor == null:
		return {}
	var origin := actor.global_position + Vector3(0, 1.5, 0)
	var forward := -actor.global_transform.basis.z
	if actor.has_method("_active_camera"):
		var view: Camera3D = actor._active_camera()
		if view:
			forward = -view.global_basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		return {}
	forward = forward.normalized()
	var best := {}
	var best_score := 0.35
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("hack_node"):
			if not (node is Node3D):
				continue
			var gadget := node as Node3D
			var score := _score(origin, forward, gadget.global_position, 32.0)
			if score > best_score:
				best_score = score
				best = {
					"kind": str(gadget.get_meta("kind", "cruce")),
					"label": str(gadget.get_meta("label", "Nudo")),
					"at": gadget.global_position,
					"node": gadget,
				}
		for node in get_tree().get_nodes_in_group("npc"):
			if not (node is Node3D) or node == actor or node.is_in_group("police"):
				continue
			var person := node as Node3D
			var score := _score(origin, forward, person.global_position, 14.0)
			if score > best_score:
				best_score = score
				best = {"kind": "ficha", "label": "Ficha de paso", "at": person.global_position, "node": person}
	return best


func _score(origin: Vector3, forward: Vector3, at: Vector3, reach: float) -> float:
	var to := at - origin
	to.y = 0.0
	var dist := to.length()
	if dist < 0.6 or dist > reach:
		return 0.0
	return forward.dot(to.normalized())


func _seen(actor: Node3D) -> bool:
	if actor != null and actor.has_method("_witnessed"):
		return bool(actor._witnessed(actor.global_position))
	return false


func _label(kind: String) -> String:
	match kind:
		"cruce":
			return "Cruce forzado"
		"ojo":
			return "Ojo tomado"
		"manzana":
			return "Manzana a oscuras"
		"pilon":
			return "Pilones arriba"
		"ficha":
			return "Ficha abierta"
		_:
			return kind


func _fail(reason: String) -> Dictionary:
	status_line = reason
	return {"ok": false, "reason": reason}
