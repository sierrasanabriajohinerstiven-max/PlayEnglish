class_name ProgressionManager
extends RefCounted
## Reglas de progresión sobre un PlayerData: comprar y elegir motos, comprar
## mejoras, desbloquear pistas y aplicar el resultado de una carrera.
## Son funciones estáticas sobre los datos: fáciles de probar y de reutilizar
## en el servidor (que será quien aplique las recompensas online).
## Cada operación devuelve { "ok": bool, "error": String }.

enum TrackState { LOCKED, BUYABLE, UNLOCKED }


static func _ok() -> Dictionary:
	return {"ok": true, "error": ""}


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "error": msg}


# --- Motos -------------------------------------------------------------

static func owns_vehicle(p: PlayerData, id: StringName) -> bool:
	return p.unlocked_vehicles.has(String(id))


static func buy_vehicle(p: PlayerData, v: VehicleData) -> Dictionary:
	if owns_vehicle(p, v.id):
		return _fail("You already own this bike")
	if v.requires_vehicle != &"" and not owns_vehicle(p, v.requires_vehicle):
		return _fail("Buy %s first" % GameData.vehicle(v.requires_vehicle).display_name)
	if int(p.stats.get("podiums", 0)) < v.podiums_needed:
		return _fail("You need more podiums (%d/%d)" % [int(p.stats.get("podiums", 0)), v.podiums_needed])
	if p.coins < v.price:
		return _fail("Not enough coins (%d/%d)" % [p.coins, v.price])
	p.coins -= v.price
	p.unlocked_vehicles.append(String(v.id))
	return _ok()


## Cilindrada real de una moto: la base más un 1.2 % por cada nivel de mejora comprado.
static func effective_cc(p: PlayerData, v: VehicleData) -> int:
	var levels := 0
	for lvl in upgrade_levels(p, v.id).values():
		levels += int(lvl)
	return int(round(float(v.displacement_cc) * (1.0 + 0.012 * float(levels))))


## Una pista exige una cilindrada: hay que mejorar la moto o comprar una más grande.
static func can_race(p: PlayerData, t: TrackData, v: VehicleData) -> Dictionary:
	var cc := effective_cc(p, v)
	if cc < t.required_cc:
		return _fail("%s needs %d cc and your %s has %d. Upgrade it or buy a bigger bike." % [t.display_name, t.required_cc, v.display_name, cc])
	return _ok()


static func select_vehicle(p: PlayerData, id: StringName) -> Dictionary:
	if not owns_vehicle(p, id):
		return _fail("Bike locked")
	p.selected_vehicle = String(id)
	return _ok()


# --- Mejoras -----------------------------------------------------------

static func upgrade_levels(p: PlayerData, vehicle_id: StringName) -> Dictionary:
	return p.upgrades.get(String(vehicle_id), {})


static func upgrade_level(p: PlayerData, vehicle_id: StringName, upgrade_id: StringName) -> int:
	return int(upgrade_levels(p, vehicle_id).get(String(upgrade_id), 0))


static func buy_upgrade(p: PlayerData, vehicle_id: StringName, u: UpgradeData) -> Dictionary:
	if not owns_vehicle(p, vehicle_id):
		return _fail("You need the bike first")
	var lvl := upgrade_level(p, vehicle_id, u.id)
	var cost := u.cost_for(lvl)
	if cost < 0:
		return _fail("Max level")
	if p.coins < cost:
		return _fail("Not enough coins (%d/%d)" % [p.coins, cost])
	p.coins -= cost
	var levels: Dictionary = p.upgrades.get(String(vehicle_id), {})
	levels[String(u.id)] = lvl + 1
	p.upgrades[String(vehicle_id)] = levels
	return _ok()


## Estadísticas finales de una moto del jugador (base + mejoras compradas).
static func build_stats(p: PlayerData, vehicle: VehicleData) -> VehicleStats:
	return UpgradeManager.build_stats(vehicle, upgrade_levels(p, vehicle.id))


# --- Pistas ------------------------------------------------------------

static func track_state(p: PlayerData, t: TrackData) -> TrackState:
	if p.unlocked_tracks.has(String(t.id)):
		return TrackState.UNLOCKED
	if t.requires_track != &"" and not p.records.has(String(t.requires_track)):
		return TrackState.LOCKED
	return TrackState.BUYABLE


static func buy_track(p: PlayerData, t: TrackData) -> Dictionary:
	match track_state(p, t):
		TrackState.UNLOCKED:
			return _fail("Already unlocked")
		TrackState.LOCKED:
			return _fail("Finish the required track first")
	if p.coins < t.unlock_cost:
		return _fail("Not enough coins (%d/%d)" % [p.coins, t.unlock_cost])
	p.coins -= t.unlock_cost
	p.unlocked_tracks.append(String(t.id))
	return _ok()


static func select_track(p: PlayerData, id: StringName) -> Dictionary:
	if not p.unlocked_tracks.has(String(id)):
		return _fail("Track locked")
	p.selected_track = String(id)
	return _ok()


# --- Resultado de carrera ----------------------------------------------

## Aplica la entrada del jugador en los resultados que calculó el SERVIDOR
## (monedas ya validadas). Las carreras online no cuentan para récords offline.
static func apply_online_result(p: PlayerData, entry: Dictionary, player_count: int) -> int:
	var reward: Dictionary = entry.get("reward", {})
	var total := maxi(0, int(reward.get("total", 0)))
	p.coins += total
	p.stats["races"] = int(p.stats["races"]) + 1
	p.stats["crashes"] = int(p.stats["crashes"]) + int(entry.get("crashes", 0))
	p.stats["coins_earned"] = int(p.stats["coins_earned"]) + total
	if bool(entry.get("finished", false)):
		p.stats["finished"] = int(p.stats["finished"]) + 1
		if player_count > 1 and int(entry.get("position", 0)) == 1:
			p.stats["wins"] = int(p.stats["wins"]) + 1
		if player_count > 1 and int(entry.get("position", 0)) <= 3:
			p.stats["podiums"] = int(p.stats.get("podiums", 0)) + 1
	return total


## Aplica el resultado: monedas, récord y estadísticas. Rellena result.new_record
## y result.previous_record. El llamador debe guardar después (SaveManager.commit()).
static func apply_race_result(p: PlayerData, track: TrackData, result: RaceResult,
		breakdown: Dictionary, training: bool = false) -> void:
	var total := int(breakdown.get("total", 0))
	result.reward_coins = total
	p.coins += total
	p.stats["races"] = int(p.stats["races"]) + 1
	p.stats["crashes"] = int(p.stats["crashes"]) + result.crashes
	p.stats["coins_earned"] = int(p.stats["coins_earned"]) + total
	if result.finished:
		p.stats["finished"] = int(p.stats["finished"]) + 1
		if result.players > 1 and result.position == 1:
			p.stats["wins"] = int(p.stats["wins"]) + 1
		if result.players > 1 and result.position <= 3 and not training:
			p.stats["podiums"] = int(p.stats.get("podiums", 0)) + 1
	var key := String(track.id)
	var old: Dictionary = p.records.get(key, {})
	result.previous_record = float(old.get("time", 0.0))
	result.new_record = false
	if result.finished and not training and (old.is_empty() or result.time < result.previous_record):
		p.records[key] = {
			"time": result.time,
			"vehicle": String(result.vehicle_id),
			"date": Time.get_date_string_from_system(),
		}
		result.new_record = true
