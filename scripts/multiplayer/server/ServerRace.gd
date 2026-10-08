class_name ServerRace
extends RefCounted
## Reglas y validación de UNA carrera en el servidor. Sin escenas ni nodos.
##
## Los clientes simulan su propia moto (control inmediato) y reportan su estado;
## aquí se comprueba que sea plausible y se decide TODO lo importante:
## checkpoints, meta, tiempo, monedas, posiciones y recompensas.
## Lo que no pasa la validación se descarta y suma una infracción; con
## demasiadas infracciones el jugador queda descalificado.

signal event(slot: int, kind: String, data: Dictionary)
signal race_over

enum Phase { COUNTDOWN, RACING, DONE }

const CLOCK_TOLERANCE_MS := 300     ## Margen: un cliente no puede ir "por delante" del reloj del servidor.
const SLACK_PX := 60.0              ## Holgura de desplazamiento por redondeos y saltos de reporte.
## Cotas calibradas con el piloto automático en Valle Rojo: ninguna moto legítima
## pasa de 1.05× su max_speed en instantáneo ni de 0.90× de media en 2 s.
const V_MAX_Y := 2600.0             ## Velocidad vertical máxima plausible (caídas largas).
const H_MAX_FACTOR := 1.35          ## Velocidad horizontal máx = max_speed de la moto × factor + H_MAX_EXTRA.
const H_MAX_EXTRA := 250.0
const SPEED_CAP_EXTRA := 400.0
const AVG_WINDOW_MS := 2000         ## Ventana de la velocidad media de avance.
const AVG_FACTOR := 1.0
const AVG_EXTRA := 100.0
const COIN_REACH := 55.0
const UNDERGROUND_MARGIN := 140.0
const MAX_ALTITUDE := 2600.0
const OUT_OF_TRACK_MARGIN := 1200.0
const RESPAWN_COOLDOWN_MS := 800
const RESPAWN_GRACE_MS := 1500
const RESPAWN_POS_TOL := 260.0
const RESPAWN_RIDE_HEIGHT := 90.0
const VIOLATION_LIMIT := 8
const VIOLATION_WINDOW_MS := 10000

class Racer:
	var slot: int = 0
	var peer_id: int = 0
	var player_name: String = ""
	var vehicle_id: String = ""
	var h_max: float = 1500.0
	var avg_cap: float = 1200.0       ## Máxima velocidad media de avance (px/s) en AVG_WINDOW_MS.
	var speed_cap: float = 3000.0
	var hist: Array[Vector2] = []     ## Historial (t_ms, x) para la velocidad media.

	var has_state: bool = false
	var pos: Vector2 = Vector2.ZERO
	var rot: float = 0.0
	var vel: Vector2 = Vector2.ZERO
	var flags: int = 0
	var rear_angle: float = 0.0
	var front_angle: float = 0.0
	var rear_comp: float = 0.0
	var front_comp: float = 0.0
	var lean: float = 0.0

	var last_t: int = -1            ## Último reloj de carrera del cliente aceptado (ms).
	var last_seq: int = -1
	var last_recv_ms: int = 0
	var checkpoint: int = -1
	var finished: bool = false
	var finish_ms: int = -1
	var coins_taken: Dictionary = {}
	var crashes: int = 0
	var was_crashed: bool = false

	var respawn_pending: bool = false
	var respawn_expected: Vector2 = Vector2.ZERO
	var respawn_deadline_ms: int = 0
	var last_respawn_ms: int = -1000000

	var disconnected: bool = false
	var dnf: bool = false
	var disqualified: bool = false
	var dnf_reason: String = ""
	var violations: Array[int] = []
	var accepted_count: int = 0
	var rejected_count: int = 0

	func is_active() -> bool:
		return not (finished or dnf or disconnected or disqualified)


var track: TrackData
var geo: TrackGeometry
var phase: Phase = Phase.COUNTDOWN
var start_ms: int = 0
var racers: Array[Racer] = []
var player_count: int = 0
var finish_deadline_ms: int = -1

var _min_possible_ms: int = 0


## players: Array de { peer_id, name, vehicle } (el índice en el array = slot).
func setup(p_track: TrackData, p_geo: TrackGeometry, players: Array, p_start_ms: int) -> void:
	track = p_track
	geo = p_geo
	start_ms = p_start_ms
	player_count = players.size()
	var spawn := geo.spawn_transform(RESPAWN_RIDE_HEIGHT).origin
	for i in players.size():
		var r := Racer.new()
		r.slot = i
		r.peer_id = int(players[i].peer_id)
		r.player_name = str(players[i].name)
		r.vehicle_id = str(players[i].vehicle)
		var v := GameData.vehicle(StringName(r.vehicle_id))
		var vmax := v.max_speed if v != null else 1000.0
		r.h_max = vmax * H_MAX_FACTOR + H_MAX_EXTRA
		r.avg_cap = vmax * AVG_FACTOR + AVG_EXTRA
		r.speed_cap = r.h_max + SPEED_CAP_EXTRA
		r.pos = spawn
		r.last_recv_ms = p_start_ms
		racers.append(r)
	_min_possible_ms = 0


