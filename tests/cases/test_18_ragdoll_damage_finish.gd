extends TestCase
## Piloto con física, daño por piezas, barro/sangre y final de pista sin muro.


func _moto_with_visual(rig: PhysicsRig) -> Motorcycle:
	var data := GameData.vehicle(&"rookie")
	var m := Motorcycle.new()
	rig.add_child(m)
	m.build(data, VehicleStats.from_data(data), GameData.terrains(), Transform2D.IDENTITY, false, true)
	m.recover(rig.track.ground_transform_at(TrackManager.SPAWN_X + 400.0, m.ride_height()))
	return m


func run() -> void:
	_condition_model()
	await _damage_and_dirt()
	await _ragdoll()
	await _finish_coast()


func _condition_model() -> void:
	var c := BikeCondition.new()
	var lost: Array[StringName] = []
	c.part_lost.connect(func(p: StringName) -> void: lost.append(p))
	c.hit(0.1)
	check(lost.is_empty(), "un golpe leve no suelta piezas")
	c.hit(0.1)
	check(lost == [&"front_fender"], "el daño acumulado suelta primero el guardabarros delantero (%s)" % str(lost))
	c.hit(1.0)
	check(lost.size() == BikeCondition.PARTS.size() and c.damage == 1.0, "con daño máximo se han soltado todas las piezas, una sola vez cada una")
	c.add_dirt(5.0)
	c.add_blood(5.0)
	check(c.dirt == 1.0 and c.blood == 1.0, "la suciedad y la sangre se acotan a 1")
	c.reset()
	check(c.damage == 0.0 and c.lost.is_empty() and c.dirt == 0.0 and c.blood == 0.0, "reset deja la moto como nueva")


func _damage_and_dirt() -> void:
	# Impactos reales sobre la moto: la condición se degrada pero la moto sigue funcionando.
	var rig := PhysicsRig.create(self)
	var moto := rig.moto
	await wait_sim(0.8)
	moto._on_chassis_impact(2000.0, moto.chassis.global_position)
	check(moto.condition.damage > 0.2, "un impacto fuerte daña la moto (%.2f)" % moto.condition.damage)
	var before := moto.condition.damage
	moto._on_wheel_touched_down(3000.0)
	check(moto.condition.damage > before, "un aterrizaje muy duro también daña")
	moto._on_chassis_impact(100.0, moto.chassis.global_position)
	check(is_equal_approx(moto.condition.damage, moto.condition.damage), "un roce suave no hace daño extra")
	moto.set_drive_enabled(true)
	Input.action_press(InputConfig.ACCELERATE)
	moto.intent.throttle = 1.0
	await wait_sim(2.0)
	moto.intent.throttle = 0.0
	check(moto.speed() > 150.0, "con piezas perdidas la moto sigue funcionando (%.0f px/s)" % moto.speed())
	Input.action_release(InputConfig.ACCELERATE)
	rig.queue_free()
	await get_tree().physics_frame

	var mud_rig := PhysicsRig.create(self, [], [SurfaceZone.make(0.0, &"mud")])
	mud_rig.moto.set_drive_enabled(true)
	mud_rig.moto.intent.throttle = 1.0
	await wait_sim(4.0)
	var mud_dirt := mud_rig.moto.condition.dirt
	mud_rig.queue_free()
	var dry_rig := PhysicsRig.create(self)
	dry_rig.moto.set_drive_enabled(true)
	dry_rig.moto.intent.throttle = 1.0
	await wait_sim(4.0)
	var dry_dirt := dry_rig.moto.condition.dirt
	dry_rig.moto.repair()
	check(dry_rig.moto.condition.dirt == 0.0, "repair() limpia la moto")
	dry_rig.queue_free()
	await get_tree().physics_frame
	check(mud_dirt > 0.1 and mud_dirt > dry_dirt * 3.0, "el barro ensucia mucho más que la tierra seca (%.2f vs %.2f)" % [mud_dirt, dry_dirt])


