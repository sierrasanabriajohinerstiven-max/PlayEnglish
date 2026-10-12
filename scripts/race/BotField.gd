class_name BotField
extends RefCounted
## Rivales virtuales de la misma cilindrada que el jugador. No se ven en pantalla: solo deciden el puesto
## final y, con él, las monedas. Una moto de más cc corre contra rivales más rápidos.

const COUNT := 7
const NAMES: Array[String] = ["Max", "Lena", "Rafa", "Kira", "Tomas", "Nina", "Diego"]


## Tiempo de referencia de la categoría para la pista (todas las vueltas).
static func class_time(track: TrackData, cc: int, laps: int = 1) -> float:
	return track.par_time * float(laps) * pow(125.0 / float(maxi(cc, 50)), 0.3)


static func build(track: TrackData, cc: int, laps: int = 1) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var base := class_time(track, cc, laps)
	var seed_v := float(String(track.id).hash() % 997) + float(cc)
	for i in COUNT:
		var jitter := fposmod(sin(seed_v * 12.9898 + float(i) * 78.233) * 43758.5453, 1.0)
		out.append({"name": NAMES[i], "time": base * (0.86 + 0.05 * float(i) + 0.03 * jitter)})
	return out


## Puesto (1 = primero) del jugador entre los rivales para un tiempo dado.
static func position_for(bots: Array[Dictionary], time: float) -> int:
	var pos := 1
	for b in bots:
		if float(b.time) < time:
			pos += 1
	return pos


## Tabla completa ordenada por tiempo, con el jugador marcado.
static func standings(bots: Array[Dictionary], player_name: String, time: float, player_finished: bool = true) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for b in bots:
		rows.append({"name": b.name, "time": b.time, "finished": true, "is_local": false})
	rows.append({"name": player_name, "time": time if player_finished else INF, "finished": player_finished, "is_local": true})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.time) < float(b.time))
	for i in rows.size():
		rows[i]["position"] = i + 1
	return rows
