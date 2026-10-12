class_name PlayerData
extends RefCounted
## Datos persistentes del jugador. Se serializan a JSON (nunca a Resource):
## cargar un .tres/.res desde user:// permitiría ejecutar scripts embebidos.

const SCHEMA_VERSION := 1

var player_id: String = ""
var player_name: String = "Rider"
var coins: int = 0
var unlocked_vehicles: Array[String] = []
var selected_vehicle: String = "rookie"
## { vehicle_id: { upgrade_id: nivel } }
var upgrades: Dictionary = {}
var unlocked_tracks: Array[String] = []
var selected_track: String = "valle_rojo"
## { track_id: { "time": float, "vehicle": String, "date": String } }
var records: Dictionary = {}
var stats: Dictionary = {"races": 0, "finished": 0, "crashes": 0, "coins_earned": 0, "wins": 0, "podiums": 0}
var settings: Dictionary = default_settings()
## { vehicle_id: { "paint": int, "suit": int } } índices de Customization.
var customization: Dictionary = {}


static func default_settings() -> Dictionary:
	return {
		"vol_master": 1.0, "vol_music": 0.7, "vol_sfx": 0.9,
		"vol_engine": 0.7, "vol_ui": 0.9, "vol_env": 0.6,
		"touch_opacity": 1.0, "blood": true, "fuel_enabled": false, "show_debug": false, "performance_mode": false,
		"server_address": "127.0.0.1:%d" % NetProtocol.DEFAULT_PORT, "english_level": "A1", "tutorial_done": false,
	}


static func new_profile() -> PlayerData:
	var p := PlayerData.new()
	p.player_id = Crypto.new().generate_random_bytes(12).hex_encode()
	return p


func to_dict() -> Dictionary:
	return {
		"player_id": player_id, "player_name": player_name, "coins": coins,
		"unlocked_vehicles": unlocked_vehicles, "selected_vehicle": selected_vehicle,
		"upgrades": upgrades, "unlocked_tracks": unlocked_tracks, "selected_track": selected_track,
		"records": records, "stats": stats, "settings": settings, "customization": customization,
	}


## Reconstruye validando tipos: un archivo manipulado o de otra versión
## nunca debe provocar errores ni valores imposibles.
static func from_dict(d: Dictionary) -> PlayerData:
	var p := PlayerData.new()
	p.player_id = str(d.get("player_id", ""))
	if p.player_id == "":
		p.player_id = Crypto.new().generate_random_bytes(12).hex_encode()
	p.player_name = str(d.get("player_name", "Rider")).substr(0, 20)
	p.coins = maxi(0, int(d.get("coins", 0)))
	p.unlocked_vehicles = _string_array(d.get("unlocked_vehicles", []))
	p.selected_vehicle = str(d.get("selected_vehicle", "rookie"))
	p.upgrades = _clean_upgrades(d.get("upgrades", {}))
	p.unlocked_tracks = _string_array(d.get("unlocked_tracks", []))
	p.selected_track = str(d.get("selected_track", "valle_rojo"))
	p.records = _clean_records(d.get("records", {}))
	p.customization = _clean_customization(d.get("customization", {}))
	var st = d.get("stats", {})
	if st is Dictionary:
		for k in p.stats.keys():
			p.stats[k] = maxi(0, int(st.get(k, 0)))
	var se = d.get("settings", {})
	if se is Dictionary:
		for k in p.settings.keys():
			if se.has(k) and typeof(se[k]) == typeof(p.settings[k]):
				p.settings[k] = se[k]
			elif se.has(k) and p.settings[k] is float and (se[k] is int):
				p.settings[k] = float(se[k])
	return p


static func _string_array(v) -> Array[String]:
	var out: Array[String] = []
	if v is Array:
		for e in v:
			if e is String and not out.has(e):
				out.append(e)
	return out


static func _clean_upgrades(v) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for vid in v:
			if v[vid] is Dictionary:
				var levels := {}
				for cat in v[vid]:
					levels[str(cat)] = clampi(int(v[vid][cat]), 0, 20)
				out[str(vid)] = levels
	return out


static func _clean_customization(v) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for vid in v:
			if v[vid] is Dictionary:
				out[str(vid)] = {
					"paint": clampi(int(v[vid].get("paint", 0)), 0, Customization.PAINTS.size() - 1),
					"suit": clampi(int(v[vid].get("suit", 0)), 0, Customization.SUITS.size() - 1),
				}
	return out


static func _clean_records(v) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for tid in v:
			var r = v[tid]
			if r is Dictionary and float(r.get("time", 0.0)) > 0.0:
				out[str(tid)] = {
					"time": float(r["time"]),
					"vehicle": str(r.get("vehicle", "")),
					"date": str(r.get("date", "")),
				}
	return out
