class_name NetworkNode
extends Node
## Transporte y mensajería de red (ENet sobre UDP + RPC de Godot).
##
## Es el autoload `NetworkManager` en el juego real, pero también se puede
## instanciar varias veces (servidor y clientes) dentro de un mismo proceso,
## cada una con su propio SceneMultiplayer, para las pruebas automáticas.
##
## Todos los RPC viven aquí porque RPC exige la misma ruta de nodo en ambos
## extremos. Cada método solo valida el origen y reenvía:
##   srv_*  cliente → servidor (any_peer; se ignoran si no soy servidor)
##   cli_*  servidor → cliente (authority; un cliente solo los acepta del servidor)

enum Role { NONE, SERVER, CLIENT }

# --- Señales del cliente (las escucha la interfaz y la carrera online) ---
signal connected
signal connection_failed
signal disconnected
signal welcomed(info: Dictionary)
signal error_received(code: String, message: String)
signal room_state_received(state: Dictionary)
signal left_room(reason: String)
signal race_prepare_received(info: Dictionary)
signal event_received(kind: String, data: Dictionary)
signal results_received(results: Dictionary)
signal snapshot_received(packet: PackedByteArray)

var role: Role = Role.NONE
var server: GameServer = null
## Modelo de lobby del cliente (vive tanto como la conexión: sobrevive a los cambios de escena).
var lobby: LobbyManager = null

## Estado del cliente.
var my_peer_id: int = 0
var is_welcomed: bool = false
var rtt_ms: int = 0
var clock_offset_ms: int = 0   ## server_now - local_now (estimado).

## Solo para pruebas: permiten simular un cliente con otra versión o que no se identifica.
var hello_protocol: int = NetProtocol.PROTOCOL_VERSION
var auto_hello: bool = true

var _peer: ENetMultiplayerPeer = null
var _best_rtt: int = 1 << 30
var _pending_name: String = ""
var _pending_player_id: String = ""


func _ready() -> void:
	lobby = LobbyManager.new()
	lobby.name = "Lobby"
	add_child(lobby)
	lobby.setup(self)


func is_server() -> bool:
	return role == Role.SERVER


func is_client_connected() -> bool:
	return role == Role.CLIENT and _peer != null and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Hora del servidor (ms) estimada desde el cliente. En el servidor es su propio reloj.
func server_now_msec() -> int:
	return NetClock.now_msec() + (clock_offset_ms if role == Role.CLIENT else 0)


# ---------------------------------------------------------------------------
# Arranque / parada
# ---------------------------------------------------------------------------

func start_server(port: int, max_clients: int = 128, config: Dictionary = {}) -> Error:
	stop()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, max_clients)
	if err != OK:
		Log.error("No se pudo abrir el servidor en el puerto %d (error %d)" % [port, err], "Network")
		_peer = null
		return err
	_attach_peer()
	role = Role.SERVER
	server = GameServer.new()
	server.name = "GameServer"
	add_child(server)
	server.setup(self, config)
	Log.info("Servidor escuchando en el puerto %d" % port, "Network")
	return OK


func connect_to_server(address: String, port: int, player_name: String, player_id: String) -> Error:
	stop()
	_pending_name = player_name
	_pending_player_id = player_id
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(address, port)
	if err != OK:
		Log.error("No se pudo iniciar la conexión a %s:%d (error %d)" % [address, port, err], "Network")
		_peer = null
		return err
	_attach_peer()
	role = Role.CLIENT
	Log.info("Conectando a %s:%d..." % [address, port], "Network")
	return OK


## Expulsa a un cliente (servidor). Con `delay` da tiempo a que le llegue el
## último mensaje (p. ej. el motivo): ENet descarta lo pendiente al desconectar.
func kick(peer_id: int, delay: float = 0.0) -> void:
	if role != Role.SERVER or _peer == null:
		return
	if delay > 0.0:
		await get_tree().create_timer(delay, true, true).timeout
		if role != Role.SERVER or _peer == null:
			return
	_peer.disconnect_peer(peer_id)


