class_name DevCommands
extends Node
## Utilidades de desarrollo, solo en builds de depuración. Boot lo crea una vez
## y persiste entre escenas. Se activan con argumentos de usuario:
##   godot --path . -- --race --skip-countdown --autodrive --shot=out.png --shot-at=3 --quit-at=5
##   --race             arranca directo en una carrera (salta el menú)
##   --screen=NOMBRE    abre una pantalla del menú (play, vehicles, upgrades, tracks, settings)
##   --skip-countdown   empieza la carrera sin cuenta atrás
##   --autodrive        mantiene el acelerador pulsado (prueba de humo)
##   --bot              un piloto automatico juega la carrera a la vista (acelera, nivela y usa el nitro)
##   --wheelie          con --autodrive, además se inclina atrás (caballito sostenido)
##   --shot=RUTA        guarda una captura PNG tras --shot-at segundos
##   --shot-at=S        segundo de la captura (por defecto 3)
##   --shot-every=S     con --shot=ruta.png guarda ruta_01.png, ruta_02.png... cada S segundos
##   --timescale=N      acelera el juego N veces
##   --quit-at=S        cierra el juego pasados S segundos (espera a la captura si hay)
##   --pause-at=S       abre el menú de pausa de la carrera en el segundo S
##   --near-finish      salta a 500 px de la meta con todos los checkpoints (ver resultados)
##   --stats            imprime FPS, llamadas de dibujo y memoria cada segundo
##   --online=host|join cliente de prueba automático (con --code-file, --as-name, --as-vehicle, --as-look=P,S)
##   --touch            muestra controles táctiles y usa el ratón como dedo

var _t: float = 0.0
var _args: PackedStringArray
var _autodrive: bool = false
var _wheelie: bool = false
var _bot: bool = false
var _screen: String = ""
var _shot_path: String = ""
var _shot_at: float = 3.0
var _quit_at: float = -1.0
var _pause_at: float = -1.0
var _shot_requested: bool = false
var _shot_saved: bool = false
var _shot_every: float = 0.0
var _shot_n: int = 0
var _last_scene: Node = null
var _stats: bool = false
var _stats_accum: float = 0.0
# Cliente online automático (solo desarrollo, para probar con dos instancias reales).
var _online: String = ""
var _jitter: bool = false
var _crash_at: float = -1.0
var _jit_hist: Array[float] = []
var _jit_acc: Array[float] = []
var _jit_next: float = 4.0
var _code_file: String = ""
var _bot_step: int = 0
var _bot_t: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # sigue contando con el juego en pausa
	_args = OS.get_cmdline_user_args()
	_autodrive = _args.has("--autodrive")
	_stats = _args.has("--stats")
	if _args.has("--near-finish") or _args.has("--online=host") or _args.has("--online=join"):
		SaveManager.save_dir = "user://dev_save"   # las pruebas de desarrollo no tocan el perfil real
	_jitter = _args.has("--jitter")
	if _args.has("--no-interp"):
		MotorcycleVisual.interpolate = false
	for a in _args:
		if a.begins_with("--screen="):
			_screen = a.substr(9)
		elif a.begins_with("--shot="):
			_shot_path = a.substr(7)
		elif a == "--bot":
			_bot = true
		elif a == "--wheelie":
			_wheelie = true
		elif a.begins_with("--shot-every="):
			_shot_every = float(a.substr(13))
		elif a.begins_with("--timescale="):
			Engine.time_scale = float(a.substr(12))
		elif a.begins_with("--shot-at="):
			_shot_at = float(a.substr(10))
		elif a.begins_with("--quit-at="):
			_quit_at = float(a.substr(10))
		elif a.begins_with("--crash-at="):
			_crash_at = float(a.substr(11))
		elif a.begins_with("--online="):
			_online = a.substr(9)
		elif a.begins_with("--code-file="):
			_code_file = a.substr(12)
		elif a.begins_with("--pause-at="):
			_pause_at = float(a.substr(11))


