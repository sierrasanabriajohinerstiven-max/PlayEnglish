class_name RewardCalculator
extends RefCounted
## Reglas de recompensa. Función pura: offline la ejecuta el cliente local y en
## online la ejecuta el servidor con exactamente este código, así el cliente
## nunca decide cuántas monedas gana.

const COIN_VALUE := 2
const MAX_TIME_BONUS := 0.6
## Fracción de la recompensa base por puesto (1º, 2º, 3º). Solo con 2+ jugadores.
const POSITION_BONUS: Array[float] = [0.5, 0.25, 0.1]
## Contra rivales virtuales: ganar paga mucho más. Se multiplica por la cilindrada (cc / 125).
const BOT_POSITION: Array[float] = [1.6, 1.0, 0.7, 0.45, 0.3, 0.2, 0.1, 0.0]


## Devuelve { finish, time_bonus, position_bonus, pickups, total }.
static func compute(track: TrackData, finished: bool, time: float, coins_collected: int,
		position: int = 1, players: int = 1, training: bool = false, cc: int = 125, bots: bool = false) -> Dictionary:
	var r := {"finish": 0, "time_bonus": 0, "position_bonus": 0, "pickups": 0, "total": 0}
	r.pickups = maxi(0, coins_collected) * COIN_VALUE
	if finished and not training:
		var mult := clampf(float(cc) / 125.0, 1.0, 6.0) if bots else 1.0
		r.finish = int(round(track.reward_coins * mult))
		var par := track.par_time * float(maxi(track.laps, 1))
		if time > 0.0 and par > 0.0 and time < par:
			var frac := clampf((par - time) / par, 0.0, MAX_TIME_BONUS)
			r.time_bonus = int(round(track.reward_coins * frac * mult))
		if bots and position >= 1 and position <= BOT_POSITION.size():
			r.position_bonus = int(round(track.reward_coins * BOT_POSITION[position - 1] * mult))
		elif players > 1 and position >= 1 and position <= POSITION_BONUS.size():
			r.position_bonus = int(round(track.reward_coins * POSITION_BONUS[position - 1]))
	r.total = r.finish + r.time_bonus + r.position_bonus + r.pickups
	return r
