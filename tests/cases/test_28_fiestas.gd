extends TestCase
## Haunted Hollow y North Pole: decorado animado, montaña rusa y túneles, y el piloto automático los completa.


func _run_track(id: StringName) -> void:
	var td := GameData.track(id)
	check(td != null, "existe %s" % id)
	check(td.props.size() >= 18, "%s: tiene decorado animado (%d valores)" % [id, td.props.size()])
	check(td.tunnels.size() >= 6, "%s: tiene túneles" % id)
	TrackData.active_level = 4
	var rig := PhysicsRig.create_on_track(self, td, &"rookie")
	var moto := rig.moto
	var finish := td.finish_x()
	var nitros: PackedVector2Array = rig.track.geometry.nitros
	var taken := {}
	var boost := 0.0
	var t := 0.0
	var crashes := 0
	var wait := 0.0
	var last_cp := -1
	while t < 260.0 and moto.chassis.global_position.x < finish:
		Autopilot.drive(moto, rig.track.points)
		for i in nitros.size():
			if not taken.has(i) and moto.chassis.global_position.x >= nitros[i].x:
				taken[i] = true
				boost = EnglishRace.NITRO_PICKUP_SECONDS
		await steps(2)
		var dt := 2.0 / Engine.physics_ticks_per_second
		t += dt
		if boost > 0.0 and moto.state == Motorcycle.State.ACTIVE:
			boost -= dt
			moto.rig.impulse_body(Vector2.RIGHT.rotated(moto.chassis.rotation) * moto.stats.chassis_mass * EnglishRace.NITRO_ACCEL * dt)
		for i in rig.track.checkpoints.size():
			if moto.chassis.global_position.x > rig.track.checkpoints[i].position.x:
				last_cp = maxi(last_cp, i)
		if moto.state == Motorcycle.State.CRASHED:
			wait += dt
			if wait >= 1.3:
				wait = 0.0
				crashes += 1
				moto.recover(rig.track.respawn_transform(last_cp, moto.ride_height()))
	log_line("%s: llega=%s tiempo=%.1f s caídas=%d" % [id, moto.chassis.global_position.x >= finish, t, crashes])
	check(moto.chassis.global_position.x >= finish, "el piloto automático completa %s" % id)
	check(crashes <= 6, "pocas caídas en %s (%d)" % [id, crashes])
	rig.queue_free()
	await get_tree().physics_frame


func run() -> void:
	await _run_track(&"haunted_hollow")
	await _run_track(&"sunset_beach")