func racer(slot: int) -> Racer:
	if slot < 0 or slot >= racers.size():
		return null
	return racers[slot]


func racer_by_peer(peer_id: int) -> Racer:
	for r in racers:
		if r.peer_id == peer_id:
			return r
	return null


# ---------------------------------------------------------------------------
# Ciclo de vida
# ---------------------------------------------------------------------------

func tick(now_ms: int) -> void:
	if phase == Phase.DONE:
		return
	if phase == Phase.COUNTDOWN and now_ms >= start_ms:
		phase = Phase.RACING
		for r in racers:
			r.last_t = 0
			r.last_recv_ms = now_ms
		event.emit(-1, "go", {})
	if phase != Phase.RACING:
		return
	for r in racers:
		if r.is_active() and now_ms - r.last_recv_ms > int(NetProtocol.STALL_TIMEOUT_S * 1000.0):
			_mark_dnf(r, "timeout")
	if finish_deadline_ms >= 0 and now_ms >= finish_deadline_ms:
		for r in racers:
			if r.is_active():
				_mark_dnf(r, "tiempo_agotado")
	_check_over()


func _check_over() -> void:
	if phase == Phase.DONE:
		return
	for r in racers:
		if r.is_active():
			return
	phase = Phase.DONE
	race_over.emit()


func player_left(slot: int, reason: String = "left") -> void:
	var r := racer(slot)
	if r == null or r.disconnected:
		return
	r.disconnected = true
	if not r.finished:
		r.dnf = true
		r.dnf_reason = reason
	event.emit(slot, "player_left", {"name": r.player_name, "reason": reason})
	_check_over()


func _mark_dnf(r: Racer, reason: String) -> void:
	r.dnf = true
	r.dnf_reason = reason
	event.emit(r.slot, "dnf", {"reason": reason})


func _disqualify(r: Racer, reason: String) -> void:
	r.disqualified = true
	r.dnf = true
	r.dnf_reason = "descalificado:" + reason
	Log.warn("Jugador %s (peer %d) descalificado: %s" % [r.player_name, r.peer_id, reason], "ServerRace")
	event.emit(r.slot, "disqualified", {"reason": reason})
	_check_over()


# ---------------------------------------------------------------------------
# Validación de estados
# ---------------------------------------------------------------------------

func _violation(r: Racer, reason: String, now_ms: int) -> Dictionary:
	r.rejected_count += 1
	r.violations.append(now_ms)
	while not r.violations.is_empty() and now_ms - r.violations[0] > VIOLATION_WINDOW_MS:
		r.violations.pop_front()
	if r.rejected_count % 3 == 1:
		# Corrección autoritativa: el cliente debe volver al último estado válido.
		event.emit(r.slot, "correction", {"pos": r.pos, "rot": r.rot, "reason": reason, "checkpoint": r.checkpoint})
	if r.violations.size() >= VIOLATION_LIMIT and not r.disqualified:
		_disqualify(r, reason)
	return {"ok": false, "reason": reason}


