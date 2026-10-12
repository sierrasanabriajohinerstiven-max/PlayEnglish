extends TestCase
## Bombeo: con el freno en el aire la moto cae más rápido; al soltar la inclinación el giro se frena.


func _fall(brake: float) -> float:
	var rig := PhysicsRig.create(self, [], [], &"rookie")
	var m := rig.moto
	await wait_sim(0.5)
	m.teleport(Transform2D(0.0, m.chassis.global_position + Vector2(0.0, -500.0)))
	m.intent.brake = brake
	await wait_sim(0.45)
	var vy := m.chassis.linear_velocity.y
	rig.queue_free()
	await get_tree().physics_frame
	return vy


func _spin_after_release(lean: float) -> float:
	var rig := PhysicsRig.create(self, [], [], &"rookie")
	var m := rig.moto
	await wait_sim(0.5)
	m.teleport(Transform2D(0.0, m.chassis.global_position + Vector2(0.0, -3000.0)))
	m.chassis.angular_velocity = -6.0
	m.intent.lean = lean
	await wait_sim(1.2)
	var w := absf(m.chassis.angular_velocity)
	rig.queue_free()
	await get_tree().physics_frame
	return w


func run() -> void:
	var free := await _fall(0.0)
	var pumped := await _fall(1.0)
	log_line("velocidad de caída: libre %.0f, bombeando %.0f" % [free, pumped])
	check(pumped > free + 150.0, "el bombeo en el aire empuja hacia abajo")
	var kept := await _spin_after_release(-1.0)
	var stopped := await _spin_after_release(0.0)
	log_line("giro tras 1.2 s: inclinado %.1f, soltado %.1f rad/s" % [kept, stopped])
	check(stopped < kept * 0.5, "soltar la inclinación frena el giro en el aire")
