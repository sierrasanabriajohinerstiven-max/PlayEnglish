extends TestCase
## Cada terreno cambia la conducción de verdad: distancia de arranque y de frenada.


func _accel_distance(terrain: StringName) -> float:
	var zones: Array[SurfaceZone] = [SurfaceZone.make(0.0, terrain)]
	var rig := PhysicsRig.create(self, [], zones)
	var moto := rig.moto
	await wait_sim(1.0)
	var x0 := moto.chassis.global_position.x
	moto.intent.throttle = 1.0
	await wait_sim(5.0)
	var d := moto.chassis.global_position.x - x0
	var tid := moto.rear_wheel.terrain_id
	log_line("%-5s arranque 5 s: %5.0f px | vel %4.0f | terreno detectado: %s" % [terrain, d, moto.speed(), tid])
	check(tid == terrain, "%s: la rueda detecta el terreno (%s)" % [terrain, tid])
	rig.queue_free()
	await get_tree().physics_frame
	return d


func _brake_distance(terrain: StringName) -> float:
	var zones: Array[SurfaceZone] = [SurfaceZone.make(0.0, terrain)]
	var rig := PhysicsRig.create(self, [], zones)
	var moto := rig.moto
	await wait_sim(1.0)
	# Lanza la moto a 500 px/s sin depender del agarre.
	moto.chassis.linear_velocity = Vector2(500.0, 0.0)
	moto.rear_wheel.angular_velocity = 500.0 / moto.stats.wheel_radius
	moto.front_wheel.angular_velocity = 500.0 / moto.stats.wheel_radius
	moto.rear_wheel.linear_velocity = Vector2(500.0, 0.0)
	moto.front_wheel.linear_velocity = Vector2(500.0, 0.0)
	await steps(2)
	var x0 := moto.chassis.global_position.x
	moto.intent.brake = 1.0
	var t := 0.0
	while t < 8.0 and moto.speed() > 20.0:
		await steps(4)
		t += 4.0 / Engine.physics_ticks_per_second
	var d := moto.chassis.global_position.x - x0
	log_line("%-5s frenada desde 500 px/s: %5.0f px en %.1f s" % [terrain, d, t])
	rig.queue_free()
	await get_tree().physics_frame
	return d


func run() -> void:
	var dirt: float = await _accel_distance(&"dirt")
	var mud: float = await _accel_distance(&"mud")
	var sand: float = await _accel_distance(&"sand")
	var rock: float = await _accel_distance(&"rock")
	var ice: float = await _accel_distance(&"ice")
	check(mud < dirt * 0.9, "barro: arranca peor que tierra (%.0f < %.0f)" % [mud, dirt])
	check(sand < dirt * 0.9, "arena: arranca peor que tierra (%.0f < %.0f)" % [sand, dirt])
	check(ice < dirt * 0.5, "hielo: arranca MUCHO peor que tierra (%.0f < %.0f)" % [ice, dirt])
	check(rock > dirt * 0.5 and rock < dirt, "piedra: peor que tierra por su rugosidad, pero transitable (%.0f vs %.0f)" % [rock, dirt])

	var b_dirt: float = await _brake_distance(&"dirt")
	var b_ice: float = await _brake_distance(&"ice")
	check(b_ice > b_dirt * 2.0, "hielo: frenada ≥2× más larga que en tierra (%.0f vs %.0f)" % [b_ice, b_dirt])
	# Barro y arena frenan por resistencia al avance, no por agarre: solo se registra.
	await _brake_distance(&"mud")
	await _brake_distance(&"sand")
