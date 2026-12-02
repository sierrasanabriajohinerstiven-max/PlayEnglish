extends TestCase
## Carrera 3D (Race3D): se construye la pista 3D desde el perfil 2D, la moto avanza,
## salta un cañón sin caerse, recoge letras, hace una pirueta, cruza los checkpoints
## en orden, llega a la meta y pide ordenar la palabra con las mismas recompensas.

var _scene: Race3D
var _finished: Array = []


func _set_axis(action: StringName, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func run() -> void:
	SaveManager.reset_directory("user://_test_save_race3d")
	GameManager.current_request = RaceRequest.new()
	_scene = (load("res://scenes/race/OfflineRace3D.tscn") as PackedScene).instantiate()
	_scene.skip_countdown = true
	add_child(_scene)
	await steps(10)
	var race := _scene.race
	var bike := _scene.bike
	var track := _scene.track
	race.race_finished.connect(func(r: RaceResult) -> void: _finished.append(r))
	var cps: Array[int] = []
	race.checkpoint_passed.connect(func(i: int, _t: float) -> void: cps.append(i))

	check(race.is_racing(), "la carrera 3D arranca")
	check(track.length > 500.0 and track.finish_s < track.length, "la pista 3D sale del perfil 2D (%.0f m)" % track.length)
	check(track.checkpoint_s.size() == race.checkpoint_total and race.checkpoint_total >= 4, "checkpoints en 3D (%d)" % race.checkpoint_total)
	check(absf(track.height(10.0) - 0.0) < 3.0, "la altura arranca cerca de 0")
	var letters := _scene._pickups.filter(func(p: Dictionary) -> bool: return p.kind == &"letter")
	check(letters.size() == _scene.word.length(), "hay una letra en la pista por cada letra de la palabra (%s)" % _scene.word)

	# Pirueta: en el aire, inclinarse atrás da una vuelta (se fuerza un salto alto).
	var tricks_before := _scene.tricks
	bike.y += 14.0
	bike.vy = 9.0
	bike.airborne = true
	_set_axis(InputConfig.LEAN_BACK, true)
	var guard := 0.0
	var start_pitch := bike.pitch
	while bike.pitch - start_pitch < TAU * 0.55 and guard < 3.0:
		await steps(1)
		guard += 1.0 / Engine.physics_ticks_per_second
	_set_axis(InputConfig.LEAN_BACK, false)
	# Frena el giro para aterrizar recto, como haría el jugador (inclinarse hacia delante).
	while bike.airborne and bike.pitch_rate > 0.5:
		_set_axis(InputConfig.LEAN_FORWARD, absf(angle_difference(bike.pitch, 0.0)) < 2.0)
		await steps(1)
	_set_axis(InputConfig.LEAN_FORWARD, false)
	await wait_until(func() -> bool: return not bike.airborne, 4.0)
	await wait_sim(0.8)
	log_line("pirueta: pitch=%.2f trucos=%d estado=%d" % [bike.pitch, _scene.tricks, bike.state])
	check(_scene.tricks > tricks_before, "un backflip en 3D cuenta como pirueta con elogio en inglés")

	# Piloto automático: acelera y se pone en el carril de la próxima letra.
	_scene._autopilot = true
	_set_axis(InputConfig.ACCELERATE, true)
	var t := 0.0
	var next_log := 20.0
	var max_air := 0.0
	var max_at := ""
	while _finished.is_empty() and t < 400.0:
		await steps(4)
		t += 4.0 / Engine.physics_ticks_per_second
		var air := bike.y - maxf(track.height(bike.s), track.side_height(bike.s))
		if air > max_air:
			max_air = air
			max_at = "s=%.0f y=%.1f suelo=%.1f lado=%.1f v=%.1f vy=%.1f" % [bike.s, bike.y, track.height(bike.s), track.side_height(bike.s), bike.speed, bike.vy]
		if t >= next_log:
			next_log += 20.0
			log_line("t=%3.0fs s=%6.0f v=%4.1f cp=%d caídas=%d letras=%d" % [t, bike.s, bike.speed, race.last_checkpoint, race.crashes, _scene.picked.size()])
	_set_axis(InputConfig.ACCELERATE, false)
	check(not _finished.is_empty(), "la moto 3D llega a la meta")
	log_line("vuelo más alto: " + max_at)
	check(max_air < 14.0, "la moto no sale disparada al cielo (máx. %.1f m sobre el suelo)" % max_air)
	check(cps == range(race.checkpoint_total), "checkpoints en orden")
	check(_scene.collected.all(func(c: bool) -> bool: return c), "recoge todas las letras (%s)" % str(_scene.picked))
	check(race.coins_collected > 10, "recoge monedas (%d)" % race.coins_collected)
	if not _finished.is_empty():
		var r: RaceResult = _finished[0]
		check(r.finished and not r.lost, "carrera ganada con todas las letras")
		check(SaveManager.data.coins >= r.reward_coins and r.reward_coins > 0, "recompensa guardada (%d)" % r.reward_coins)
		await wait_sim(2.0)
		check(_scene._order != null, "en la meta se pide ordenar la palabra")
		if _scene._order != null:
			_scene._order.cancel()
		await steps(4)
		check(_scene.results.is_open(), "se muestran los resultados")
		_scene.results.replay_requested.emit()
		await steps(4)
		check(not _scene.results.is_open() and race.last_checkpoint == -1 and bike.s < 20.0, "VOLVER A JUGAR reinicia la carrera 3D")
	_scene._autopilot = false
	_scene.queue_free()
	await steps(2)
