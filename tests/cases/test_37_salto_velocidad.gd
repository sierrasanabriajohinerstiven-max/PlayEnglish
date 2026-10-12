extends TestCase
## Saltar no da velocidad: la horizontal en el aire se conserva y al aterrizar no sube.


func _jump(throttle: float) -> Dictionary:
	var segs: Array[TrackSegment] = [
		TrackSegment.make(TrackSegment.Kind.FLAT, 3000.0),
		TrackSegment.make(TrackSegment.Kind.RAMP, 560.0, 240.0),
		TrackSegment.make(TrackSegment.Kind.VALLEY, 1000.0, 300.0),
		TrackSegment.make(TrackSegment.Kind.DROP, 800.0, -240.0),
		TrackSegment.make(TrackSegment.Kind.FLAT, 3000.0),
	]
	var rig := PhysicsRig.create(self, segs, [], &"falcon")
	var m := rig.moto
	await wait_sim(0.5)
	m.intent.throttle = 1.0
	var takeoff := 0.0
	var peak_air := 0.0
	var landed := 0.0
	var was_air := false
	for i in 900:
		await steps(2)
		if m.chassis.global_position.x > 3300.0:
			m.intent.throttle = throttle
		var air := m.physics.airborne and m.chassis.global_position.x > 3400.0
		var vx := m.chassis.linear_velocity.x
		if air and not was_air:
			takeoff = vx
		if air:
			peak_air = maxf(peak_air, vx)
		if was_air and not air:
			landed = vx
			break
		was_air = air
	rig.queue_free()
	await get_tree().physics_frame
	return {"takeoff": takeoff, "peak": peak_air, "landed": landed}


func run() -> void:
	for th in [0.0, 1.0]:
		var r: Dictionary = await _jump(th)
		log_line("gas %.0f: despega a %.0f, máxima en el aire %.0f, aterriza a %.0f" % [th, r.takeoff, r.peak, r.landed])
		check(r.takeoff > 300.0, "el salto ocurre (gas %.0f)" % th)
		check(r.peak <= r.takeoff * 1.04, "en el aire la velocidad horizontal no sube (gas %.0f)" % th)
		check(r.landed <= r.takeoff * 1.04, "al aterrizar no gana velocidad (gas %.0f)" % th)
