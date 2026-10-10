extends CanvasLayer
## Autoload. Cambia de escena con fundido y carga en segundo plano.
## Si una escena falla al cargar se registra el error y se conserva la actual.

signal scene_changed(path: String)

const FADE_TIME := 0.18

var is_changing: bool = false

var _fade: ColorRect
var _current_path: String = ""


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.04, 0.06, 1.0)
	_fade.modulate.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)


func goto_scene(path: String) -> void:
	if is_changing:
		Log.warn("goto_scene ignored, a change is already in progress: " + path, "SceneManager")
		return
	_change(path)


func reload_current() -> void:
	if _current_path != "":
		goto_scene(_current_path)


func _change(path: String) -> void:
	is_changing = true
	if not ResourceLoader.exists(path):
		Log.error("The scene does not exist: " + path, "SceneManager")
		is_changing = false
		return
	ResourceLoader.load_threaded_request(path)
	await _fade_to(1.0)
	var packed: PackedScene = null
	while true:
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			packed = ResourceLoader.load_threaded_get(path) as PackedScene
			break
		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			break
		await get_tree().process_frame
	if packed == null:
		Log.error("Failed to load the scene: " + path, "SceneManager")
		await _fade_to(0.0)
		is_changing = false
		return
	get_tree().paused = false
	var err := get_tree().change_scene_to_packed(packed)
	if err != OK:
		Log.error("change_scene_to_packed returned %d for %s" % [err, path], "SceneManager")
	else:
		_current_path = path
	await get_tree().process_frame
	await _fade_to(0.0)
	is_changing = false
	if err == OK:
		scene_changed.emit(path)


func _fade_to(alpha: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", alpha, FADE_TIME)
	await tw.finished
