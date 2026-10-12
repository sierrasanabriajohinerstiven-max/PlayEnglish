extends TestCase
## Caída → pausa → reaparición en el último checkpoint; reinicio con R; pausa con ESC.

var _scene: Node


func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await steps(2)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await steps(1)


func run() -> void:
	GameManager.current_request = RaceRequest.new()
	_scene = (load("res://scenes/race/OfflineRace.tscn") as PackedScene).instantiate()
	_scene.skip_countdown = true
	add_child(_scene)
	await steps(10)
	var race: RaceManager = _scene.race
	var moto: Motorcycle = _scene.moto
	var track: TrackManager = _scene.track

	# Llegar al primer checkpoint "teletransportando" la moto justo antes (no es una prueba de conducción).
	var cp0 := track.checkpoints[0]
	moto.teleport(track.ground_transform_at(cp0.position.x - 150.0, moto.ride_height()))
	moto.set_drive_enabled(true)
	Input.action_press(InputConfig.ACCELERATE)
	var t := 0.0
	while race.last_checkpoint < 0 and t < 6.0:
		await steps(2)
		t += 2.0 / Engine.physics_ticks_per_second
	Input.action_release(InputConfig.ACCELERATE)
	check(race.last_checkpoint == 0, "cruzar el checkpoint 0 lo registra (último=%d)" % race.last_checkpoint)

	# Caída: boca abajo.
	var crashes: Array[StringName] = []
	moto.crashed.connect(func(r: StringName) -> void: crashes.append(r))
	var pos := moto.chassis.global_position
	moto.teleport(Transform2D(PI, pos + Vector2(500.0, -40.0)))
	await wait_sim(1.2)
	check(moto.state == Motorcycle.State.CRASHED, "boca abajo → caída detectada (%s)" % str(crashes))
	check(not moto.physics.drive_enabled, "tras caer el motor queda sin control")
	check(race.crashes == 1, "la carrera contabiliza la caída")

	# Pequeña pausa y reinicio automático.
	var back := [false]
	moto.respawned.connect(func() -> void: back[0] = true)
	var waited := 0.0
	while not back[0] and waited < RaceScene.CRASH_RESPAWN_DELAY + 2.0:
		await steps(2)
		waited += 2.0 / Engine.physics_ticks_per_second
	await steps(2)
	check(moto.state == Motorcycle.State.ACTIVE, "tras la pausa la moto reaparece")
	var expect_x := cp0.position.x - 60.0
	check_between(moto.chassis.global_position.x, expect_x - 40.0, expect_x + 40.0, "reaparece en el último checkpoint")
	check(moto.speed() < 80.0, "reaparece casi parada (%.0f px/s)" % moto.speed())
	check(race.is_racing() and moto.physics.drive_enabled, "puede volver a conducir")

	# Reinicio con R.
	await _press(InputConfig.RESTART)
	await steps(4)
	check(race.last_checkpoint == -1 and race.crashes == 0, "R reinicia el estado de la carrera")
	check_between(moto.chassis.global_position.x, TrackManager.SPAWN_X - 60.0, TrackManager.SPAWN_X + 60.0, "R devuelve la moto a la salida")
	check(race.elapsed < 0.2, "R reinicia el cronómetro (%.2f)" % race.elapsed)

	# Pausa con ESC.
	await wait_sim(0.5)
	var x_before := moto.chassis.global_position
	await _press(InputConfig.PAUSE)
	check(get_tree().paused and _scene.pause_menu.is_open(), "ESC abre el menú de pausa")
	await wait_sim(0.5)
	check(moto.chassis.global_position.distance_to(x_before) < 1.0, "en pausa la física no avanza")
	await _press(InputConfig.PAUSE)
	check(not get_tree().paused, "ESC de nuevo reanuda")
	_scene.queue_free()
