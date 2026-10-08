extends Node
## Autoload. Guardado local a prueba de cierres inesperados:
##  1. Se escribe a un archivo temporal completo y se verifica releyéndolo.
##  2. Solo entonces el archivo bueno anterior pasa a .bak y el temporal a principal.
##  3. Cada archivo lleva un checksum SHA-256: si está corrupto se usa la copia.
## Funciona 100 % offline y sin cuenta.

signal profile_loaded
signal saved
signal changed

const FORMAT_VERSION := 1

var data: PlayerData = PlayerData.new()
var save_dir: String = "user://save"
## Cuántas veces se ha tenido que recuperar de una copia (para diagnóstico/tests).
var recoveries: int = 0

var _dirty: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_game()


func _path(name: String) -> String:
	return "%s/%s" % [save_dir, name]


## Redirige el guardado a otra carpeta y carga desde ahí.
func use_directory(dir: String) -> void:
	save_dir = dir
	load_game()


## Redirige a una carpeta, la vacía y empieza con un perfil nuevo (tests).
func reset_directory(dir: String) -> void:
	save_dir = dir
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute("%s/%s" % [dir, f])
	recoveries = 0
	load_game()


func load_game() -> bool:
	DirAccess.make_dir_recursive_absolute(save_dir)
	var candidates := ["profile.json", "profile.tmp", "profile.bak"]
	for i in candidates.size():
		var d: Variant = _read_verified(_path(candidates[i]))
		if d != null:
			data = PlayerData.from_dict(d)
			_ensure_defaults()
			if i > 0:
				recoveries += 1
				Log.warn("Perfil recuperado desde %s" % candidates[i], "SaveManager")
			profile_loaded.emit()
			return true
	var existed := FileAccess.file_exists(_path("profile.json"))
	if existed:
		Log.error("Todos los archivos de guardado están corruptos; se crea un perfil nuevo", "SaveManager")
		DirAccess.rename_absolute(_path("profile.json"), _path("profile.corrupt"))
	data = PlayerData.new_profile()
	_ensure_defaults()
	profile_loaded.emit()
	save_game()
	return false


## Garantiza lo mínimo jugable: moto/pista iniciales desbloqueadas y selección válida.
func _ensure_defaults() -> void:
	for v: VehicleData in GameData.vehicles().values():
		if v.unlocked_by_default and not data.unlocked_vehicles.has(String(v.id)):
			data.unlocked_vehicles.append(String(v.id))
	for t: TrackData in GameData.tracks().values():
		if t.unlocked_by_default and not data.unlocked_tracks.has(String(t.id)):
			data.unlocked_tracks.append(String(t.id))
	if not data.unlocked_vehicles.has(data.selected_vehicle) and not data.unlocked_vehicles.is_empty():
		data.selected_vehicle = data.unlocked_vehicles[0]
	if not data.unlocked_tracks.has(data.selected_track) and not data.unlocked_tracks.is_empty():
		data.selected_track = data.unlocked_tracks[0]


func mark_dirty() -> void:
	_dirty = true


## Guarda ahora (compras, fin de carrera, cambios de ajustes) y avisa a la UI.
func commit() -> bool:
	changed.emit()
	return save_game()


func save_game() -> bool:
	DirAccess.make_dir_recursive_absolute(save_dir)
	var payload := JSON.stringify(data.to_dict())
	var envelope := JSON.stringify({
		"format": FORMAT_VERSION,
		"schema": PlayerData.SCHEMA_VERSION,
		"checksum": payload.sha256_text(),
		"payload": payload,
	})
	var tmp := _path("profile.tmp")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		Log.error("No se pudo escribir %s (error %d)" % [tmp, FileAccess.get_open_error()], "SaveManager")
		return false
	f.store_string(envelope)
	f.flush()
	f.close()
	if _read_verified(tmp) == null:
		Log.error("El archivo temporal no verifica tras escribirlo; se conserva el guardado anterior", "SaveManager")
		return false
	var main := _path("profile.json")
	var bak := _path("profile.bak")
	if FileAccess.file_exists(main):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		DirAccess.rename_absolute(main, bak)
	var err := DirAccess.rename_absolute(tmp, main)
	if err != OK:
		Log.error("No se pudo promover el guardado (error %d)" % err, "SaveManager")
		return false
	_dirty = false
	saved.emit()
	return true


## Lee y valida un archivo de guardado. Devuelve el diccionario de datos o null.
func _read_verified(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		return null
	var env = _parse_json(text)
	if not (env is Dictionary) or not env.has("payload") or not env.has("checksum"):
		return null
	var payload := str(env["payload"])
	if payload.sha256_text() != str(env["checksum"]):
		Log.warn("Checksum incorrecto en %s" % path, "SaveManager")
		return null
	var d = _parse_json(payload)
	if d is Dictionary:
		return d
	return null


## Parseo silencioso: un archivo corrupto es un caso esperado, no un error del motor.
func _parse_json(text: String) -> Variant:
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if _dirty:
				save_game()
