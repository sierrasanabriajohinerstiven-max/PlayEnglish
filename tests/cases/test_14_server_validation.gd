extends TestCase
## Validación del servidor (ServerRace) con reportes sintéticos: un piloto legítimo
## pasa; trampas (velocidad, teletransporte, bajo el suelo, reloj, checkpoints
## saltados, tiempo falso, monedas) se rechazan; resultados y recompensas son del servidor.

var geo: TrackGeometry
var track: TrackData


func _make_race(n: int = 2, vehicles: Array = []) -> ServerRace:
	var players: Array = []
	for i in n:
		players.append({"peer_id": 100 + i, "name": "P%d" % i, "vehicle": vehicles[i] if i < vehicles.size() else "rookie"})
	var race := ServerRace.new()
	race.setup(track, geo, players, 10000)
	return race


var _seqs: Dictionary = {}


func _state(slot: int, t: int, pos: Vector2, vel: Vector2 = Vector2(600, 0), flags: int = 0) -> PackedByteArray:
	var seq: int = _seqs.get(slot, 0) + 1
	_seqs[slot] = seq
	return NetSnapshot.encode_client_state(t, seq, pos, 0.0, vel, flags, 0.0, 0.0, 0.3, 0.3, 0.0)


func _ground_pos(x: float) -> Vector2:
	return Vector2(x, geo.ground_y_at(x) - 70.0)


## Conduce legítimamente de x0 a x1 a `speed` px/s, a 20 Hz. Devuelve el último now_ms.
func _drive(race: ServerRace, slot: int, x0: float, x1: float, speed: float, t0: int, skew_ms: int = 0) -> int:
	var t := t0
	var x := x0
	while x < x1:
		t += 50
		x = minf(x + speed * 0.05, x1)
		race.submit_state(slot, _state(slot, t + skew_ms, _ground_pos(x), Vector2(speed, 0)), race.start_ms + t, 5)
		race.tick(race.start_ms + t)
	return t


func run() -> void:
	track = GameData.track(&"valle_rojo")
	geo = TrackGeometry.build(track, GameData.terrains())
	_test_legit_race()
	_test_cheats()
	_test_finish_without_checkpoints_and_time_clamp()
	_test_coins()
	_test_respawn_rules()
	_test_disqualification_and_stale()
	_test_ranking_and_results()
	_test_timeouts_and_departures()
	await get_tree().process_frame


func _test_legit_race() -> void:
	var race := _make_race(1)
	var events: Array = []
	race.event.connect(func(slot: int, kind: String, data: Dictionary) -> void: events.append(kind))
	# Antes de la salida: moto parada en la línea (fase de cuenta atrás).
	race.submit_state(0, _state(0, 0, _ground_pos(TrackGeometry.SPAWN_X), Vector2.ZERO), race.start_ms - 500, 5)
	race.tick(race.start_ms + 10)
	var t := 10
	t = _drive(race, 0, TrackGeometry.SPAWN_X, geo.finish_x + 100.0, 700.0, t)
	var r := race.racer(0)
	var expected := (geo.finish_x - TrackGeometry.SPAWN_X) / 700.0 * 1000.0
	log_line("carrera legítima: checkpoints %d/%d, meta=%s tiempo=%d ms (esperado ≈ %.0f)" % [r.checkpoint + 1, geo.checkpoint_count(), r.finished, r.finish_ms, expected])
	check(r.rejected_count == 0, "un piloto legítimo no recibe ninguna infracción (%d)" % r.rejected_count)
	check(r.checkpoint == geo.checkpoint_count() - 1, "cruza todos los checkpoints en orden")
	check(events.count("checkpoint") == geo.checkpoint_count(), "se emite un evento por checkpoint")
	check(r.finished and absf(float(r.finish_ms) - expected) < 250.0, "tiempo de meta correcto (%d ms)" % r.finish_ms)
	check(events.has("finished"), "se emite el evento de meta")
	check(race.phase == ServerRace.Phase.DONE, "al terminar el único jugador la carrera acaba")


