extends TestCase
## Los mapas crecen con el nivel de inglés: mismas medidas, más obstáculos.


## Relieve total: suma de todos los subes y bajas del perfil.
func _relief(pts: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, pts.size()):
		total += absf(pts[i].y - pts[i - 1].y)
	return total


func run() -> void:
	var terrains := GameData.terrains()
	check(terrains.has(&"snow"), "existe el terreno de nieve")
	var snow: TerrainData = terrains[&"snow"]
	check(snow.grip < terrains[&"dirt"].grip and snow.grip > terrains[&"ice"].grip, "la nieve agarra menos que la tierra y más que el hielo")

	for id in [&"frozen_peaks", &"valle_rojo", &"haunted_hollow", &"sunset_beach", &"crystal_caverns", &"sky_islands", &"volcano_rush", &"sakura_peaks", &"savanna_run"]:
		var td := GameData.track(id)
		check(td != null, "existe la pista %s" % id)
		TrackData.active_level = 0
		var a1 := TrackProfile.build(td, terrains)
		TrackData.active_level = 4
		var c1 := TrackProfile.build(td, terrains)
		check(a1.size() == c1.size() and is_equal_approx(a1[a1.size() - 1].x, c1[c1.size() - 1].x), "%s: A1 y C1 miden lo mismo" % id)
		check(_relief(c1) > _relief(a1) + 100.0, "%s: C1 tiene más relieve que A1 (%.0f vs %.0f)" % [id, _relief(c1), _relief(a1)])
		var prev := 0.0
		var grows := true
		for lv in 5:
			TrackData.active_level = lv
			var h := _relief(TrackProfile.build(td, terrains))
			if h < prev - 0.5:
				grows = false
			prev = h
		check(grows, "%s: el relieve nunca baja al subir de nivel" % id)
	TrackData.active_level = 4

	var wood := TrackSegment.make(TrackSegment.Kind.WOOD, 500.0, 150.0)
	var dirt := TrackSegment.make(TrackSegment.Kind.RAMP, 500.0, 150.0)
	check(is_equal_approx(TrackProfile.offset_at(wood, 0.7), TrackProfile.offset_at(dirt, 0.7)), "la rampa de madera tiene la forma de una rampa de tierra")

	var nieve := GameData.track(&"frozen_peaks")
	var has_ice := false
	var has_snow := false
	for z in nieve.zones:
		has_ice = has_ice or z.terrain_id == &"ice"
		has_snow = has_snow or z.terrain_id == &"snow"
	check(has_ice and has_snow, "la pista de nieve tiene nieve y placas de hielo")
	check(nieve.biome == &"nieve" and TexturedBackdrop.BIOMES.has(&"nieve"), "la pista de nieve usa su bioma")
	for id in [&"practica", &"valle_rojo", &"frozen_peaks", &"haunted_hollow", &"sunset_beach", &"crystal_caverns", &"sky_islands", &"volcano_rush", &"sakura_peaks", &"savanna_run"]:
		check(TexturedBackdrop.BIOMES.has(GameData.track(id).biome), "%s tiene fondo de bioma" % id)

	# El atajo elevado solo existe desde el nivel indicado.
	var parque := GameData.track(&"frozen_peaks")
	TrackData.active_level = 0
	var rig0 := PhysicsRig.create_on_track(self, parque, &"rookie")
	var n0: int = rig0.track.shortcuts.size()
	rig0.queue_free()
	await get_tree().physics_frame
	TrackData.active_level = 4
	var rig4 := PhysicsRig.create_on_track(self, parque, &"rookie")
	var n4: int = rig4.track.shortcuts.size()
	rig4.queue_free()
	check(n0 == 0 and n4 >= 2, "los atajos aparecen con el nivel (A1: %d, C1: %d)" % [n0, n4])
