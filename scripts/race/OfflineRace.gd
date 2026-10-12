extends RaceScene
## Carrera offline: el cliente local gobierna las reglas, calcula las
## recompensas y guarda el progreso. La parte común (mundo, HUD, caídas) vive
## en RaceScene; una carrera online usa la misma base y delega las reglas en el servidor.

const RESULTS_DELAY := 1.4

var request: RaceRequest
var last_result: RaceResult
var last_breakdown: Dictionary = {}
var english: EnglishRace


func _ready() -> void:
	request = GameManager.current_request
	var vehicle := GameData.vehicle(request.vehicle_id)
	var track_def := GameData.track(request.track_id)
	if vehicle == null or track_def == null:
		Log.error("Race cancelled: missing data (bike=%s track=%s)" % [request.vehicle_id, request.track_id], "OfflineRace")
		return
	var stats := ProgressionManager.build_stats(SaveManager.data, vehicle)
	TrackData.active_level = _level_index()
	build_race_world(vehicle, track_def if _is_training() else track_def.unrolled(), stats, "TUTORIAL" if _is_tutorial() else ("TRAINING" if _is_training() else "RACE"))
	english = EnglishRace.new()
	english.name = "English"
	add_child(english)
	english.setup(self)
	if _is_tutorial() or track_def.id == &"practica":
		var guide := TutorialGuide.new()
		guide.name = "Tutorial"
		add_child(guide)
		guide.setup(self, english)
		SaveManager.data.settings["tutorial_done"] = true
		SaveManager.commit()

	race.race_started.connect(_on_race_started)
	race.race_finished.connect(_on_race_finished)
	track.finish_crossed.connect(func(_ch: Chassis) -> void: race.register_finish(track_data.id, vehicle_data.id))
	pause_menu.restart_requested.connect(restart)
	pause_menu.quit_requested.connect(exit_to_menu)
	results.replay_requested.connect(restart)
	results.back_requested.connect(exit_to_menu)
	_start_race()


## Nivel de inglés elegido (0 = A1 ... 4 = C1): decide qué obstáculos tiene el mapa. `--level=N` lo fuerza (solo desarrollo).
func _level_index() -> int:
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--level="):
				return clampi(int(a.substr(8)), 0, 4)
	return maxi(EnglishData.LEVELS.find(EnglishData.level()), 0)


func _exit_tree() -> void:
	TrackData.active_level = 4


func _is_training() -> bool:
	return request.mode == &"training" or _is_tutorial()


func _is_tutorial() -> bool:
	return request.mode == &"tutorial"


func _start_race() -> void:
	_generation += 1
	results.hide_screen()
	pause_menu.enabled = true
	track.reset_checkpoints()
	english.begin()
	race.reset()
	race.laps_total = 1 if _is_training() else maxi(track_data.laps, 1)
	moto.recover(track.spawn_transform(moto.ride_height()))
	moto.set_drive_enabled(false)
	camera.snap_to_target()
	race.begin(skip_countdown)


func restart() -> void:
	_start_race()


func on_restart_pressed() -> void:
	if english.order_open():
		return
	restart()


func on_nitro_collected(_index: int) -> void:
	english.add_nitro(EnglishRace.NITRO_PICKUP_SECONDS)


func _on_race_started() -> void:
	moto.set_drive_enabled(true)


func _on_race_finished(result: RaceResult) -> void:
	Log.info("Finish: %s | crashes %d | coins %d" % [RaceResult.format_time(result.time), result.crashes, result.coins_collected], "OfflineRace")
	moto.set_drive_enabled(false)
	moto.intent.clear()
	var training := _is_training()
	var cc := ProgressionManager.effective_cc(SaveManager.data, vehicle_data)
	var bots: Array[Dictionary] = [] if training else BotField.build(track_data, cc, track_data.laps)
	result.players = 1 if training else bots.size() + 1
	result.lost = not training and not english.collected.all(func(c: bool) -> bool: return c)
	if result.lost:
		result.finished = false
	result.position = 1 if training else (result.players if result.lost else BotField.position_for(bots, result.time))
	last_breakdown = RewardCalculator.compute(track_data, not result.lost, result.time, result.coins_collected, result.position, result.players, training, cc, not training)
	ProgressionManager.apply_race_result(SaveManager.data, track_data, result, last_breakdown, _is_training())
	SaveManager.commit()
	last_result = result
	var gen := _generation
	await get_tree().create_timer(RESULTS_DELAY, false).timeout
	if gen != _generation:
		return
	pause_menu.enabled = false
	touch.release_all()
	var extra: Dictionary = await english.ask_order(not training and not result.lost)
	if gen != _generation:
		return
	var bonus := int(extra.word) + int(extra.tricks)
	last_breakdown["word"] = extra.word
	last_breakdown["tricks"] = extra.tricks
	last_breakdown["total"] = int(last_breakdown.total) + bonus
	if bonus > 0:
		SaveManager.data.coins += bonus
		SaveManager.data.stats["coins_earned"] = int(SaveManager.data.stats.get("coins_earned", 0)) + bonus
		result.reward_coins += bonus
		SaveManager.commit()
	var standings: Array = [{
		"name": SaveManager.data.player_name, "position": 1, "time": result.time,
		"finished": true, "is_local": true,
	}] if training else BotField.standings(bots, SaveManager.data.player_name, result.time, not result.lost)
	touch.release_all()
	results.show_result(result, last_breakdown, standings, track_data.display_name)