## Procesa un reporte de estado. Devuelve { ok, reason }.
func submit_state(slot: int, bytes: PackedByteArray, now_ms: int, rtt_ms: int = 0) -> Dictionary:
	var r := racer(slot)
	if r == null or not r.is_active() or phase == Phase.DONE:
		return {"ok": false, "reason": "inactive"}
	var s := NetSnapshot.decode_client_state(bytes)
	if s.is_empty():
		return _violation(r, "malformed", now_ms)
	if r.last_seq >= 0 and _is_stale_seq(int(s.seq), r.last_seq):
		return {"ok": false, "reason": "stale"}  # duplicado o fuera de orden: se ignora sin penalizar
	var pos: Vector2 = s.pos
	var vel: Vector2 = s.vel

	# Fuera de la zona jugable o a una velocidad imposible.
	if pos.x < geo.points[0].x - OUT_OF_TRACK_MARGIN or pos.x > geo.finish_x + track.end_length + OUT_OF_TRACK_MARGIN:
		return _violation(r, "out_of_track", now_ms)
	if vel.length() > r.speed_cap:
		return _violation(r, "speed", now_ms)
	var ground := geo.ground_y_at(pos.x)
	if pos.y > ground + UNDERGROUND_MARGIN:
		return _violation(r, "underground", now_ms)
	if ground - pos.y > MAX_ALTITUDE:
		return _violation(r, "too_high", now_ms)

	if phase == Phase.COUNTDOWN:
		# Antes de la salida solo se acepta la moto parada cerca de la línea.
		if absf(pos.x - TrackGeometry.SPAWN_X) > 400.0:
			return _violation(r, "early_move", now_ms)
		_store(r, s, now_ms)
		return {"ok": true, "reason": ""}

	var elapsed := now_ms - start_ms
	var t: int = s.t
	if t > elapsed + CLOCK_TOLERANCE_MS:
		return _violation(r, "clock_ahead", now_ms)
	if t <= r.last_t:
		return {"ok": false, "reason": "stale"}

	var dt := float(t - r.last_t) / 1000.0
	var dp := pos - r.pos
	var continuous := absf(dp.x) <= r.h_max * dt + SLACK_PX and absf(dp.y) <= V_MAX_Y * dt + SLACK_PX

	if r.respawn_pending:
		# Mientras hay una reaparición avisada se acepta: continuidad con la posición
		# vieja (estados aún en vuelo) o llegada al punto de reaparición (nuevo origen).
		# Pedirla nunca adelanta al jugador: el punto es siempre un checkpoint ya validado.
		if not continuous and pos.distance_to(r.respawn_expected) <= RESPAWN_POS_TOL:
			r.respawn_pending = false
			continuous = true
			r.hist.clear()  # nuevo origen: la velocidad media empieza de cero
		elif now_ms > r.respawn_deadline_ms:
			r.respawn_pending = false
		elif not continuous:
			return {"ok": false, "reason": "respawn_wait"}  # estado viejo fuera de rango: se ignora sin penalizar

	if not continuous:
		return _violation(r, "teleport", now_ms)
	# Velocidad media sostenida: frena al que va "un poco más rápido" todo el rato.
	r.hist.append(Vector2(t, pos.x))
	while r.hist.size() > 2 and t - r.hist[0].x > AVG_WINDOW_MS:
		r.hist.pop_front()
	if r.hist.size() > 1 and t - r.hist[0].x >= AVG_WINDOW_MS * 0.75:
		var avg := (pos.x - r.hist[0].y) / ((t - r.hist[0].x) / 1000.0)
		if avg > r.avg_cap:
			r.hist.pop_back()
			return _violation(r, "avg_speed", now_ms)

	var old_pos := r.pos
	var old_t := r.last_t
	_store(r, s, now_ms)
	r.last_t = t
	r.accepted_count += 1
	if (r.flags & NetSnapshot.FLAG_CRASHED) != 0 and not r.was_crashed:
		r.crashes += 1
	r.was_crashed = (r.flags & NetSnapshot.FLAG_CRASHED) != 0

	var lag_allow := mini(rtt_ms, 500) + 120
	_process_coins(r, old_pos, pos)
	_process_checkpoints(r, old_pos, pos)
	_process_finish(r, old_pos, pos, old_t, t, elapsed, lag_allow)
	_check_over()
	return {"ok": true, "reason": ""}


## Comparación de secuencias u16 con vuelta (65535 → 0).
static func _is_stale_seq(new_seq: int, last_seq: int) -> bool:
	var diff := (new_seq - last_seq) & 0xFFFF
	return diff == 0 or diff > 0x8000


func _store(r: Racer, s: Dictionary, now_ms: int) -> void:
	r.has_state = true
	r.pos = s.pos
	r.rot = s.rot
	r.vel = s.vel
	r.flags = s.flags
	r.rear_angle = s.rear_angle
	r.front_angle = s.front_angle
	r.rear_comp = s.rear_comp
	r.front_comp = s.front_comp
	r.lean = s.lean
	r.last_seq = s.seq
	r.last_recv_ms = now_ms


func _process_checkpoints(r: Racer, old_pos: Vector2, new_pos: Vector2) -> void:
	while r.checkpoint + 1 < geo.checkpoint_xs.size():
		var cx := geo.checkpoint_xs[r.checkpoint + 1]
		if old_pos.x < cx and new_pos.x >= cx:
			r.checkpoint += 1
			event.emit(r.slot, "checkpoint", {"index": r.checkpoint})
		else:
			break


