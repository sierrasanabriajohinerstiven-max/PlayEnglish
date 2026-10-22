class_name ContentDefs
extends RefCounted
## Fuente de los recursos .tres iniciales (motos, terrenos, pistas).
## `tools/generate_content.gd` los vuelca a data/. Después se pueden editar
## directamente en el inspector de Godot; este archivo solo sirve para
## regenerarlos desde cero.


static func terrains() -> Array[TerrainData]:
	var out: Array[TerrainData] = []
	out.append(_terrain(&"dirt", "Dirt", 0.92, 0.10, 1.0, 0.0, 0.0,
		Color(0.80, 0.37, 0.22), Color(0.56, 0.23, 0.15), Color(0.86, 0.56, 0.40, 0.6)))
	out.append(_terrain(&"mud", "Mud", 0.55, 0.55, 0.75, 0.0, 0.0,
		Color(0.40, 0.27, 0.17), Color(0.29, 0.19, 0.13), Color(0.40, 0.28, 0.18, 0.7), 1.5, 0.8, 520.0, 1.2))
	out.append(_terrain(&"rock", "Rock", 0.85, 0.15, 1.0, 4.0, 0.05,
		Color(0.62, 0.58, 0.58), Color(0.42, 0.38, 0.40), Color(0.70, 0.68, 0.68, 0.5), 0.7, 0.55, 380.0, 1.4))
	out.append(_terrain(&"sand", "Sand", 0.50, 0.70, 0.80, 2.0, 0.0,
		Color(0.93, 0.78, 0.46), Color(0.82, 0.62, 0.34), Color(0.95, 0.84, 0.55, 0.7), 1.9, 1.6, -10.0, 1.3))
	out.append(_terrain(&"ice", "Ice", 0.07, 0.02, 1.0, 0.0, 0.0,
		Color(0.80, 0.93, 0.98), Color(0.55, 0.75, 0.88), Color(0.9, 0.97, 1.0, 0.5), 1.3, 0.7, 140.0, 1.1))
	out.append(_terrain(&"moondust", "Moon dust", 0.62, 0.22, 0.92, 3.0, 0.32,
		Color(0.62, 0.63, 0.7), Color(0.36, 0.37, 0.46), Color(0.78, 0.8, 0.88, 0.55), 1.4, 1.2, -90.0, 1.5))
	out.append(_terrain(&"snow", "Snow", 0.55, 0.52, 0.78, 1.0, 0.0,
		Color(0.94, 0.97, 1.0), Color(0.62, 0.74, 0.88), Color(0.95, 0.98, 1.0, 0.7), 1.6, 1.1, 120.0, 1.2))
	out.append(_terrain(&"ash", "Volcanic ash", 0.66, 0.30, 0.90, 3.0, 0.02,
		Color(0.30, 0.27, 0.29), Color(0.13, 0.11, 0.12), Color(0.55, 0.5, 0.5, 0.6), 1.6, 1.2, 60.0, 1.2))
	out.append(_terrain(&"autumn", "Fallen leaves", 0.68, 0.40, 0.88, 2.0, 0.0,
		Color(0.78, 0.4, 0.12), Color(0.40, 0.21, 0.10), Color(0.85, 0.52, 0.25, 0.6), 1.7, 1.2, 20.0, 1.2))
	out.append(_terrain(&"blossom", "Blossom soil", 0.62, 0.34, 0.90, 1.5, 0.0,
		Color(0.96, 0.72, 0.8), Color(0.56, 0.37, 0.43), Color(0.98, 0.78, 0.84, 0.6), 1.5, 1.1, 0.0, 1.3))
	out.append(_terrain(&"savanna", "Dry savanna", 0.62, 0.45, 0.88, 2.5, 0.0,
		Color(0.88, 0.72, 0.3), Color(0.58, 0.38, 0.17), Color(0.92, 0.78, 0.4, 0.6), 1.8, 1.4, 0.0, 1.1))
	return out


static func _terrain(id: StringName, name: String, grip: float, rr: float, eff: float,
		rough: float, bounce: float, top: Color, fill: Color, dust: Color,
		spray_amount: float = 1.0, spray_size: float = 1.0, spray_weight: float = 0.0, spray_lift: float = 1.0) -> TerrainData:
	var t := TerrainData.new()
	t.id = id
	t.display_name = name
	t.grip = grip
	t.rolling_resistance = rr
	t.drive_efficiency = eff
	t.roughness = rough
	t.bounce = bounce
	t.color_top = top
	t.color_fill = fill
	t.dust_color = dust
	t.spray_amount = spray_amount
	t.spray_size = spray_size
	t.spray_weight = spray_weight
	t.spray_lift = spray_lift
	return t


static func _tunnel_run(b: TrackBuilder, tn: PackedFloat32Array, lvl: int, _a: float = 0.0, _c: float = 0.0, wet: bool = true) -> void:
	var K := TrackSegment.Kind
	var x := b.x
	b.add(K.SLOPE, 2600.0, -620.0, 1, lvl)
	b.add(K.FLAT, 400.0, 0.0, 1, lvl)
	b.add(K.ROLLERS, 1500.0, 26.0, 5, lvl)
	b.add(K.FLAT, 300.0, 0.0, 1, lvl)
	if wet:
		b.add(K.PUDDLE, 800.0, 70.0, 1, lvl)
	else:
		b.add(K.ROLLERS, 800.0, 14.0, 3, lvl)
	b.add(K.FLAT, 300.0, 0.0, 1, lvl)
	b.add(K.BUMPS, 1400.0, 30.0, 7, lvl)
	b.add(K.FLAT, 300.0, 0.0, 1, lvl)
	b.add(K.ROLLERS, 1200.0, 22.0, 4, lvl)
	b.add(K.FLAT, 400.0, 0.0, 1, lvl)
	b.add(K.SLOPE, 2600.0, 620.0, 1, lvl)
	tn.append_array([x, b.x, float(lvl)])


## Mapa entero bajo tierra: baja por un hueco y recorre una cueva que se complica con el nivel.
static func _cave_course(b: TrackBuilder, tn: PackedFloat32Array, nit: PackedFloat32Array, br: PackedFloat32Array) -> void:
	var K := TrackSegment.Kind
	var x0 := b.x
	b.add(K.SLOPE, 2600.0, -620.0)
	b.add(K.FLAT, 400.0)
	b.add(K.ROLLERS, 1500.0, 26.0, 5)
	b.add(K.FLAT, 300.0)
	b.add(K.PUDDLE, 800.0, 70.0)
	b.add(K.FLAT, 300.0)
	b.add(K.BUMPS, 1400.0, 30.0, 7)
	b.add(K.FLAT, 400.0)
	b.add(K.ROLLERS, 1200.0, 30.0, 6, 1)
	b.add(K.FLAT, 300.0, 0.0, 1, 1)
	b.add(K.DROP, 1100.0, -300.0, 1, 1)
	b.add(K.FLAT, 500.0, 0.0, 1, 1)
	nit.append(b.x - 120.0)
	b.add(K.RAMP, 520.0, 220.0, 1, 2)
	br.append_array([b.x, 900.0, 2.0])
	b.add(K.VALLEY, 900.0, 640.0, 1, 2)
	b.add(K.DROP, 600.0, -220.0, 1, 2)
	b.add(K.FLAT, 500.0, 0.0, 1, 2)
	b.add(K.BUMPS, 1200.0, 30.0, 6, 2)
	b.add(K.FLAT, 300.0, 0.0, 1, 2)
	nit.append(b.x - 120.0)
	b.add(K.SLOPE, 1700.0, 300.0, 1, 1)
	b.add(K.FLAT, 400.0, 0.0, 1, 1)
	b.add(K.SLOPE, 800.0, 130.0, 1, 3)
	b.add(K.BUMPS, 1300.0, 16.0, 7, 3)
	b.add(K.ROLLERS, 1000.0, 18.0, 5, 3)
	b.add(K.SLOPE, 800.0, -130.0, 1, 3)
	b.add(K.FLAT, 400.0, 0.0, 1, 3)
	b.add(K.DROP, 900.0, -300.0, 1, 4)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 600.0, 300.0, 1, 4)
	b.add(K.VALLEY, 700.0, 700.0, 1, 4)
	b.add(K.DROP, 600.0, -300.0, 1, 4)
	b.add(K.FLAT, 500.0, 0.0, 1, 4)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 600.0, 300.0, 1, 4)
	b.add(K.VALLEY, 750.0, 700.0, 1, 4)
	b.add(K.DROP, 600.0, -300.0, 1, 4)
	b.add(K.SLOPE, 1700.0, 300.0, 1, 4)
	b.add(K.FLAT, 400.0)
	b.add(K.SLOPE, 2600.0, 620.0)
	tn.append_array([x0, b.x, 0.0])


