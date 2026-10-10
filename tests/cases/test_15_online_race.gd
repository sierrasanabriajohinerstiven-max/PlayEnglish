extends TestCase
## Carrera online completa con servidor real y bots con física real:
## sincronización, interpolación, checkpoints/meta/posiciones validados por el
## servidor, resultados y recompensas, desconexión a mitad de carrera y tramposos.

var rig: NetRig
var bots: Array[NetBot] = []


func _bot(player_name: String, vehicle: String, cheat: String = "") -> NetBot:
	var net := rig.new_client("B%d" % bots.size())
	var bot := NetBot.new()
	bot.cheat = cheat
	add_child(bot)
	bot.attach(net)
	rig.connect_client(net, player_name)
	await wait_until(func() -> bool: return net.is_welcomed, 5.0)
	bots.append(bot)
	bot.set_meta("vehicle", vehicle)
	return bot


func _lobby_and_start(code_holder: Array) -> void:
	var host := bots[0]
	host.lobby_model.create_room(str(host.get_meta("vehicle")), "valle_rojo")
	await wait_until(func() -> bool: return host.lobby_model.in_room, 3.0)
	var code := host.lobby_model.code()
	code_holder.append(code)
	for i in range(1, bots.size()):
		bots[i].lobby_model.join_room(code, str(bots[i].get_meta("vehicle")))
		bots[i].lobby_model.set_ready(true)
	await wait_until(func() -> bool: return host.lobby_model.players().size() == bots.size(), 3.0)
	await wait_sim(0.3)
	host.lobby_model.start_race()
	await wait_until(func() -> bool: return bots[bots.size() - 1].my_slot >= 0, 3.0)


func _all_have_results(list: Array) -> bool:
	for b in list:
		if b.results.is_empty():
			return false
	return true


func _server_race() -> ServerRace:
	for code in rig.server.server.rooms.rooms:
		return rig.server.server.rooms.rooms[code].race
	return null


func run() -> void:
	await _test_clean_race()
	await _test_disconnect_and_cheaters()


func _test_clean_race() -> void:
	rig = NetRig.create(self, {"min_players": 2})
	bots.clear()
	await _bot("Johiner", "rookie")
	await _bot("Carlos", "storm")
	await _bot("Andres", "falcon")
	var code: Array = []
	await _lobby_and_start(code)
	var race := _server_race()
	check(race != null, "el servidor creó la carrera")
	var slots := {}
	for b in bots:
		slots[b.my_slot] = true
		check(b.start_ms == bots[0].start_ms, "todos comparten la salida (%s)" % b.net.get_parent().name)
	check(slots.size() == 3, "cada jugador tiene su puesto de salida")

	var done := await wait_until(func() -> bool: return _all_have_results(bots), 130.0)
	check(done, "los 3 jugadores reciben los resultados del servidor")
	if not done:
		for b in bots:
			log_line("bot %d: cp=%d finished=%s results=%s" % [b.my_slot, b.confirmed_cp, b.finished_locally, not b.results.is_empty()])
		rig.shutdown()
		return

	var res: Dictionary = bots[0].results
	log_line("resultados: " + str(res.players.map(func(p: Dictionary) -> String: return "%d° %s %.2fs +%d" % [p.position, p.name, float(p.time_ms) / 1000.0, p.reward.total])))
	check(res.players.size() == 3 and res.count == 3, "resultado con los 3 jugadores")
	var same := true
	for b in bots:
		if b.results.players[0].name != res.players[0].name:
			same = false
	check(same, "todos reciben el mismo resultado")
	var positions := {}
	var ordered := true
	var last_time := -1
	for p: Dictionary in res.players:
		positions[p.position] = true
		if not p.finished or p.time_ms < last_time:
			ordered = false
		last_time = p.time_ms
		check_between(float(p.time_ms) / 1000.0, 50.0, 120.0, "tiempo de %s razonable" % p.name)
		check(p.checkpoints == race.geo.checkpoint_count(), "%s cruzó todos los checkpoints validados" % p.name)
		check(p.coins > 0 and p.reward.pickups == p.coins * RewardCalculator.COIN_VALUE, "%s: monedas validadas por el servidor (%d)" % [p.name, p.coins])
		check(p.reward.finish == race.track.reward_coins and p.reward.total > 0, "%s: recompensa calculada por el servidor (+%d)" % [p.name, p.reward.total])
	check(positions.size() == 3 and ordered, "posiciones 1..3 ordenadas por tiempo")
	check(res.players[0].reward.position_bonus > res.players[1].reward.position_bonus, "el ganador cobra más bonificación de puesto")
	# El servidor jamás rechazó a un jugador honesto.
	for r in race.racers:
		check(r.rejected_count == 0, "%s: sin infracciones (%d)" % [r.player_name, r.rejected_count])
		check(r.accepted_count > 600, "%s: reportes aceptados (%d)" % [r.player_name, r.accepted_count])
	# Los demás jugadores se ven fluidos.
	for b in bots:
		for other in range(3):
			if other == b.my_slot:
				continue
			var step := b.max_ghost_step(other)
			check(step < 220.0, "fantasma %d visto por %d sin saltos (máx %.0f px entre fotogramas)" % [other, b.my_slot, step])
	check(bots[0].count_events("checkpoint") == race.geo.checkpoint_count(), "el servidor confirmó cada checkpoint al jugador")
	check(bots[0].count_events("player_finished") >= 2, "se avisó de los demás que terminaron")
	# Rematch: volver al lobby.
	for b in bots:
		b.net.back_to_lobby()
	await wait_sim(0.5)
	var room: Room = null
	for c in rig.server.server.rooms.rooms:
		room = rig.server.server.rooms.rooms[c]
	check(room != null and room.state == Room.State.LOBBY and room.race == null, "tras los resultados la sala vuelve al lobby")
	for b in bots:
		b.queue_free()
	rig.shutdown()
	await get_tree().process_frame


