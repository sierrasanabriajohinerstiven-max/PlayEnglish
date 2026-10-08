class_name Room
extends RefCounted
## Sala de espera y carrera de un grupo de amigos (2–8 jugadores).

enum State { LOBBY, COUNTDOWN, RACING, RESULTS }

var code: String = ""
var track_id: String = "valle_rojo"
var host: NetPlayer = null
var players: Array[NetPlayer] = []
var state: State = State.LOBBY
var race: ServerRace = null
var created_ms: int = 0
var max_players: int = NetProtocol.MAX_PLAYERS_PER_ROOM


func is_full() -> bool:
	return players.size() >= max_players


func connected_players() -> Array[NetPlayer]:
	var out: Array[NetPlayer] = []
	for p in players:
		if p.connected:
			out.append(p)
	return out


func add_player(p: NetPlayer) -> void:
	players.append(p)
	p.room = self
	p.ready = false
	if host == null:
		host = p


## Quita al jugador y reasigna el anfitrión si hacía falta. Devuelve true si la sala queda vacía.
func remove_player(p: NetPlayer) -> bool:
	players.erase(p)
	p.room = null
	p.ready = false
	if host == p:
		reassign_host()
	return connected_players().is_empty()


## El anfitrión pasa al primer jugador conectado (o a nadie).
func reassign_host() -> void:
	host = null
	for q in players:
		if q.connected:
			host = q
			return


## null si se puede empezar; si no, un código de NetProtocol.ERR_*.
func start_error(min_players: int) -> String:
	if state != State.LOBBY:
		return NetProtocol.ERR_ROOM_BUSY
	var connected := connected_players()
	if connected.size() < min_players:
		return NetProtocol.ERR_NOT_ENOUGH_PLAYERS
	for p in connected:
		if p != host and not p.ready:
			return NetProtocol.ERR_NOT_ALL_READY
	return ""


## Datos de la sala para los clientes (se envían en cada cambio).
func to_state(min_players: int) -> Dictionary:
	var plist: Array = []
	for p in players:
		plist.append({
			"id": p.peer_id, "name": p.player_name, "vehicle": p.vehicle_id, "paint": p.paint, "suit": p.suit,
			"ready": p.ready or p == host, "host": p == host, "connected": p.connected,
		})
	return {
		"code": code, "track": track_id, "state": int(state), "host": host.peer_id if host != null else 0,
		"players": plist, "min_players": min_players, "max_players": max_players,
	}
