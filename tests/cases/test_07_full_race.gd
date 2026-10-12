extends TestCase
## Integración: un piloto automático corre Valle Rojo completo en la escena real
## (OfflineRace). Comprueba checkpoints, caídas con reaparición, meta y resultado.

var _scene: Node
var _finished: Array = []


func _autopilot() -> void:
	var moto: Motorcycle = _scene.moto
	var track: TrackManager = _scene.track
	if moto.state != Motorcycle.State.ACTIVE:
		_release_all()
		return
	var x := moto.chassis.global_position.x
	var vx := moto.chassis.linear_velocity.x
	var look := x + clampf(vx, 0.0, 900.0) * (0.3 if moto.physics.airborne else 0.05)
	var target := TrackProfile.slope_angle_at(track.points, look)
	var err := target - moto.chassis.rotation
	err = wrapf(err, -PI, PI)
	var lean := clampf(err * 3.0 - moto.chassis.angular_velocity * 0.7, -1.0, 1.0)
	_set_axis(InputConfig.LEAN_FORWARD, maxf(lean, 0.0))
	_set_axis(InputConfig.LEAN_BACK, maxf(-lean, 0.0))
	_set_axis(InputConfig.ACCELERATE, 0.0 if moto.physics.airborne else 1.0)
	_set_axis(InputConfig.BRAKE, 0.0)


func _set_axis(action: StringName, strength: float) -> void:
	if strength > 0.01:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _release_all() -> void:
	for a in InputConfig.DRIVE_ACTIONS:
		Input.action_release(a)


func run() -> void:
	SaveManager.reset_directory("user://_test_save_race")
	GameManager.current_request = RaceRequest.new()
	var packed := load("res://scenes/race/OfflineRace.tscn") as PackedScene
	_scene = packed.instantiate()
	_scene.skip_countdown = true
	add_child(_scene)
	await steps(10)

	var race: RaceManager = _scene.race
	var moto: Motorcycle = _scene.moto
	race.race_finished.connect(func(r: RaceResult) -> void: _finished.append(r))
	var cps: Array[int] = []
	race.checkpoint_passed.connect(func(i: int, _t: float) -> void: cps.append(i))
	check(race.is_racing(), "la carrera arranca (skip_countdown)")
	_scene.english.collected.fill(true)
	check(race.checkpoint_total >= 4, "la carrera conoce sus checkpoints (%d)" % race.checkpoint_total)

	var max_time := 520.0
	var t := 0.0
	var next_log := 10.0
	while _finished.is_empty() and t < max_time:
		_autopilot()
		await steps(2)
		t += 2.0 / Engine.physics_ticks_per_second
		if t >= next_log:
			next_log += 10.0
			log_line("t=%3.0fs x=%6.0f vel=%4.0f cp=%d caídas=%d" % [
				t, moto.chassis.global_position.x, moto.speed(), race.last_checkpoint, race.crashes])
	_release_all()

	log_line("terminó=%s tiempo=%.1f s caídas=%d checkpoints=%s" % [
		not _finished.is_empty(), race.elapsed, race.crashes, str(cps)])
	check(not _finished.is_empty(), "el piloto automático llega a la meta en %.0f s" % max_time)
	check(cps == range(race.checkpoint_total), "los checkpoints se cruzaron en orden, vuelta tras vuelta %s" % str(cps))
	if not _finished.is_empty():
		var r: RaceResult = _finished[0]
		check_between(r.time, 25.0, 500.0, "tiempo de carrera razonable")
		check(r.checkpoints_reached == race.checkpoint_total, "resultado: todos los checkpoints")
		check(r.coins_collected == 0, "ya no hay monedas en el camino (%d)" % r.coins_collected)
		check(r.new_record, "primera meta = récord personal")
		check(r.reward_coins == _scene.last_breakdown.total and r.reward_coins >= 150, "recompensa calculada (%d)" % r.reward_coins)
		check(SaveManager.data.coins == r.reward_coins, "las monedas se abonan al perfil")
		check(is_equal_approx(SaveManager.data.records["valle_rojo"]["time"], r.time), "el récord se guarda en el perfil")
		# El guardado en disco ya contiene la carrera (cierre inesperado = no se pierde).
		var coins_saved := SaveManager.data.coins
		SaveManager.data = PlayerData.new()
		SaveManager.load_game()
		check(SaveManager.data.coins == coins_saved, "tras recargar desde disco siguen las monedas")
		await wait_sim(2.0)
		check(_scene.english._order != null, "al llegar a la meta se pide ordenar la palabra")
		_scene.english._order.cancel()
		await steps(4)
		check(_scene.results.is_open(), "se muestra la pantalla de resultados")
		check(SaveManager.data.coins == r.reward_coins, "el bonus de inglés se abona al perfil")
		check(not _scene.pause_menu.enabled, "la pausa se desactiva sobre los resultados")
		# Volver a jugar.
		_scene.results.replay_requested.emit()
		await steps(4)
		check(not _scene.results.is_open() and race.last_checkpoint == -1 and race.elapsed < 0.2, "VOLVER A JUGAR reinicia la carrera")
		check(_scene.pause_menu.enabled, "la pausa vuelve a estar disponible")
	_scene.queue_free()
