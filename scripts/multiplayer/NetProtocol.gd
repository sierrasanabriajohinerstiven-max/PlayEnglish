class_name NetProtocol
extends RefCounted
## Constantes y validaciones del protocolo de red. Todo lo que llega por la red
## es entrada no confiable: se valida aquí antes de usarlo.

const PROTOCOL_VERSION := 1
const GAME_VERSION := "0.1.0"
const DEFAULT_PORT := 24680
const PUBLIC_SERVER_HOST := "motostith.newonline.digital"   ## Servidor de producción al que se conectan las versiones publicadas.


## Dirección que se propone al jugador: el servidor público en las versiones exportadas y localhost al desarrollar.
static func default_server_address() -> String:
	return "%s:%d" % ["127.0.0.1" if OS.is_debug_build() else PUBLIC_SERVER_HOST, DEFAULT_PORT]

const MAX_PLAYERS_PER_ROOM := 8
const MIN_PLAYERS_TO_START := 2
const NAME_MAX := 16
const ROOM_CODE_PREFIX := "MX-"

const HELLO_TIMEOUT := 10.0          ## s para identificarse tras conectar.
const STATE_SEND_HZ := 20            ## Reportes de estado cliente → servidor.
const SNAPSHOT_HZ := 20              ## Difusión de estados servidor → clientes.
const MAX_STATE_PACKET := 96         ## Bytes máximos de un reporte de estado.
const PREPARE_LEAD_MS := 5500        ## Margen entre "carrera lista" y el pistoletazo (incluye la cuenta atrás).
const COUNTDOWN_MS := 3000
const FINISH_GRACE_S := 45.0         ## Tiempo que tienen los demás para terminar tras el primero.
const STALL_TIMEOUT_S := 15.0        ## Sin reportes durante la carrera → abandono.
const RECONNECT_WINDOW_S := 60.0     ## Reservado: ventana de reconexión (arquitectura preparada).

# Códigos de error (cadenas estables que la interfaz traduce).
const ERR_VERSION := "version"
const ERR_NOT_HELLO := "not_hello"
const ERR_BAD_REQUEST := "bad_request"
const ERR_ROOM_NOT_FOUND := "room_not_found"
const ERR_ROOM_FULL := "room_full"
const ERR_ROOM_BUSY := "room_busy"
const ERR_NOT_HOST := "not_host"
const ERR_NOT_ALL_READY := "not_all_ready"
const ERR_NOT_ENOUGH_PLAYERS := "not_enough_players"
const ERR_ALREADY_IN_ROOM := "already_in_room"
const ERR_RATE_LIMIT := "rate_limit"
const ERR_SERVER_FULL := "server_full"

static var _code_regex: RegEx = null


static func error_text(code: String) -> String:
	match code:
		ERR_VERSION: return "Game version not compatible with the server"
		ERR_NOT_HELLO: return "Connection not identified"
		ERR_BAD_REQUEST: return "Invalid request"
		ERR_ROOM_NOT_FOUND: return "No room with that code"
		ERR_ROOM_FULL: return "The room is full"
		ERR_ROOM_BUSY: return "The room is already racing"
		ERR_NOT_HOST: return "Only the host can do that"
		ERR_NOT_ALL_READY: return "All players must be ready"
		ERR_NOT_ENOUGH_PLAYERS: return "More players are needed to start"
		ERR_ALREADY_IN_ROOM: return "You are already in a room"
		ERR_RATE_LIMIT: return "Too many messages, wait a moment"
		ERR_SERVER_FULL: return "The server is full"
	return "Network error (%s)" % code


## Nombre seguro: sin caracteres de control, recortado y no vacío.
static func sanitize_name(raw: String) -> String:
	var out := ""
	for i in raw.length():
		var c := raw.unicode_at(i)
		if c >= 32 and c != 127:
			out += raw[i]
	out = out.strip_edges().substr(0, NAME_MAX)
	return out if out != "" else "Rider"


static func normalize_code(raw: String) -> String:
	var s := raw.strip_edges().to_upper().replace(" ", "")
	if s.is_valid_int() and s.length() == 5:
		s = ROOM_CODE_PREFIX + s  # permite escribir solo los 5 dígitos
	return s


static func is_valid_room_code(code: String) -> bool:
	if _code_regex == null:
		_code_regex = RegEx.create_from_string("^MX-[0-9]{5}$")
	return _code_regex.search(code) != null


static func make_room_code(rng: RandomNumberGenerator) -> String:
	return "%s%05d" % [ROOM_CODE_PREFIX, rng.randi_range(10000, 99999)]


static func is_valid_vehicle(id: String) -> bool:
	return GameData.vehicles().has(StringName(id))


static func is_valid_track(id: String) -> bool:
	return GameData.tracks().has(StringName(id))


static func is_finite_vec(v: Vector2) -> bool:
	return is_finite(v.x) and is_finite(v.y)