func stop() -> void:
	if server != null:
		server.set_physics_process(false)  # que no emita RPC con el peer ya cerrado
	if _peer != null:
		_peer.close()
	if multiplayer.multiplayer_peer == _peer:
		multiplayer.multiplayer_peer = null
	_peer = null
	if server != null:
		server.queue_free()
		server = null
	role = Role.NONE
	is_welcomed = false
	my_peer_id = 0
	rtt_ms = 0
	clock_offset_ms = 0
	_best_rtt = 1 << 30


func _attach_peer() -> void:
	var api := multiplayer as SceneMultiplayer
	if api != null:
		api.server_relay = false  # los clientes no pueden hablar entre sí a través del servidor
	multiplayer.multiplayer_peer = _peer
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		multiplayer.connected_to_server.connect(_on_connected_to_server)
		multiplayer.connection_failed.connect(_on_connection_failed)
		multiplayer.server_disconnected.connect(_on_server_disconnected)


func _on_peer_connected(id: int) -> void:
	if role == Role.SERVER and server != null:
		server.on_peer_connected(id)


func _on_peer_disconnected(id: int) -> void:
	if role == Role.SERVER and server != null:
		server.on_peer_disconnected(id)


func _on_connected_to_server() -> void:
	my_peer_id = multiplayer.get_unique_id()
	connected.emit()
	if auto_hello:
		srv_hello.rpc_id(1, hello_protocol, NetProtocol.GAME_VERSION, _pending_name, _pending_player_id)


func _on_connection_failed() -> void:
	Log.warn("Falló la conexión con el servidor", "Network")
	role = Role.NONE
	connection_failed.emit()


func _on_server_disconnected() -> void:
	Log.warn("Desconectado del servidor", "Network")
	is_welcomed = false
	role = Role.NONE
	disconnected.emit()


# ---------------------------------------------------------------------------
# Cliente → servidor
# ---------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func srv_hello(protocol: int, game_version: String, player_name: String, player_id: String) -> void:
	if role == Role.SERVER:
		server.on_hello(multiplayer.get_remote_sender_id(), protocol, game_version, player_name, player_id)


@rpc("any_peer", "call_remote", "reliable")
func srv_ping(client_msec: int) -> void:
	if role == Role.SERVER:
		server.on_ping(multiplayer.get_remote_sender_id(), client_msec)


@rpc("any_peer", "call_remote", "reliable")
func srv_create_room(vehicle_id: String, track_id: String) -> void:
	if role == Role.SERVER:
		server.on_create_room(multiplayer.get_remote_sender_id(), vehicle_id, track_id)


@rpc("any_peer", "call_remote", "reliable")
func srv_join_room(code: String, vehicle_id: String) -> void:
	if role == Role.SERVER:
		server.on_join_room(multiplayer.get_remote_sender_id(), code, vehicle_id)


