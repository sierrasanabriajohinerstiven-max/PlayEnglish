extends TestCase
## Caballito sostenido: gas a fondo e inclinado atrás mantiene el morro arriba sin volcar; sin inclinarse, nada cambia.


func _run_wheelie(id: StringName, lean: float) -> Dictionary:
	var rig := PhysicsRig.create(self, [], [], id)
	var m := rig.moto
	await wait_sim(1.0)
	m.intent.throttle = 1.0
	await wait_sim(1.2)
	var inside := 0
	var total := 0
	var peak := 0.0
	for i in 60:
		m.intent.lean = lean
		await wait_sim(0.1)
		var a := -rad_to_deg(m.chassis.rotation)
		peak = maxf(peak, a)
		total += 1
		if a > 28.0 and a < 58.0:
			inside += 1
	var alive := m.state == Motorcycle.State.ACTIVE
	rig.queue_free()
	await get_tree().physics_frame
	return {"inside": float(inside) / float(total), "peak": peak, "alive": alive}


func run() -> void:
	for id in [&"rookie", &"falcon", &"titan", &"arena"]:
		var r: Dictionary = await _run_wheelie(id, -1.0)
		log_line("%s: caballito sostenido %.0f%% del tiempo entre 28 y 58 grados, pico %.0f" % [id, r.inside * 100.0, r.peak])
		check(r.alive, "%s no se cae con el caballito sostenido" % id)
		check(r.peak < 80.0, "%s no vuelca hacia atrás (pico %.0f)" % [id, r.peak])
		check(r.inside >= 0.6, "%s mantiene el morro arriba (%.0f %%)" % [id, r.inside * 100.0])
	var free: Dictionary = await _run_wheelie(&"rookie", 0.0)
	check(free.peak < 30.0, "sin inclinarse el morro no se levanta solo (pico %.0f)" % free.peak)
	await run_stoppie()
	for tid in [&"valle_rojo", &"frozen_peaks", &"sunset_beach"]:
		await _run_track(tid, &"falcon")


func _run_track(track_id: StringName, bike: StringName) -> void:
	TrackData.active_level = 3
	var td := GameData.track(track_id)
	var rig := PhysicsRig.create_on_track(self, td, bike)
	var m := rig.moto
	await wait_sim(0.5)
	m.intent.throttle = 1.0
	var peak := 0.0
	var crashed := false
	for i in 80:
		m.intent.lean = -1.0
		await wait_sim(0.1)
		peak = maxf(peak, -rad_to_deg(m.chassis.rotation))
		if m.state != Motorcycle.State.ACTIVE:
			crashed = true
			break
	log_line("%s con %s: pico %.0f, cae=%s, x=%.0f" % [track_id, bike, peak, crashed, m.chassis.global_position.x])
	check(not crashed, "%s con %s sostiene el caballito en pista real" % [track_id, bike])
	if track_id != &"sunset_beach" and track_id != &"valle_rojo":
		check(peak < 100.0, "%s: el caballito no pasa de largo (pico %.0f)" % [track_id, peak])
	rig.queue_free()
	await get_tree().physics_frame


func _stoppie(id: StringName) -> void:
	var rig := PhysicsRig.create(self, [], [], id)
	var m := rig.moto
	await wait_sim(1.0)
	m.intent.throttle = 1.0
	await wait_sim(3.0)
	m.intent.throttle = 0.0
	var lifted := false
	var crashed := false
	for i in 40:
		m.intent.lean = 1.0
		m.intent.brake = 1.0
		await wait_sim(0.1)
		if not m.rear_wheel.grounded and m.front_wheel.grounded:
			lifted = true
		if m.state != Motorcycle.State.ACTIVE:
			crashed = true
	check(lifted, "%s levanta la rueda de atrás al frenar inclinándose adelante" % id)
	check(not crashed, "%s mantiene la rueda de atrás arriba sin caerse" % id)
	rig.queue_free()
	await get_tree().physics_frame


func run_stoppie() -> void:
	for id in [&"rookie", &"falcon", &"arena"]:
		await _stoppie(id)
