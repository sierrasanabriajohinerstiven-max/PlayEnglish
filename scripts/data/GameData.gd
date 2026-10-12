class_name GameData
extends RefCounted
## Acceso a los recursos de contenido (motos, terrenos, pistas) guardados en
## res://data. Cache en memoria; no es un autoload porque no tiene estado vivo.

const VEHICLES_DIR := "res://data/vehicles"
const TERRAINS_DIR := "res://data/terrains"
const TRACKS_DIR := "res://data/tracks"
const UPGRADES_DIR := "res://data/upgrades"

static var _vehicles: Dictionary = {}
static var _terrains: Dictionary = {}
static var _tracks: Dictionary = {}
static var _upgrades: Dictionary = {}
static var _loaded: bool = false


static func upgrades() -> Dictionary:
	_ensure_loaded()
	return _upgrades


## Mejoras ordenadas para mostrarlas en el menú.
static func upgrade_list() -> Array[UpgradeData]:
	_ensure_loaded()
	var out: Array[UpgradeData] = []
	for u: UpgradeData in _upgrades.values():
		out.append(u)
	out.sort_custom(func(a: UpgradeData, b: UpgradeData) -> bool: return a.order < b.order)
	return out


static func vehicle_list() -> Array[VehicleData]:
	_ensure_loaded()
	var out: Array[VehicleData] = []
	for v: VehicleData in _vehicles.values():
		out.append(v)
	out.sort_custom(func(a: VehicleData, b: VehicleData) -> bool: return a.price < b.price)
	return out


static func track_list() -> Array[TrackData]:
	_ensure_loaded()
	var out: Array[TrackData] = []
	for t: TrackData in _tracks.values():
		out.append(t)
	out.sort_custom(func(a: TrackData, b: TrackData) -> bool: return a.order < b.order if a.order != b.order else a.difficulty < b.difficulty)
	return out


static func vehicles() -> Dictionary:
	_ensure_loaded()
	return _vehicles


static func terrains() -> Dictionary:
	_ensure_loaded()
	return _terrains


static func tracks() -> Dictionary:
	_ensure_loaded()
	return _tracks


static func vehicle(id: StringName) -> VehicleData:
	_ensure_loaded()
	var v: VehicleData = _vehicles.get(id)
	if v == null:
		Log.error("Unknown bike: %s" % id, "GameData")
	return v


static func track(id: StringName) -> TrackData:
	_ensure_loaded()
	var t: TrackData = _tracks.get(id)
	if t == null:
		Log.error("Unknown track: %s" % id, "GameData")
	return t


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_vehicles = _load_dir(VEHICLES_DIR, "VehicleData")
	_terrains = _load_dir(TERRAINS_DIR, "TerrainData")
	_tracks = _load_dir(TRACKS_DIR, "TrackData")
	_upgrades = _load_dir(UPGRADES_DIR, "UpgradeData")
	_loaded = true
	Log.info("Content: %d bikes, %d terrains, %d tracks, %d upgrades" % [
		_vehicles.size(), _terrains.size(), _tracks.size(), _upgrades.size()], "GameData")


static func _load_dir(dir: String, expected_class: String) -> Dictionary:
	var out := {}
	for file in DirAccess.get_files_at(dir):
		# En builds exportados los .tres aparecen como .tres.remap.
		var clean := file.trim_suffix(".remap")
		if not clean.ends_with(".tres"):
			continue
		var res := load(dir + "/" + clean)
		if res == null:
			Log.error("Could not load %s/%s" % [dir, clean], "GameData")
			continue
		var script: Script = res.get_script()
		if script == null or script.get_global_name() != expected_class:
			Log.error("%s/%s is not a %s" % [dir, clean, expected_class], "GameData")
			continue
		out[res.get("id")] = res
	return out