func _process(delta: float) -> void:
	_t += delta
	if _stats:
		_stats_accum += delta
		if _stats_accum >= 1.0:
			_stats_accum = 0.0
			print("STATS fps=%d draw_calls=%d objects_in_frame=%d prims=%d mem_MB=%.0f nodes=%d" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), OS.get_static_memory_usage() / 1048576.0, get_tree().get_node_count()])
	if _online != "":
		_online_bot(delta)
	if _jitter:
		_measure_jitter()
	if _crash_at > 0.0 and _t >= _crash_at and get_tree().current_scene != null and get_tree().current_scene.get("moto") != null:
		_crash_at = -1.0
		get_tree().current_scene.moto._crash(&"rider")  # solo desarrollo: provoca una caída
	var scene := get_tree().current_scene
	if scene != _last_scene and scene != null:
		_last_scene = scene
		_on_scene(scene)
	if _bot:
		_bot_drive()
	if _autodrive:
		Input.action_press(InputConfig.ACCELERATE)
		if _wheelie:
			Input.action_press(InputConfig.LEAN_BACK)
	if _pause_at > 0.0 and _t >= _pause_at and _last_scene != null and _last_scene.get("pause_menu") != null:
		_pause_at = -1.0
		_last_scene.pause_menu.open()
	if _shot_every > 0.0 and _shot_path != "" and _t >= _shot_every * float(_shot_n + 1):
		_shot_n += 1
		_save_shot(_shot_path.get_basename() + "_%02d.png" % _shot_n)
	elif _shot_every <= 0.0 and _shot_path != "" and not _shot_requested and _t >= _shot_at:
		_shot_requested = true
		_save_shot(_shot_path)
	if _quit_at > 0.0 and _t >= _quit_at and (_shot_path == "" or _shot_saved):
		get_tree().quit()


func _on_scene(scene: Node) -> void:
	# Diagnóstico de rendimiento: --hide=hud,bike,track,coins,effects,backdrop
	for a in _args:
		if a.begins_with("--hide=") and scene.get("hud") != null:
			for part in a.substr(7).split(","):
				match part:
					"hud": scene.hud.visible = false
					"bike": scene.moto.visual.visible = false
					"track": scene.track.visible = false
					"effects": scene.get_node("Effects").visible = false
					"scenery": scene.track.get_node("Scenery").visible = false
					"backdrop":
						for c in scene.get_children():
							if c is Backdrop:
								c.visible = false
	for a in _args:
		if a.begins_with("--cond=") and scene.get("moto") != null:   # solo desarrollo: estado inicial de la moto
			var v := a.substr(7).split(",")
			scene.moto.condition.hit(float(v[0]))
			scene.moto.condition.dirt = float(v[1]) if v.size() > 1 else 0.0
			scene.moto.condition.blood = float(v[2]) if v.size() > 2 else 0.0
	if _args.has("--skip-countdown") and scene.get("skip_countdown") != null:
		scene.skip_countdown = true
		scene.restart()
	for a in _args:
		if a.begins_with("--at-x=") and scene.get("track") != null and scene.get("moto") != null:   # solo desarrollo
			scene.moto.teleport(scene.track.ground_transform_at(float(a.substr(7)), scene.moto.ride_height()))
			scene.moto.set_drive_enabled(true)
			_autodrive = true
	if _args.has("--near-finish") and scene.get("race") != null:
		# Solo desarrollo: salta al final de la pista para ver pantalla de meta/resultados.
		scene.race.last_checkpoint = scene.race.checkpoint_total - 1
		scene.moto.teleport(scene.track.ground_transform_at(scene.track.finish_x() - 500.0, scene.moto.ride_height()))
		scene.moto.set_drive_enabled(true)
		_autodrive = true
	if _screen != "" and scene.has_method("_show"):
		scene._show(StringName(_screen))
		_screen = ""
		if _args.has("--customize") and scene.get("_screens") != null:
			scene._screens[&"vehicles"]._on_customize()  # solo desarrollo: abre el panel de personalización


func _save_shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(path)
	Log.info("Capture %s -> error %d" % [path, err], "DevCommands")
	_shot_saved = true