static func vehicles() -> Array[VehicleData]:
	var out: Array[VehicleData] = []
	var rookie := _vehicle(&"rookie", "Rookie", "Red Valley bike. Balanced and easy: perfect for learning.", 0, true)
	rookie.displacement_cc = 125
	rookie.podiums_needed = 0
	rookie.color_primary = Color(0.9, 0.25, 0.15)
	rookie.color_rider = Color(0.2, 0.45, 0.85)
	out.append(rookie)

	var falcon := _vehicle(&"falcon", "Dune Falcon", "Desert bike. Launches fast and sips fuel. Watch out for wheelies.", 1600, false)
	falcon.displacement_cc = 150
	falcon.podiums_needed = 2
	falcon.requires_vehicle = &"rookie"
	falcon.max_speed = 1060.0
	falcon.torque = 135000.0
	falcon.acceleration = 0.85
	falcon.weight = 8.5
	falcon.stability = 0.3
	falcon.air_control = 15.0
	falcon.fuel_economy = 0.6
	falcon.color_primary = Color(0.95, 0.75, 0.2)
	falcon.color_rider = Color(0.15, 0.15, 0.2)
	out.append(falcon)

	var ranger := _vehicle(&"ranger", "Frost Ranger", "Snow bike. Big grip and long suspension, and it cuts through the wind.", 2700, false)
	ranger.displacement_cc = 200
	ranger.podiums_needed = 5
	ranger.requires_vehicle = &"falcon"
	ranger.acceleration = 0.60
	ranger.max_speed = 1080.0
	ranger.torque = 138000.0
	ranger.weight = 11.0
	ranger.grip = 1.3
	ranger.susp_stiffness = 280.0
	ranger.susp_compression = 45.0
	ranger.susp_rebound = 70.0
	ranger.susp_travel = 60.0
	ranger.stability = 0.65
	ranger.air_control = 12.0
	ranger.wind_resist = 0.6
	ranger.color_primary = Color(0.35, 0.65, 0.95)
	ranger.color_rider = Color(0.92, 0.95, 1.0)
	out.append(ranger)

	var titan := _vehicle(&"titan", "Yule Titan", "Christmas bike. Heavy and stable, it lands like a rock and shrugs off the wind.", 4000, false)
	titan.displacement_cc = 250
	titan.podiums_needed = 9
	titan.requires_vehicle = &"ranger"
	titan.max_speed = 1100.0
	titan.torque = 142000.0
	titan.acceleration = 0.60
	titan.weight = 15.0
	titan.grip = 1.05
	titan.susp_stiffness = 430.0
	titan.susp_compression = 55.0
	titan.susp_rebound = 80.0
	titan.susp_travel = 52.0
	titan.stability = 0.9
	titan.air_control = 9.5
	titan.wheel_radius = 33.0
	titan.wheelbase = 140.0
	titan.wind_resist = 0.4
	titan.color_primary = Color(0.8, 0.15, 0.18)
	titan.color_rider = Color(0.95, 0.95, 0.95)
	out.append(titan)

	var storm := _vehicle(&"storm", "Night Storm", "Night bike. Very high top speed and a long headlight beam, but twitchy.", 5400, false)
	storm.displacement_cc = 300
	storm.podiums_needed = 14
	storm.requires_vehicle = &"titan"
	storm.max_speed = 1250.0
	storm.torque = 146000.0
	storm.acceleration = 0.92
	storm.weight = 9.5
	storm.grip = 0.95
	storm.susp_stiffness = 340.0
	storm.stability = 0.35
	storm.light_power = 1.9
	storm.color_primary = Color(0.5, 0.2, 0.85)
	storm.color_rider = Color(0.1, 0.1, 0.14)
	out.append(storm)

	var ghoul := _vehicle(&"ghoul", "Ghoul", "Halloween bike. Wild in the air, with a bright lantern for spooky nights.", 6800, false)
	ghoul.displacement_cc = 350
	ghoul.podiums_needed = 20
	ghoul.requires_vehicle = &"storm"
	ghoul.grip = 1.05
	ghoul.max_speed = 1180.0
	ghoul.torque = 150000.0
	ghoul.acceleration = 0.75
	ghoul.weight = 9.0
	ghoul.stability = 0.4
	ghoul.air_control = 16.0
	ghoul.light_power = 1.3
	ghoul.color_primary = Color(0.95, 0.5, 0.1)
	ghoul.color_rider = Color(0.15, 0.12, 0.2)
	out.append(ghoul)

	var orbit := _vehicle(&"orbit", "Orbit", "Moon bike. Very light, with huge air control for low gravity.", 9000, false)
	orbit.displacement_cc = 400
	orbit.podiums_needed = 27
	orbit.requires_vehicle = &"ghoul"
	orbit.acceleration = 0.80
	orbit.max_speed = 1200.0
	orbit.torque = 153000.0
	orbit.weight = 7.5
	orbit.grip = 1.05
	orbit.stability = 0.45
	orbit.air_control = 17.5
	orbit.light_power = 1.4
	orbit.color_primary = Color(0.4, 0.9, 0.95)
	orbit.color_rider = Color(0.95, 0.95, 1.0)
	out.append(orbit)

	var neon := _vehicle(&"neon", "Neon", "City bike. Quick, grippy and with very strong brakes.", 11200, false)
	neon.displacement_cc = 450
	neon.podiums_needed = 35
	neon.requires_vehicle = &"orbit"
	neon.max_speed = 1250.0
	neon.torque = 156000.0
	neon.acceleration = 0.85
	neon.weight = 9.5
	neon.grip = 1.15
	neon.brake_power = 125000.0
	neon.stability = 0.5
	neon.light_power = 1.5
	neon.color_primary = Color(0.95, 0.25, 0.75)
	neon.color_rider = Color(0.12, 0.1, 0.18)
	out.append(neon)

	var wave := _vehicle(&"wave", "Wave", "Beach bike. Soft long suspension, sips fuel and stays calm in the sea wind.", 13300, false)
	wave.displacement_cc = 500
	wave.podiums_needed = 44
	wave.requires_vehicle = &"neon"
	wave.air_control = 15.00
	wave.acceleration = 0.88
	wave.max_speed = 1280.0
	wave.torque = 158000.0
	wave.weight = 10.0
	wave.grip = 1.20
	wave.susp_travel = 62.0
	wave.susp_stiffness = 270.0
	wave.stability = 0.6
	wave.fuel_economy = 0.8
	wave.wind_resist = 0.3
	wave.color_primary = Color(0.1, 0.8, 0.75)
	wave.color_rider = Color(1.0, 0.55, 0.15)
	out.append(wave)

	var arena := _vehicle(&"arena", "Champion", "Stadium bike. The fastest and most powerful: built to win.", 16200, false)
	arena.displacement_cc = 600
	arena.podiums_needed = 55
	arena.requires_vehicle = &"wave"
	arena.max_speed = 1400.0
	arena.torque = 160000.0
	arena.acceleration = 0.95
	arena.weight = 9.0
	arena.grip = 1.25
	arena.brake_power = 110000.0
	arena.stability = 0.5
	arena.air_control = 17.00
	arena.color_primary = Color(0.2, 0.85, 0.35)
	arena.color_rider = Color(0.95, 0.95, 0.95)
	out.append(arena)

	return out