func _test_cheats() -> void:
	var race := _make_race(1)
	race.tick(race.start_ms + 10)
	var base_t := 200
	race.submit_state(0, _state(0, base_t, _ground_pos(400.0)), race.start_ms + base_t, 5)
	var ok1 := race.submit_state(0, _state(0, base_t + 50, _ground_pos(430.0)), race.start_ms + base_t + 50, 5)
	check(ok1.ok, "estado normal aceptado")

	var bad := race.submit_state(0, _state(0, base_t + 100, _ground_pos(460.0), Vector2(9000, 0)), race.start_ms + base_t + 100, 5)
	check(not bad.ok and bad.reason == "speed", "velocidad imposible rechazada (%s)" % bad.reason)
	bad = race.submit_state(0, _state(0, base_t + 150, _ground_pos(6000.0)), race.start_ms + base_t + 150, 5)
	check(not bad.ok and bad.reason == "teleport", "teletransporte hacia delante rechazado (%s)" % bad.reason)
	bad = race.submit_state(0, _state(0, base_t + 200, Vector2(470.0, geo.ground_y_at(470.0) + 600.0)), race.start_ms + base_t + 200, 5)
	check(not bad.ok and bad.reason == "underground", "posición bajo el suelo rechazada (%s)" % bad.reason)
	bad = race.submit_state(0, _state(0, base_t + 250, Vector2(470.0, geo.ground_y_at(470.0) - 5000.0)), race.start_ms + base_t + 250, 5)
	check(not bad.ok and bad.reason == "too_high", "volar demasiado alto rechazado (%s)" % bad.reason)
	bad = race.submit_state(0, _state(0, base_t + 5000, _ground_pos(480.0)), race.start_ms + base_t + 300, 5)
	check(not bad.ok and bad.reason == "clock_ahead", "reloj del cliente adelantado al servidor rechazado (%s)" % bad.reason)
	bad = race.submit_state(0, PackedByteArray([1, 2, 3]), race.start_ms + 600, 5)
	check(not bad.ok and bad.reason == "malformed", "paquete corrupto rechazado (%s)" % bad.reason)
	var nan_pkt := NetSnapshot.encode_client_state(base_t + 400, 99, Vector2(NAN, 0), 0.0, Vector2.ZERO, 0, 0.0, 0.0, 0.0, 0.0, 0.0)
	bad = race.submit_state(0, nan_pkt, race.start_ms + base_t + 400, 5)
	check(not bad.ok and bad.reason == "malformed", "valores NaN rechazados (%s)" % bad.reason)
	var rr := race.racer(0)
	check(rr.pos.x < 440.0, "las posiciones rechazadas no modifican el estado validado (x=%.0f)" % rr.pos.x)

	# Una moto más lenta no puede ir tan rápido como una rápida (cota por moto).
	var slow := _make_race(1, ["titan"])
	slow.tick(slow.start_ms + 10)
	slow.submit_state(0, _state(0, 100, _ground_pos(400.0)), slow.start_ms + 100, 5)
	var fast_move := slow.submit_state(0, _state(0, 150, _ground_pos(400.0 + 0.05 * 3000.0)), slow.start_ms + 150, 5)
	check(not fast_move.ok, "recorrer 3000 px/s con una Titan no es plausible (%s)" % fast_move.reason)
	# Velocidad media sostenida por encima de lo posible (sin teletransportes bruscos).
	var turbo := _make_race(1)
	turbo.tick(turbo.start_ms + 10)
	var tt := 10
	var tx := TrackGeometry.SPAWN_X
	var flagged := ""
	while tt < 6000 and flagged == "":
		tt += 50
		tx += 1500.0 * 0.05   # 1500 px/s: pasa el límite instantáneo (1600) pero no el medio (1100)
		var rs := turbo.submit_state(0, _state(0, tt, _ground_pos(tx), Vector2(1500, 0)), turbo.start_ms + tt, 5)
		if not rs.ok:
			flagged = rs.reason
	check(flagged == "avg_speed", "ir 1500 px/s sostenidos con una Rookie se detecta por velocidad media (%s)" % flagged)
	# Antes de la salida no se puede avanzar.
	var early := _make_race(1)
	var e := early.submit_state(0, _state(0, 0, _ground_pos(900.0), Vector2.ZERO), early.start_ms - 1000, 5)
	check(not e.ok and e.reason == "early_move", "mover la moto antes de la salida se rechaza (%s)" % e.reason)


