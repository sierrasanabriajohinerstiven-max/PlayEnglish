extends TestCase
## La suspensión absorbe impactos, es configurable y las mejoras afectan la física.


func _drop_test(mods: Dictionary, vehicle: StringName = &"rookie") -> Dictionary:
	var rig := PhysicsRig.create(self, [], [], vehicle, mods)
	var moto := rig.moto
	await wait_sim(1.0)
	var sag := (moto.rear_susp.compression + moto.front_susp.compression) * 0.5
	# Elevar 160 px y dejar caer.
	var xf := moto.chassis.global_transform
	moto.teleport(Transform2D(xf.get_rotation(), xf.origin + Vector2(0.0, -160.0)))
	var peak := 0.0
	var bounces := 0
	var last_comp := 0.0
	var rising := false
	for i in 240:
		await steps(1)
		var c := (moto.rear_susp.compression + moto.front_susp.compression) * 0.5
		peak = maxf(peak, c)
		if i > 20:
			if c > last_comp + 0.0005:
				if not rising:
					rising = true
			elif c < last_comp - 0.0005 and rising:
				bounces += 1
				rising = false
		last_comp = c
	var settled := (moto.rear_susp.compression + moto.front_susp.compression) * 0.5
	var out := {"sag": sag, "peak": peak, "settled": settled, "bounces": bounces,
		"crashed": moto.state == Motorcycle.State.CRASHED}
	rig.queue_free()
	await get_tree().physics_frame
	return out


func run() -> void:
	var base: Dictionary = await _drop_test({})
	log_line("base: sag %.2f pico %.2f final %.2f rebotes %d" % [base.sag, base.peak, base.settled, base.bounces])
	check(base.peak > base.sag + 0.15, "al caer se comprime más que en reposo (pico %.2f vs sag %.2f)" % [base.peak, base.sag])
	check(absf(base.settled - base.sag) < 0.08, "vuelve al equilibrio (%.2f vs %.2f)" % [base.settled, base.sag])
	check(base.bounces <= 3, "amortigua: ≤3 rebotes (%d)" % base.bounces)
	check(not base.crashed, "la caída vertical no tumba la moto")

	var stiff: Dictionary = await _drop_test({&"susp_stiffness": 2.0})
	var soft: Dictionary = await _drop_test({&"susp_stiffness": 0.5})
	log_line("rigida ×2: sag %.2f pico %.2f | blanda ×0.5: sag %.2f pico %.2f" % [stiff.sag, stiff.peak, soft.sag, soft.peak])
	check(stiff.sag < base.sag, "muelle más rígido → menos compresión en reposo")
	check(soft.sag > base.sag, "muelle más blando → más compresión en reposo")

	var loose: Dictionary = await _drop_test({&"susp_rebound": 0.2, &"susp_compression": 0.3})
	log_line("poca amortiguación: rebotes %d (base %d)" % [loose.bounces, base.bounces])
	check(loose.bounces >= base.bounces, "menos amortiguación → igual o más rebotes")

	# Mejoras (modificadores) afectan la simulación: más torque → más distancia.
	var rig := PhysicsRig.create(self)
	await wait_sim(0.5)
	rig.moto.intent.throttle = 1.0
	var x0 := rig.moto.chassis.global_position.x
	await wait_sim(3.0)
	var d_base := rig.moto.chassis.global_position.x - x0
	rig.queue_free()
	await get_tree().physics_frame
	var rig2 := PhysicsRig.create(self, [], [], &"rookie", {&"engine_torque": 1.4, &"max_speed": 1.2})
	await wait_sim(0.5)
	rig2.moto.intent.throttle = 1.0
	var y0 := rig2.moto.chassis.global_position.x
	await wait_sim(3.0)
	var d_up := rig2.moto.chassis.global_position.x - y0
	log_line("3 s: base %.0f px, mejorada %.0f px" % [d_base, d_up])
	check(d_up > d_base * 1.1, "mejora de motor: más distancia (%.0f vs %.0f)" % [d_up, d_base])
	rig2.queue_free()
