extends TestCase
## Los charcos son físicos: frenan la moto y reducen el agarre; el servidor los ve igual.

const K := TrackSegment.Kind


func _run_through(with_puddle: bool) -> Dictionary:
	var td := TrackData.new()
	td.id = &"test_water"
	td.start_length = 1000.0
	td.end_length = 600.0
	var segs: Array[TrackSegment] = [TrackSegment.make(K.FLAT, 1500.0)]
	if with_puddle:
		segs.append(TrackSegment.make(K.PUDDLE, 700.0, 60.0))
	else:
		segs.append(TrackSegment.make(K.FLAT, 700.0))
	segs.append(TrackSegment.make(K.FLAT, 2500.0))
	td.segments = segs
	var z: Array[SurfaceZone] = [SurfaceZone.make(0.0, &"dirt")]
	td.zones = z
	var rig := PhysicsRig.create_on_track(self, td, &"rookie")
	var moto := rig.moto
	await wait_sim(1.0)
	moto.intent.throttle = 1.0
	var entered: Array[float] = []
	moto.physics.entered_water.connect(func(s: float) -> void: entered.append(s))
	var t := 0.0
	var max_sub := 0.0
	var x_end := 1000.0 + 1500.0 + 700.0 + 300.0
	while moto.chassis.global_position.x < x_end and t < 20.0:
		await steps(2)
		t += 2.0 / Engine.physics_ticks_per_second
		max_sub = maxf(max_sub, maxf(moto.rear_wheel.submerge, moto.front_wheel.submerge))
	var out := {"time": t, "entered": entered.size(), "max_sub": max_sub, "pools": rig.track.geometry.pools.size(), "crashed": moto.state == Motorcycle.State.CRASHED}
	rig.queue_free()
	await get_tree().physics_frame
	return out


func run() -> void:
	var dry: Dictionary = await _run_through(false)
	var wet: Dictionary = await _run_through(true)
	log_line("tramo seco %.2f s | con charco %.2f s | sumersión máx %.2f | entradas %d" % [dry.time, wet.time, wet.max_sub, wet.entered])
	check(dry.pools == 0 and wet.pools == 1, "la geometría detecta el charco (%d)" % wet.pools)
	check(dry.max_sub == 0.0 and dry.entered == 0, "sin charco no hay agua")
	check(wet.max_sub > 0.2 and wet.entered == 1, "las ruedas se sumergen y se avisa una vez al entrar")
	check(wet.time > dry.time + 0.4, "el charco frena la moto (%.2f s vs %.2f s)" % [wet.time, dry.time])
	check(not wet.crashed, "se puede cruzar un charco sin caer")
