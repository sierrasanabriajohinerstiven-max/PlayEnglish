class_name Race3D
extends Node3D
## Carrera offline en 3D. Usa las mismas reglas que la carrera 2D (OfflineRace):
## checkpoints, monedas, bidones de nitro, una palabra en inglés repartida en letras
## por la pista, piruetas con elogios en inglés, ordenar la palabra en la meta y las
## mismas recompensas y guardado (RewardCalculator, ProgressionManager, SaveManager).

const MAIN_MENU := "res://scenes/main/MainMenu.tscn"
const RESULTS_DELAY := 1.4
const CRASH_RESPAWN_DELAY := 1.8
const PICK_RADIUS := 1.9
const SKY := {
	&"valle": [Color(0.32, 0.55, 0.9), Color(0.72, 0.85, 0.98)],
	&"desierto": [Color(0.45, 0.62, 0.9), Color(0.98, 0.86, 0.66)],
	&"nieve": [Color(0.5, 0.65, 0.88), Color(0.88, 0.92, 1.0)],
	&"noche": [Color(0.03, 0.04, 0.12), Color(0.12, 0.15, 0.3)],
	&"halloween": [Color(0.12, 0.05, 0.18), Color(0.55, 0.25, 0.15)],
	&"playa": [Color(0.25, 0.6, 0.95), Color(0.98, 0.78, 0.6)],
	&"cavernas": [Color(0.08, 0.06, 0.14), Color(0.25, 0.2, 0.35)],
}

var request: RaceRequest
var vehicle_data: VehicleData
var track_data: TrackData
var track: Track3D
var bike: Bike3D
var camera: Camera3D
var race: RaceManager
var word_hud: WordHUD
var pause_menu: PauseMenu
var results: ResultsScreen
var touch: TouchControls
var skip_countdown: bool = false

# Inglés.
var level: String = "A1"
var word: String = ""
var meaning: String = ""
var collected: Array[bool] = []
var picked: Array[String] = []
var trick_coins: int = 0
var tricks: int = 0
var _detector := TrickDetector.new()
var _nitro: float = 0.0
var _order: OrderScreen = null

var _pickups: Array[Dictionary] = []   ## { node, kind, index, pos, taken }
var _pickup_root: Node3D
var _generation: int = 0
var _hud_time: Label
var _hud_speed: Label
var _hud_coins: Label
var _hud_center: Label
var _hud_help: Label
var _cam_pos: Vector3 = Vector3.ZERO
var last_result: RaceResult
var last_breakdown: Dictionary = {}
var _backdrop: Array[MeshInstance3D] = []   ## Anillos con el arte 2D del fondo (siguen a la cámara).
var _cam_side: float = 0.0   ## Solo desarrollo: cámara de revisión del modelo.
var _autopilot: bool = false   ## Solo desarrollo: lleva la moto hacia las letras.


func _ready() -> void:
	request = GameManager.current_request
	if request == null:
		request = RaceRequest.new()
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--track="):
				request.track_id = StringName(a.substr(8))
			elif a.begins_with("--bike="):
				request.vehicle_id = StringName(a.substr(7))
	vehicle_data = GameData.vehicle(request.vehicle_id)
	var track_def := GameData.track(request.track_id)
	if vehicle_data == null or track_def == null:
		Log.error("Race3D cancelled: missing data (bike=%s track=%s)" % [request.vehicle_id, request.track_id], "Race3D")
		return
	skip_countdown = skip_countdown or OS.is_debug_build() and OS.get_cmdline_user_args().has("--no-countdown")
	TrackData.active_level = _level_index()
	track_data = track_def if _is_training() else track_def.unrolled()
	var stats := ProgressionManager.build_stats(SaveManager.data, vehicle_data)

	_build_environment()
	track = Track3D.new()
	track.name = "Track3D"
	add_child(track)
	track.build(track_data, GameData.terrains())
	_build_backdrop()

	bike = Bike3D.new()
	bike.name = "Bike3D"
	add_child(bike)
	bike.setup(track, vehicle_data, stats)
	bike.crashed.connect(_on_crashed)

	camera = Camera3D.new()
	camera.name = "ChaseCamera"
	camera.fov = 68.0
	camera.far = 1500.0
	add_child(camera)
	camera.make_current()

	_pickup_root = Node3D.new()
	_pickup_root.name = "Pickups"
	add_child(_pickup_root)

	race = RaceManager.new()
	race.name = "RaceManager"
	add_child(race)
	race.setup(track.checkpoint_s.size())
	race.race_started.connect(func() -> void: bike.drive_enabled = true)
	race.race_finished.connect(_on_race_finished)
	race.countdown_tick.connect(func(v: int) -> void:
		AudioManager.play_sfx(&"go" if v == 0 else &"beep")
		_flash("GO!" if v == 0 else str(v)))
	race.checkpoint_passed.connect(func(_i: int, _t: float) -> void:
		AudioManager.play_sfx(&"checkpoint")
		_flash("CHECKPOINT"))

	_build_hud()
	word_hud = WordHUD.new()
	add_child(word_hud)
	_detector.trick_done.connect(_on_trick)

	var ui := CanvasLayer.new()
	ui.layer = 40
	add_child(ui)
	touch = TouchControls.new()
	touch.visible = GameManager.show_touch_controls or OS.get_cmdline_user_args().has("--touch")
	touch.mouse_emulation = OS.get_cmdline_user_args().has("--touch")
	ui.add_child(touch)
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.resumed.connect(func() -> void: touch.release_all())
	pause_menu.restart_requested.connect(restart)
	pause_menu.quit_requested.connect(exit_to_menu)
	results = ResultsScreen.new()
	add_child(results)
	results.replay_requested.connect(restart)
	results.back_requested.connect(exit_to_menu)
	if _is_tutorial() or track_def.id == &"practica":
		SaveManager.data.settings["tutorial_done"] = true
		SaveManager.commit()
	AudioManager.play_music()
	_start_race()
	if OS.is_debug_build():
		_dev_tools()


