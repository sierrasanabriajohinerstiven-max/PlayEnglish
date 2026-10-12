extends TestCase
## Guardado seguro, progresión (compras, mejoras, récords) y recompensas.


func _fresh() -> void:
	SaveManager.reset_directory("user://_test_save_case")


func run() -> void:
	_test_roundtrip_and_sanitize()
	_test_save_and_reload()
	_test_corruption_recovery()
	_test_rewards()
	_test_progression()
	_test_race_result_and_records()
	_test_upgrades_affect_stats()
	await get_tree().process_frame


func _test_roundtrip_and_sanitize() -> void:
	var p := PlayerData.new_profile()
	p.coins = 777
	p.unlocked_vehicles = ["rookie", "storm"]
	p.upgrades = {"rookie": {"engine": 2}}
	p.records = {"valle_rojo": {"time": 80.5, "vehicle": "rookie", "date": "2026-10-07"}}
	var json := JSON.stringify(p.to_dict())
	var q := PlayerData.from_dict(JSON.parse_string(json))
	check(q.coins == 777 and q.unlocked_vehicles == ["rookie", "storm"], "ida y vuelta JSON: monedas y motos")
	check(q.upgrades["rookie"]["engine"] == 2, "ida y vuelta JSON: mejoras")
	check(is_equal_approx(q.records["valle_rojo"]["time"], 80.5), "ida y vuelta JSON: récords")
	check(q.player_id == p.player_id, "se conserva el identificador de jugador")

	var evil := PlayerData.from_dict({
		"coins": -50, "player_name": "X".repeat(100), "unlocked_vehicles": [1, "ok", null, "ok"],
		"upgrades": {"rookie": {"engine": 9999}}, "records": {"t": {"time": -3}}, "settings": {"vol_master": "alto"},
	})
	check(evil.coins == 0, "sanea: monedas negativas → 0")
	check(evil.player_name.length() <= 20, "sanea: nombre recortado")
	check(evil.unlocked_vehicles == ["ok"], "sanea: lista de motos solo con textos únicos")
	check(evil.upgrades["rookie"]["engine"] <= 20, "sanea: niveles acotados")
	check(evil.records.is_empty(), "sanea: récord con tiempo inválido descartado")
	check(evil.settings["vol_master"] == 1.0, "sanea: ajuste con tipo incorrecto → valor por defecto")


func _test_save_and_reload() -> void:
	_fresh()
	check(SaveManager.data.unlocked_vehicles.has("rookie"), "perfil nuevo: Rookie desbloqueada")
	check(SaveManager.data.unlocked_tracks.has("valle_rojo"), "perfil nuevo: Valle Rojo desbloqueada")
	SaveManager.data.coins = 1234
	SaveManager.data.selected_vehicle = "rookie"
	SaveManager.data.settings["vol_music"] = 0.25
	check(SaveManager.commit(), "guardar devuelve OK")
	SaveManager.data = PlayerData.new()
	SaveManager.load_game()
	check(SaveManager.data.coins == 1234, "tras recargar, las monedas persisten")
	check(is_equal_approx(SaveManager.data.settings["vol_music"], 0.25), "tras recargar, los ajustes persisten")
	check(not FileAccess.file_exists("user://_test_save_case/profile.tmp"), "no quedan temporales tras guardar")


func _test_corruption_recovery() -> void:
	_fresh()
	SaveManager.data.coins = 100
	SaveManager.commit()
	SaveManager.data.coins = 200
	SaveManager.commit()
	check(FileAccess.file_exists("user://_test_save_case/profile.bak"), "existe copia de seguridad")

	# 1) Archivo principal corrupto → recupera la copia.
	var f := FileAccess.open("user://_test_save_case/profile.json", FileAccess.WRITE)
	f.store_string("{esto no es json válido")
	f.close()
	var rec_before := SaveManager.recoveries
	SaveManager.load_game()
	check(SaveManager.data.coins == 100, "principal corrupto: recupera la copia (monedas=%d)" % SaveManager.data.coins)
	check(SaveManager.recoveries == rec_before + 1, "se contabiliza la recuperación")

	# 2) Archivo truncado.
	_fresh()
	SaveManager.data.coins = 50
	SaveManager.commit()
	SaveManager.data.coins = 60
	SaveManager.commit()
	var text := FileAccess.get_file_as_string("user://_test_save_case/profile.json")
	f = FileAccess.open("user://_test_save_case/profile.json", FileAccess.WRITE)
	f.store_string(text.substr(0, text.length() / 2))
	f.close()
	SaveManager.load_game()
	check(SaveManager.data.coins == 50, "archivo truncado (corte de energía): usa la copia")

	# 3) Datos manipulados a mano sin recalcular el checksum.
	_fresh()
	SaveManager.data.coins = 10
	SaveManager.commit()
	SaveManager.data.coins = 20
	SaveManager.commit()
	text = FileAccess.get_file_as_string("user://_test_save_case/profile.json")
	text = text.replace("\\\"coins\\\":20", "\\\"coins\\\":999999")
	f = FileAccess.open("user://_test_save_case/profile.json", FileAccess.WRITE)
	f.store_string(text)
	f.close()
	SaveManager.load_game()
	check(SaveManager.data.coins != 999999, "checksum: una edición manual no se acepta")

	# 4) Todo corrupto → perfil nuevo jugable (se registra el error a propósito).
	var errors_before := Log.error_count
	var warns_before := Log.warn_count
	for name in ["profile.json", "profile.bak"]:
		f = FileAccess.open("user://_test_save_case/" + name, FileAccess.WRITE)
		f.store_string("basura")
		f.close()
	SaveManager.load_game()
	check(Log.error_count == errors_before + 1, "todo corrupto: se registra un error (no es silencioso)")
	Log.error_count = errors_before  # error esperado: no debe hacer fallar la suite
	Log.warn_count = warns_before
	check(SaveManager.data.coins == 0 and SaveManager.data.unlocked_vehicles.has("rookie"), "todo corrupto: perfil nuevo jugable")