static func _vehicle(id: StringName, name: String, desc: String, price: int, unlocked: bool) -> VehicleData:
	var v := VehicleData.new()
	v.id = id
	v.display_name = name
	v.description = desc
	v.price = price
	v.unlocked_by_default = unlocked
	return v


static func upgrades() -> Array[UpgradeData]:
	var out: Array[UpgradeData] = []
	out.append(_upgrade(&"engine", "Engine", "More torque and top speed.", 0,
		[250, 500, 850, 1300, 1900], {&"engine_torque": 0.07, &"max_speed": 0.035}, {}))
	out.append(_upgrade(&"suspension", "Suspension", "More travel and damping for better landings.", 1,
		[200, 400, 700, 1100, 1600],
		{&"susp_travel": 0.04, &"susp_stiffness": 0.05, &"susp_compression": 0.06, &"susp_rebound": 0.05}, {}))
	out.append(_upgrade(&"tires", "Tires", "More grip on any surface.", 2,
		[200, 400, 700, 1100, 1600], {&"tire_grip": 0.04}, {}))
	out.append(_upgrade(&"chassis", "Chassis", "Lighter, with better brakes.", 3,
		[300, 600, 1000, 1500, 2200], {&"chassis_mass": -0.03, &"brake_torque": 0.05}, {}))
	out.append(_upgrade(&"traction", "Traction", "Less power loss in mud and sand.", 4,
		[250, 500, 850, 1300, 1900], {}, {&"loose_traction": 0.08}))
	out.append(_upgrade(&"stability", "Stability", "Fewer rollovers: lower center of gravity.", 5,
		[200, 400, 700, 1100, 1600], {}, {&"stability": 0.06}))
	out.append(_upgrade(&"control", "Control", "Faster leaning in the air and on the ground.", 6,
		[200, 400, 700, 1100, 1600], {&"air_lean_accel": 0.06, &"ground_lean_accel": 0.05}, {}))
	return out


static func _upgrade(id: StringName, name: String, desc: String, order: int, costs: Array,
		mods: Dictionary, adds: Dictionary) -> UpgradeData:
	var u := UpgradeData.new()
	u.id = id
	u.display_name = name
	u.description = desc
	u.order = order
	u.costs = PackedInt32Array(costs)
	u.max_level = costs.size()
	u.mods = mods
	u.adds = adds
	return u


static func tracks() -> Array[TrackData]:
	return [valle_rojo(), practica(), frozen_peaks(), haunted_hollow(), sunset_beach(), crystal_caverns(), sky_islands(), volcano_rush(), sakura_peaks(), savanna_run()]


## Pista 1. Calienta con colinas, sigue con saltos, barro, roca, arena y un salto final.
static func valle_rojo() -> TrackData:
	var t := TrackData.new()
	t.id = &"valle_rojo"
	t.required_cc = 125
	t.mountain = 304.0
	t.laps = 2
	t.display_name = "Red Valley"
	t.description = "Red hills, jumps and three kinds of terrain. The starter track."
	t.difficulty = 1
	t.unlock_cost = 0
	t.order = 1
	t.underground = &"stones"
	t.unlocked_by_default = true
	t.reward_coins = 150
	t.par_time = 105.0
	t.start_length = 500.0
	t.end_length = 4200.0   # tramo largo tras la meta: la moto sigue rodando y frena sola, sin muro cercano
	t.checkpoint_spacing = 3800.0

	var b := TrackBuilder.new(t.start_length)
	var K := TrackSegment.Kind
	var nit := PackedFloat32Array()
	b.zone(&"dirt")

	# A. Calentamiento: lomas suaves, ondulaciones y badenes pequeños.
	b.add(K.FLAT, 500.0)
	b.add(K.SLOPE, 1000.0, 150.0)
	b.add(K.HILL, 800.0, 70.0)
	b.add(K.ROLLERS, 1400.0, 14.0, 5)
	b.add(K.SLOPE, 1000.0, -180.0)
	b.add(K.BUMPS, 1000.0, 16.0, 6)
	b.add(K.FLAT, 300.0)
	b.add(K.PUDDLE, 760.0, 70.0)   # primer charco
	b.add(K.FLAT, 400.0)
	# A2: primera rampa de madera.
	nit.append(b.x - 260.0)
	b.add(K.WOOD, 440.0, 120.0, 1, 1)
	b.add(K.DROP, 700.0, -120.0, 1, 1)
	b.add(K.FLAT, 400.0)
	# B. Primer salto con hueco: rampa, cuchillas abajo y el otro lado. Si no llegas, caes sobre ellas.
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 480.0, 170.0)
	b.add(K.VALLEY, 480.0, 500.0)
	b.add(K.DROP, 600.0, -180.0)
	b.add(K.FLAT, 500.0)
	b.add(K.HILL, 900.0, 85.0)
	b.add(K.ROLLERS, 1000.0, 12.0, 4)
	b.add(K.FLAT, 300.0)
	# C. Gran subida.
	nit.append(b.x - 120.0)
	b.add(K.SLOPE, 1600.0, 360.0)
	b.add(K.HILL, 1100.0, 190.0)
	b.add(K.SLOPE, 1200.0, -260.0)
	b.add(K.BUMPS, 800.0, 22.0, 4)
	# D. Barro: menos agarre y más resistencia.
	b.zone(&"mud")
	b.add(K.FLAT, 500.0)
	b.add(K.SLOPE, 1000.0, 100.0)
	b.add(K.PUDDLE, 800.0, 60.0)   # charco en el barro
	b.add(K.FLAT, 300.0)
	b.add(K.ROLLERS, 1200.0, 14.0, 4)
	b.add(K.SLOPE, 800.0, -100.0)
	b.add(K.FLAT, 500.0)
	b.zone(&"dirt")
	# E. Doble salto.
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 500.0, 170.0)
	b.add(K.DROP, 750.0, -320.0)
	b.add(K.FLAT, 600.0)
	# Segundo salto del doble: hueco más ancho con cuchillas.
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 440.0, 220.0)
	b.add(K.VALLEY, 580.0, 500.0)
	b.add(K.DROP, 700.0, -200.0)
	b.add(K.FLAT, 700.0)
	# A2: segunda rampa de madera.
	nit.append(b.x - 260.0)
	b.add(K.WOOD, 480.0, 150.0, 1, 1)
	b.add(K.DROP, 800.0, -150.0, 1, 1)
	b.add(K.FLAT, 500.0)
	# F. Piedra: suelo irregular.
	b.zone(&"rock")
	b.add(K.SLOPE, 1200.0, 200.0)
	b.add(K.FLAT, 600.0)
	b.add(K.HILL, 1000.0, 120.0)
	b.add(K.SLOPE, 1200.0, -250.0)
	b.add(K.BUMPS, 1000.0, 22.0, 5)
	b.zone(&"dirt")
	# G. Gran descenso y lomas.
	b.add(K.FLAT, 500.0)
	b.add(K.DROP, 1200.0, -420.0)
	b.add(K.ROLLERS, 1200.0, 18.0, 4)
	b.add(K.ROLLERS, 1800.0, 15.0, 5)   # "whoops": baches seguidos pero suaves (pendiente < 17°)
	b.add(K.ROLLERS, 2400.0, 22.0, 5)
	b.add(K.SLOPE, 1200.0, 150.0)
	# H. Dunas de arena: poco agarre, mucha resistencia.
	b.zone(&"sand")
	b.add(K.FLAT, 700.0)
	b.add(K.ROLLERS, 1600.0, 24.0, 4)
	b.add(K.SLOPE, 1100.0, 120.0)
	b.add(K.HILL, 900.0, 100.0)
	b.add(K.SLOPE, 1000.0, -200.0)
	b.zone(&"dirt")
	# I. Salto final y recta de meta.
	b.add(K.FLAT, 600.0)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 560.0, 240.0)
	b.add(K.DROP, 1100.0, -420.0)
	b.add(K.BUMPS, 900.0, 18.0, 5)
	b.add(K.FLAT, 300.0)
	b.add(K.PUDDLE, 760.0, 70.0)   # último charco antes de la meta
	b.add(K.FLAT, 300.0)
	b.add(K.SLOPE, 900.0, 100.0)
	b.add(K.FLAT, 900.0)

	t.segments = b.segments
	t.zones = b.zones
	# Grupos de monedas cada ~1800 px, evitando las zonas de salida y meta.
	var groups := PackedFloat32Array()
	var cx := 1700.0
	while cx < t.finish_x() - 1200.0:
		groups.append(cx)
		cx += 1800.0
	t.coin_groups = groups
	t.nitro_xs = nit
	return t


