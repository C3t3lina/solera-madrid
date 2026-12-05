class_name TestUtil
extends RefCounted

static func check(name: String, cond: bool, detail: String = "") -> Dictionary:
	return {"name": name, "ok": cond, "detail": detail}
