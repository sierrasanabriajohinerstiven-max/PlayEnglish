class_name ContentDefs
extends RefCounted
## Fuente de los recursos .tres iniciales (motos, terrenos, pistas).
## `tools/generate_content.gd` los vuelca a data/. Después se pueden editar
## directamente en el inspector de Godot; este archivo solo sirve para
## regenerarlos desde cero.


static func terrains() -> Array[TerrainData]:
	var out: Array[TerrainData] = []
	out.append(_terrain(&"dirt", "Tierra", 0.92, 0.10, 1.0, 0.0, 0.0,
		Color(0.80, 0.37, 0.22), Color(0.56, 0.23, 0.15), Color(0.86, 0.56, 0.40, 0.6)))
	out.append(_terrain(&"mud", "Barro", 0.55, 0.55, 0.75, 0.0, 0.0,
		Color(0.40, 0.27, 0.17), Color(0.29, 0.19, 0.13), Color(0.40, 0.28, 0.18, 0.7)))
	out.append(_terrain(&"rock", "Piedra", 0.85, 0.15, 1.0, 4.0, 0.05,
		Color(0.62, 0.58, 0.58), Color(0.42, 0.38, 0.40), Color(0.70, 0.68, 0.68, 0.5)))
	out.append(_terrain(&"sand", "Arena", 0.50, 0.70, 0.80, 2.0, 0.0,
		Color(0.93, 0.78, 0.46), Color(0.82, 0.62, 0.34), Color(0.95, 0.84, 0.55, 0.7)))
	out.append(_terrain(&"ice", "Hielo", 0.07, 0.02, 1.0, 0.0, 0.0,
		Color(0.80, 0.93, 0.98), Color(0.55, 0.75, 0.88), Color(0.9, 0.97, 1.0, 0.5)))
	return out


static func _terrain(id: StringName, name: String, grip: float, rr: float, eff: float,
		rough: float, bounce: float, top: Color, fill: Color, dust: Color) -> TerrainData:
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
	return t


