class_name UpgradeManager
extends RefCounted
## Traduce niveles de mejora en modificadores de VehicleStats.


## levels = { upgrade_id: nivel } → { "mods": {stat: multiplicador}, "adds": {stat: suma} }
static func modifiers_for(levels: Dictionary) -> Dictionary:
	var mods := {}
	var adds := {}
	for u: UpgradeData in GameData.upgrades().values():
		var lvl := clampi(int(levels.get(String(u.id), 0)), 0, u.max_level)
		if lvl == 0:
			continue
		for stat in u.mods:
			var key := StringName(stat)
			mods[key] = float(mods.get(key, 1.0)) * (1.0 + float(u.mods[stat]) * lvl)
		for stat in u.adds:
			var key := StringName(stat)
			adds[key] = float(adds.get(key, 0.0)) + float(u.adds[stat]) * lvl
	return {"mods": mods, "adds": adds}


## Estadísticas finales de una moto con las mejoras del jugador.
static func build_stats(data: VehicleData, levels: Dictionary) -> VehicleStats:
	var m := modifiers_for(levels)
	return VehicleStats.from_data(data, m.mods, m.adds)
