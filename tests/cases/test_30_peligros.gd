extends TestCase
## Cada bioma tiene su dificultad: viento, gasolina o gravedad. Y las pistas se desbloquean una a una.


func _distance(track_id: StringName, apply: bool, seconds: float) -> Dictionary:
	TrackData.active_level = 4
	var td := GameData.track(track_id)
	var rig := PhysicsRig.create_on_track(self, td, &"rookie")
	if apply:
		rig.moto.apply_hazards(td)
	await wait_sim(0.5)
	var x0 := rig.moto.chassis.global_position.x
	var t := 0.0
	while t < seconds:
		Autopilot.drive(rig.moto, rig.track.points)
		await steps(2)
		t += 2.0 / Engine.physics_ticks_per_second
	var res := {"dist": rig.moto.chassis.global_position.x - x0, "fuel": rig.moto.physics.fuel, "engine": rig.moto.physics.engine_running, "gravity": rig.moto.rig.gravity_scale}
	rig.queue_free()
	await get_tree().physics_frame
	return res


func run() -> void:
	# Orden de desbloqueo: cada pista pide haber terminado la anterior.
	var list := GameData.track_list()
	var ids: Array[StringName] = []
	for t in list:
		ids.append(t.id)
	check(ids == [&"practica", &"valle_rojo", &"frozen_peaks", &"haunted_hollow", &"sunset_beach", &"crystal_caverns", &"sky_islands", &"volcano_rush", &"sakura_peaks", &"savanna_run"], "las pistas salen en orden: %s" % [ids])
	var chain := [&"valle_rojo", &"frozen_peaks", &"haunted_hollow", &"sunset_beach", &"crystal_caverns", &"sky_islands", &"volcano_rush", &"sakura_peaks", &"savanna_run"]
	for i in range(1, chain.size()):
		var t := GameData.track(chain[i])
		check(t.requires_track == chain[i - 1] and not t.unlocked_by_default and t.unlock_cost > 0, "%s pide terminar %s" % [chain[i], chain[i - 1]])
	var p := PlayerData.new()
	p.coins = 99999
	check(ProgressionManager.track_state(p, GameData.track(&"frozen_peaks")) == ProgressionManager.TrackState.LOCKED, "Frozen Peaks está bloqueada sin haber terminado Valle Rojo")
	p.records["valle_rojo"] = {"time": 40.0}
	check(ProgressionManager.track_state(p, GameData.track(&"frozen_peaks")) == ProgressionManager.TrackState.BUYABLE, "al terminar Valle Rojo se puede comprar Frozen Peaks")

	# Nieve: viento en contra.
	check(GameData.track(&"frozen_peaks").wind < 0.0, "la nieve tiene viento en contra")
	var free := await _distance(&"frozen_peaks", false, 5.0)
	var windy := await _distance(&"frozen_peaks", true, 5.0)
	check(windy.dist < free.dist - 20.0, "el viento frena la moto (%.0f vs %.0f px)" % [windy.dist, free.dist])

	# Luna: gravedad baja y se tarda en volver al suelo.
	var moon := GameData.track(&"sky_islands")
	check(moon.gravity_scale < 1.0, "las islas tienen poca gravedad")
	var m := await _distance(&"sky_islands", true, 1.0)
	check(is_equal_approx(float(m.gravity), moon.gravity_scale), "la gravedad se aplica a la moto")
	await _fall_time()
	TrackData.active_level = 4


func _fall_time() -> void:
	var times := []
	for g in [1.0, 0.3]:
		var rig := PhysicsRig.create(self)
		rig.moto.rig.gravity_scale = g
		rig.moto.physics.gravity_scale = g
		await wait_sim(1.0)
		rig.moto.recover(Transform2D(0.0, rig.moto.chassis.global_position + Vector2(0.0, -600.0)))
		var t := 0.0
		while t < 6.0 and not (rig.moto.rear_wheel.grounded or rig.moto.front_wheel.grounded):
			await steps(2)
			t += 2.0 / Engine.physics_ticks_per_second
		times.append(t)
		rig.queue_free()
		await get_tree().physics_frame
	check(times[1] > times[0] * 1.5, "con poca gravedad se tarda más en caer (%.2f s vs %.2f s)" % [times[1], times[0]])
