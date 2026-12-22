class_name LocalAI
extends Node
## Puente con Ollama en este mismo ordenador. Solo traduce una frase a una propuesta de la lista cerrada.
## Nunca ejecuta, nunca redacta texto que se muestre y nunca habla con otra máquina.

signal finished(proposal: Dictionary)

const HOST := "http://127.0.0.1"
const SETTINGS := "user://hilo_ia.cfg"
const KINDS: Array[String] = ["action", "impossible", "dangerous", "help", "prohibited", "unknown"]

var enabled := false
var port := 11434
var model := ""
var busy := false
var _http: HTTPRequest
var _phrase := ""
var _asking := false
var _rest_until := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	port = int(_rule("port", 11434))
	_http = HTTPRequest.new()
	_http.max_redirects = 0
	_http.body_size_limit = 262144
	_http.request_completed.connect(_on_reply)
	add_child(_http)
	enabled = bool(_rule("enabled", false))
	var file := ConfigFile.new()
	if file.load(SETTINGS) == OK:
		enabled = bool(file.get_value("ia", "enabled", enabled))


func set_enabled(value: bool) -> void:
	enabled = value
	cancel()
	_rest_until = 0
	var file := ConfigFile.new()
	file.set_value("ia", "enabled", value)
	file.save(SETTINGS)


## Tras un fallo descansa un rato: sin Ollama, el juego no se queda esperando en cada frase.
func usable() -> bool:
	return enabled and not busy and Time.get_ticks_msec() >= _rest_until and not OS.has_feature("mobile")


func ask(phrase: String) -> bool:
	if not usable():
		return false
	busy = true
	_phrase = phrase
	if model == "":
		_asking = false
		_http.timeout = float(_rule("find_seconds", 2.0))
		if _http.request("%s:%d/api/tags" % [HOST, port]) != OK:
			_fail()
	else:
		_send()
	return true


func cancel() -> void:
	if busy:
		_http.cancel_request()
	busy = false
	_phrase = ""


func _send() -> void:
	_asking = true
	_http.timeout = float(_rule("answer_seconds", 25.0))
	var body := {
		"model": model, "stream": false, "think": false, "format": schema(), "keep_alive": "10m",
		"options": {"temperature": 0, "num_predict": 120},
		"messages": [{"role": "system", "content": guide()}, {"role": "user", "content": _phrase}],
	}
	if _http.request("%s:%d/api/chat" % [HOST, port], ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		_fail()


func _on_reply(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not busy:
		return
	var data: Variant = _json(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and status == 200 else null
	if not data is Dictionary:
		_fail()
	elif not _asking:
		model = choose_model(data)
		if model == "":
			_fail()
		else:
			_send.call_deferred()
	else:
		var message: Variant = (data as Dictionary).get("message", {})
		_finish(parse(str(message.get("content", "")) if message is Dictionary else ""))


func _fail() -> void:
	model = ""
	_rest_until = Time.get_ticks_msec() + int(float(_rule("retry_seconds", 60.0)) * 1000.0)
	_finish({"kind": "failure"})


func _finish(proposal: Dictionary) -> void:
	busy = false
	_phrase = ""
	finished.emit(proposal)


## El modelo local más ligero capaz de seguir instrucciones. Los de la nube quedan fuera: sacarían la frase de aquí.
static func choose_model(tags: Dictionary) -> String:
	var wanted := str(_rule("model", ""))
	var best := ""
	var best_size := INF
	var list: Variant = tags.get("models", [])
	for entry: Variant in list if list is Array else []:
		if not entry is Dictionary:
			continue
		var id := str(entry.get("name", ""))
		if id == "" or id.contains("cloud") or id.contains("embed") or str(entry.get("remote_host", "")) != "":
			continue
		if id == wanted:
			return id
		var size := float(entry.get("size", 0))
		if size >= float(_rule("min_model_bytes", 0)) and size < best_size:
			best = id
			best_size = size
	return best


## Copia solo los campos esperados. Lo que sobre se tira; lo que no encaje es "unknown".
static func parse(text: String) -> Dictionary:
	var data: Variant = _json(text) if text.length() < 4000 and text.begins_with("{") else null
	if not data is Dictionary:
		return {"kind": "failure"}
	var kind := str(data.get("kind", ""))
	if not kind in KINDS:
		return {"kind": "unknown"}
	return {"kind": kind, "id": str(data.get("id", "")).left(40), "param": str(data.get("param", "")).left(40), "negative": data.get("negative", false) is bool and bool(data.get("negative", false))}


## Como JSON.parse_string, pero sin llenar la consola cuando el modelo responde mal.
static func _json(text: String) -> Variant:
	var reader := JSON.new()
	return reader.data if reader.parse(text) == OK else null


static func schema() -> Dictionary:
	var ids: Array[String] = [""]
	var params: Array[String] = [""]
	for entry: Dictionary in GameData.director.get("actions", []):
		ids.append(str(entry.id))
		for key: String in entry.get("options", {}):
			params.append(key)
		if entry.has("default") and not params.has(str(entry.default)):
			params.append(str(entry.default))
	for entry: Dictionary in GameData.director.get("impossible", []):
		ids.append(str(entry.id))
	return {
		"type": "object", "required": ["kind", "id", "param", "negative"],
		"properties": {
			"kind": {"type": "string", "enum": KINDS}, "id": {"type": "string", "enum": ids},
			"param": {"type": "string", "enum": params}, "negative": {"type": "boolean"},
		},
	}


static func guide() -> String:
	var lines := PackedStringArray([str(_rule("guide", ""))])
	for entry: Dictionary in GameData.director.get("actions", []):
		lines.append("action %s: %s. Ejemplo: %s. param: %s" % [entry.id, entry.label, entry.example, ", ".join((entry.get("options", {}) as Dictionary).keys())])
	for entry: Dictionary in GameData.director.get("impossible", []):
		lines.append("impossible %s" % entry.id)
	return "\n".join(lines)


static func _rule(key: String, fallback: Variant) -> Variant:
	return (GameData.director.get("ai", {}) as Dictionary).get(key, fallback)
