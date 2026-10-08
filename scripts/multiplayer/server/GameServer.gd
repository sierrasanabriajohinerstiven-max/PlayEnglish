class_name GameServer
extends Node
## Lógica del servidor dedicado (sin interfaz): conexiones, identificación,
## salas, carreras y difusión de estados. Funciona en cualquier máquina que
## ejecute el proyecto en modo headless; ningún jugador actúa de servidor.
##
## Todo lo que llega de un cliente es entrada no confiable: se valida el
## estado del jugador, los parámetros y el ritmo de mensajes antes de actuar.

const MSG_RATE := 40.0      ## mensajes/s sostenidos por cliente
const MSG_BURST := 60.0
const STATE_RATE := 60.0    ## reportes de estado/s (el cliente envía ~20)
const STATE_BURST := 80.0
const LOG_STATS_EVERY_S := 60.0

var net: NetworkNode
var players: Dictionary = {}     ## peer_id → NetPlayer
var rooms: RoomManager = RoomManager.new()
var min_players: int = NetProtocol.MIN_PLAYERS_TO_START
var max_connections: int = 256

var _geometry_cache: Dictionary = {}
var _snapshot_accum: float = 0.0
var _stats_accum: float = 0.0


func setup(p_net: NetworkNode, config: Dictionary) -> void:
	net = p_net
	min_players = int(config.get("min_players", NetProtocol.MIN_PLAYERS_TO_START))
	max_connections = int(config.get("max_connections", 256))
	rooms.max_rooms = int(config.get("max_rooms", 100))


func _now() -> int:
	return NetClock.now_msec()


# ---------------------------------------------------------------------------
# Conexiones
# ---------------------------------------------------------------------------

func on_peer_connected(id: int) -> void:
	if players.size() >= max_connections:
		_send_error(id, NetProtocol.ERR_SERVER_FULL)
		net.kick(id, 0.4)
		return
	var p := NetPlayer.new()
	p.peer_id = id
	p.connected_ms = _now()
	p.last_refill_ms = p.connected_ms
	players[id] = p


func on_peer_disconnected(id: int) -> void:
	var p: NetPlayer = players.get(id)
	if p == null:
		return
	p.connected = false
	p.disconnected_ms = _now()
	var room := p.room
	if room != null:
		if room.state == Room.State.COUNTDOWN or room.state == Room.State.RACING:
			# La carrera continúa para los demás; el jugador queda marcado como desconectado.
			if room.race != null:
				room.race.player_left(p.slot, "desconectado")
			if room.host == p:
				room.reassign_host()
			_send_room_state(room)
		else:
			_leave_room(p, "disconnected")
	players.erase(id)


func _physics_process(delta: float) -> void:
	if net == null or not net.is_server():
		return
	var now := _now()
	for p: NetPlayer in players.values():
		if not p.hello_done and now - p.connected_ms > int(NetProtocol.HELLO_TIMEOUT * 1000.0):
			Log.warn("Peer %d no se identificó a tiempo; se expulsa" % p.peer_id, "GameServer")
			net.kick(p.peer_id)
			p.connected_ms = now + 1000000  # evita repetir el kick mientras se cierra
	for code in rooms.rooms.keys():
		var room: Room = rooms.rooms[code]
		if room.race != null:
			room.race.tick(now)
		if room.connected_players().is_empty():
			_dispose_room(room)
	_snapshot_accum += delta
	if _snapshot_accum >= 1.0 / float(NetProtocol.SNAPSHOT_HZ):
		_snapshot_accum = 0.0
		_broadcast_snapshots(now)
	_stats_accum += delta
	if _stats_accum >= LOG_STATS_EVERY_S:
		_stats_accum = 0.0
		Log.info("Estado: %d conexiones, %d salas" % [players.size(), rooms.rooms.size()], "GameServer")


# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

func _allow(p: NetPlayer, state: bool = false) -> bool:
	var now := _now()
	var elapsed := float(now - p.last_refill_ms) / 1000.0
	p.last_refill_ms = now
	p.msg_tokens = minf(MSG_BURST, p.msg_tokens + elapsed * MSG_RATE)
	p.state_tokens = minf(STATE_BURST, p.state_tokens + elapsed * STATE_RATE)
	if state:
		if p.state_tokens < 1.0:
			return false
		p.state_tokens -= 1.0
		return true
	if p.msg_tokens < 1.0:
		_send_error(p.peer_id, NetProtocol.ERR_RATE_LIMIT)
		return false
	p.msg_tokens -= 1.0
	return true


