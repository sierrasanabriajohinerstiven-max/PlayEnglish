extends TestCase
## La moto se asienta, acelera, frena y no se vuelca en llano.


func run() -> void:
	var rig := PhysicsRig.create(self)
	var moto := rig.moto
	await wait_sim(1.5)

	var angle0 := absf(rad_to_deg(moto.chassis.rotation))
	check_between(angle0, 0.0, 6.0, "reposo: inclinación (°)")
	check_between(moto.rear_susp.compression, 0.15, 0.9, "reposo: compresión trasera")
	check_between(moto.front_susp.compression, 0.15, 0.9, "reposo: compresión delantera")
	check(moto.rear_wheel.grounded and moto.front_wheel.grounded, "reposo: ambas ruedas tocan el suelo")
	check(moto.state == Motorcycle.State.ACTIVE, "reposo: sin caída")
	check(moto.speed() < 15.0, "reposo: velocidad ≈ 0 (%.1f)" % moto.speed())
	log_line("sag: trasera %.2f delantera %.2f" % [moto.rear_susp.compression, moto.front_susp.compression])

	# Aceleración a fondo.
	moto.intent.throttle = 1.0
	var max_angle := 0.0
	var wheelie := 0.0
	var speed_at := {}
	var x0 := moto.chassis.global_position.x
	for i in 12:
		await wait_sim(0.5)
		max_angle = maxf(max_angle, absf(rad_to_deg(moto.chassis.rotation)))
		wheelie = maxf(wheelie, -rad_to_deg(moto.chassis.rotation))
		speed_at[i] = moto.speed()
		log_line("t=%.1fs vel=%4.0f rueda=%5.1f ang=%5.1f° dist=%5.0f" % [
			(i + 1) * 0.5, moto.speed(), moto.rear_wheel.angular_velocity,
			rad_to_deg(moto.chassis.rotation), moto.chassis.global_position.x - x0])
	check(speed_at[5] > 350.0, "acelera: >350 px/s a los 3 s (%.0f)" % speed_at[5])
	check(speed_at[11] > speed_at[3], "acelera: sigue ganando velocidad")
	check(speed_at[11] <= 1000.0 * VehicleStats.SPEED_SCALE * 1.06, "acelera: no supera la velocidad máxima (%.0f)" % speed_at[11])
	check(max_angle < 60.0, "acelera: no vuelca (máx %.1f°)" % max_angle)
	check_between(wheelie, 0.0, 25.0, "acelera fuerte: el morro no se levanta solo (%.1f°)" % wheelie)
	check(moto.state == Motorcycle.State.ACTIVE, "acelera: sin caída")

	# Frenada.
	var v_before := moto.speed()
	moto.intent.throttle = 0.0
	moto.intent.brake = 1.0
	await wait_sim(2.5)
	log_line("frenada: %.0f -> %.0f px/s, ángulo %.1f°" % [v_before, moto.speed(), rad_to_deg(moto.chassis.rotation)])
	check(moto.speed() < v_before * 0.25, "frena: pierde >75%% de la velocidad en 2.5 s")
	check(moto.state == Motorcycle.State.ACTIVE, "frena: sin caída (no hace 'stoppie' fatal)")

	# Marcha atrás.
	await wait_sim(2.0)
	var x_stop := moto.chassis.global_position.x
	await wait_sim(2.0)
	check(moto.chassis.global_position.x < x_stop - 20.0, "marcha atrás: retrocede (Δx %.0f)" % (moto.chassis.global_position.x - x_stop))