## A jagged volcanic ridge with lava rivers and a smoking crater. Cross the bridges, then jump the lava.
static func volcano_rush() -> TrackData:
	var t := TrackData.new()
	t.id = &"volcano_rush"
	t.required_cc = 500
	t.mountain = 416.0
	t.laps = 3
	t.display_name = "Volcano Rush"
	t.description = "A jagged volcanic ridge with lava rivers and a smoking crater. Cross the bridges, then jump the lava."
	t.difficulty = 4
	t.unlock_cost = 2200
	t.order = 17
	t.requires_track = &"sky_islands"
	t.unlocked_by_default = false
	t.reward_coins = 260
	t.par_time = 105.0
	t.biome = &"volcan"
	t.underground = &"lava"
	t.sky_top = Color(0.12, 0.04, 0.06)
	t.sky_bottom = Color(0.75, 0.25, 0.08)
	t.far_color = Color(0.3, 0.1, 0.1)
	t.near_color = Color(0.2, 0.08, 0.08)
	t.prop_tint = Color(1.0, 0.7, 0.55)
	t.start_length = 500.0
	t.end_length = 4200.0
	t.checkpoint_spacing = 3800.0

	var b := TrackBuilder.new(t.start_length)
	var K := TrackSegment.Kind
	var nit := PackedFloat32Array()
	var tn := PackedFloat32Array()
	var br := PackedFloat32Array()
	var pr := PackedFloat32Array()

	b.zone(&"ash")
	pr.append_array([16.0, b.x + 3000.0, 0.0, 2.20, 0.0, 0.0])
	pr.append_array([16.0, b.x + 22000.0, 0.0, 1.60, 0.0, 0.0])
	b.add(K.FLAT, 700.0)
	b.add(K.SLOPE, 1400.0, 360.0)
	b.add(K.DROP, 1100.0, -360.0)
	b.add(K.SLOPE, 1400.0, 420.0)
	b.add(K.DROP, 1100.0, -420.0)
	b.add(K.BUMPS, 1200.0, 24.0, 7)
	b.add(K.FLAT, 500.0)
	nit.append(b.x - 260.0)
	br.append_array([b.x, 1100.0, 0.0])
	b.add(K.VALLEY, 1100.0, 540.0)
	b.add(K.FLAT, 700.0)
	b.add(K.SLOPE, 1600.0, 520.0, 1, 1)
	b.add(K.DROP, 1300.0, -520.0, 1, 1)
	b.add(K.SLOPE, 1600.0, 560.0, 1, 1)
	b.add(K.DROP, 1300.0, -560.0, 1, 1)
	b.add(K.BUMPS, 1400.0, 30.0, 8, 1)
	b.add(K.FLAT, 500.0, 0.0, 1, 1)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 640.0, 260.0, 1, 2)
	b.add(K.VALLEY, 1000.0, 560.0, 1, 2)
	b.add(K.DROP, 900.0, -260.0, 1, 2)
	b.add(K.FLAT, 600.0, 0.0, 1, 2)
	b.add(K.SLOPE, 3000.0, 900.0, 1, 3)
	b.add(K.FLAT, 800.0, 0.0, 1, 3)
	b.add(K.DROP, 2600.0, -900.0, 1, 3)
	b.add(K.FLAT, 500.0, 0.0, 1, 3)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 700.0, 300.0, 1, 4)
	b.add(K.VALLEY, 1200.0, 600.0, 1, 4)
	b.add(K.DROP, 1000.0, -300.0, 1, 4)
	b.add(K.FLAT, 500.0, 0.0, 1, 4)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 700.0, 320.0, 1, 4)
	b.add(K.VALLEY, 1300.0, 620.0, 1, 4)
	b.add(K.DROP, 1100.0, -320.0, 1, 4)
	b.add(K.FLAT, 1100.0)

	t.segments = b.segments
	t.zones = b.zones
	var groups := PackedFloat32Array()
	var cx := 1700.0
	while cx < t.finish_x() - 1200.0:
		groups.append(cx)
		cx += 1800.0
	t.coin_groups = groups
	t.nitro_xs = nit
	t.tunnels = tn
	t.bridges = br
	t.props = pr
	return t


## Terraced cherry-blossom mountains with torii gates, a pagoda jump and a long glide down.
static func sakura_peaks() -> TrackData:
	var t := TrackData.new()
	t.id = &"sakura_peaks"
	t.required_cc = 550
	t.mountain = 416.0
	t.laps = 3
	t.display_name = "Sakura Peaks"
	t.description = "Terraced cherry-blossom mountains with torii gates, a pagoda jump and a long glide down."
	t.difficulty = 4
	t.unlock_cost = 3400
	t.order = 19
	t.requires_track = &"volcano_rush"
	t.unlocked_by_default = false
	t.reward_coins = 270
	t.par_time = 110.0
	t.biome = &"sakura"
	t.underground = &"stones"
	t.sky_top = Color(0.62, 0.7, 0.95)
	t.sky_bottom = Color(1.0, 0.88, 0.92)
	t.far_color = Color(0.75, 0.7, 0.9)
	t.near_color = Color(0.8, 0.6, 0.7)
	t.prop_tint = Color(1.0, 0.85, 0.95)
	t.start_length = 500.0
	t.end_length = 4200.0
	t.checkpoint_spacing = 3800.0

	var b := TrackBuilder.new(t.start_length)
	var K := TrackSegment.Kind
	var nit := PackedFloat32Array()
	var tn := PackedFloat32Array()
	var br := PackedFloat32Array()
	var pr := PackedFloat32Array()

	b.zone(&"blossom")
	pr.append_array([17.0, b.x + 3400.0, 0.0, 1.10, 0.0, 0.0])
	pr.append_array([18.0, b.x + 12000.0, 0.0, 1.50, 0.0, 0.0])
	pr.append_array([17.0, b.x + 22000.0, 0.0, 1.30, 0.0, 0.0])
	b.add(K.FLAT, 700.0)
	b.add(K.SLOPE, 700.0, 220.0)
	b.add(K.FLAT, 900.0)
	b.add(K.SLOPE, 700.0, 220.0)
	b.add(K.FLAT, 900.0)
	b.add(K.SLOPE, 700.0, 220.0)
	b.add(K.FLAT, 900.0)
	b.add(K.DROP, 2600.0, -660.0)
	b.add(K.ROLLERS, 1800.0, 16.0, 5)
	b.add(K.FLAT, 500.0)
	b.add(K.SLOPE, 900.0, 300.0, 1, 1)
	b.add(K.FLAT, 800.0, 0.0, 1, 1)
	b.add(K.SLOPE, 900.0, 300.0, 1, 1)
	b.add(K.FLAT, 800.0, 0.0, 1, 1)
	b.add(K.SLOPE, 2000.0, 400.0, 1, 1)
	b.add(K.HILL, 1200.0, 140.0, 1, 1)
	b.add(K.DROP, 3000.0, -1100.0, 1, 1)
	b.add(K.FLAT, 500.0, 0.0, 1, 1)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 660.0, 280.0, 1, 2)
	b.add(K.VALLEY, 1100.0, 560.0, 1, 2)
	b.add(K.DROP, 1000.0, -280.0, 1, 2)
	b.add(K.FLAT, 600.0, 0.0, 1, 2)
	b.add(K.BUMPS, 2000.0, 22.0, 10, 3)
	b.add(K.SLOPE, 2400.0, 520.0, 1, 3)
	b.add(K.DROP, 2600.0, -520.0, 1, 3)
	b.add(K.FLAT, 500.0, 0.0, 1, 3)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 720.0, 310.0, 1, 4)
	b.add(K.VALLEY, 1300.0, 500.0, 1, 4)
	b.add(K.DROP, 1000.0, -310.0, 1, 4)
	b.add(K.FLAT, 400.0, 0.0, 1, 4)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 720.0, 330.0, 1, 4)
	b.add(K.VALLEY, 1400.0, 560.0, 1, 4)
	b.add(K.DROP, 1100.0, -330.0, 1, 4)
	b.add(K.FLAT, 1100.0)

	t.segments = b.segments
	t.zones = b.zones
	var groups := PackedFloat32Array()
	var cx := 1700.0
	while cx < t.finish_x() - 1200.0:
		groups.append(cx)
		cx += 1800.0
	t.coin_groups = groups
	t.nitro_xs = nit
	t.tunnels = tn
	t.bridges = br
	t.props = pr
	return t