func _test_rewards() -> void:
	var t := GameData.track(&"valle_rojo")
	var par := t.par_time * float(t.laps)
	var normal := RewardCalculator.compute(t, true, par + 20.0, 4)
	check(normal.finish == t.reward_coins and normal.time_bonus == 0, "sin bonificación si no se mejora el tiempo de referencia")
	check(normal.pickups == 4 * RewardCalculator.COIN_VALUE, "monedas recogidas valen %d c/u" % RewardCalculator.COIN_VALUE)
	var fast := RewardCalculator.compute(t, true, par * 0.7, 0)
	check(fast.time_bonus > 0, "tiempo mejor que la referencia da bonificación (%d)" % fast.time_bonus)
	var dnf := RewardCalculator.compute(t, false, 0.0, 6)
	check(dnf.finish == 0 and dnf.total == dnf.pickups, "no terminar: solo monedas recogidas")
	var multi := RewardCalculator.compute(t, true, t.par_time + 5.0, 0, 1, 4)
	check(multi.position_bonus > 0, "ganar con varios jugadores da bonificación de puesto")
	var last := RewardCalculator.compute(t, true, t.par_time + 5.0, 0, 4, 4)
	check(last.position_bonus == 0, "4º no recibe bonificación de puesto")
	var training := RewardCalculator.compute(t, true, 60.0, 3, 1, 1, true)
	check(training.finish == 0 and training.total == training.pickups, "entrenamiento: sin recompensa de meta")
	var neg := RewardCalculator.compute(t, true, 60.0, -5)
	check(neg.pickups == 0, "monedas negativas se ignoran")


func _test_progression() -> void:
	var p := PlayerData.new()
	p.unlocked_vehicles = ["rookie"]
	p.unlocked_tracks = ["valle_rojo"]
	var falcon := GameData.vehicle(&"falcon")
	var r := ProgressionManager.buy_vehicle(p, falcon)
	check(not r.ok, "comprar sin monedas falla: %s" % r.error)
	check(not ProgressionManager.owns_vehicle(p, &"falcon"), "la moto no se desbloquea si falla")
	p.coins = falcon.price + 500
	r = ProgressionManager.buy_vehicle(p, falcon)
	check(not r.ok, "sin podios no se compra: %s" % r.error)
	p.stats["podiums"] = falcon.podiums_needed
	r = ProgressionManager.buy_vehicle(p, falcon)
	check(r.ok and ProgressionManager.owns_vehicle(p, &"falcon"), "comprar con monedas suficientes funciona")
	check(p.coins == 500, "se descuenta el precio (%d)" % p.coins)
	check(not ProgressionManager.buy_vehicle(p, falcon).ok, "no se puede comprar dos veces")
	check(ProgressionManager.select_vehicle(p, &"falcon").ok and p.selected_vehicle == "falcon", "se puede elegir una moto propia")
	check(not ProgressionManager.select_vehicle(p, &"titan").ok, "no se puede elegir una moto bloqueada")

	var engine := GameData.upgrades()[&"engine"] as UpgradeData
	p.coins = 100
	check(not ProgressionManager.buy_upgrade(p, &"falcon", engine).ok, "mejora sin monedas falla")
	p.coins = 100000
	var costs := 0
	for lvl in engine.max_level:
		var c := engine.cost_for(lvl)
		var rr := ProgressionManager.buy_upgrade(p, &"falcon", engine)
		check(rr.ok, "mejora de motor nivel %d comprada" % (lvl + 1))
		costs += c
	check(100000 - p.coins == costs, "el coste total coincide con la tabla (%d)" % costs)
	check(ProgressionManager.upgrade_level(p, &"falcon", &"engine") == engine.max_level, "nivel máximo alcanzado")
	check(not ProgressionManager.buy_upgrade(p, &"falcon", engine).ok, "más allá del nivel máximo falla")
	check(ProgressionManager.upgrade_level(p, &"rookie", &"engine") == 0, "las mejoras son por moto")
	check(not ProgressionManager.buy_upgrade(p, &"titan", engine).ok, "no se mejora una moto que no se tiene")

	# Pistas.
	var track := TrackData.new()
	track.id = &"montana"
	track.unlock_cost = 800
	track.requires_track = &"valle_rojo"
	check(ProgressionManager.track_state(p, track) == ProgressionManager.TrackState.LOCKED, "pista bloqueada por requisito")
	p.records["valle_rojo"] = {"time": 90.0, "vehicle": "rookie", "date": ""}
	check(ProgressionManager.track_state(p, track) == ProgressionManager.TrackState.BUYABLE, "tras completar la requerida se puede comprar")
	p.coins = 700
	check(not ProgressionManager.buy_track(p, track).ok, "pista sin monedas falla")
	p.coins = 900
	check(ProgressionManager.buy_track(p, track).ok and p.unlocked_tracks.has("montana"), "pista comprada y desbloqueada")


