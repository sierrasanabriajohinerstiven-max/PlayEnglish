extends TestCase
## Si el checkpoint se cruza sobre un puente, la moto reaparece sobre el puente y no en el suelo de abajo.


func run() -> void:
	var td := TrackData.new()
	td.id = &"test_puente"
	td.start_length = 500.0
	td.end_length = 600.0
	td.checkpoint_spacing = 1500.0
	td.segments = [TrackSegment.make(TrackSegment.Kind.FLAT, 6000.0)]
	td.zones = [SurfaceZone.make(0.0, &"dirt")]
	td.shortcuts = PackedFloat32Array([1200.0, 900.0, -160.0, 0.0])
	TrackData.active_level = 4
	var rig := PhysicsRig.create_on_track(self, td, &"rookie")
	var track: TrackManager = rig.track
	check(track.shortcuts.size() == 1, "hay un puente")
	var sc: UpperRoute = track.shortcuts[0]
	var cp_x: float = track.geometry.checkpoint_xs[0]
	var rx := cp_x - TrackGeometry.RESPAWN_BACK
	check(rx > sc.x0 + 40.0 and rx < sc.x1 - 40.0, "el punto de reaparición cae sobre el puente (%.0f en %.0f..%.0f)" % [rx, sc.x0, sc.x1])

	var ground := rig.moto.ride_height()
	var below := track.respawn_transform(0, ground)
	check(absf(below.origin.y - (track.ground_y_at(rx) - ground)) < 40.0, "sin haber cruzado por arriba reaparece en el suelo")

	rig.moto.chassis.global_position = Vector2(cp_x, sc.top_y - 60.0)
	track._remember_surface(0, rig.moto.chassis)
	var above := track.respawn_transform(0, ground)
	check(above.origin.y < below.origin.y - 100.0, "cruzando por arriba reaparece sobre el puente (%.0f vs %.0f)" % [above.origin.y, below.origin.y])
	check(is_zero_approx(above.get_rotation()), "sobre el puente la moto reaparece nivelada")

	rig.moto.chassis.global_position = Vector2(cp_x, track.ground_y_at(cp_x) - 40.0)
	track._remember_surface(0, rig.moto.chassis)
	check(track.respawn_transform(0, ground).origin.y > above.origin.y + 100.0, "cruzando por abajo vuelve a reaparecer en el suelo")
	rig.queue_free()