## Wide-open African plains: long waves, water holes, termite mounds and a fast river jump under a huge sun.
static func savanna_run() -> TrackData:
	var t := TrackData.new()
	t.id = &"savanna_run"
	t.required_cc = 600
	t.mountain = 288.0
	t.laps = 3
	t.display_name = "Savanna Run"
	t.description = "Wide-open African plains: long waves, water holes, termite mounds and a fast river jump under a huge sun."
	t.difficulty = 4
	t.unlock_cost = 4000
	t.order = 20
	t.requires_track = &"sakura_peaks"
	t.unlocked_by_default = false
	t.reward_coins = 290
	t.par_time = 110.0
	t.biome = &"sabana"
	t.underground = &"bones"
	t.sky_top = Color(0.95, 0.55, 0.3)
	t.sky_bottom = Color(1.0, 0.9, 0.55)
	t.far_color = Color(0.75, 0.55, 0.3)
	t.near_color = Color(0.6, 0.45, 0.2)
	t.prop_tint = Color(1.0, 0.9, 0.7)
	t.start_length = 500.0
	t.end_length = 4200.0
	t.checkpoint_spacing = 3800.0

	var b := TrackBuilder.new(t.start_length)
	var K := TrackSegment.Kind
	var nit := PackedFloat32Array()
	var tn := PackedFloat32Array()
	var br := PackedFloat32Array()
	var pr := PackedFloat32Array()

	b.zone(&"savanna")
	pr.append_array([19.0, b.x + 4000.0, 0.0, 1.40, 0.0, 0.0])
	pr.append_array([19.0, b.x + 20000.0, 0.0, 1.80, 0.0, 0.0])
	b.add(K.FLAT, 700.0)
	b.add(K.ROLLERS, 3600.0, 36.0, 3)
	b.add(K.PUDDLE, 1400.0, 60.0)
	b.add(K.FLAT, 500.0)
	b.add(K.SLOPE, 2200.0, 240.0)
	b.add(K.HILL, 1800.0, 110.0)
	b.add(K.SLOPE, 2400.0, -350.0)
	b.add(K.FLAT, 500.0)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 560.0, 200.0)
	b.add(K.VALLEY, 1000.0, 300.0)
	b.add(K.DROP, 800.0, -200.0)
	b.add(K.FLAT, 700.0)
	b.add(K.ROLLERS, 4200.0, 44.0, 3, 1)
	b.add(K.PUDDLE, 1800.0, 70.0, 1, 1)
	b.add(K.BUMPS, 1200.0, 26.0, 8, 1)
	b.add(K.FLAT, 500.0, 0.0, 1, 1)
	nit.append(b.x - 260.0)
	br.append_array([b.x, 1500.0, 2.0])
	b.add(K.VALLEY, 1500.0, 520.0, 1, 2)
	b.add(K.FLAT, 700.0, 0.0, 1, 2)
	b.add(K.SLOPE, 3000.0, 700.0, 1, 3)
	b.add(K.DROP, 3000.0, -700.0, 1, 3)
	b.add(K.ROLLERS, 2400.0, 40.0, 3, 3)
	b.add(K.FLAT, 500.0, 0.0, 1, 3)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 620.0, 260.0, 1, 4)
	b.add(K.VALLEY, 1100.0, 380.0, 1, 4)
	b.add(K.DROP, 900.0, -260.0, 1, 4)
	b.add(K.FLAT, 400.0, 0.0, 1, 4)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 700.0, 300.0, 1, 4)
	b.add(K.VALLEY, 1200.0, 420.0, 1, 4)
	b.add(K.DROP, 1000.0, -300.0, 1, 4)
	b.add(K.FLAT, 1100.0)

	t.segments = b.segments
	t.zones = b.zones
	var groups := PackedFloat32Array()
	var cx := 1700.0
	while cx < t.finish_x() - 1200.0:
		groups.append(cx)
		cx += 1800.0
	t.coin_groups = groups
	t.nitro_xs = nit
	t.tunnels = tn
	t.bridges = br
	t.props = pr
	return t


## Pista corta para aprender: acelerar, frenar, saltos para piruetas y letras.
static func practica() -> TrackData:
	var t := TrackData.new()
	t.id = &"practica"
	t.required_cc = 0
	t.mountain = 128.0
	t.laps = 1
	t.display_name = "Practice Track"
	t.description = "Short track to learn the controls, tricks and letters."
	t.difficulty = 1
	t.unlock_cost = 0
	t.order = 0
	t.underground = &"stones"
	t.unlocked_by_default = true
	t.reward_coins = 0
	t.par_time = 75.0
	t.start_length = 500.0
	t.end_length = 1500.0
	t.checkpoint_spacing = 5000.0

	var b := TrackBuilder.new(t.start_length)
	var K := TrackSegment.Kind
	var nit := PackedFloat32Array()
	b.zone(&"dirt")
	b.add(K.FLAT, 1000.0)
	b.add(K.SLOPE, 800.0, 120.0)
	b.add(K.SLOPE, 800.0, -120.0)
	b.add(K.FLAT, 600.0)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 450.0, 130.0)
	b.add(K.DROP, 700.0, -230.0)
	b.add(K.FLAT, 700.0)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 450.0, 130.0)
	b.add(K.DROP, 700.0, -230.0)
	b.add(K.FLAT, 600.0)
	b.add(K.ROLLERS, 1000.0, 12.0, 4)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 450.0, 130.0)
	b.add(K.DROP, 700.0, -230.0)
	b.add(K.FLAT, 900.0)

	t.segments = b.segments
	t.zones = b.zones
	var groups := PackedFloat32Array()
	var cx := 1100.0
	while cx < t.finish_x() - 800.0:
		groups.append(cx)
		cx += 520.0
	t.coin_groups = groups
	t.nitro_xs = nit
	return t