func _test_race_result_and_records() -> void:
	var p := PlayerData.new()
	var t := GameData.track(&"valle_rojo")
	var r1 := RaceResult.new()
	r1.track_id = t.id
	r1.vehicle_id = &"rookie"
	r1.finished = true
	r1.time = 95.0
	r1.crashes = 2
	var b1 := RewardCalculator.compute(t, true, r1.time, 3)
	ProgressionManager.apply_race_result(p, t, r1, b1)
	check(p.coins == b1.total and r1.reward_coins == b1.total, "se abonan las monedas de la carrera (%d)" % p.coins)
	check(r1.new_record and p.records.has("valle_rojo"), "primera carrera termina = récord")
	check(p.stats.races == 1 and p.stats.finished == 1 and p.stats.crashes == 2, "estadísticas actualizadas")

	var r2 := RaceResult.new()
	r2.track_id = t.id
	r2.finished = true
	r2.time = 99.0
	ProgressionManager.apply_race_result(p, t, r2, RewardCalculator.compute(t, true, r2.time, 0))
	check(not r2.new_record and is_equal_approx(r2.previous_record, 95.0), "tiempo peor no bate el récord")
	check(is_equal_approx(p.records["valle_rojo"]["time"], 95.0), "el récord se mantiene")

	var r3 := RaceResult.new()
	r3.track_id = t.id
	r3.finished = true
	r3.time = 90.5
	ProgressionManager.apply_race_result(p, t, r3, RewardCalculator.compute(t, true, r3.time, 0))
	check(r3.new_record and is_equal_approx(p.records["valle_rojo"]["time"], 90.5), "tiempo mejor bate el récord")

	var r4 := RaceResult.new()
	r4.track_id = t.id
	r4.finished = true
	r4.time = 50.0
	ProgressionManager.apply_race_result(p, t, r4, RewardCalculator.compute(t, true, r4.time, 0, 1, 1, true), true)
	check(not r4.new_record and is_equal_approx(p.records["valle_rojo"]["time"], 90.5), "entrenamiento no cuenta para récords")


func _test_upgrades_affect_stats() -> void:
	var rookie := GameData.vehicle(&"rookie")
	var base := VehicleStats.from_data(rookie)
	var up := UpgradeManager.build_stats(rookie, {"engine": 3})
	check(up.engine_torque > base.engine_torque * 1.15, "Motor 3: más torque (%.0f vs %.0f)" % [up.engine_torque, base.engine_torque])
	check(up.max_speed > base.max_speed, "Motor 3: más velocidad máxima")
	var susp := UpgradeManager.build_stats(rookie, {"suspension": 5})
	check(susp.susp_travel > base.susp_travel and susp.susp_stiffness > base.susp_stiffness, "Suspensión 5: más recorrido y rigidez")
	var tires := UpgradeManager.build_stats(rookie, {"tires": 5})
	check(tires.tire_grip > base.tire_grip, "Neumáticos: más agarre")
	var chassis := UpgradeManager.build_stats(rookie, {"chassis": 5})
	check(chassis.chassis_mass < base.chassis_mass and chassis.brake_torque > base.brake_torque, "Chasis: más ligero y mejores frenos")
	var grip := UpgradeManager.build_stats(rookie, {"traction": 5})
	check(grip.loose_traction > 0.3, "Agarre: recupera tracción en suelo suelto (%.2f)" % grip.loose_traction)
	var stab := UpgradeManager.build_stats(rookie, {"stability": 5})
	check(stab.reaction_factor < base.reaction_factor and stab.chassis_angular_damp > base.chassis_angular_damp, "Estabilidad: menos reacción y más amortiguación de giro")
	var ctrl := UpgradeManager.build_stats(rookie, {"control": 5})
	check(ctrl.air_lean_accel > base.air_lean_accel, "Control: más inclinación en el aire")