## Jugador identificado y dentro del límite de mensajes; si no, null.
func _checked(peer_id: int) -> NetPlayer:
	var p: NetPlayer = players.get(peer_id)
	if p == null:
		return null
	if not p.hello_done:
		_send_error(peer_id, NetProtocol.ERR_NOT_HELLO)
		return null
	if not _allow(p):
		return null
	return p


func _send_error(peer_id: int, code: String) -> void:
	net.cli_error.rpc_id(peer_id, code, NetProtocol.error_text(code))


func _send_room_state(room: Room) -> void:
	var state := room.to_state(min_players)
	for p in room.players:
		if p.connected:
			net.cli_room_state.rpc_id(p.peer_id, state)


func _broadcast_event(room: Room, kind: String, data: Dictionary) -> void:
	for p in room.players:
		if p.connected:
			net.cli_event.rpc_id(p.peer_id, kind, data)


func _geometry(track_id: String) -> TrackGeometry:
	if not _geometry_cache.has(track_id):
		_geometry_cache[track_id] = TrackGeometry.build(GameData.track(StringName(track_id)), GameData.terrains())
	return _geometry_cache[track_id]


# ---------------------------------------------------------------------------
# Identificación
# ---------------------------------------------------------------------------

func on_hello(peer_id: int, protocol: int, game_version: String, player_name: String, player_id: String) -> void:
	var p: NetPlayer = players.get(peer_id)
	if p == null or p.hello_done:
		return
	if protocol != NetProtocol.PROTOCOL_VERSION:
		Log.info("Peer %d rechazado: protocolo %d (versión %s)" % [peer_id, protocol, game_version.substr(0, 16)], "GameServer")
		_send_error(peer_id, NetProtocol.ERR_VERSION)
		net.kick(peer_id, 0.4)
		return
	p.player_name = NetProtocol.sanitize_name(player_name)
	p.player_id = _clean_id(player_id)
	p.session_token = Crypto.new().generate_random_bytes(8).hex_encode()
	p.hello_done = true
	net.cli_welcome.rpc_id(peer_id, {
		"peer_id": peer_id, "server_time": _now(), "protocol": NetProtocol.PROTOCOL_VERSION,
		"game_version": NetProtocol.GAME_VERSION, "player_id": p.player_id,
		"min_players": min_players, "max_players": NetProtocol.MAX_PLAYERS_PER_ROOM,
		"name": p.player_name,
	})
	Log.info("Jugador '%s' conectado (peer %d)" % [p.player_name, peer_id], "GameServer")