## Pista de nieve: poco agarre, placas de hielo y rampas de madera. Crece con el nivel.
static func frozen_peaks() -> TrackData:
	var t := TrackData.new()
	t.id = &"frozen_peaks"
	t.required_cc = 150
	t.mountain = 416.0
	t.laps = 2
	t.display_name = "Frozen Peaks"
	t.description = "Snow and ice with little grip. Wooden ramps and a high bridge unlock as you level up."
	t.difficulty = 3
	t.unlock_cost = 700
	t.order = 3
	t.requires_track = &"valle_rojo"
	t.wind = -150.0
	t.unlocked_by_default = false
	t.reward_coins = 200
	t.par_time = 70.0
	t.biome = &"nieve"
	t.underground = &"ice"
	t.sky_top = Color(0.42, 0.6, 0.86)
	t.sky_bottom = Color(0.93, 0.96, 1.0)
	t.far_color = Color(0.66, 0.78, 0.9)
	t.near_color = Color(0.52, 0.66, 0.82)
	t.start_length = 500.0
	t.end_length = 4200.0
	t.checkpoint_spacing = 3600.0
	
	var b := TrackBuilder.new(t.start_length)
	var K := TrackSegment.Kind
	var nit := PackedFloat32Array()
	var sc := PackedFloat32Array()
	
	b.zone(&"snow")
	b.add(K.FLAT, 900.0)
	# Todos los niveles: lomas de nieve y rampas pequeñas.
	b.add(K.HILL, 900.0, 110.0)
	b.add(K.SLOPE, 1000.0, 180.0)
	b.add(K.SLOPE, 900.0, -180.0)
	b.add(K.FLAT, 300.0)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 440.0, 130.0)
	b.add(K.DROP, 700.0, -130.0)
	b.add(K.FLAT, 400.0)
	b.add(K.ROLLERS, 1000.0, 12.0, 4)
	b.add(K.FLAT, 300.0)
	# A2: rampa de madera y placa de hielo.
	nit.append(b.x - 260.0)
	b.add(K.WOOD, 520.0, 180.0, 1, 1)
	sc.append_array([b.x, 700.0, 70.0, 2.0])
	b.add(K.DROP, 900.0, -180.0, 1, 1)
	b.add(K.FLAT, 400.0)
	b.zone(&"ice")
	b.add(K.FLAT, 900.0, 0.0, 1, 1)
	b.zone(&"snow")
	b.add(K.FLAT, 300.0)
	# Montana: sube mucho y baja.
	nit.append(b.x - 120.0)
	b.add(K.SLOPE, 2200.0, 520.0, 1, 1)
	b.add(K.HILL, 800.0, 160.0, 1, 1)
	b.add(K.SLOPE, 2000.0, -520.0, 1, 1)
	b.add(K.FLAT, 500.0)
	# B1: baches y salto con hoyo.
	b.add(K.BUMPS, 900.0, 18.0, 5, 2)
	b.add(K.FLAT, 300.0)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 500.0, 170.0, 1, 2)
	b.add(K.VALLEY, 800.0, 200.0, 1, 2)
	b.add(K.DROP, 750.0, -170.0, 1, 2)
	b.add(K.FLAT, 500.0)
	# B2: gran subida de nieve.
	nit.append(b.x - 120.0)
	b.add(K.SLOPE, 1400.0, 300.0, 1, 3)
	b.add(K.HILL, 800.0, 150.0, 1, 3)
	b.add(K.SLOPE, 1200.0, -300.0, 1, 3)
	b.add(K.FLAT, 500.0)
	# Gran montana: una subida enorme y una bajada larga.
	nit.append(b.x - 120.0)
	b.add(K.SLOPE, 3000.0, 820.0, 1, 3)
	b.add(K.HILL, 1100.0, 240.0, 1, 3)
	b.add(K.SLOPE, 2800.0, -820.0, 1, 3)
	b.add(K.FLAT, 500.0)
	# C1: salto final largo en madera, con puente.
	nit.append(b.x - 260.0)
	b.add(K.WOOD, 600.0, 260.0, 1, 4)
	sc.append_array([b.x, 850.0, 80.0, 4.0])
	b.add(K.VALLEY, 900.0, 220.0, 1, 4)
	b.add(K.DROP, 1100.0, -260.0, 1, 4)
	b.add(K.FLAT, 900.0)
	
	t.segments = b.segments
	t.zones = b.zones
	var groups := PackedFloat32Array()
	var cx := 1100.0
	while cx < t.finish_x() - 1000.0:
		groups.append(cx)
		cx += 650.0
	t.coin_groups = groups
	t.nitro_xs = nit
	t.shortcuts = sc
	return t

## Halloween: ghosts, glowing pumpkins, a haunted ferris wheel, tunnels and a roller coaster. Grows with your level.
static func haunted_hollow() -> TrackData:
	var t := TrackData.new()
	t.id = &"haunted_hollow"
	t.required_cc = 200
	t.mountain = 320.0
	t.laps = 3
	t.display_name = "Haunted Hollow"
	t.description = "Halloween: ghosts, glowing pumpkins, a haunted ferris wheel, tunnels and a roller coaster. Grows with your level."
	t.difficulty = 4
	t.unlock_cost = 1800
	t.order = 6
	t.requires_track = &"frozen_peaks"
	t.unlocked_by_default = false
	t.reward_coins = 230
	t.par_time = 85.0
	t.biome = &"halloween"
	t.underground = &"lava"
	t.sky_top = Color(0.10, 0.04, 0.18)
	t.sky_bottom = Color(0.45, 0.2, 0.3)
	t.far_color = Color(0.3, 0.14, 0.26)
	t.near_color = Color(0.18, 0.08, 0.2)
	t.prop_tint = Color(0.75, 0.45, 0.85)
	t.start_length = 500.0
	t.end_length = 4200.0
	t.checkpoint_spacing = 3800.0
	
	var b := TrackBuilder.new(t.start_length)
	var K := TrackSegment.Kind
	var nit := PackedFloat32Array()
	var sc := PackedFloat32Array()
	var tn := PackedFloat32Array()
	var pr := PackedFloat32Array()
	
	b.zone(&"dirt")
	b.add(K.FLAT, 900.0)
	pr.append_array([3.0, b.x + 300.0, 260.0, 1.00, 0.0, 0.0])
	pr.append_array([5.0, b.x + 500.0, 0.0, 1.00, 0.0, 0.0])
	# Todos los niveles: lomas redondas y baches suaves.
	b.add(K.HILL, 1100.0, 140.0)
	b.add(K.ROLLERS, 1300.0, 18.0, 5)
	b.add(K.SLOPE, 1000.0, 220.0)
	b.add(K.HILL, 700.0, 90.0)
	b.add(K.SLOPE, 900.0, -220.0)
	pr.append_array([0.0, b.x + 100.0, 0.0, 1.30, 0.0, 0.0])
	b.add(K.FLAT, 300.0)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 460.0, 150.0)
	b.add(K.DROP, 800.0, -150.0)
	b.add(K.FLAT, 400.0)
	pr.append_array([5.0, b.x + 200.0, 0.0, 1.20, 0.0, 0.0])
	pr.append_array([3.0, b.x + 400.0, 300.0, 1.20, 0.0, 0.0])
	# A2: tunel y rampa de madera.
	_tunnel_run(b, tn, 1, 150.0, -250.0)
	nit.append(b.x - 260.0)
	b.add(K.WOOD, 540.0, 190.0, 1, 1)
	sc.append_array([b.x, 800.0, 70.0, 2.0])
	b.add(K.DROP, 950.0, -190.0, 1, 1)
	b.add(K.FLAT, 400.0)
	pr.append_array([1.0, b.x + 600.0, 0.0, 1.00, 0.0, 1.0])
	# Montana: sube mucho y baja.
	nit.append(b.x - 120.0)
	b.add(K.SLOPE, 2200.0, 520.0, 1, 1)
	b.add(K.HILL, 800.0, 160.0, 1, 1)
	b.add(K.SLOPE, 2000.0, -520.0, 1, 1)
	b.add(K.FLAT, 500.0)
	# B1: la montana rusa del cementerio.
	nit.append(b.x - 120.0)
	b.add(K.FLAT, 400.0)
	b.add(K.COASTER, 3000.0, 200.0, 3, 2)
	b.add(K.FLAT, 500.0)
	pr.append_array([3.0, b.x + 800.0, 330.0, 1.30, 0.0, 2.0])
	# B2: pared curva de madera para lanzarse hacia arriba.
	nit.append(b.x - 260.0)
	b.add(K.WALL, 560.0, 330.0, 1, 3)
	b.add(K.DROP, 1100.0, -330.0, 1, 3)
	b.add(K.FLAT, 600.0)
	# B2: salto con hoyo, baches y segundo tunel.
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 500.0, 170.0, 1, 3)
	b.add(K.VALLEY, 800.0, 200.0, 1, 3)
	b.add(K.DROP, 750.0, -170.0, 1, 3)
	b.add(K.FLAT, 500.0)
	_tunnel_run(b, tn, 3, 150.0, -250.0)
	# Gran montana: una subida enorme y una bajada larga.
	nit.append(b.x - 120.0)
	b.add(K.SLOPE, 3000.0, 820.0, 1, 3)
	b.add(K.HILL, 1100.0, 240.0, 1, 3)
	b.add(K.SLOPE, 2800.0, -820.0, 1, 3)
	b.add(K.FLAT, 500.0)
	# C1: montana rusa doble y gran salto de madera.
	nit.append(b.x - 120.0)
	b.add(K.FLAT, 300.0)
	b.add(K.COASTER, 3600.0, 250.0, 4, 4)
	b.add(K.FLAT, 600.0)
	pr.append_array([2.0, b.x + 900.0, 700.0, 1.00, 1800.0, 4.0])
	nit.append(b.x - 260.0)
	b.add(K.WOOD, 660.0, 290.0, 1, 4)
	sc.append_array([b.x, 900.0, 90.0, 4.0])
	b.add(K.VALLEY, 1000.0, 240.0, 1, 4)
	b.add(K.DROP, 1200.0, -290.0, 1, 4)
	b.add(K.FLAT, 900.0)
	
	t.segments = b.segments
	t.zones = b.zones
	var groups := PackedFloat32Array()
	var cx := 1100.0
	while cx < t.finish_x() - 1000.0:
		groups.append(cx)
		cx += 650.0
	t.coin_groups = groups
	t.nitro_xs = nit
	t.shortcuts = sc
	t.tunnels = tn
	t.props = pr
	return t