## Solo desarrollo: `--autodrive` acelera solo, `--shot=ruta.png@segundos[,…]` guarda capturas y `--quit-after=S` cierra.
func _dev_tools() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--autodrive"):
		Input.action_press(InputConfig.ACCELERATE)
		_autopilot = true
	for a in args:
		if a.begins_with("--shot="):
			for item in a.substr(7).split(","):
				var parts := item.split("@")
				_shot_later(parts[0], float(parts[1]) if parts.size() > 1 else 3.0)
		elif a.begins_with("--flip-at="):
			_flip_later(float(a.substr(10)))
		elif a.begins_with("--cam="):
			_cam_side = 1.0 if a.substr(6) == "side" else -1.0
		elif a.begins_with("--quit-after="):
			get_tree().create_timer(float(a.substr(13))).timeout.connect(get_tree().quit)


func _shot_later(path: String, at: float) -> void:
	await get_tree().create_timer(at).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	Log.info("Captura: %s (s=%.1f m, letras %d/%d, monedas %d)" % [path, bike.s, picked.size(), word.length(), race.coins_collected], "Race3D")


func _flip_later(at: float) -> void:
	await get_tree().create_timer(at).timeout
	Input.action_press(InputConfig.LEAN_BACK)
	await get_tree().create_timer(1.2).timeout
	Input.action_release(InputConfig.LEAN_BACK)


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


# --- Mundo -----------------------------------------------------------------

func _build_environment() -> void:
	var cols: Array = SKY.get(track_data.biome, SKY[&"valle"])
	var night := track_data.biome in [&"noche", &"halloween", &"cavernas"]
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = cols[0]
	sky_mat.sky_horizon_color = cols[1]
	sky_mat.ground_horizon_color = cols[1]
	sky_mat.ground_bottom_color = (cols[1] as Color).darkened(0.4)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = (cols[0] as Color).lerp(Color.WHITE, 0.4)
	env.ambient_light_energy = 0.25 if night else 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = cols[1]
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.0
	# Brillo suave en letras, nitro y arcos; colores un poco más vivos.
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation = Vector3(deg_to_rad(-50.0), deg_to_rad(35.0), 0.0)
	sun.light_energy = 0.45 if night else 0.8
	sun.light_color = Color(0.7, 0.75, 1.0) if night else Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)


