extends TestCase
## Subidas: la moto escala pendientes razonables y se ve limitada por el agarre en las extremas.

const K := TrackSegment.Kind


func _climb(deg: float, vehicle: StringName = &"rookie") -> Dictionary:
	var slope_len := 1800.0
	var rise := tan(deg_to_rad(deg)) * (slope_len - 80.0)
	var segs: Array[TrackSegment] = [
		TrackSegment.make(K.FLAT, 2500.0),
		TrackSegment.make(K.SLOPE, slope_len, rise),
		TrackSegment.make(K.FLAT, 2000.0),
	]
	var rig := PhysicsRig.create(self, segs, [], vehicle)
	var moto := rig.moto
	await wait_sim(1.0)
	moto.intent.throttle = 1.0
	var slope_start := 1000.0 + 2500.0
	var max_angle := 0.0
	var t := 0.0
	var crashed := false
	while t < 16.0:
		await wait_sim(0.25)
		t += 0.25
		max_angle = maxf(max_angle, absf(rad_to_deg(moto.chassis.rotation)))
		if moto.state == Motorcycle.State.CRASHED:
			crashed = true
			break
		if moto.chassis.global_position.x > slope_start + slope_len + 300.0:
			break
	var result := {
		"reached": moto.chassis.global_position.x - slope_start,
		"time": t, "max_angle": max_angle, "crashed": crashed,
	}
	rig.queue_free()
	await get_tree().physics_frame
	return result


func run() -> void:
	for deg in [12.0, 20.0, 28.0, 36.0]:
		var r: Dictionary = await _climb(deg)
		log_line("pendiente %2.0f°: avanzó %5.0f px sobre la cuesta en %.1f s | ángulo máx %.0f° | caída=%s" % [
			deg, r.reached, r.time, r.max_angle, r.crashed])
		if deg <= 20.0:
			check(not r.crashed and r.reached > slope_clear(), "sube la cuesta de %.0f° completa" % deg)
		if deg == 28.0:
			check(not r.crashed, "28°: no se vuelca al intentarlo")
	# Más agarre y torque → llega más lejos en una pendiente exigente.
	var ranger: Dictionary = await _climb(28.0, &"ranger")
	var rookie: Dictionary = await _climb(28.0, &"rookie")
	log_line("28°: ranger %.0f px vs rookie %.0f px" % [ranger.reached, rookie.reached])
	check(ranger.reached >= rookie.reached - 50.0, "Ranger (más agarre) no sube peor que Rookie en 28°")


func slope_clear() -> float:
	return 1900.0
