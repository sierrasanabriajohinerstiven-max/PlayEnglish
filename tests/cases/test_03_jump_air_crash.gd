extends TestCase
## Saltos: despegue, control aéreo por torque, aterrizaje y detección de caída.

const K := TrackSegment.Kind


func _jump_rig() -> PhysicsRig:
	var segs: Array[TrackSegment] = [
		TrackSegment.make(K.FLAT, 3500.0),
		TrackSegment.make(K.RAMP, 420.0, 130.0),
		TrackSegment.make(K.DROP, 700.0, -260.0),
		TrackSegment.make(K.FLAT, 4000.0),
	]
	return PhysicsRig.create(self, segs)


## Acelera hasta el labio y devuelve en cuanto la moto está en el aire.
func _launch(rig: PhysicsRig) -> bool:
	var moto := rig.moto
	await wait_sim(1.0)
	moto.intent.throttle = 1.0
	var lip_x := 1000.0 + 3500.0 + 420.0
	var t := 0.0
	while t < 14.0:
		await steps(2)
		t += 2.0 / Engine.physics_ticks_per_second
		if moto.chassis.global_position.x > lip_x - 60.0 and moto.physics.airborne:
			return true
	return false


func run() -> void:
	# --- Despegue y aterrizaje sin tocar nada.
	var rig := _jump_rig()
	var moto := rig.moto
	var airborne := await _launch(rig)
	check(airborne, "despega en la rampa")
	if airborne:
		var v := moto.chassis.linear_velocity
		log_line("despegue: vel (%.0f, %.0f), ángulo %.0f°" % [v.x, v.y, rad_to_deg(moto.chassis.rotation)])
		var landings: Array[float] = []   # un Array se comparte con la lambda (un bool no)
		moto.touched_down.connect(func(i: float) -> void: landings.append(i))
		var max_comp := 0.0
		var t := 0.0
		while t < 5.0 and not (landings.size() > 0 and t > 0.8):
			await steps(2)
			t += 2.0 / Engine.physics_ticks_per_second
			max_comp = maxf(max_comp, maxf(moto.rear_susp.compression, moto.front_susp.compression))
		log_line("aterrizajes %s | %.1f s | compresión máx %.2f | ángulo %.0f° | estado %s" % [
			landings, t, max_comp, rad_to_deg(moto.chassis.rotation), moto.state])
		check(landings.size() > 0, "aterriza (se emite touched_down)")
		check(max_comp > 0.28, "la suspensión trabaja al aterrizar (%.2f; el impacto fuerte se mide en test_05)" % max_comp)
		await wait_sim(1.5)
		check(moto.state == Motorcycle.State.ACTIVE, "aterrizaje con las ruedas: sin caída")
	rig.queue_free()
	await get_tree().physics_frame

	# --- Control aéreo: inclinar atrás gira en sentido antihorario (rotación negativa).
	rig = _jump_rig()
	moto = rig.moto
	airborne = await _launch(rig)
	check(airborne, "control aéreo: despega")
	if airborne:
		moto.intent.throttle = 0.0
		var spin0 := moto.chassis.angular_velocity
		moto.intent.lean = -1.0
		await wait_sim(0.4)
		var spin1 := moto.chassis.angular_velocity
		log_line("inclinar atrás 0.4 s: ω %.2f -> %.2f rad/s" % [spin0, spin1])
		# Girar hacia atrás = velocidad angular negativa (antihorario en pantalla).
		check(spin1 < spin0 - 1.5, "inclinar atrás aplica torque antihorario (Δω %.2f)" % (spin1 - spin0))
		moto.intent.lean = 1.0
		await wait_sim(0.4)
		var spin2 := moto.chassis.angular_velocity
		check(spin2 > spin1 + 1.5, "inclinar adelante invierte el giro (Δω %.2f)" % (spin2 - spin1))
	rig.queue_free()
	await get_tree().physics_frame

	# --- Mala caída: aterrizar de espaldas.
	rig = _jump_rig()
	moto = rig.moto
	airborne = await _launch(rig)
	var reason: StringName = &""
	moto.crashed.connect(func(r: StringName) -> void: reason = r)
	moto.intent.throttle = 0.0
	moto.intent.lean = 0.0
	# Con el control aéreo actual girar atrás todo el salto da una vuelta completa y aterriza bien;
	# para probar la caída se deja la moto boca abajo en pleno vuelo y se la suelta.
	await wait_sim(0.2)
	moto.teleport(Transform2D(2.8, moto.chassis.global_position + Vector2(0.0, -60.0)))
	var t2 := 0.0
	while t2 < 8.0 and moto.state != Motorcycle.State.CRASHED:
		await steps(2)
		t2 += 2.0 / Engine.physics_ticks_per_second
	log_line("aterrizaje de espaldas: caída=%s causa=%s en %.1f s" % [moto.state == Motorcycle.State.CRASHED, reason, t2])
	check(moto.state == Motorcycle.State.CRASHED, "aterrizar mal provoca una caída")
	rig.queue_free()