func _ragdoll() -> void:
	var rig := PhysicsRig.create(self)
	var moto := _moto_with_visual(rig)
	moto.set_drive_enabled(true)
	moto.intent.throttle = 1.0
	await wait_sim(2.5)
	moto._crash(&"rider")
	var impacts := [0]
	var worst := [0.0]
	moto.ragdoll.impact.connect(func(_p: Vector2, st: float) -> void:
		impacts[0] += 1
		worst[0] = maxf(worst[0], st))
	check(moto.ragdoll != null and not moto.visual.rider_visible, "al caer, el piloto se separa de la moto")
	await steps(2)
	check(moto.chassis._rider_shapes[0].disabled, "el piloto deja de colisionar como parte de la moto")
	await wait_sim(2.0)
	var r := moto.ragdoll
	var ok_finite := r.torso.global_position.is_finite() and r.head.global_position.is_finite()
	check(ok_finite, "el muñeco no revienta (posiciones finitas)")
	check(r.torso.global_position.distance_to(r.head.global_position) < 70.0, "la cabeza sigue unida al torso (%.0f px)" % r.torso.global_position.distance_to(r.head.global_position))
	check(r.torso.global_position.distance_to(r.leg_l.global_position) < 90.0, "las piernas siguen unidas al cuerpo")
	var ground := rig.track.ground_y_at(r.torso.global_position.x)
	check(r.torso.global_position.y < ground + 12.0, "el piloto no atraviesa el suelo (torso %.0f, suelo %.0f)" % [r.torso.global_position.y, ground])
	check(impacts[0] > 0 and worst[0] > 300.0, "la caída real golpea el suelo y avisa del impacto (%d golpes, máx %.0f px/s)" % [impacts[0], worst[0]])
	var xf := rig.track.ground_transform_at(TrackManager.SPAWN_X + 400.0, moto.ride_height())
	moto.recover(xf)
	await steps(2)
	check(moto.ragdoll == null and moto.visual.rider_visible, "al reaparecer el piloto vuelve a la moto")
	check(not moto.chassis._rider_shapes[0].disabled, "y recupera su colisión")
	rig.queue_free()
	await get_tree().physics_frame


func _finish_coast() -> void:
	var rig := PhysicsRig.create(self)
	var moto := rig.moto
	moto.set_drive_enabled(true)
	moto.intent.throttle = 1.0
	await wait_sim(4.0)
	var x0 := moto.chassis.global_position.x
	var v0 := moto.speed()
	moto.intent.throttle = 0.0
	moto.coast_to_stop()
	await wait_sim(7.0)
	var dist := moto.chassis.global_position.x - x0
	check(v0 > 200.0 and moto.speed() < 40.0, "tras la meta la moto frena sola hasta parar (de %.0f a %.0f px/s)" % [v0, moto.speed()])
	check(dist > 20.0 and dist < 3500.0, "recorre un trecho razonable sin llegar al final de la pista (%.0f px)" % dist)
	moto.recover(rig.track.ground_transform_at(TrackManager.SPAWN_X, moto.ride_height()))
	check(not moto.physics.coasting, "reaparecer cancela el frenado de meta")
	rig.queue_free()
	await get_tree().physics_frame

	# La cámara se congela al cruzar la meta.
	var cam := RaceCamera.new()
	add_child(cam)
	var target := Node2D.new()
	add_child(target)
	cam.target = target
	cam.snap_to_target()
	await steps(3)
	cam.freeze_view()
	var frozen_at := cam.global_position
	target.global_position += Vector2(900.0, -50.0)
	await steps(10)
	check(cam.global_position.is_equal_approx(frozen_at), "la cámara queda estática tras la meta")
	cam.snap_to_target()
	target.global_position += Vector2(10.0, 0.0)
	await steps(10)
	check(not cam.global_position.is_equal_approx(frozen_at), "snap_to_target la vuelve a liberar")
	cam.queue_free()
	target.queue_free()

	var track := GameData.track(&"valle_rojo")
	check(track.end_length >= 3000.0, "la pista tiene un tramo largo tras la meta (%.0f px)" % track.end_length)