func _test_disconnect_and_cheaters() -> void:
	rig = NetRig.create(self, {"min_players": 2})
	bots.clear()
	await _bot("Honesto", "rookie")
	await _bot("Se_va", "rookie")
	await _bot("Saltarin", "rookie", "teleport")
	await _bot("Turbo", "rookie", "turbo")
	var code: Array = []
	await _lobby_and_start(code)
	var race := _server_race()
	bots[1].stop_after_ms = 25000   # el segundo jugador abandona la conexión a los 25 s
	var honest := bots[0]
	var done := await wait_until(func() -> bool: return not honest.results.is_empty(), 160.0)
	check(done, "la carrera termina aunque un jugador se desconecte y otros hagan trampas")
	if not done:
		rig.shutdown()
		return
	var by_name := {}
	for p: Dictionary in honest.results.players:
		by_name[p.name] = p
	log_line("resultados: " + str(honest.results.players.map(func(p: Dictionary) -> String: return "%d° %s fin=%s %s" % [p.position, p.name, p.finished, p.dnf_reason])))
	check(honest.count_events("player_left") >= 1, "los demás reciben 'Jugador desconectado'")
	check(by_name["Honesto"].finished, "el jugador honesto termina la carrera")
	check(not by_name["Se_va"].finished and by_name["Se_va"].dnf_reason != "", "el desconectado figura como no finalizado (%s)" % by_name["Se_va"].dnf_reason)
	check(by_name["Se_va"].reward.finish == 0, "el desconectado no cobra recompensa de meta")
	check(not by_name["Saltarin"].finished, "el que se teletransporta no termina (%s)" % by_name["Saltarin"].dnf_reason)
	check(str(by_name["Saltarin"].dnf_reason).begins_with("descalificado"), "el que se teletransporta queda descalificado")
	check(bots[2].corrections > 0, "el servidor le envió correcciones al tramposo (%d)" % bots[2].corrections)
	check(bots[2].count_events("disqualified") == 1, "el tramposo recibe el aviso de descalificación")
	# Límite conocido del modelo (física en el cliente): quien modifica sus estadísticas puede
	# ir más rápido DENTRO de los límites plausibles. El servidor acota la ventaja; la solución
	# completa sería re-simular en el servidor (ver server/README.md).
	var turbo_dnf: bool = not by_name["Turbo"].finished
	var turbo_ms: int = by_name["Turbo"].time_ms
	var honest_ms: int = by_name["Honesto"].time_ms
	log_line("turbo: fin=%s %d ms vs honesto %d ms" % [by_name["Turbo"].finished, turbo_ms, honest_ms])
	check(turbo_dnf or turbo_ms >= int(honest_ms * 0.6), "la ventaja del cliente modificado queda acotada (≥60 %% del tiempo honesto)")
	var hr := race.racer(0)
	check(hr.rejected_count == 0, "el honesto no recibió infracciones por culpa de los demás")
	for b in bots:
		b.queue_free()
	rig.shutdown()
	await get_tree().process_frame
