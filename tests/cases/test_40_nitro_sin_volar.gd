extends TestCase
## El nitro empuja por el suelo: en el aire no empuja y con el morro arriba no apunta al cielo.


func run() -> void:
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
	var f := EnglishRace.nitro_force(m)
	check(f.length() > 0.0 and absf(f.angle()) <= EnglishRace.NITRO_MAX_ANGLE + 0.01, "en el suelo empuja hacia delante (%.2f rad)" % f.angle())

	m.intent.throttle = 1.0
	var max_up := 0.0
	var air_force := 0.0
	var start_y := m.chassis.global_position.y
	for i in 900:
		await steps(2)
		if m.chassis.global_position.x > 2800.0:
			var force := EnglishRace.nitro_force(m)
			if m.physics.airborne:
				air_force = maxf(air_force, force.length())
			max_up = maxf(max_up, absf(force.angle()))
			m.rig.push_body(force)
		if m.chassis.global_position.x > 5200.0:
			break
	check(air_force == 0.0, "en el aire el nitro no empuja")
	check(max_up <= EnglishRace.NITRO_MAX_ANGLE + 0.01, "el empuje nunca apunta más arriba de %.2f rad (%.2f)" % [EnglishRace.NITRO_MAX_ANGLE, max_up])
	check(m.chassis.global_position.y > start_y - 600.0, "con nitro la moto no sale volando (sube %.0f px)" % (start_y - m.chassis.global_position.y))
	rig.queue_free()