## Fondo ilustrado del juego 2D (cañones, cactus, montañas...) puesto como dos anillos
## panorámicos alrededor de la cámara: el lejano casi quieto y el cercano con algo de paralaje.
func _build_backdrop() -> void:
	var cfg: Dictionary = TexturedBackdrop.BIOMES.get(track_data.biome, TexturedBackdrop.BIOMES[&"valle"])
	var tint: Color = cfg.get("tint", Color.WHITE)
	var layers := [["far", 720.0, 4, 0.0], ["near", 380.0, 7, -3.0]]
	for l in layers:
		var key: String = l[0]
		if not cfg.has(key):
			continue
		var path := TexturedBackdrop.DIR + str(cfg[key]) + ".png"
		if not ResourceLoader.exists(path):
			continue
		var tex := load(path) as Texture2D
		var radius: float = l[1]
		var repeats: int = l[2]
		var aspect := float(tex.get_width()) / float(tex.get_height())
		var height := TAU * radius / float(repeats) / aspect
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = height
		cyl.radial_segments = 96
		cyl.rings = 1
		cyl.cap_top = false
		cyl.cap_bottom = false
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.albedo_color = tint
		m.uv1_scale = Vector3(float(repeats), 1.0, 1.0)
		m.texture_repeat = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_fog = key == "far"
		var mi := MeshInstance3D.new()
		mi.name = "Backdrop_" + key
		mi.mesh = cyl
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("lift", height * 0.5 + float(l[3]))
		mi.set_meta("par", 0.0 if key == "far" else 0.25)
		add_child(mi)
		_backdrop.append(mi)


func _update_backdrop() -> void:
	for mi in _backdrop:
		var par: float = mi.get_meta("par")
		var base_y := track.side_height(bike.s) - 6.0
		var c := camera.global_position
		mi.global_position = Vector3(c.x, base_y + float(mi.get_meta("lift")), c.z)
		mi.rotation.y = par * (bike.s / 200.0)


func _clear_pickups() -> void:
	for p in _pickups:
		(p.node as Node3D).queue_free()
	_pickups.clear()


func _lane(s: float) -> float:
	return sin(s / 13.0) * 2.3


func _add_pickup(kind: StringName, index: int, s: float, lift: float, node: Node3D) -> void:
	var d := _lane(s)
	var pos := track.world(s, d, track.height(s) + lift)
	node.position = pos
	node.set_meta("s", s)
	_pickup_root.add_child(node)
	_pickups.append({"node": node, "kind": kind, "index": index, "pos": pos, "taken": false})


func _coin_node() -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.35
	c.bottom_radius = 0.35
	c.height = 0.08
	mi.mesh = c
	mi.rotation.x = PI / 2.0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.8, 0.15)
	m.metallic = 0.8
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = Color(0.6, 0.45, 0.05)
	mi.material_override = m
	n.add_child(mi)
	return n


func _nitro_node() -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.28
	c.bottom_radius = 0.28
	c.height = 0.8
	mi.mesh = c
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.15, 0.55, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.1, 0.4, 1.0)
	m.emission_energy_multiplier = 0.8
	mi.material_override = m
	n.add_child(mi)
	var l := Label3D.new()
	l.text = "N"
	l.font_size = 64
	l.pixel_size = 0.01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 0.75
	l.outline_size = 12
	n.add_child(l)
	return n


func _letter_node(letter: String) -> Node3D:
	var n := Node3D.new()
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.75
	t.outer_radius = 0.9
	ring.mesh = t
	ring.rotation.x = PI / 2.0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.35, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.6, 0.2, 1.0)
	m.emission_energy_multiplier = 1.4
	ring.material_override = m
	ring.name = "Ring"
	n.add_child(ring)
	var l := Label3D.new()
	l.text = letter
	l.font_size = 160
	l.pixel_size = 0.008
	l.outline_size = 28
	l.outline_modulate = Color(0.25, 0.05, 0.45)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	n.add_child(l)
	return n


## Cimas del relieve (máximos locales) fuera de la salida y de la meta: igual que en 2D.
func _peaks() -> Array[float]:
	var pts := track.geometry.points
	var lo := track_data.start_length + 1500.0
	var hi := pts[pts.size() - 1].x - track_data.end_length - 2200.0
	var found: Array[float] = []
	var win := 14
	var i := win
	while i < pts.size() - win:
		var p := pts[i]
		if p.x < lo or p.x > hi:
			i += 1
			continue
		var top := true
		for k in range(i - win, i + win + 1):
			if pts[k].y < p.y:
				top = false
				break
		if top and (found.is_empty() or p.x - found[found.size() - 1] > 600.0):
			found.append(p.x)
			i += win
		else:
			i += 1
	return found


