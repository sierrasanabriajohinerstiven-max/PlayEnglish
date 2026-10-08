extends TestCase
## Medición de rendimiento de la simulación (sin render): coste por tick con 1 y 8 motos.
## Presupuesto: a 120 Hz un tick tiene 8.3 ms; en móvil de gama media queremos < 2 ms en PC.


func _bench(n: int) -> Dictionary:
	var td := GameData.track(&"valle_rojo")
	var rigs: Array[PhysicsRig] = []
	rigs.append(PhysicsRig.create_on_track(self, td, &"rookie"))
	var motos: Array[Motorcycle] = [rigs[0].moto]
	for i in range(1, n):  # el resto comparte la pista del primero
		var m := Motorcycle.new()
		rigs[0].add_child(m)
		var data := GameData.vehicle(&"rookie")
		m.build(data, VehicleStats.from_data(data), GameData.terrains(), Transform2D.IDENTITY, false, false)
		m.recover(rigs[0].track.ground_transform_at(TrackManager.SPAWN_X, m.ride_height()))
		motos.append(m)
	await wait_sim(1.0)
	var frames := 600
	var t0 := Time.get_ticks_usec()
	for f in frames:
		for m in motos:
			Autopilot.drive(m, rigs[0].track.points)
		await get_tree().physics_frame
	var per_tick_ms := float(Time.get_ticks_usec() - t0) / 1000.0 / frames
	var objs := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for r in rigs:
		r.queue_free()
	await get_tree().process_frame
	return {"ms": per_tick_ms, "objects": objs}


func run() -> void:
	var one: Dictionary = await _bench(1)
	var eight: Dictionary = await _bench(8)
	log_line("1 moto: %.2f ms/tick | 8 motos: %.2f ms/tick | objetos %d" % [one.ms, eight.ms, eight.objects])
	check(one.ms < 2.0, "1 moto: coste de simulación < 2 ms/tick (%.2f)" % one.ms)
	check(eight.ms < 6.0, "8 motos en pista: < 6 ms/tick (%.2f)" % eight.ms)