## Beach at sunset: sand, puddles, a wooden pier and a coaster on the shore. A headwind blows from the sea. Grows with your level.
static func sunset_beach() -> TrackData:
	var t := TrackData.new()
	t.id = &"sunset_beach"
	t.required_cc = 300
	t.mountain = 288.0
	t.laps = 3
	t.display_name = "Sunset Beach"
	t.description = "Beach at sunset: sand, puddles, a wooden pier and a coaster on the shore. A headwind blows from the sea. Grows with your level."
	t.difficulty = 5
	t.order = 9
	t.requires_track = &"haunted_hollow"
	t.unlocked_by_default = false
	t.unlock_cost = 3200
	t.reward_coins = 280
	t.par_time = 90.0
	t.biome = &"playa"
	t.underground = &"shells"
	t.wind = -110.0
	t.sky_top = Color(0.95, 0.5, 0.3)
	t.sky_bottom = Color(1.0, 0.82, 0.55)
	t.far_color = Color(0.9, 0.6, 0.45)
	t.near_color = Color(0.75, 0.5, 0.4)
	t.prop_tint = Color(0.95, 0.85, 0.6)
	t.start_length = 500.0
	t.end_length = 4200.0
	t.checkpoint_spacing = 3800.0
	
	var b := TrackBuilder.new(t.start_length)
	var K := TrackSegment.Kind
	var nit := PackedFloat32Array()
	var sc := PackedFloat32Array()
	var tn := PackedFloat32Array()
	var pr := PackedFloat32Array()
	
	b.zone(&"sand")
	b.add(K.FLAT, 900.0)
	pr.append_array([0.0, b.x + 200.0, 0.0, 1.40, 0.0, 0.0])
	pr.append_array([2.0, b.x + 0.0, 740.0, 0.90, 1800.0, 0.0])
	# Todos los niveles: dunas suaves y olas de arena.
	b.add(K.HILL, 1000.0, 120.0)
	b.add(K.ROLLERS, 1300.0, 18.0, 5)
	b.add(K.SLOPE, 900.0, 180.0)
	b.add(K.HILL, 700.0, 90.0)
	b.add(K.SLOPE, 800.0, -180.0)
	b.add(K.FLAT, 300.0)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 460.0, 150.0)
	b.add(K.DROP, 760.0, -150.0)
	b.add(K.FLAT, 400.0)
	b.add(K.PUDDLE, 760.0, 60.0)
	b.add(K.FLAT, 400.0)
	pr.append_array([0.0, b.x + 300.0, 0.0, 1.20, 0.0, 0.0])
	# A2: arco de roca y rampa de madera (muelle).
	_tunnel_run(b, tn, 1, 150.0, -250.0)
	nit.append(b.x - 260.0)
	b.add(K.WOOD, 560.0, 200.0, 1, 1)
	sc.append_array([b.x, 800.0, 80.0, 2.0])
	b.add(K.DROP, 950.0, -200.0, 1, 1)
	b.add(K.FLAT, 400.0)
	pr.append_array([1.0, b.x + 600.0, 0.0, 1.00, 0.0, 1.0])
	# Montana: sube mucho y baja.
	nit.append(b.x - 120.0)
	b.add(K.SLOPE, 2200.0, 520.0, 1, 1)
	b.add(K.HILL, 800.0, 160.0, 1, 1)
	b.add(K.SLOPE, 2000.0, -520.0, 1, 1)
	b.add(K.FLAT, 500.0)
	# B1: montana rusa de madera sobre la orilla.
	nit.append(b.x - 120.0)
	b.add(K.FLAT, 400.0)
	b.add(K.COASTER, 3000.0, 200.0, 3, 2)
	b.add(K.FLAT, 500.0)
	b.add(K.PUDDLE, 800.0, 70.0, 1, 2)
	b.add(K.FLAT, 400.0, 0.0, 1, 2)
	# B2: salto con hoyo sobre el mar.
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 520.0, 180.0, 1, 3)
	b.add(K.VALLEY, 900.0, 220.0, 1, 3)
	b.add(K.DROP, 850.0, -180.0, 1, 3)
	b.add(K.FLAT, 500.0)
	_tunnel_run(b, tn, 3, 150.0, -250.0)
	# Gran montana: una subida enorme y una bajada larga.
	nit.append(b.x - 120.0)
	b.add(K.SLOPE, 3000.0, 820.0, 1, 3)
	b.add(K.HILL, 1100.0, 240.0, 1, 3)
	b.add(K.SLOPE, 2800.0, -820.0, 1, 3)
	b.add(K.FLAT, 500.0)
	# C1: gran muelle y salto final.
	nit.append(b.x - 120.0)
	b.add(K.FLAT, 300.0)
	b.add(K.COASTER, 3400.0, 230.0, 4, 4)
	b.add(K.FLAT, 600.0)
	nit.append(b.x - 260.0)
	b.add(K.WOOD, 660.0, 290.0, 1, 4)
	sc.append_array([b.x, 900.0, 90.0, 4.0])
	b.add(K.VALLEY, 1000.0, 240.0, 1, 4)
	b.add(K.DROP, 1200.0, -290.0, 1, 4)
	b.add(K.FLAT, 900.0)
	
	t.segments = b.segments
	t.zones = b.zones
	var groups := PackedFloat32Array()
	var cx := 1100.0
	while cx < t.finish_x() - 1000.0:
		groups.append(cx)
		cx += 650.0
	t.coin_groups = groups
	t.nitro_xs = nit
	t.shortcuts = sc
	t.tunnels = tn
	t.props = pr
	return t