func _spawn_pickups() -> void:
	_clear_pickups()
	var g := track.geometry
	for i in g.coins.size():
		var c := g.coins[i]
		var lift := maxf((TrackProfile.height_at(g.points, c.x) - c.y) * Track3D.SC, 0.9)
		_add_pickup(&"coin", i, c.x * Track3D.SC, lift, _coin_node())
	for i in g.nitros.size():
		_add_pickup(&"nitro", i, g.nitros[i].x * Track3D.SC, 0.9, _nitro_node())
	var spots := _peaks()
	if spots.size() < word.length():
		spots.clear()
		for c in g.coins:
			spots.append(c.x)
	if spots.size() < word.length():
		var x0 := track_data.start_length + 800.0
		var x1 := g.finish_x - 800.0
		spots.clear()
		for k in word.length() + 2:
			spots.append(lerpf(x0, x1, float(k) / float(word.length() + 1)))
	var step := float(spots.size()) / float(word.length())
	var order := EnglishData.letter_order(word.length())
	for k in word.length():
		var sx := spots[mini(int(step * (float(k) + 0.5)), spots.size() - 1)]
		_add_pickup(&"letter", order[k], sx * Track3D.SC + 0.5, 1.6, _letter_node(word[order[k]].to_upper()))


# --- Carrera ---------------------------------------------------------------

func _start_race() -> void:
	_generation += 1
	results.hide_screen()
	pause_menu.enabled = true
	if _order != null and is_instance_valid(_order):
		_order.cancel()
	level = EnglishData.level()
	var pick := EnglishData.pick_word(level)
	word = str(pick[0])
	meaning = str(pick[1])
	collected.clear()
	collected.resize(word.length())
	collected.fill(false)
	picked.clear()
	trick_coins = 0
	tricks = 0
	_nitro = 0.0
	race.reset()
	race.laps_total = 1
	bike.place(track_data.start_length * Track3D.SC - 6.0)
	bike.drive_enabled = false
	_detector.reset(bike.rotation_2d())
	_spawn_pickups()
	word_hud.set_word(level, word.length(), meaning, picked)
	word_hud.set_nitro(0.0)
	_snap_camera()
	Log.info("Pista 3D %s: %.0f m, meta en %.0f m, palabra %s (%s)" % [track_data.id, track.length, track.finish_s, word, level], "Race3D")
	race.begin(skip_countdown)


func restart() -> void:
	_start_race()


func exit_to_menu() -> void:
	get_tree().paused = false
	AudioManager.stop_music()
	SceneManager.goto_scene(MAIN_MENU)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputConfig.RESTART) and not (_order != null and is_instance_valid(_order)) and not results.is_open():
		restart()


func _on_crashed() -> void:
	race.register_crash()
	_flash("CRASH!")
	Log.info("Crash s=%.1f y=%.2f suelo=%.2f v=%.1f abismo=%s pitch=%.2f" % [bike.s, bike.y, track.height(bike.s), bike.speed, track.in_abyss(bike.s, bike.y), bike.pitch], "Race3D")
	var gen := _generation
	await get_tree().create_timer(CRASH_RESPAWN_DELAY, false).timeout
	if gen != _generation or bike.state != Bike3D.State.CRASHED:
		return
	var s0 := track_data.start_length * Track3D.SC - 6.0
	if race.last_checkpoint >= 0:
		s0 = track.checkpoint_s[race.last_checkpoint] - 4.0
	bike.place(s0)
	bike.drive_enabled = race.is_racing()
	_detector.reset(bike.rotation_2d())


func _physics_process(delta: float) -> void:
	if bike == null or race == null:
		return
	if race.is_racing():
		_detector.update(delta, bike.rotation_2d(), bike.airborne, bike.state == Bike3D.State.ACTIVE)
		var next := race.last_checkpoint + 1
		if next < track.checkpoint_s.size() and bike.s >= track.checkpoint_s[next] and bike.state == Bike3D.State.ACTIVE:
			race.register_checkpoint(next)
		if bike.s >= track.finish_s and bike.state == Bike3D.State.ACTIVE:
			race.register_finish(track_data.id, vehicle_data.id)
		if _autopilot:
			_autopilot_step(delta)
		_check_pickups()
		_nitro = maxf(_nitro - delta, 0.0) if _nitro > 0.0 else 0.0
		bike.nitro_active = _nitro > 0.0 and not bike.airborne
		word_hud.set_nitro(_nitro / EnglishRace.NITRO_MAX)
	elif race.state == RaceManager.State.FINISHED:
		bike.drive_enabled = false
		bike.speed = move_toward(bike.speed, 0.0, 6.0 * delta)