@rpc("any_peer", "call_remote", "reliable")
func srv_leave_room() -> void:
	if role == Role.SERVER:
		server.on_leave_room(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func srv_set_vehicle(vehicle_id: String) -> void:
	if role == Role.SERVER:
		server.on_set_vehicle(multiplayer.get_remote_sender_id(), vehicle_id)


@rpc("any_peer", "call_remote", "reliable")
func srv_set_look(paint: int, suit: int) -> void:
	if role == Role.SERVER:
		server.on_set_look(multiplayer.get_remote_sender_id(), paint, suit)


@rpc("any_peer", "call_remote", "reliable")
func srv_set_ready(ready: bool) -> void:
	if role == Role.SERVER:
		server.on_set_ready(multiplayer.get_remote_sender_id(), ready)


@rpc("any_peer", "call_remote", "reliable")
func srv_set_track(track_id: String) -> void:
	if role == Role.SERVER:
		server.on_set_track(multiplayer.get_remote_sender_id(), track_id)


@rpc("any_peer", "call_remote", "reliable")
func srv_start_race() -> void:
	if role == Role.SERVER:
		server.on_start_race(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func srv_respawn(checkpoint_index: int) -> void:
	if role == Role.SERVER:
		server.on_respawn(multiplayer.get_remote_sender_id(), checkpoint_index)


@rpc("any_peer", "call_remote", "reliable")
func srv_back_to_lobby() -> void:
	if role == Role.SERVER:
		server.on_back_to_lobby(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func srv_state(packet: PackedByteArray) -> void:
	if role == Role.SERVER:
		server.on_state(multiplayer.get_remote_sender_id(), packet)


# ---------------------------------------------------------------------------
# Servidor → cliente (solo se aceptan del servidor: autoridad = peer 1)
# ---------------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func cli_welcome(info: Dictionary) -> void:
	if role != Role.CLIENT:
		return
	is_welcomed = true
	my_peer_id = int(info.get("peer_id", my_peer_id))
	welcomed.emit(info)
	_send_ping()


@rpc("authority", "call_remote", "reliable")
func cli_error(code: String, message: String) -> void:
	if role == Role.CLIENT:
		error_received.emit(code, message)


@rpc("authority", "call_remote", "reliable")
func cli_pong(client_msec: int, server_msec: int) -> void:
	if role != Role.CLIENT:
		return
	var now := NetClock.now_msec()
	var rtt := now - client_msec
	rtt_ms = rtt
	if rtt <= _best_rtt:  # la muestra de menor RTT es la más fiable
		_best_rtt = rtt
		clock_offset_ms = server_msec + rtt / 2 - now


@rpc("authority", "call_remote", "reliable")
func cli_room_state(state: Dictionary) -> void:
	if role == Role.CLIENT:
		room_state_received.emit(state)


@rpc("authority", "call_remote", "reliable")
func cli_left_room(reason: String) -> void:
	if role == Role.CLIENT:
		left_room.emit(reason)


@rpc("authority", "call_remote", "reliable")
func cli_race_prepare(info: Dictionary) -> void:
	if role == Role.CLIENT:
		race_prepare_received.emit(info)


@rpc("authority", "call_remote", "reliable")
func cli_event(kind: String, data: Dictionary) -> void:
	if role == Role.CLIENT:
		event_received.emit(kind, data)


@rpc("authority", "call_remote", "reliable")
func cli_results(results: Dictionary) -> void:
	if role == Role.CLIENT:
		results_received.emit(results)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func cli_snapshot(packet: PackedByteArray) -> void:
	if role == Role.CLIENT:
		snapshot_received.emit(packet)


# ---------------------------------------------------------------------------
# API de alto nivel para la interfaz del cliente
# ---------------------------------------------------------------------------

func _send_ping() -> void:
	if is_client_connected():
		srv_ping.rpc_id(1, NetClock.now_msec())


## Repite el ping unas veces para afinar RTT y desfase de reloj.
func resync_clock(samples: int = 5) -> void:
	for i in samples:
		_send_ping()
		await get_tree().create_timer(0.12, true, false, true).timeout


func create_room(vehicle_id: String, track_id: String) -> void:
	srv_create_room.rpc_id(1, vehicle_id, track_id)


func join_room(code: String, vehicle_id: String) -> void:
	srv_join_room.rpc_id(1, NetProtocol.normalize_code(code), vehicle_id)


func leave_room() -> void:
	srv_leave_room.rpc_id(1)


func set_vehicle(vehicle_id: String) -> void:
	srv_set_vehicle.rpc_id(1, vehicle_id)


func set_look(paint: int, suit: int) -> void:
	srv_set_look.rpc_id(1, paint, suit)


func set_ready(ready: bool) -> void:
	srv_set_ready.rpc_id(1, ready)


func set_track(track_id: String) -> void:
	srv_set_track.rpc_id(1, track_id)


func start_race() -> void:
	srv_start_race.rpc_id(1)


func report_respawn(checkpoint_index: int) -> void:
	srv_respawn.rpc_id(1, checkpoint_index)


func back_to_lobby() -> void:
	srv_back_to_lobby.rpc_id(1)


func send_state(packet: PackedByteArray) -> void:
	if is_client_connected():
		srv_state.rpc_id(1, packet)
