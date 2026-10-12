extends TestCase
## Diez motos, una por bioma: se compran una a una y sus barras de estadísticas dicen lo que la moto hace de verdad.


func _measure(v: VehicleData) -> Dictionary:
	var rig := PhysicsRig.create(self, [], [], v.id)
	var m := rig.moto
	await wait_sim(1.0)
	m.intent.throttle = 1.0
	var v1 := 0.0
	var top := 0.0
	for i in 70:
		await wait_sim(0.1)
		if i == 9:
			v1 = m.speed()
		top = maxf(top, m.speed())
	rig.queue_free()
	await get_tree().physics_frame
	return {"top": top, "v1": v1}


func _rank_agree(names: Array, rating: Array, measured: Array, label: String, tolerance: float) -> void:
	var bad := []
	for i in names.size():
		for j in names.size():
			if rating[i] > rating[j] + tolerance and measured[i] < measured[j] * 0.97:
				bad.append("%s>%s" % [names[i], names[j]])
	check(bad.is_empty(), "%s: la barra coincide con la medición %s" % [label, bad])


func run() -> void:
	var list := GameData.vehicle_list()
	var ids: Array[StringName] = []
	for v in list:
		ids.append(v.id)
	check(ids == [&"rookie", &"falcon", &"ranger", &"titan", &"storm", &"ghoul", &"orbit", &"neon", &"wave", &"arena"], "diez motos en orden de bioma: %s" % [ids])
	for i in range(1, list.size()):
		check(list[i].requires_vehicle == list[i - 1].id and list[i].price > list[i - 1].price, "%s se compra después de %s" % [list[i].id, list[i - 1].id])
	var p := PlayerData.new()
	p.coins = 99999
	p.stats["podiums"] = 99
	check(not ProgressionManager.buy_vehicle(p, GameData.vehicle(&"ranger")).ok, "no se puede saltar a la tercera moto sin la segunda")
	p.unlocked_vehicles.append("rookie")
	check(ProgressionManager.buy_vehicle(p, GameData.vehicle(&"falcon")).ok, "con la primera se compra la segunda")

	var names := []
	var speed_rating := []
	var accel_rating := []
	var top := []
	var v1 := []
	for v in list:
		var st := VehicleStats.from_data(v)
		var m := await _measure(v)
		names.append(v.id)
		speed_rating.append(float(st.ratings()[&"speed"]))
		accel_rating.append(float(st.ratings()[&"acceleration"]))
		top.append(float(m.top))
		v1.append(float(m.v1))
		log_line("%-7s vmax=%4.0f v@1s=%4.0f | barras vel=%.2f acel=%.2f" % [v.id, m.top, m.v1, speed_rating[-1], accel_rating[-1]])
	_rank_agree(names, speed_rating, top, "velocidad", 0.04)
	_rank_agree(names, accel_rating, v1, "aceleración", 0.06)

	# Rasgos de bioma: cada moto hace lo que dice.
	check(GameData.vehicle(&"falcon").fuel_economy < 0.8, "la moto del desierto gasta menos gasolina")
	check(GameData.vehicle(&"ranger").wind_resist > 0.4, "la moto de nieve aguanta el viento")
	check(GameData.vehicle(&"storm").light_power > 1.5, "la moto de noche alumbra más lejos")
	var t := GameData.track(&"frozen_peaks")
	var rig := PhysicsRig.create(self, [], [], &"ranger")
	rig.moto.apply_hazards(t)
	check(absf(rig.moto.physics.wind) < absf(t.wind) * 0.6, "el viento le afecta menos a la moto de nieve")
	rig.queue_free()
	await get_tree().physics_frame