func _test_finish_without_checkpoints_and_time_clamp() -> void:
	# Meta sin haber cruzado todos los checkpoints: no cuenta.
	var race := _make_race(1)
	race.tick(race.start_ms + 10)
	var r := race.racer(0)
	r.pos = _ground_pos(geo.finish_x - 100.0)
	r.last_t = 1000
	r.checkpoint = 2  # faltan checkpoints
	race.submit_state(0, _state(0, 1100, _ground_pos(geo.finish_x + 10.0)), race.start_ms + 1100, 5)
	check(not r.finished, "cruzar la meta sin todos los checkpoints no termina la carrera")

	# Tiempo falso: el cliente reporta su reloj 10 s atrasado para "ganar" tiempo.
	var race2 := _make_race(1)
	race2.tick(race2.start_ms + 10)
	var r2 := race2.racer(0)
	r2.checkpoint = geo.checkpoint_count() - 1
	var now_elapsed := 60000
	r2.pos = _ground_pos(geo.finish_x - 20.0)
	r2.last_t = now_elapsed - 10050 - 50
	race2.submit_state(0, _state(0, now_elapsed - 10000, _ground_pos(geo.finish_x + 10.0)), race2.start_ms + now_elapsed, 30)
	log_line("tiempo falso: declarado %d ms, servidor %d ms → válido %d ms" % [now_elapsed - 10000, now_elapsed, r2.finish_ms])
	check(r2.finished, "la meta se detecta")
	check(r2.finish_ms >= now_elapsed - (30 + 120), "el tiempo de meta nunca baja del reloj del servidor menos la latencia (%d)" % r2.finish_ms)


func _test_coins() -> void:
	var race := _make_race(1)
	race.tick(race.start_ms + 10)
	var coin_x := geo.coins[0].x
	var t := _drive(race, 0, TrackGeometry.SPAWN_X, coin_x + 300.0, 600.0, 10)
	var r := race.racer(0)
	check(r.coins_taken.size() >= 3, "pasar por un grupo de monedas las recoge (%d)" % r.coins_taken.size())
	var n := r.coins_taken.size()
	# Volver a pasar no las cuenta dos veces (reaparición hacia atrás y otra pasada).
	r.pos = _ground_pos(coin_x - 200.0)
	r.last_t = t
	t = _drive(race, 0, coin_x - 200.0, coin_x + 300.0, 600.0, t)
	check(r.coins_taken.size() == n, "una moneda solo se cuenta una vez por jugador")
	# Pasar lejos (200 px por encima) no recoge nada.
	var far := _make_race(1)
	far.tick(far.start_ms + 10)
	var rf := far.racer(0)
	var tt := 10
	var x := TrackGeometry.SPAWN_X
	while x < coin_x + 300.0:
		tt += 50
		x += 30.0
		far.submit_state(0, _state(0, tt, Vector2(x, geo.ground_y_at(x) - 70.0 - 400.0)), far.start_ms + tt, 5)
	check(rf.coins_taken.is_empty(), "pasar a 400 px del suelo no recoge monedas (%d)" % rf.coins_taken.size())


