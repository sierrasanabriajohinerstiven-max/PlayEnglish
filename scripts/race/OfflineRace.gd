extends RaceScene
## Carrera offline: el cliente local gobierna las reglas, calcula las
## recompensas y guarda el progreso. La parte común (mundo, HUD, caídas) vive
## en RaceScene; una carrera online usa la misma base y delega las reglas en el servidor.

const RESULTS_DELAY := 1.4

var request: RaceRequest
var last_result: RaceResult
var last_breakdown: Dictionary = {}


func _ready() -> void:
	request = GameManager.current_request
	var vehicle := GameData.vehicle(request.vehicle_id)
	var track_def := GameData.track(request.track_id)
	if vehicle == null or track_def == null:
		Log.error("Carrera cancelada: faltan datos (moto=%s pista=%s)" % [request.vehicle_id, request.track_id], "OfflineRace")
		return
	var stats := ProgressionManager.build_stats(SaveManager.data, vehicle)
	build_race_world(vehicle, track_def, stats, "ENTRENAMIENTO" if _is_training() else "CARRERA")

	race.race_started.connect(_on_race_started)
	race.race_finished.connect(_on_race_finished)
	track.finish_crossed.connect(func(_ch: Chassis) -> void: race.register_finish(track_data.id, vehicle_data.id))
	pause_menu.restart_requested.connect(restart)
	pause_menu.quit_requested.connect(exit_to_menu)
	results.replay_requested.connect(restart)
	results.back_requested.connect(exit_to_menu)
	_start_race()


func _is_training() -> bool:
	return request.mode == &"training"


func _start_race() -> void:
	_generation += 1
	results.hide_screen()
	pause_menu.enabled = true
	track.reset_checkpoints()
	race.reset()
	moto.recover(track.spawn_transform(moto.ride_height()))
	moto.set_drive_enabled(false)
	camera.snap_to_target()
	race.begin(skip_countdown)


func restart() -> void:
	_start_race()


func on_restart_pressed() -> void:
	restart()


func _on_race_started() -> void:
	moto.set_drive_enabled(true)


func _on_race_finished(result: RaceResult) -> void:
	Log.info("Meta: %s | caídas %d | monedas %d" % [RaceResult.format_time(result.time), result.crashes, result.coins_collected], "OfflineRace")
	moto.set_drive_enabled(false)
	moto.intent.clear()
	result.players = 1
	result.position = 1
	last_breakdown = RewardCalculator.compute(track_data, true, result.time, result.coins_collected, 1, 1, _is_training())
	ProgressionManager.apply_race_result(SaveManager.data, track_data, result, last_breakdown, _is_training())
	SaveManager.commit()
	last_result = result
	var gen := _generation
	await get_tree().create_timer(RESULTS_DELAY, false).timeout
	if gen != _generation:
		return
	pause_menu.enabled = false
	var standings := [{
		"name": SaveManager.data.player_name, "position": 1, "time": result.time,
		"finished": true, "is_local": true,
	}]
	touch.release_all()
	results.show_result(result, last_breakdown, standings, track_data.display_name)
