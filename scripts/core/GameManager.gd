extends Node
## Autoload. Estado global mínimo: plataforma, solicitud de carrera actual y
## utilidades de arranque. No contiene lógica de juego ni de física.

signal race_requested(request: RaceRequest)

## Solicitud de carrera vigente (la lee la escena de carrera al cargar).
var current_request: RaceRequest = RaceRequest.new()
## Datos de preparación de la carrera online (los envía el servidor).
var online_info: Dictionary = {}

var is_mobile: bool = false
var show_touch_controls: bool = false
## True al ejecutar como servidor dedicado (argumento --server o exportación "dedicated_server").
var is_server: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputConfig.register_defaults()
	is_mobile = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	is_server = OS.has_feature("dedicated_server") or OS.get_cmdline_user_args().has("--server")
	show_touch_controls = is_mobile
	UITheme.install()
	SaveManager.profile_loaded.connect(apply_performance_mode)
	apply_performance_mode()
	Log.info("Arranque en %s | mobile=%s | Godot %s" % [OS.get_name(), is_mobile, Engine.get_version_info().string], "GameManager")


## "Modo rendimiento": física a 60 Hz en vez de 120 (móviles de gama baja).
## Probado: las 5 motos completan la pista igual de estables (tiempos ~8 % más lentos).
func apply_performance_mode() -> void:
	if is_server:
		return
	var low: bool = bool(SaveManager.data.settings.get("performance_mode", false))
	Engine.physics_ticks_per_second = 60 if low else 120


## Entra en la carrera online que el servidor acaba de preparar.
func start_online_race(info: Dictionary) -> void:
	online_info = info
	SceneManager.goto_scene("res://scenes/race/OnlineRace.tscn")


## Inicia una carrera offline con la configuración dada.
func start_offline_race(request: RaceRequest) -> void:
	current_request = request
	race_requested.emit(request)
	SceneManager.goto_scene("res://scenes/race/OfflineRace.tscn")
