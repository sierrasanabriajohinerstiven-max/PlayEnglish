extends TestCase
## Parque de Saltos: tiene rampas para piruetas y el piloto automático lo completa.


func run() -> void:
	var td := GameData.track(&"parque_saltos")
	check(td != null, "existe la pista Parque de Saltos")
	var ramps := 0
	var gaps := 0
	for seg in td.segments:
		if seg.kind == TrackSegment.Kind.RAMP:
			ramps += 1
		elif seg.kind == TrackSegment.Kind.VALLEY:
			gaps += 1
	check(ramps >= 6, "tiene al menos 6 rampas (%d)" % ramps)
	check(gaps >= 2, "tiene al menos 2 saltos con hoyo (%d)" % gaps)
	check(td.coin_groups.size() >= 11, "tiene monedas para una palabra de 9 letras (%d)" % td.coin_groups.size())

	var rig := PhysicsRig.create_on_track(self, td, &"rookie")
	var moto := rig.moto
	var finish := td.finish_x()
	var t := 0.0
	var crashes := 0
	var crash_wait := 0.0
	var last_cp := -1
	while t < 200.0 and moto.chassis.global_position.x < finish:
		Autopilot.drive(moto, rig.track.points)
		await steps(2)
		var dt := 2.0 / Engine.physics_ticks_per_second
		t += dt
		for i in rig.track.checkpoints.size():
			if moto.chassis.global_position.x > rig.track.checkpoints[i].position.x:
				last_cp = maxi(last_cp, i)
		if moto.state == Motorcycle.State.CRASHED:
			crash_wait += dt
			if crash_wait >= 1.3:
				crash_wait = 0.0
				crashes += 1
				moto.recover(rig.track.respawn_transform(last_cp, moto.ride_height()))
	log_line("Parque de Saltos: llega=%s tiempo=%.1f s caídas=%d" % [moto.chassis.global_position.x >= finish, t, crashes])
	check(moto.chassis.global_position.x >= finish, "el piloto automático completa el Parque de Saltos")
	check(crashes <= 6, "pocas caídas con el piloto automático (%d)" % crashes)
	rig.queue_free()
