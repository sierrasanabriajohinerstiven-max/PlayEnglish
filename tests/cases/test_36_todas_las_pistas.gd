extends TestCase
## Un piloto automático corre cada pista completa (todas las vueltas) en la escena real de carrera.

const MAX_SECONDS := 900.0


func _drive(track_id: StringName) -> void:
	SaveManager.reset_directory("user://_test_save_all_tracks")
	SaveManager.data.settings["english_level"] = "C1"
	var req := RaceRequest.new()
	req.track_id = track_id
	req.vehicle_id = &"rookie"
	GameManager.current_request = req
	var scene := (load("res://scenes/race/OfflineRace.tscn") as PackedScene).instantiate()
	scene.skip_countdown = true
	add_child(scene)
	await steps(10)
	var race: RaceManager = scene.race
	var moto: Motorcycle = scene.moto
	var finished: Array = []
	race.race_finished.connect(func(r: RaceResult) -> void: finished.append(r))
	var t := 0.0
	var laps_seen := 1
	while finished.is_empty() and t < MAX_SECONDS:
		_autopilot(scene)
		await steps(2)
		t += 2.0 / Engine.physics_ticks_per_second
		laps_seen = maxi(laps_seen, race.lap)
	_release_all()
	var laps: int = scene.track_data.laps
	log_line("%-16s vueltas=%d/%d terminó=%s tiempo=%.0f s caídas=%d" % [track_id, laps_seen, laps, not finished.is_empty(), race.elapsed, race.crashes])
	check(not finished.is_empty(), "%s: el piloto automático la completa (%d vueltas)" % [track_id, laps])
	check(laps_seen == laps, "%s: pasó por las %d vueltas" % [track_id, laps])
	check(race.crashes <= 12 * laps, "%s: pocas caídas (%d)" % [track_id, race.crashes])
	scene.queue_free()
	await get_tree().physics_frame


func _autopilot(scene: Node) -> void:
	var moto: Motorcycle = scene.moto
	if moto.state != Motorcycle.State.ACTIVE:
		_release_all()
		return
	var x := moto.chassis.global_position.x
	var vx := moto.chassis.linear_velocity.x
	var look := x + clampf(vx, 0.0, 900.0) * (0.3 if moto.physics.airborne else 0.05)
	var target := TrackProfile.slope_angle_at(scene.track.points, look)
	var err := wrapf(target - moto.chassis.rotation, -PI, PI)
	var lean := clampf(err * 3.0 - moto.chassis.angular_velocity * 0.7, -1.0, 1.0)
	_set_axis(InputConfig.LEAN_FORWARD, maxf(lean, 0.0))
	_set_axis(InputConfig.LEAN_BACK, maxf(-lean, 0.0))
	_set_axis(InputConfig.ACCELERATE, 0.0 if moto.physics.airborne else 1.0)
	_set_axis(InputConfig.BRAKE, 0.0)


func _set_axis(action: StringName, strength: float) -> void:
	if strength > 0.01:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _release_all() -> void:
	for a in InputConfig.DRIVE_ACTIONS:
		Input.action_release(a)


func run() -> void:
	for t in GameData.track_list():
		if t.id == &"practica":
			continue
		await _drive(t.id)
