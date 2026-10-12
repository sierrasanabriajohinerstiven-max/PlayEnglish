extends TestCase
## Medición (no prueba): qué hace cada moto de verdad en llano, para comparar con sus barras de estadísticas.


func run() -> void:
	for v in GameData.vehicle_list():
		var rig := PhysicsRig.create(self, [], [], v.id)
		var m := rig.moto
		var st := VehicleStats.from_data(v)
		await wait_sim(1.0)
		m.intent.throttle = 1.0
		var x0 := m.chassis.global_position.x
		var v1 := 0.0
		var v2 := 0.0
		var top := 0.0
		var wheelie := 0.0
		for i in 80:
			await wait_sim(0.1)
			if i == 9:
				v1 = m.speed()
			if i == 19:
				v2 = m.speed()
			top = maxf(top, m.speed())
			wheelie = maxf(wheelie, -rad_to_deg(m.chassis.rotation))
		var d := m.chassis.global_position.x - x0
		m.intent.throttle = 0.0
		m.intent.brake = 1.0
		var vb := m.speed()
		await wait_sim(2.0)
		var brake_loss := 1.0 - m.speed() / maxf(vb, 1.0)
		log_line("%-7s vmax=%4.0f v@1s=%4.0f v@2s=%4.0f dist8s=%5.0f rueda=%4.1f° freno=%3.0f%% | rating vel=%.2f acel=%.2f peso=%.2f torque=%.2f agarre=%.2f" % [
			String(v.id), top, v1, v2, d, wheelie, brake_loss * 100.0,
			st.ratings()[&"speed"], st.ratings()[&"acceleration"], st.ratings()[&"weight"], st.ratings()[&"torque"], st.ratings()[&"grip"]])
		rig.queue_free()
		await get_tree().physics_frame
	check(true, "medido")