## Go underground: stepped descents, a lake with a plank bridge, glowing crystals and a mine-cart rail. Grows with your level.
static func crystal_caverns() -> TrackData:
	var t := TrackData.new()
	t.id = &"crystal_caverns"
	t.required_cc = 350
	t.mountain = 208.0
	t.laps = 2
	t.display_name = "Crystal Caverns"
	t.description = "Go underground: stepped descents, a lake with a plank bridge, glowing crystals and a mine-cart rail. Grows with your level."
	t.difficulty = 5
	t.order = 12
	t.requires_track = &"sunset_beach"
	t.unlocked_by_default = false
	t.unlock_cost = 4500
	t.reward_coins = 310
	t.par_time = 95.0
	t.biome = &"cavernas"
	t.underground = &"crystals"
	t.card_image = "res://assets/art/mapas/crystal_caverns.jpg"
	t.sky_top = Color(0.05, 0.05, 0.16)
	t.sky_bottom = Color(0.15, 0.25, 0.4)
	t.far_color = Color(0.2, 0.25, 0.45)
	t.near_color = Color(0.15, 0.2, 0.38)
	t.prop_tint = Color(0.6, 0.9, 1.0)
	t.start_length = 500.0
	t.end_length = 4200.0
	t.checkpoint_spacing = 3800.0
	
	var b := TrackBuilder.new(t.start_length)
	var K := TrackSegment.Kind
	var nit := PackedFloat32Array()
	var sc := PackedFloat32Array()
	var tn := PackedFloat32Array()
	var pr := PackedFloat32Array()
	var br := PackedFloat32Array()
	
	b.zone(&"rock")
	b.add(K.FLAT, 900.0)
	pr.append_array([3.0, b.x + 500.0, 240.0, 1.00, 0.0, 0.0])
	pr.append_array([15.0, b.x + 1500.0, 0.0, 1.40, 0.0, 0.0])
	pr.append_array([15.0, b.x + 4800.0, 0.0, 1.70, 0.0, 0.0])
	pr.append_array([15.0, b.x + 9000.0, 0.0, 1.50, 0.0, 0.0])
	_cave_course(b, tn, nit, br)
	b.add(K.FLAT, 1200.0)
	
	t.segments = b.segments
	t.zones = b.zones
	var groups := PackedFloat32Array()
	var cx := 1100.0
	while cx < t.finish_x() - 1000.0:
		groups.append(cx)
		cx += 650.0
	t.coin_groups = groups
	t.nitro_xs = nit
	t.shortcuts = sc
	t.tunnels = tn
	t.props = pr
	t.bridges = br
	return t


## Floating islands split by huge gaps: ramp up, fly over the clouds and land on the next island. Light wind, lighter gravity.
static func sky_islands() -> TrackData:
	var t := TrackData.new()
	t.id = &"sky_islands"
	t.required_cc = 400
	t.mountain = 304.0
	t.laps = 2
	t.display_name = "Sky Islands"
	t.description = "Floating islands split by huge gaps: ramp up, fly over the clouds and land on the next island. Light wind, lighter gravity."
	t.difficulty = 5
	t.order = 13
	t.requires_track = &"crystal_caverns"
	t.unlocked_by_default = false
	t.unlock_cost = 5000
	t.reward_coins = 330
	t.par_time = 100.0
	t.biome = &"cielo"
	t.underground = &"stones"
	t.card_image = "res://assets/art/mapas/sky_islands.jpg"
	t.gravity_scale = 0.8
	t.wind = -30.0
	t.sky_top = Color(0.35, 0.65, 0.95)
	t.sky_bottom = Color(0.85, 0.95, 1.0)
	t.far_color = Color(0.6, 0.75, 0.9)
	t.near_color = Color(0.5, 0.65, 0.85)
	t.prop_tint = Color(1.0, 0.95, 0.85)
	t.start_length = 500.0
	t.end_length = 4200.0
	t.checkpoint_spacing = 3800.0
	
	var b := TrackBuilder.new(t.start_length)
	var K := TrackSegment.Kind
	var nit := PackedFloat32Array()
	var sc := PackedFloat32Array()
	var tn := PackedFloat32Array()
	var pr := PackedFloat32Array()
	var br := PackedFloat32Array()
	
	b.zone(&"dirt")
	b.add(K.FLAT, 900.0)
	pr.append_array([0.0, b.x + 300.0, 0.0, 1.20, 0.0, 0.0])
	pr.append_array([2.0, b.x + 0.0, 800.0, 1.00, 2000.0, 0.0])
	# Todos los niveles: primera isla y dos saltos al vacio, cada isla mas alta.
	b.add(K.HILL, 700.0, 100.0)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 500.0, 200.0)
	b.add(K.VALLEY, 980.0, 700.0)
	b.add(K.FLAT, 700.0)
	pr.append_array([0.0, b.x + 100.0, 0.0, 1.20, 0.0, 0.0])
	pr.append_array([12.0, b.x + 1200.0, 0.0, 0.65, 0.0, 0.0])
	pr.append_array([13.0, b.x + 3200.0, 0.0, 0.8, 0.0, 0.0])
	b.add(K.FLAT, 700.0)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 520.0, 230.0)
	b.add(K.VALLEY, 1020.0, 760.0)
	b.add(K.FLAT, 800.0)
	b.add(K.ROLLERS, 900.0, 14.0, 4)
	# A2: puente de cuerdas entre islas y rampa de madera.
	b.add(K.FLAT, 300.0, 0.0, 1, 1)
	br.append_array([b.x, 1390.0, 1.0])
	b.add(K.VALLEY, 1390.0, 760.0, 1, 1)
	b.add(K.FLAT, 600.0, 0.0, 1, 1)
	nit.append(b.x - 260.0)
	b.add(K.WOOD, 600.0, 280.0, 1, 1)
	b.add(K.VALLEY, 1020.0, 780.0, 1, 1)
	b.add(K.FLAT, 700.0, 0.0, 1, 1)
	# B1: rieles flotantes.
	nit.append(b.x - 120.0)
	b.add(K.COASTER, 2600.0, 200.0, 3, 2)
	b.add(K.FLAT, 600.0, 0.0, 1, 2)
	# Gran montana en espiral: sube, da la vuelta por la cima y baja por el otro lado.
	nit.append(b.x - 120.0)
	b.add(K.SLOPE, 2400.0, 900.0, 1, 2)
	b.add(K.HILL, 700.0, 240.0, 1, 2)
	b.add(K.SLOPE, 1400.0, -420.0, 1, 2)
	b.add(K.SLOPE, 1200.0, 380.0, 1, 2)
	b.add(K.HILL, 600.0, 200.0, 1, 2)
	b.add(K.SLOPE, 2800.0, -860.0, 1, 2)
	b.add(K.FLAT, 1400.0, 0.0, 1, 2)
	# B2: pared curva y salto largo.
	nit.append(b.x - 260.0)
	b.add(K.WALL, 560.0, 330.0, 1, 3)
	b.add(K.DROP, 1000.0, -330.0, 1, 3)
	b.add(K.FLAT, 500.0, 0.0, 1, 3)
	nit.append(b.x - 260.0)
	b.add(K.RAMP, 580.0, 280.0, 1, 3)
	b.add(K.VALLEY, 940.0, 800.0, 1, 3)
	b.add(K.FLAT, 700.0, 0.0, 1, 3)
	# C1: salto enorme entre las dos islas finales.
	nit.append(b.x - 260.0)
	b.add(K.WOOD, 700.0, 320.0, 1, 4)
	b.add(K.VALLEY, 1230.0, 860.0, 1, 4)
	b.add(K.DROP, 1000.0, -320.0, 1, 4)
	b.add(K.FLAT, 1000.0)
	
	t.segments = b.segments
	t.zones = b.zones
	var groups := PackedFloat32Array()
	var cx := 1100.0
	while cx < t.finish_x() - 1000.0:
		groups.append(cx)
		cx += 650.0
	t.coin_groups = groups
	t.nitro_xs = nit
	t.shortcuts = sc
	t.tunnels = tn
	t.props = pr
	t.bridges = br
	return t


## Ayuda para encadenar segmentos llevando la cuenta de la x acumulada.
class TrackBuilder:
	var segments: Array[TrackSegment] = []
	var zones: Array[SurfaceZone] = []
	var x: float

	func _init(start_x: float) -> void:
		x = start_x

	func add(kind: TrackSegment.Kind, length: float, amount: float = 0.0, count: int = 1, min_level: int = 0) -> void:
		segments.append(TrackSegment.make(kind, length, amount, count, min_level))
		x += length

	func zone(terrain: StringName) -> void:
		zones.append(SurfaceZone.make(x if not zones.is_empty() else 0.0, terrain))