func _test_respawn_rules() -> void:
	var race := _make_race(1)
	race.tick(race.start_ms + 10)
	var r := race.racer(0)
	var t := _drive(race, 0, TrackGeometry.SPAWN_X, geo.checkpoint_xs[1] + 100.0, 800.0, 10)
	check(r.checkpoint == 1, "llega al checkpoint 1")
	check(not race.report_respawn(0, 3, race.start_ms + t), "reaparecer por delante de lo validado se rechaza")
	r.violations.clear()
	t += 1000
	check(race.report_respawn(0, 1, race.start_ms + t), "reaparecer en el último checkpoint válido se acepta")
	check(not race.report_respawn(0, 1, race.start_ms + t + 100), "el cooldown de reaparición se respeta")
	r.violations.clear()
	# Llega un estado viejo (aún lejos del punto de reaparición pero continuo): se ignora sin penalizar.
	var viol_before := r.rejected_count
	race.submit_state(0, _state(0, t + 50, _ground_pos(r.pos.x + 20.0)), race.start_ms + t + 50, 5)
	# Llega el estado en la posición de reaparición: se acepta y reinicia la continuidad.
	var expected := geo.respawn_transform(1, 90.0).origin
	t += 100
	var res := race.submit_state(0, _state(0, t, expected + Vector2(0, -8), Vector2.ZERO), race.start_ms + t, 5)
	check(res.ok, "el estado en la posición de reaparición se acepta (%s)" % res.reason)
	check(not r.respawn_pending and absf(r.pos.x - expected.x) < 5.0, "la reaparición actualiza el punto de continuidad")
	check(r.rejected_count == viol_before, "la reaparición legítima no genera infracciones")

	# Teletransporte "disfrazado" de reaparición: sin avisar con srv_respawn.
	var bad := race.submit_state(0, _state(0, t + 50, _ground_pos(expected.x + 5000.0)), race.start_ms + t + 50, 5)
	check(not bad.ok and bad.reason == "teleport", "teletransporte sin aviso de reaparición se rechaza (%s)" % bad.reason)


func _test_disqualification_and_stale() -> void:
	var race := _make_race(2)
	race.tick(race.start_ms + 10)
	var events: Array = []
	race.event.connect(func(slot: int, kind: String, data: Dictionary) -> void: events.append({"slot": slot, "kind": kind}))
	race.submit_state(0, _state(0, 100, _ground_pos(400.0)), race.start_ms + 100, 5)
	# Duplicado / fuera de orden: se ignora sin sumar infracciones.
	var seq_pkt := _state(0, 150, _ground_pos(420.0))
	race.submit_state(0, seq_pkt, race.start_ms + 150, 5)
	var dup := race.submit_state(0, seq_pkt, race.start_ms + 160, 5)
	check(not dup.ok and dup.reason == "stale" and race.racer(0).rejected_count == 0, "paquete duplicado ignorado sin penalizar")
	# Trampa persistente → descalificación.
	var now := 400
	for i in 12:
		now += 100
		race.submit_state(0, _state(0, now, _ground_pos(9000.0 + i)), race.start_ms + now, 5)
	check(race.racer(0).disqualified, "demasiadas infracciones descalifican al jugador")
	check(events.any(func(e: Dictionary) -> bool: return e.kind == "disqualified" and e.slot == 0), "se emite el evento de descalificación")
	check(events.any(func(e: Dictionary) -> bool: return e.kind == "correction"), "el servidor envía correcciones al cliente que se desvía")
	var after := race.submit_state(0, _state(0, now + 100, _ground_pos(500.0)), race.start_ms + now + 100, 5)
	check(not after.ok and after.reason == "inactive", "un descalificado ya no puede reportar")
	check(not race.racer(1).disqualified, "los demás jugadores no se ven afectados")


