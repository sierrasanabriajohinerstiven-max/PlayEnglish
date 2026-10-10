class_name RaceScene
extends Node2D
## Base común de las carreras (offline y online): ensambla pista, moto local,
## cámara, fondo, HUD, controles táctiles, pausa y la mecánica de caída →
## reaparición en el último checkpoint. Las subclases deciden quién gobierna
## las reglas (OfflineRace: el cliente; OnlineRace: el servidor).

const MAIN_MENU := "res://scenes/main/MainMenu.tscn"
const CRASH_RESPAWN_DELAY := 2.4   ## Tiempo para ver la caída del piloto antes de reaparecer.

var vehicle_data: VehicleData
var track_data: TrackData

var track: TrackManager
var moto: Motorcycle
var camera: RaceCamera
var race: RaceManager
var hud: RaceHUD
var debug_hud: DebugHUD
var pause_menu: PauseMenu
var results: ResultsScreen
var touch: TouchControls

var skip_countdown: bool = false

var _generation: int = 0   ## Se incrementa en cada reinicio para invalidar temporizadores viejos.


## Construye el mundo de carrera. Lo llaman las subclases desde su _ready().
func build_race_world(p_vehicle: VehicleData, p_track: TrackData, stats: VehicleStats, hud_mode_text: String) -> void:
	vehicle_data = p_vehicle
	track_data = p_track

	track = TrackManager.new()
	track.name = "Track"
	add_child(track)
	track.build(track_data, GameData.terrains())

	moto = Motorcycle.new()
	moto.name = "Motorcycle"
	add_child(moto)
	moto.build(vehicle_data, stats, GameData.terrains(), Transform2D.IDENTITY, true)

	moto.visual.ground_query = func(x: float) -> Vector2: return Vector2(track.ground_y_at(x), TrackProfile.slope_angle_at(track.points, x, 30.0))
	moto.physics.water_query = func(pos: Vector2, r: float) -> float: return track.geometry.water_submerge(pos, r)

	camera = RaceCamera.new()
	camera.name = "Camera"
	camera.target = moto.chassis
	camera.max_x = track.finish_x()
	camera.render_source = moto.visual
	add_child(camera)
	camera.make_current()

	var backdrop := Backdrop.new()
	backdrop.camera = camera
	backdrop.track = track_data
	add_child(backdrop)

	race = RaceManager.new()
	race.name = "RaceManager"
	add_child(race)
	race.setup(track.checkpoints.size())

	track.checkpoint_reached.connect(func(idx: int, _ch: Chassis) -> void: race.register_checkpoint(idx))
	track.coin_collected.connect(_on_coin_collected)
	moto.crashed.connect(_on_crashed)
	moto.touched_down.connect(_on_touched_down)

	var mobile_ui: bool = GameManager.show_touch_controls or OS.get_cmdline_user_args().has("--touch")
	hud = RaceHUD.new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(moto, race, track, mobile_ui, hud_mode_text)
	hud.pause_pressed.connect(func() -> void: pause_menu.open())

	debug_hud = DebugHUD.new()
	debug_hud.moto = moto
	add_child(debug_hud)
	debug_hud.set_visible_panel(bool(SaveManager.data.settings.get("show_debug", false)))

	var ui := CanvasLayer.new()
	ui.layer = 40
	add_child(ui)
	touch = TouchControls.new()
	touch.visible = mobile_ui
	touch.mouse_emulation = OS.get_cmdline_user_args().has("--touch")
	touch.modulate.a = float(SaveManager.data.settings.get("touch_opacity", 1.0))
	ui.add_child(touch)

	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.resumed.connect(func() -> void: touch.release_all())

	results = ResultsScreen.new()
	add_child(results)

	# Efectos visuales y sonido (separados de la física: solo leen la moto).
	var fx := VehicleEffects.new()
	fx.name = "Effects"
	add_child(fx)
	fx.setup(moto, GameData.terrains())
	var vaudio := VehicleAudio.new()
	vaudio.name = "VehicleAudio"
	add_child(vaudio)
	vaudio.setup(moto)
	race.countdown_tick.connect(func(v: int) -> void: AudioManager.play_sfx(&"go" if v == 0 else &"beep"))
	race.checkpoint_passed.connect(func(_i: int, _t: float) -> void: AudioManager.play_sfx(&"checkpoint"))
	race.race_started.connect(func() -> void:
		moto.repair()
		fx.clear_stains())
	race.race_finished.connect(func(_r: RaceResult) -> void:
		AudioManager.play_sfx(&"win")
		camera.freeze_view()
		moto.coast_to_stop())
	AudioManager.play_music()


# --- Ganchos para las subclases ---------------------------------------------

## Checkpoint donde reaparece el jugador tras caerse.
func respawn_checkpoint() -> int:
	return race.last_checkpoint


## Se llama tras reaparecer (la subclase online avisa al servidor).
func after_respawn() -> void:
	pass


func on_coin_collected(_index: int) -> void:
	pass


## Pulsación de R. Offline reinicia la carrera; online solo reaparece.
func on_restart_pressed() -> void:
	pass


# --- Mecánica común ---------------------------------------------------------

func exit_to_menu() -> void:
	get_tree().paused = false
	AudioManager.stop_music()
	if ResourceLoader.exists(MAIN_MENU):
		SceneManager.goto_scene(MAIN_MENU)
	else:
		get_tree().quit()


func _on_coin_collected(index: int) -> void:
	AudioManager.play_sfx(&"coin", -4.0)
	race.register_coin()
	on_coin_collected(index)


func _on_crashed(reason: StringName) -> void:
	race.register_crash()
	camera.add_trauma(0.7)
	Log.info("Caída (%s) en x=%.0f" % [reason, moto.chassis.global_position.x], "RaceScene")
	var gen := _generation
	await get_tree().create_timer(CRASH_RESPAWN_DELAY, false).timeout
	if gen != _generation or moto.state != Motorcycle.State.CRASHED:
		return
	respawn()


## Reaparece en el último checkpoint válido (o en la salida).
func respawn() -> void:
	var cp := respawn_checkpoint()
	var xf := track.respawn_transform(cp, moto.ride_height())
	moto.recover(xf)
	moto.set_drive_enabled(race.is_racing())
	camera.snap_to_target()
	after_respawn()


func _on_touched_down(impact: float) -> void:
	if impact > 500.0:
		camera.add_trauma(clampf(impact / 1600.0, 0.0, 0.6))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputConfig.RESTART):
		on_restart_pressed()
		get_viewport().set_input_as_handled()