static func vehicles() -> Array[VehicleData]:
	var out: Array[VehicleData] = []
	var rookie := _vehicle(&"rookie", "Rookie", "Equilibrada. Perfecta para aprender.", 0, true)
	rookie.color_primary = Color(0.90, 0.25, 0.15)
	rookie.color_rider = Color(0.20, 0.45, 0.85)
	out.append(rookie)

	var storm := _vehicle(&"storm", "Storm", "Velocidad punta altísima, pero nerviosa.", 1800, false)
	storm.max_speed = 1250.0
	storm.torque = 105000.0
	storm.acceleration = 0.45
	storm.weight = 9.5
	storm.grip = 0.95
	storm.susp_stiffness = 340.0
	storm.stability = 0.35
	storm.color_primary = Color(0.25, 0.45, 0.95)
	storm.color_rider = Color(0.95, 0.85, 0.2)
	out.append(storm)

	var falcon := _vehicle(&"falcon", "Falcon", "Arranca como un rayo. Cuidado con el caballito.", 1400, false)
	falcon.torque = 135000.0
	falcon.acceleration = 0.85
	falcon.weight = 8.5
	falcon.stability = 0.3
	falcon.air_control = 15.0
	falcon.color_primary = Color(0.98, 0.72, 0.1)
	falcon.color_rider = Color(0.15, 0.15, 0.2)
	out.append(falcon)

	var titan := _vehicle(&"titan", "Titan", "Pesada y estable. Aterriza como una roca.", 3200, false)
	titan.max_speed = 900.0
	titan.torque = 145000.0
	titan.acceleration = 0.35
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
	titan.color_primary = Color(0.25, 0.3, 0.32)
	titan.color_rider = Color(0.85, 0.3, 0.2)
	out.append(titan)

	var ranger := _vehicle(&"ranger", "Ranger", "Agarre y recorrido para terrenos difíciles.", 2400, false)
	ranger.max_speed = 920.0
	ranger.torque = 126000.0
	ranger.weight = 11.0
	ranger.grip = 1.3
	ranger.susp_stiffness = 280.0
	ranger.susp_compression = 45.0
	ranger.susp_rebound = 70.0
	ranger.susp_travel = 60.0
	ranger.stability = 0.65
	ranger.air_control = 12.0
	ranger.color_primary = Color(0.25, 0.6, 0.35)
	ranger.color_rider = Color(0.9, 0.55, 0.15)
	out.append(ranger)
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
	out.append(_upgrade(&"engine", "Motor", "Más torque y velocidad máxima.", 0,
		[250, 500, 850, 1300, 1900], {&"engine_torque": 0.07, &"max_speed": 0.035}, {}))
	out.append(_upgrade(&"suspension", "Suspensión", "Más recorrido y amortiguación para aterrizar mejor.", 1,
		[200, 400, 700, 1100, 1600],
		{&"susp_travel": 0.04, &"susp_stiffness": 0.05, &"susp_compression": 0.06, &"susp_rebound": 0.05}, {}))
	out.append(_upgrade(&"tires", "Neumáticos", "Más agarre en cualquier superficie.", 2,
		[200, 400, 700, 1100, 1600], {&"tire_grip": 0.04}, {}))
	out.append(_upgrade(&"chassis", "Chasis", "Más ligero y con mejores frenos.", 3,
		[300, 600, 1000, 1500, 2200], {&"chassis_mass": -0.03, &"brake_torque": 0.05}, {}))
	out.append(_upgrade(&"traction", "Agarre", "Menos pérdida de potencia en barro y arena.", 4,
		[250, 500, 850, 1300, 1900], {}, {&"loose_traction": 0.08}))
	out.append(_upgrade(&"stability", "Estabilidad", "Menos vuelcos: centro de gravedad más bajo.", 5,
		[200, 400, 700, 1100, 1600], {}, {&"stability": 0.06}))
	out.append(_upgrade(&"control", "Control", "Inclinación más rápida en el aire y en el suelo.", 6,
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
	return [valle_rojo(), practica(), parque_saltos()]


## Pista 1. Calienta con colinas, sigue con saltos, barro, roca, arena y un salto final.
static func valle_rojo() -> TrackData:
	var t := TrackData.new()
	t.id = &"valle_rojo"
	t.display_name = "Valle Rojo"
	t.description = "Colinas rojizas, saltos y tres tipos de terreno. La pista de iniciación."
	t.difficulty = 1
	t.unlock_cost = 0
	t.unlocked_by_default = true
	t.reward_coins = 150
	t.par_time = 105.0
	t.start_length = 500.0
	t.end_length = 4200.0   # tramo largo tras la meta: la moto sigue rodando y frena sola, sin muro cercano
	t.checkpoint_spacing = 5000.0

	var b := TrackBuilder.new(t.start_length)
	var K := TrackSegment.Kind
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
	# B. Primer salto.
	b.add(K.RAMP, 400.0, 100.0)
	b.add(K.DROP, 600.0, -230.0)
	b.add(K.FLAT, 500.0)
	b.add(K.HILL, 900.0, 85.0)
	b.add(K.ROLLERS, 1000.0, 12.0, 4)
	b.add(K.FLAT, 300.0)
	# C. Gran subida.
	b.add(K.SLOPE, 1600.0, 300.0)
	b.add(K.HILL, 1100.0, 110.0)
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
	b.add(K.RAMP, 450.0, 120.0)
	b.add(K.DROP, 650.0, -250.0)
	b.add(K.FLAT, 600.0)
	b.add(K.RAMP, 400.0, 110.0)
	b.add(K.DROP, 600.0, -210.0)
	b.add(K.FLAT, 700.0)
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
	b.add(K.RAMP, 480.0, 150.0)
	b.add(K.DROP, 900.0, -320.0)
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
	return t


## Pista corta para aprender: acelerar, frenar, saltos para piruetas y letras.
static func practica() -> TrackData:
	var t := TrackData.new()
	t.id = &"practica"
	t.display_name = "Práctica"
	t.description = "Pista corta para aprender los controles, las piruetas y las letras."
	t.difficulty = 1
	t.unlock_cost = 0
	t.unlocked_by_default = true
	t.reward_coins = 0
	t.par_time = 75.0
	t.start_length = 500.0
	t.end_length = 1500.0
	t.checkpoint_spacing = 5000.0

	var b := TrackBuilder.new(t.start_length)
	var K := TrackSegment.Kind
	b.zone(&"dirt")
	b.add(K.FLAT, 1000.0)
	b.add(K.SLOPE, 800.0, 120.0)
	b.add(K.SLOPE, 800.0, -120.0)
	b.add(K.FLAT, 600.0)
	b.add(K.RAMP, 450.0, 130.0)
	b.add(K.DROP, 700.0, -230.0)
	b.add(K.FLAT, 700.0)
	b.add(K.RAMP, 450.0, 130.0)
	b.add(K.DROP, 700.0, -230.0)
	b.add(K.FLAT, 600.0)
	b.add(K.ROLLERS, 1000.0, 12.0, 4)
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
	return t


## Pista de acrobacias: rampas chicas, medianas, dobles, con hoyo y un gran salto.
static func parque_saltos() -> TrackData:
	var t := TrackData.new()
	t.id = &"parque_saltos"
	t.display_name = "Parque de Saltos"
	t.description = "Rampas para hacer piruetas: chicas, medianas, dobles, con hoyo y un gran salto final."
	t.difficulty = 2
	t.unlock_cost = 0
	t.unlocked_by_default = true
	t.reward_coins = 180
	t.par_time = 45.0
	t.start_length = 500.0
	t.end_length = 4200.0
	t.checkpoint_spacing = 5000.0

	var b := TrackBuilder.new(t.start_length)
	var K := TrackSegment.Kind
	b.zone(&"dirt")
	b.add(K.FLAT, 900.0)
	# Rampa chica para calentar.
	b.add(K.RAMP, 420.0, 90.0)
	b.add(K.DROP, 650.0, -90.0)
	b.add(K.FLAT, 600.0)
	# Rampa mediana.
	b.add(K.RAMP, 450.0, 120.0)
	b.add(K.DROP, 750.0, -120.0)
	b.add(K.FLAT, 600.0)
	# Salto con hoyo: hay que cruzarlo en el aire.
	b.add(K.RAMP, 450.0, 130.0)
	b.add(K.VALLEY, 700.0, 160.0)
	b.add(K.DROP, 650.0, -130.0)
	b.add(K.FLAT, 700.0)
	# Doble salto.
	b.add(K.RAMP, 400.0, 100.0)
	b.add(K.DROP, 500.0, -100.0)
	b.add(K.RAMP, 400.0, 100.0)
	b.add(K.DROP, 650.0, -100.0)
	b.add(K.FLAT, 800.0)
	# Lomas para tomar velocidad y otra rampa mediana.
	b.add(K.ROLLERS, 1200.0, 14.0, 4)
	b.add(K.RAMP, 450.0, 125.0)
	b.add(K.DROP, 750.0, -125.0)
	b.add(K.FLAT, 700.0)
	# Gran salto final.
	b.add(K.FLAT, 1200.0)
	b.add(K.RAMP, 520.0, 170.0)
	b.add(K.VALLEY, 400.0, 150.0)
	b.add(K.DROP, 900.0, -170.0)
	b.add(K.FLAT, 900.0)

	t.segments = b.segments
	t.zones = b.zones
	var groups := PackedFloat32Array()
	var cx := 1100.0
	while cx < t.finish_x() - 1000.0:
		groups.append(cx)
		cx += 600.0
	t.coin_groups = groups
	return t


## Ayuda para encadenar segmentos llevando la cuenta de la x acumulada.
class TrackBuilder:
	var segments: Array[TrackSegment] = []
	var zones: Array[SurfaceZone] = []
	var x: float

	func _init(start_x: float) -> void:
		x = start_x

	func add(kind: TrackSegment.Kind, length: float, amount: float = 0.0, count: int = 1) -> void:
		segments.append(TrackSegment.make(kind, length, amount, count))
		x += length

	func zone(terrain: StringName) -> void:
		zones.append(SurfaceZone.make(x if not zones.is_empty() else 0.0, terrain))