func _autopilot_step(delta: float) -> void:
	for p in _pickups:
		if p.taken or p.kind != &"letter":
			continue
		var ps := (p.node as Node3D).get_meta("s", 0.0) as float
		if ps > bike.s and ps - bike.s < 45.0:
			bike.d = move_toward(bike.d, _lane(ps), 3.0 * delta)
		break


func _check_pickups() -> void:
	if bike.state != Bike3D.State.ACTIVE:
		return
	var bp := bike.global_position + Vector3.UP * 0.8
	for p in _pickups:
		if p.taken:
			continue
		if (p.pos as Vector3).distance_to(bp) > PICK_RADIUS + (0.6 if p.kind == &"letter" else 0.0):
			continue
		p.taken = true
		(p.node as Node3D).visible = false
		match p.kind:
			&"coin":
				AudioManager.play_sfx(&"coin", -4.0)
				race.register_coin()
			&"nitro":
				AudioManager.play_sfx(&"checkpoint", -4.0, 1.3)
				_nitro = minf(_nitro + EnglishRace.NITRO_PICKUP_SECONDS, EnglishRace.NITRO_MAX)
			&"letter":
				_on_letter(int(p.index), p.pos)


func _on_letter(i: int, pos: Vector3) -> void:
	collected[i] = true
	var letter := word[i].to_upper()
	AudioManager.play_sfx(&"coin", -2.0, 1.25)
	var slot := picked.size()
	picked.append(letter)
	var anchor := func() -> Vector2: return camera.unproject_position(pos)
	word_hud.fly_letter(letter, LetterPickup.style_for(track_data.biome), anchor, slot, func() -> void:
		word_hud.set_word(level, word.length(), meaning, picked))


func _on_trick(flips: int, backward: bool) -> void:
	tricks += flips
	Log.info("Pirueta: %d %s" % [flips, "atrás" if backward else "adelante"], "Race3D")
	var coins := flips * (EnglishData.BACKFLIP_COINS if backward else EnglishData.FRONTFLIP_COINS)
	trick_coins += coins
	_nitro = minf(_nitro + EnglishRace.NITRO_SECONDS, EnglishRace.NITRO_MAX)
	var kind := "BACKFLIP" if backward else "FRONTFLIP"
	if flips > 1:
		kind += "  x%d" % flips
	word_hud.show_trick(EnglishData.praise(level, flips).to_upper() + "!", kind, coins)
	AudioManager.play_sfx(&"checkpoint")


func _on_race_finished(result: RaceResult) -> void:
	AudioManager.play_sfx(&"win")
	_flash("FINISH!")
	Log.info("Meta: %s | letras %d/%d | monedas %d | piruetas %d" % [RaceResult.format_time(result.time), picked.size(), word.length(), result.coins_collected, tricks], "Race3D")
	bike.drive_enabled = false
	var training := _is_training()
	var cc := ProgressionManager.effective_cc(SaveManager.data, vehicle_data)
	var bots: Array[Dictionary] = [] if training else BotField.build(track_data, cc, track_data.laps)
	result.players = 1 if training else bots.size() + 1
	result.lost = not training and not collected.all(func(c: bool) -> bool: return c)
	if result.lost:
		result.finished = false
	result.position = 1 if training else (result.players if result.lost else BotField.position_for(bots, result.time))
	last_breakdown = RewardCalculator.compute(track_data, not result.lost, result.time, result.coins_collected, result.position, result.players, training, cc, not training)
	ProgressionManager.apply_race_result(SaveManager.data, track_data, result, last_breakdown, training)
	SaveManager.commit()
	last_result = result
	var gen := _generation
	await get_tree().create_timer(RESULTS_DELAY, false).timeout
	if gen != _generation:
		return
	pause_menu.enabled = false
	touch.release_all()
	var extra := await _ask_order(not training and not result.lost)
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
	results.show_result(result, last_breakdown, standings, track_data.display_name)


func _ask_order(rewards: bool) -> Dictionary:
	_order = OrderScreen.new()
	add_child(_order)
	_order.open(word, meaning, collected, int(EnglishData.ORDER_SECONDS[level]))
	var ok: bool = await _order.finished
	if _order != null and is_instance_valid(_order):
		_order.queue_free()
	_order = null
	if not rewards:
		return {"word": 0, "tricks": 0, "word_ok": ok}
	var got := collected.count(true)
	var bonus := EnglishData.WORD_MISS
	if ok:
		bonus = int(round(EnglishData.WORD_BONUS * (0.4 + 0.6 * float(got) / float(word.length()))))
	return {"word": bonus, "tricks": trick_coins, "word_ok": ok}


