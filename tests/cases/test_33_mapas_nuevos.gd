extends TestCase
## Los 6 mapas nuevos (templo, cavernas, islas, pirámide, fábrica, océano): estructura propia y se pueden completar.

const IDS: Array[StringName] = [&"crystal_caverns", &"sky_islands", &"volcano_rush", &"sakura_peaks", &"savanna_run"]


func _drive(id: StringName) -> void:
	var td := GameData.track(id)
	TrackData.active_level = 4
	var rig := PhysicsRig.create_on_track(self, td, &"rookie")
	rig.moto.apply_hazards(td)
	var moto := rig.moto
	var finish := td.finish_x()
	var nitros: PackedVector2Array = rig.track.geometry.nitros
	var taken := {}
	var boost := 0.0
	var t := 0.0
	var crashes := 0
	var wait := 0.0
	var last_cp := -1
	var falls := 0
	var ceilings := 0
	while t < 300.0 and moto.chassis.global_position.x < finish:
		Autopilot.drive(moto, rig.track.points)
		for i in nitros.size():
			if not taken.has(i) and moto.chassis.global_position.x >= nitros[i].x:
				taken[i] = true
				boost = EnglishRace.NITRO_PICKUP_SECONDS
		if moto.state == Motorcycle.State.ACTIVE and rig.track.is_hitting_ceiling(moto.chassis.global_position):
			moto._crash(&"ceiling")
			ceilings += 1
		if moto.state == Motorcycle.State.ACTIVE and rig.track.is_in_abyss(moto.chassis.global_position):
			moto._crash(&"fall")
			falls += 1
		await steps(2)
		var dt := 2.0 / Engine.physics_ticks_per_second
		t += dt
		if boost > 0.0 and moto.state == Motorcycle.State.ACTIVE:
			boost -= dt
			moto.rig.impulse_body(Vector2.RIGHT.rotated(moto.chassis.rotation) * moto.stats.chassis_mass * EnglishRace.NITRO_ACCEL * dt)
		for i in rig.track.checkpoints.size():
			if moto.chassis.global_position.x > rig.track.checkpoints[i].position.x:
				if i > last_cp:
					moto.physics.refuel()
				last_cp = maxi(last_cp, i)
		if moto.state == Motorcycle.State.CRASHED:
			wait += dt
			if wait >= 1.3:
				wait = 0.0
				crashes += 1
				moto.recover(rig.track.respawn_transform(last_cp, moto.ride_height()))
	log_line("%s: llega=%s tiempo=%.1f s caídas=%d (al vacío %d, techo %d) x=%.0f/%.0f" % [id, moto.chassis.global_position.x >= finish, t, crashes, falls, ceilings, moto.chassis.global_position.x, finish])
	check(moto.chassis.global_position.x >= finish, "el piloto automático completa %s" % id)
	check(ceilings == 0, "no toca el techo del túnel en %s (%d)" % [id, ceilings])
	check(crashes <= 10, "pocas caídas en %s (%d)" % [id, crashes])
	rig.queue_free()
	await get_tree().physics_frame


func run() -> void:
	var shapes := {}
	for id in IDS:
		var td := GameData.track(id)
		check(td != null, "existe %s" % id)
		check(td.card_image == "" or ResourceLoader.exists(td.card_image), "%s tiene su imagen de tarjeta" % id)
		var kinds := {}
		for seg in td.segments:
			kinds[seg.kind] = true
		shapes[id] = td.segments.map(func(sg: TrackSegment) -> String: return "%d:%d" % [sg.kind, int(sg.length)])
		check(td.bridges.size() >= 3 or td.tunnels.size() >= 3 or id == &"sakura_peaks", "%s tiene al menos un puente o su propio obstáculo" % id)
	for i in IDS.size():
		for j in range(i + 1, IDS.size()):
			check(shapes[IDS[i]] != shapes[IDS[j]], "%s y %s no tienen la misma ruta" % [IDS[i], IDS[j]])

	# Puente: plataforma a la altura del borde sobre el cañón, y caer al vacío cuenta.
	TrackData.active_level = 4
	var td := GameData.track(&"sky_islands")
	var rig := PhysicsRig.create_on_track(self, td, &"rookie")
	check(rig.track.abysses.size() >= 2, "el templo tiene cañones mortales (%d)" % rig.track.abysses.size())
	var ab: Dictionary = rig.track.abysses[0]
	check(rig.track.is_in_abyss(Vector2((ab.x0 + ab.x1) * 0.5, ab.y + 50.0)), "caer por debajo del cañón es caída")
	check(not rig.track.is_in_abyss(Vector2((ab.x0 + ab.x1) * 0.5, ab.y - 400.0)), "sobre el cañón no es caída")
	var bridge: UpperRoute = rig.track.shortcuts[0]
	check(bridge.rope, "el primer puente es de cuerdas")
	var ball := RigidBody2D.new()
	ball.collision_layer = PhysLayers.VEHICLES
	ball.collision_mask = PhysLayers.TERRAIN
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 14.0
	cs.shape = sh
	ball.add_child(cs)
	rig.add_child(ball)
	ball.global_position = Vector2((bridge.x0 + bridge.x1) * 0.5, bridge.top_y - 80.0)
	await wait_sim(2.0)
	check(absf(ball.global_position.y - (bridge.top_y - 14.0)) < 12.0, "una bola cae sobre el puente y se sostiene (y=%.0f, puente=%.0f)" % [ball.global_position.y, bridge.top_y])
	rig.queue_free()
	await get_tree().physics_frame

	for id in IDS:
		await _drive(id)