func _test_ranking_and_results() -> void:
	var race := _make_race(3, ["rookie", "storm", "falcon"])
	race.tick(race.start_ms + 10)
	var a := race.racer(0)
	var b := race.racer(1)
	var c := race.racer(2)
	# A reapareció atrás pero ya cruzó el checkpoint 3; B va más adelante en x pero solo cruzó el 2.
	a.checkpoint = 3
	a.pos = _ground_pos(geo.checkpoint_xs[3] - 60.0)
	b.checkpoint = 2
	b.pos = _ground_pos(geo.checkpoint_xs[2] + 4000.0)
	c.checkpoint = 0
	c.pos = _ground_pos(geo.checkpoint_xs[0] + 100.0)
	var order := race.ranking()
	check(order[0] == a and order[1] == b and order[2] == c, "la clasificación usa checkpoints + progreso, no solo la posición X")
	check(race.rank_of(0) == 1 and race.rank_of(2) == 3, "rank_of coincide con la clasificación")

	# Quien termina va delante aunque otro tenga más progreso (no puede: pero el orden por tiempo se respeta).
	b.finished = true
	b.finish_ms = 80000
	c.finished = true
	c.finish_ms = 70000
	order = race.ranking()
	check(order[0] == c and order[1] == b and order[2] == a, "primero los que terminan, ordenados por tiempo")

	# Resultados y recompensas calculadas por el servidor.
	a.dnf = true
	a.dnf_reason = "tiempo_agotado"
	a.coins_taken = {1: true, 2: true, 3: true}
	race.race_over.connect(func() -> void: pass)
	var res := race.build_results()
	var p0: Dictionary = res.players[0]
	check(p0.slot == 2 and p0.position == 1 and p0.finished, "resultados: el ganador es el de menor tiempo")
	check(p0.reward.position_bonus > 0 and p0.reward.finish == track.reward_coins, "el ganador recibe recompensa de meta y de puesto")
	var last: Dictionary = res.players[2]
	check(last.slot == 0 and not last.finished and last.reward.finish == 0 and last.reward.pickups == 3 * RewardCalculator.COIN_VALUE, "quien no termina solo cobra sus monedas validadas")
	check(res.count == 3, "el resultado conoce cuántos jugadores corrieron")


func _test_timeouts_and_departures() -> void:
	var race := _make_race(3)
	var events: Array = []
	var overs: Array = []
	race.event.connect(func(slot: int, kind: String, data: Dictionary) -> void: events.append({"slot": slot, "kind": kind}))
	race.race_over.connect(func() -> void: overs.append(true))
	race.tick(race.start_ms + 10)
	race.player_left(1, "desconectado")
	check(race.racer(1).disconnected and race.racer(1).dnf, "un jugador que se desconecta queda como DNF")
	check(events.any(func(e: Dictionary) -> bool: return e.kind == "player_left" and e.slot == 1), "se avisa de la desconexión al resto")
	check(race.phase == ServerRace.Phase.RACING, "la carrera continúa para los demás")
	# Sin señal: tiempo de espera.
	race.tick(race.start_ms + int(NetProtocol.STALL_TIMEOUT_S * 1000.0) + 500)
	check(race.racer(0).dnf and race.racer(0).dnf_reason == "timeout", "sin reportes durante %.0f s el jugador queda DNF" % NetProtocol.STALL_TIMEOUT_S)
	check(race.phase == ServerRace.Phase.DONE and overs.size() == 1, "cuando nadie sigue activo la carrera termina una sola vez")

	# Plazo tras el primer finalista.
	var race2 := _make_race(2)
	race2.tick(race2.start_ms + 10)
	var r0 := race2.racer(0)
	r0.checkpoint = geo.checkpoint_count() - 1
	r0.pos = _ground_pos(geo.finish_x - 20.0)
	r0.last_t = 49000
	race2.submit_state(0, _state(0, 49050, _ground_pos(geo.finish_x + 10.0)), race2.start_ms + 49050, 5)
	check(r0.finished and race2.finish_deadline_ms > 0, "el primer finalista abre un plazo para los demás")
	race2.racer(1).last_recv_ms = race2.finish_deadline_ms - 500  # sigue enviando: solo el plazo lo elimina
	race2.tick(race2.finish_deadline_ms + 10)
	check(race2.racer(1).dnf and race2.racer(1).dnf_reason == "tiempo_agotado" and race2.phase == ServerRace.Phase.DONE, "vencido el plazo, quien no terminó es DNF y acaba la carrera")
