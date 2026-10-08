class_name LobbyManager
extends Node
## Modelo del lobby en el cliente: refleja la sala que el servidor mantiene y
## expone acciones sencillas a la interfaz. No decide nada: el servidor valida.

signal room_changed(room: Dictionary)
signal error_raised(code: String, message: String)
signal left(reason: String)
signal race_starting(info: Dictionary)

var net: NetworkNode
var room: Dictionary = {}
var in_room: bool = false
var last_error_code: String = ""


func setup(p_net: NetworkNode) -> void:
	net = p_net
	net.room_state_received.connect(_on_room_state)
	net.left_room.connect(_on_left)
	net.error_received.connect(_on_error)
	net.race_prepare_received.connect(func(info: Dictionary) -> void: race_starting.emit(info))


func _on_room_state(state: Dictionary) -> void:
	room = state
	in_room = true
	room_changed.emit(room)


func _on_left(reason: String) -> void:
	room = {}
	in_room = false
	left.emit(reason)


func _on_error(code: String, message: String) -> void:
	last_error_code = code
	error_raised.emit(code, message)


# --- Consultas ---------------------------------------------------------------

func code() -> String:
	return str(room.get("code", ""))


func players() -> Array:
	return room.get("players", [])


func my_entry() -> Dictionary:
	for p: Dictionary in players():
		if int(p.id) == net.my_peer_id:
			return p
	return {}


func is_host() -> bool:
	return in_room and int(room.get("host", 0)) == net.my_peer_id


func all_ready() -> bool:
	for p: Dictionary in players():
		if p.connected and not p.ready:
			return false
	return true


func can_start() -> bool:
	if not is_host():
		return false
	var connected := 0
	for p: Dictionary in players():
		if p.connected:
			connected += 1
	return connected >= int(room.get("min_players", NetProtocol.MIN_PLAYERS_TO_START)) and all_ready()


# --- Acciones ------------------------------------------------------------------

func create_room(vehicle_id: String, track_id: String) -> void:
	net.create_room(vehicle_id, track_id)
	_send_look(vehicle_id)


func join_room(code_text: String, vehicle_id: String) -> void:
	net.join_room(code_text, vehicle_id)
	_send_look(vehicle_id)


## Envía el aspecto guardado de esa moto (llega después del mensaje de sala: mismo canal ordenado).
func _send_look(vehicle_id: String) -> void:
	var c := Customization.choice(SaveManager.data, StringName(vehicle_id))
	net.set_look(c.paint, c.suit)


func leave() -> void:
	net.leave_room()


func set_ready(ready: bool) -> void:
	net.set_ready(ready)


func set_vehicle(vehicle_id: String) -> void:
	net.set_vehicle(vehicle_id)
	_send_look(vehicle_id)


func set_track(track_id: String) -> void:
	net.set_track(track_id)


func start_race() -> void:
	net.start_race()
