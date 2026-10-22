extends TestCase
## Huecos con cuchillas en Valle Rojo, agua sin polígonos rotos, fondo fijo y sin piezas del dibujo antiguo.


func run() -> void:
	_gaps_in_data()
	await _spikes_in_race()
	_water_columns()
	_backdrop_is_fixed()
	check(not ClassDB.class_exists(&"BikeDebris") and not FileAccess.file_exists("res://scripts/vehicles/BikeDebris.gd"),
		"ya no existe el código de las piezas que se caían (dibujo antiguo)")


func _gaps_in_data() -> void:
	var td := GameData.track(&"valle_rojo")
	var gaps := 0
	for seg in td.segments:
		if seg.kind == TrackSegment.Kind.VALLEY and seg.amount >= 500.0 and seg.min_level == 0:
			gaps += 1
	check(gaps >= 2, "Valle Rojo tiene al menos 2 saltos con hueco desde el nivel A1 (%d)" % gaps)


func _spikes_in_race() -> void:
	SaveManager.reset_directory("user://_test_save_spikes")
	SaveManager.data.settings["english_level"] = "A1"
	var req := RaceRequest.new()
	req.track_id = &"valle_rojo"
	req.vehicle_id = &"rookie"
	GameManager.current_request = req
	var scene := (load("res://scenes/race/OfflineRace.tscn") as PackedScene).instantiate()
	scene.skip_countdown = true
	add_child(scene)
	await steps(10)
	var track: TrackManager = scene.track
	check(track.abysses.size() >= 2 and track.abysses[0].has("rim") and track.abysses[0].has("depth"), "los huecos mortales guardan su borde y profundidad (%d)" % track.abysses.size())
	var fields := 0
	for c in track.get_children():
		if c is SpikeField:
			fields += 1
	check(fields == track.abysses.size(), "hay un campo de cuchillas por cada hueco (%d de %d)" % [fields, track.abysses.size()])

	var a: Dictionary = track.abysses[0]
	var mid_x: float = (float(a.x0) + float(a.x1)) * 0.5
	var gy := track.ground_y_at(mid_x)
	check(track.is_on_spikes(Vector2(mid_x, gy - 20.0)), "en el fondo del hueco, sobre las cuchillas, se pierde")
	check(not track.is_on_spikes(Vector2(mid_x, gy - 420.0)), "volando alto sobre el hueco no se toca el fondo")
	check(not track.is_on_spikes(Vector2(float(a.x0) - 300.0, track.ground_y_at(float(a.x0) - 300.0) - 30.0)), "antes del hueco no hay cuchillas")
	check(not track.is_on_spikes(Vector2(float(a.x1) + 300.0, track.ground_y_at(float(a.x1) + 300.0) - 30.0)), "después del hueco no hay cuchillas")

	var reasons: Array = []
	scene.moto.crashed.connect(func(r: StringName) -> void: reasons.append(r))
	scene.moto.teleport(Transform2D(0.0, Vector2(mid_x, gy - 30.0)))
	await wait_sim(0.6)
	check(reasons.has(&"spikes"), "caer en las cuchillas provoca la caída con causa 'spikes' (%s)" % str(reasons))
	check(scene.race.crashes >= 1, "la carrera cuenta la caída")
	# Tras el tiempo de espera reaparece en el último punto válido y sigue la carrera.
	await wait_sim(RaceScene.CRASH_RESPAWN_DELAY + 0.5)
	check(scene.moto.state == Motorcycle.State.ACTIVE and scene.moto.chassis.global_position.x < float(a.x0), "reaparece antes del hueco")
	scene.queue_free()
	await get_tree().physics_frame


func _water_columns() -> void:
	var ground := PackedVector2Array()
	for i in 41:
		var x := 1000.0 + float(i) * 20.0
		ground.append(Vector2(x, 500.0 + 60.0 * sin(PI * float(i) / 40.0)))
	var pool := WaterPool.new()
	add_child(pool)
	pool.build(1000.0, 1800.0, 500.0, ground, Color(0.38, 0.55, 0.62, 0.72))
	check(pool._col_x.size() >= 40 and pool._col_x.size() == pool._col_gy.size(), "el agua precalcula sus columnas de dibujo (%d)" % pool._col_x.size())
	check(absf(pool._ground_at(1400.0) - 560.0) < 1.0, "la altura del suelo bajo el agua se interpola bien (%.1f)" % pool._ground_at(1400.0))
	# Olas fuertes: la superficie dibujada nunca pasa por debajo del suelo (si pasara, el polígono se rompería y parpadearía).
	pool.disturb(1400.0, 40.0)
	pool.disturb(1010.0, -40.0)
	for _i in 120:
		pool._simulate()
	var ok := true
	for i in pool._col_x.size():
		if minf(pool._surface_y(pool._col_x[i]), pool._col_gy[i] - 1.0) > pool._col_gy[i]:
			ok = false
	check(ok, "con olas fuertes la superficie se mantiene sobre el suelo")
	pool.queue_free()


func _backdrop_is_fixed() -> void:
	# El fondo solo se desplaza en horizontal: subir 1500 px la cámara apenas lo mueve (antes subía y bajaba con el terreno).
	var src := FileAccess.get_file_as_string("res://scripts/race/TexturedBackdrop.gd")
	check(src.contains("clampf(cam.y * par * 0.01, -10.0, 10.0)"), "las capas del fondo casi no se mueven en vertical (máx. 10 px)")
	check(not src.contains("ground_y"), "el fondo ya no sigue la altura del suelo")