## Cliente de prueba: conecta con el servidor local, crea o se une a la sala (el código se
## intercambia por archivo), se marca listo y el anfitrión inicia la carrera.
func _online_bot(delta: float) -> void:
	_bot_t += delta
	var lobby := NetworkManager.lobby
	match _bot_step:
		0:
			if _bot_t < 1.0 or get_tree().current_scene == null:
				return
			var p := SaveManager.data
			var vid := "rookie"
			var name_ := "Bot"
			var look := [0, 0]
			for a in _args:
				if a.begins_with("--as-vehicle="):
					vid = a.substr(13)
				elif a.begins_with("--as-name="):
					name_ = a.substr(10)
				elif a.begins_with("--as-look="):
					look = [int(a.substr(10).get_slice(",", 0)), int(a.substr(10).get_slice(",", 1))]
			# Solo en memoria (no se guarda): perfil temporal de este cliente.
			p.selected_vehicle = vid
			if not p.unlocked_vehicles.has(vid):
				p.unlocked_vehicles.append(vid)
			Customization.set_choice(p, StringName(vid), look[0], look[1])
			p.player_name = name_
			var err := NetworkManager.connect_to_server("127.0.0.1", NetProtocol.DEFAULT_PORT, name_, "dev-" + name_)
			print("BOT %s connecting (%d)" % [name_, err])
			_bot_step = 1
		1:
			if not NetworkManager.is_welcomed:
				return
			if _online == "host":
				lobby.create_room(SaveManager.data.selected_vehicle, SaveManager.data.selected_track)
				_bot_step = 2
			elif FileAccess.file_exists(_code_file):
				var code := FileAccess.get_file_as_string(_code_file).strip_edges()
				if code != "":
					lobby.join_room(code, SaveManager.data.selected_vehicle)
					_bot_step = 3
		2:
			if lobby.in_room:
				var f := FileAccess.open(_code_file, FileAccess.WRITE)
				f.store_string(lobby.code())
				f.close()
				print("BOT host room %s" % lobby.code())
				_bot_step = 4
		3:
			if lobby.in_room:
				lobby.set_ready(true)
				print("BOT guest ready in %s" % lobby.code())
				_bot_step = 5
		4:  # anfitrión: espera al invitado listo y arranca
			if lobby.in_room and lobby.can_start():
				print("BOT host starts the race")
				lobby.start_race()
				_bot_step = 5


## Mide cuánto "tiembla" la moto en pantalla: desviación de la aceleración de su posición relativa
## a la cámara (px/fotograma²). Menos es más suave. Solo desarrollo (--jitter).
func _measure_jitter() -> void:
	var scene := get_tree().current_scene
	if scene == null or scene.get("moto") == null or scene.get("camera") == null or scene.moto.visual == null:
		return
	var screen_x: float = (scene.moto.visual.render_position() - scene.camera.get_screen_center_position()).x
	_jit_hist.append(screen_x)
	if _jit_hist.size() > 3:
		_jit_hist.pop_front()
	if _jit_hist.size() == 3 and _t > 3.0:
		_jit_acc.append(absf(_jit_hist[2] - 2.0 * _jit_hist[1] + _jit_hist[0]))
	if _t >= _jit_next and not _jit_acc.is_empty():
		var sum := 0.0
		for v in _jit_acc:
			sum += v
		print("JITTER mean_accel=%.3f px/frame^2 (interp=%s, fps=%d)" % [sum / _jit_acc.size(), MotorcycleVisual.interpolate, Engine.get_frames_per_second()])
		_jit_acc.clear()
		_jit_next += 3.0


## Piloto automatico a la vista: nivela la moto con el terreno y suelta el gas en el aire.
func _bot_drive() -> void:
	var scene := _last_scene
	if scene == null or scene.get("moto") == null or scene.get("track") == null:
		return
	var moto: Motorcycle = scene.moto
	if moto.state != Motorcycle.State.ACTIVE:
		for a in InputConfig.DRIVE_ACTIONS:
			Input.action_release(a)
		return
	var x := moto.chassis.global_position.x
	var vx := moto.chassis.linear_velocity.x
	var look := x + clampf(vx, 0.0, 900.0) * (0.3 if moto.physics.airborne else 0.05)
	var target := TrackProfile.slope_angle_at(scene.track.points, look)
	var err := wrapf(target - moto.chassis.rotation, -PI, PI)
	var lean := clampf(err * 3.0 - moto.chassis.angular_velocity * 0.7, -1.0, 1.0)
	_bot_axis(InputConfig.LEAN_FORWARD, maxf(lean, 0.0))
	_bot_axis(InputConfig.LEAN_BACK, maxf(-lean, 0.0))
	_bot_axis(InputConfig.ACCELERATE, 0.0 if moto.physics.airborne else 1.0)
	_bot_axis(InputConfig.BRAKE, 0.0)


func _bot_axis(action: StringName, strength: float) -> void:
	if strength > 0.01:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)
