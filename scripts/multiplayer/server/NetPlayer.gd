class_name NetPlayer
extends RefCounted
## Registro de una conexión en el servidor.

var peer_id: int = 0
var player_id: String = ""       ## Identificador estable del jugador (para reconexión futura).
var player_name: String = "Piloto"
var hello_done: bool = false
var connected: bool = true

var room: Room = null
var vehicle_id: String = "rookie"
var paint: int = 0               ## Aspecto (solo estético): índices de Customization.
var suit: int = 0
var ready: bool = false
var slot: int = -1               ## Posición fija durante una carrera (0..7).

var connected_ms: int = 0
var disconnected_ms: int = 0
var session_token: String = ""   ## Reservado para reconectar a una carrera en curso.

# Limitador de ritmo (cubo de fichas) para mensajes y para reportes de estado.
var msg_tokens: float = 60.0
var state_tokens: float = 60.0
var last_refill_ms: int = 0


func is_host() -> bool:
	return room != null and room.host == self
