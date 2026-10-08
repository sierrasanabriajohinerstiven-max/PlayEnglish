class_name RewardCalculator
extends RefCounted
## Reglas de recompensa. Función pura: offline la ejecuta el cliente local y en
## online la ejecuta el servidor con exactamente este código, así el cliente
## nunca decide cuántas monedas gana.

const COIN_VALUE := 2
const MAX_TIME_BONUS := 0.6
## Fracción de la recompensa base por puesto (1º, 2º, 3º). Solo con 2+ jugadores.
const POSITION_BONUS: Array[float] = [0.5, 0.25, 0.1]


## Devuelve { finish, time_bonus, position_bonus, pickups, total }.
static func compute(track: TrackData, finished: bool, time: float, coins_collected: int,
		position: int = 1, players: int = 1, training: bool = false) -> Dictionary:
	var r := {"finish": 0, "time_bonus": 0, "position_bonus": 0, "pickups": 0, "total": 0}
	r.pickups = maxi(0, coins_collected) * COIN_VALUE
	if finished and not training:
		r.finish = track.reward_coins
		if time > 0.0 and track.par_time > 0.0 and time < track.par_time:
			var frac := clampf((track.par_time - time) / track.par_time, 0.0, MAX_TIME_BONUS)
			r.time_bonus = int(round(track.reward_coins * frac))
		if players > 1 and position >= 1 and position <= POSITION_BONUS.size():
			r.position_bonus = int(round(track.reward_coins * POSITION_BONUS[position - 1]))
	r.total = r.finish + r.time_bonus + r.position_bonus + r.pickups
	return r
