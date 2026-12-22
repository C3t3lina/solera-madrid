extends Node
## Bus de señales. Los sistemas no se llaman entre sí salvo por datos y por aquí.

signal crime_committed(crime_id: String, witnessed: bool)
signal player_damaged(amount: float)
signal player_died
signal player_arrested
signal mission_started(mission_id: String)
signal mission_completed(mission_id: String)
signal mission_failed(mission_id: String)
signal money_changed(balance: int)
signal wanted_changed(level: int)
signal toast_requested(text: String)
signal pause_changed(is_paused: bool)
signal gunshot(origin: Vector3)
## Alguien ha caído. by_player distingue al jugador del tráfico de la ciudad.
signal casualty(victim: Node3D, by_player: bool)
signal game_loaded