# --- Cámara y HUD ----------------------------------------------------------

func _cam_target() -> Vector3:
	var f := Track3D.dir_of(track.heading(bike.s) + bike.yaw * 0.5)
	return bike.global_position - f * 5.2 + Vector3.UP * 2.3


func _snap_camera() -> void:
	_cam_pos = _cam_target()
	camera.global_position = _cam_pos
	camera.look_at(bike.global_position + Vector3.UP * 1.0, Vector3.UP)


func _process(delta: float) -> void:
	if bike == null:
		return
	var target := _cam_target()
	_cam_pos = _cam_pos.lerp(target, minf(delta * 5.0, 1.0))
	_cam_pos.y = maxf(_cam_pos.y, track.height(clampf(bike.s - 6.0, 0.0, track.length)) + 1.2)
	camera.global_position = _cam_pos
	var look := bike.global_position + Track3D.dir_of(track.heading(bike.s) + bike.yaw) * 3.0 + Vector3.UP * 1.0
	camera.look_at(look, Vector3.UP)
	camera.fov = lerpf(camera.fov, 66.0 + 14.0 * clampf(absf(bike.speed) / maxf(bike.max_speed, 1.0), 0.0, 1.2), minf(delta * 2.0, 1.0))
	if _cam_side != 0.0:
		# Solo desarrollo (--cam=side / --cam=front): vista cercana de la moto para revisar el modelo.
		var hd := track.heading(bike.s) + bike.yaw
		var off := Track3D.right_of(hd) * 3.2 if _cam_side > 0.0 else Track3D.dir_of(hd) * 3.6 + Track3D.right_of(hd) * 1.6
		camera.global_position = bike.global_position + off + Vector3.UP * 1.3
		camera.look_at(bike.global_position + Vector3.UP * 0.85, Vector3.UP)
		camera.fov = 50.0
	_update_backdrop()
	for p in _pickups:
		if not p.taken:
			(p.node as Node3D).rotate_y(delta * 2.2)
	_hud_time.text = RaceResult.format_time(race.elapsed)
	_hud_speed.text = "%d km/h" % int(absf(bike.speed) * 3.6)
	_hud_coins.text = "● %d    CP %d/%d" % [race.coins_collected, race.last_checkpoint + 1, track.checkpoint_s.size()]


func _label(size: int, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 10)
	l.horizontal_alignment = align
	return l


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	layer.name = "HUD3D"
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	_hud_time = _label(34, HORIZONTAL_ALIGNMENT_RIGHT)
	_hud_time.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hud_time.position = Vector2(-260, 16)
	_hud_time.size = Vector2(240, 44)
	root.add_child(_hud_time)
	_hud_coins = _label(24, HORIZONTAL_ALIGNMENT_RIGHT)
	_hud_coins.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hud_coins.position = Vector2(-320, 58)
	_hud_coins.size = Vector2(300, 34)
	_hud_coins.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	root.add_child(_hud_coins)
	_hud_speed = _label(40, HORIZONTAL_ALIGNMENT_RIGHT)
	_hud_speed.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hud_speed.position = Vector2(-280, -70)
	_hud_speed.size = Vector2(260, 52)
	root.add_child(_hud_speed)
	_hud_center = _label(64, HORIZONTAL_ALIGNMENT_CENTER)
	_hud_center.set_anchors_preset(Control.PRESET_CENTER)
	_hud_center.position = Vector2(-300, -160)
	_hud_center.size = Vector2(600, 110)
	_hud_center.modulate.a = 0.0
	root.add_child(_hud_center)
	_hud_help = _label(18, HORIZONTAL_ALIGNMENT_LEFT)
	_hud_help.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hud_help.position = Vector2(-450, 12)
	_hud_help.size = Vector2(900, 28)
	_hud_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_help.text = "W acelerar · S frenar · A/D girar (en el aire: piruetas) · R reiniciar · ESC pausa"
	_hud_help.modulate.a = 0.8
	_hud_help.visible = not touch_visible()
	root.add_child(_hud_help)


func touch_visible() -> bool:
	return GameManager.show_touch_controls or OS.get_cmdline_user_args().has("--touch")


func _flash(text: String) -> void:
	_hud_center.text = text
	_hud_center.modulate.a = 1.0
	_hud_center.scale = Vector2.ONE
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(_hud_center, "modulate:a", 0.0, 0.4)