func _process_finish(r: Racer, old_pos: Vector2, new_pos: Vector2, old_t: int, t: int, elapsed: int, lag_allow: int) -> void:
	if r.finished or r.checkpoint != geo.checkpoint_xs.size() - 1:
		return
	if not (old_pos.x < geo.finish_x and new_pos.x >= geo.finish_x):
		return
	var frac := (geo.finish_x - old_pos.x) / maxf(new_pos.x - old_pos.x, 0.001)
	var t_cross := float(old_t) + frac * float(t - old_t)
	# El cliente no puede declarar un tiempo anterior al reloj real menos la latencia.
	var t_eff := clampf(t_cross, float(elapsed - lag_allow), float(elapsed + CLOCK_TOLERANCE_MS))
	r.finished = true
	r.finish_ms = int(t_eff)
	r.flags |= NetSnapshot.FLAG_FINISHED
	event.emit(r.slot, "finished", {"time_ms": r.finish_ms})
	if finish_deadline_ms < 0:
		finish_deadline_ms = start_ms + r.finish_ms + int(NetProtocol.FINISH_GRACE_S * 1000.0)


func _process_coins(r: Racer, a: Vector2, b: Vector2) -> void:
	var lo := minf(a.x, b.x) - COIN_REACH
	var hi := maxf(a.x, b.x) + COIN_REACH
	var coins := geo.coins
	var i := _first_coin_at_or_after(lo)
	while i < coins.size() and coins[i].x <= hi:
		if not r.coins_taken.has(i) and _dist_to_segment(coins[i], a, b) <= COIN_REACH:
			r.coins_taken[i] = true
		i += 1


func _first_coin_at_or_after(x: float) -> int:
	var lo := 0
	var hi := geo.coins.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		if geo.coins[mid].x < x:
			lo = mid + 1
		else:
			hi = mid
	return lo


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


## El cliente avisa que reaparece en el checkpoint `cp`. Solo se acepta hacia
## atrás o en el mismo punto (nunca por delante de lo validado) y con cooldown.
func report_respawn(slot: int, cp: int, now_ms: int) -> bool:
	var r := racer(slot)
	if r == null or not r.is_active() or phase != Phase.RACING:
		return false
	if cp > r.checkpoint or cp < -1 or now_ms - r.last_respawn_ms < RESPAWN_COOLDOWN_MS:
		_violation(r, "bad_respawn_request", now_ms)
		return false
	r.last_respawn_ms = now_ms
	r.respawn_pending = true
	r.respawn_expected = geo.respawn_transform(cp, RESPAWN_RIDE_HEIGHT).origin
	r.respawn_deadline_ms = now_ms + RESPAWN_GRACE_MS
	return true


# ---------------------------------------------------------------------------
# Clasificación, difusión y resultados
# ---------------------------------------------------------------------------

func progress_of(r: Racer) -> float:
	return geo.race_progress(r.checkpoint, r.pos.x)


## Racers ordenados por puesto: primero los que terminaron (por tiempo), luego por progreso.
func ranking() -> Array[Racer]:
	var list: Array[Racer] = racers.duplicate()
	list.sort_custom(func(a: Racer, b: Racer) -> bool:
		if a.finished != b.finished:
			return a.finished
		if a.finished:
			return a.finish_ms < b.finish_ms
		var pa := progress_of(a)
		var pb := progress_of(b)
		if not is_equal_approx(pa, pb):
			return pa > pb
		return a.slot < b.slot)
	return list


func rank_of(slot: int) -> int:
	var list := ranking()
	for i in list.size():
		if list[i].slot == slot:
			return i + 1
	return list.size()


func build_snapshot(now_ms: int) -> PackedByteArray:
	var entries: Array = []
	var order := ranking()
	for i in order.size():
		var r := order[i]
		if not r.has_state:
			continue
		var f := r.flags
		if r.disconnected or r.dnf:
			f |= NetSnapshot.FLAG_DISCONNECTED
		entries.append({
			"slot": r.slot, "flags": f, "rank": i + 1, "cp": r.checkpoint,
			"pos": r.pos, "rot": r.rot, "vel": r.vel,
			"rear_angle": r.rear_angle, "front_angle": r.front_angle,
			"rear_comp": r.rear_comp, "front_comp": r.front_comp, "lean": r.lean,
		})
	return NetSnapshot.encode_snapshot(now_ms - start_ms, entries)


## Resultado final con recompensas calculadas por el servidor.
func build_results() -> Dictionary:
	var list: Array = []
	var order := ranking()
	for i in order.size():
		var r := order[i]
		var time_s := float(r.finish_ms) / 1000.0 if r.finished else 0.0
		var breakdown := RewardCalculator.compute(track, r.finished, time_s, r.coins_taken.size(), i + 1, player_count)
		list.append({
			"slot": r.slot, "peer_id": r.peer_id, "name": r.player_name, "vehicle": r.vehicle_id,
			"position": i + 1, "finished": r.finished, "time_ms": r.finish_ms,
			"coins": r.coins_taken.size(), "crashes": r.crashes, "checkpoints": r.checkpoint + 1,
			"dnf_reason": r.dnf_reason, "reward": breakdown,
		})
	return {"track": String(track.id), "players": list, "count": player_count}
