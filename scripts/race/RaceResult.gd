class_name RaceResult
extends RefCounted
## Resultado de una carrera para un jugador. Offline lo calcula la carrera local;
## online lo calcula el servidor (el cliente solo lo muestra).

var track_id: StringName = &""
var vehicle_id: StringName = &""
var finished: bool = false
var time: float = 0.0
var position: int = 1
var players: int = 1
var checkpoints_reached: int = 0
var crashes: int = 0
var coins_collected: int = 0
var reward_coins: int = 0
var new_record: bool = false
## Cruzó la meta sin todas las letras: cuenta como derrota.
var lost: bool = false
var previous_record: float = 0.0

## Texto mm:ss.cc para mostrar tiempos.
static func format_time(t: float) -> String:
	var total_cs := int(round(t * 100.0))
	var minutes := total_cs / 6000
	var seconds := (total_cs / 100) % 60
	var cs := total_cs % 100
	return "%02d:%02d.%02d" % [minutes, seconds, cs]