func _clean_id(raw: String) -> String:
	var out := ""
	for i in mini(raw.length(), 32):
		var c := raw[i]
		if (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9"):
			out += c
	if out == "":
		out = Crypto.new().generate_random_bytes(8).hex_encode()
	return out


func on_ping(peer_id: int, client_msec: int) -> void:
	var p := _checked(peer_id)
	if p != null:
		net.cli_pong.rpc_id(peer_id, client_msec, _now())


# ---------------------------------------------------------------------------
# Salas
# ---------------------------------------------------------------------------

func on_create_room(peer_id: int, vehicle_id: String, track_id: String) -> void:
	var p := _checked(peer_id)
	if p == null:
		return
	if p.room != null:
		_send_error(peer_id, NetProtocol.ERR_ALREADY_IN_ROOM)
		return
	if not NetProtocol.is_valid_vehicle(vehicle_id) or not NetProtocol.is_valid_track(track_id):
		_send_error(peer_id, NetProtocol.ERR_BAD_REQUEST)
		return
	p.vehicle_id = vehicle_id
	var room := rooms.create_room(p, track_id)
	if room == null:
		_send_error(peer_id, NetProtocol.ERR_SERVER_FULL)
		return
	Log.info("Sala %s creada por '%s' (%s)" % [room.code, p.player_name, track_id], "GameServer")
	_send_room_state(room)


func on_join_room(peer_id: int, code: String, vehicle_id: String) -> void:
	var p := _checked(peer_id)
	if p == null:
		return
	if p.room != null:
		_send_error(peer_id, NetProtocol.ERR_ALREADY_IN_ROOM)
		return
	var norm := NetProtocol.normalize_code(code)
	if not NetProtocol.is_valid_room_code(norm) or not NetProtocol.is_valid_vehicle(vehicle_id):
		_send_error(peer_id, NetProtocol.ERR_BAD_REQUEST)
		return
	var room := rooms.find(norm)
	if room == null:
		_send_error(peer_id, NetProtocol.ERR_ROOM_NOT_FOUND)
		return
	if room.state != Room.State.LOBBY:
		_send_error(peer_id, NetProtocol.ERR_ROOM_BUSY)
		return
	if room.is_full():
		_send_error(peer_id, NetProtocol.ERR_ROOM_FULL)
		return
	p.vehicle_id = vehicle_id
	room.add_player(p)
	Log.info("'%s' entra en %s (%d jugadores)" % [p.player_name, room.code, room.players.size()], "GameServer")
	_send_room_state(room)


func on_leave_room(peer_id: int) -> void:
	var p := _checked(peer_id)
	if p == null or p.room == null:
		return
	var room := p.room
	if (room.state == Room.State.COUNTDOWN or room.state == Room.State.RACING) and room.race != null:
		# Abandonar en plena carrera = desconexión voluntaria (los demás siguen).
		room.race.player_left(p.slot, "abandonó")
	_leave_room(p, "left")


func _leave_room(p: NetPlayer, reason: String) -> void:
	var room := p.room
	if room == null:
		return
	var empty := room.remove_player(p)
	if p.connected:
		net.cli_left_room.rpc_id(p.peer_id, reason)
	if empty:
		_dispose_room(room)
	else:
		_send_room_state(room)


func _dispose_room(room: Room) -> void:
	for p in room.players.duplicate():
		p.room = null
		p.ready = false
	room.players.clear()
	rooms.remove(room)
	Log.info("Sala %s cerrada" % room.code, "GameServer")


func on_set_vehicle(peer_id: int, vehicle_id: String) -> void:
	var p := _checked(peer_id)
	if p == null or p.room == null or p.room.state != Room.State.LOBBY:
		return
	if not NetProtocol.is_valid_vehicle(vehicle_id):
		_send_error(peer_id, NetProtocol.ERR_BAD_REQUEST)
		return
	p.vehicle_id = vehicle_id
	_send_room_state(p.room)


## Aspecto del jugador (pintura y traje). Solo estético: se acota y se reenvía a la sala.
func on_set_look(peer_id: int, paint: int, suit: int) -> void:
	var p := _checked(peer_id)
	if p == null or p.room == null or p.room.state != Room.State.LOBBY:
		return
	p.paint = clampi(paint, 0, Customization.PAINTS.size() - 1)
	p.suit = clampi(suit, 0, Customization.SUITS.size() - 1)
	_send_room_state(p.room)


func on_set_ready(peer_id: int, ready: bool) -> void:
	var p := _checked(peer_id)
	if p == null or p.room == null or p.room.state != Room.State.LOBBY:
		return
	p.ready = ready
	_send_room_state(p.room)


func on_set_track(peer_id: int, track_id: String) -> void:
	var p := _checked(peer_id)
	if p == null or p.room == null or p.room.state != Room.State.LOBBY:
		return
	if not p.is_host():
		_send_error(peer_id, NetProtocol.ERR_NOT_HOST)
		return
	if not NetProtocol.is_valid_track(track_id):
		_send_error(peer_id, NetProtocol.ERR_BAD_REQUEST)
		return
	p.room.track_id = track_id
	for q in p.room.players:
		q.ready = false
	_send_room_state(p.room)


func on_back_to_lobby(peer_id: int) -> void:
	var p := _checked(peer_id)
	if p == null or p.room == null:
		return
	var room := p.room
	if room.state == Room.State.RESULTS:
		room.state = Room.State.LOBBY
		room.race = null
		for q in room.players.duplicate():
			if not q.connected:
				room.remove_player(q)
			else:
				q.ready = false
				q.slot = -1
		_send_room_state(room)


# ---------------------------------------------------------------------------
# Carrera
# ---------------------------------------------------------------------------

func on_start_race(peer_id: int) -> void:
	var p := _checked(peer_id)
	if p == null or p.room == null:
		return
	var room := p.room
	if not p.is_host():
		_send_error(peer_id, NetProtocol.ERR_NOT_HOST)
		return
	var err := room.start_error(min_players)
	if err != "":
		_send_error(peer_id, err)
		return
	_begin_race(room)


func _begin_race(room: Room) -> void:
	var track_def := GameData.track(StringName(room.track_id))
	var start_ms := _now() + NetProtocol.PREPARE_LEAD_MS
	var entrants: Array = []
	var info_players: Array = []
	for q in room.connected_players():
		q.slot = entrants.size()
		entrants.append({"peer_id": q.peer_id, "name": q.player_name, "vehicle": q.vehicle_id})
		info_players.append({"slot": q.slot, "id": q.peer_id, "name": q.player_name, "vehicle": q.vehicle_id, "paint": q.paint, "suit": q.suit})
	var race := ServerRace.new()
	race.setup(track_def, _geometry(room.track_id), entrants, start_ms)
	race.event.connect(_on_race_event.bind(room))
	race.race_over.connect(_on_race_over.bind(room))
	room.race = race
	room.state = Room.State.COUNTDOWN
	var info := {
		"track": room.track_id, "start_server_msec": start_ms, "countdown_ms": NetProtocol.COUNTDOWN_MS,
		"players": info_players,
	}
	for q in room.connected_players():
		var mine := info.duplicate()
		mine["your_slot"] = q.slot
		net.cli_race_prepare.rpc_id(q.peer_id, mine)
	Log.info("Sala %s: carrera preparada con %d jugadores" % [room.code, entrants.size()], "GameServer")
	_send_room_state(room)


func on_state(peer_id: int, packet: PackedByteArray) -> void:
	var p: NetPlayer = players.get(peer_id)
	if p == null or not p.hello_done or p.room == null or p.room.race == null or p.slot < 0:
		return
	if packet.size() > NetProtocol.MAX_STATE_PACKET or not _allow(p, true):
		return
	var room := p.room
	if room.state == Room.State.COUNTDOWN and _now() >= room.race.start_ms:
		room.state = Room.State.RACING
	room.race.submit_state(p.slot, packet, _now(), _rtt(peer_id))


func on_respawn(peer_id: int, checkpoint_index: int) -> void:
	var p := _checked(peer_id)
	if p == null or p.room == null or p.room.race == null or p.slot < 0:
		return
	p.room.race.report_respawn(p.slot, checkpoint_index, _now())


func _rtt(peer_id: int) -> int:
	var enet_peer: ENetPacketPeer = net._peer.get_peer(peer_id) if net._peer != null else null
	if enet_peer == null:
		return 0
	return int(enet_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))


func _on_race_event(slot: int, kind: String, data: Dictionary, room: Room) -> void:
	var target := _player_in_slot(room, slot)
	match kind:
		"go":
			room.state = Room.State.RACING
			_broadcast_event(room, "go", {})
		"checkpoint":
			if target != null:
				net.cli_event.rpc_id(target.peer_id, "checkpoint", data)
		"finished":
			var d := data.duplicate()
			d["slot"] = slot
			d["name"] = target.player_name if target != null else ""
			d["rank"] = room.race.rank_of(slot)
			_broadcast_event(room, "player_finished", d)
		"correction":
			if target != null and target.connected:
				var pos: Vector2 = data.pos
				net.cli_event.rpc_id(target.peer_id, "correction",
					{"x": pos.x, "y": pos.y, "rot": data.rot, "reason": data.reason, "checkpoint": data.checkpoint})
		"player_left", "dnf":
			var d2 := data.duplicate()
			d2["slot"] = slot
			d2["name"] = target.player_name if target != null else ""
			d2["kind"] = kind
			_broadcast_event(room, "player_left", d2)
		"disqualified":
			if target != null and target.connected:
				net.cli_event.rpc_id(target.peer_id, "disqualified", data)
			var d3 := {"slot": slot, "name": target.player_name if target != null else "", "reason": "descalificado", "kind": kind}
			_broadcast_event(room, "player_left", d3)


func _player_in_slot(room: Room, slot: int) -> NetPlayer:
	for q in room.players:
		if q.slot == slot:
			return q
	return null


func _on_race_over(room: Room) -> void:
	room.state = Room.State.RESULTS
	var results := room.race.build_results()
	for q in room.connected_players():
		net.cli_results.rpc_id(q.peer_id, results)
	Log.info("Sala %s: carrera terminada" % room.code, "GameServer")
	_send_room_state(room)


func _broadcast_snapshots(now: int) -> void:
	for code in rooms.rooms.keys():
		var room: Room = rooms.rooms[code]
		if room.race == null or room.state == Room.State.LOBBY or room.state == Room.State.RESULTS:
			continue
		var packet := room.race.build_snapshot(now)
		for q in room.players:
			if q.connected:
				net.cli_snapshot.rpc_id(q.peer_id, packet)
