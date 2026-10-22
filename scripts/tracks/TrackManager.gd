class_name TrackManager
extends Node2D
## Construye una pista a partir de TrackData: terreno (colisión + dibujo),
## checkpoints, salida y meta. También responde consultas de geometría
## (altura del suelo, puntos de reaparición, progreso) usadas por la carrera.

signal checkpoint_reached(index: int, chassis: Chassis)
signal finish_crossed(chassis: Chassis)
signal coin_collected(index: int)
signal nitro_collected(index: int)

const CHUNK_LENGTH := 1600.0
const SPAWN_X := TrackGeometry.SPAWN_X
const WALL_HEIGHT := 4000.0
const BONUS_COIN_BASE := 100000   ## Los índices de monedas y bidones de los atajos empiezan aquí.

var track: TrackData
var terrains: Dictionary = {}
var geometry: TrackGeometry
var points: PackedVector2Array = PackedVector2Array()
var checkpoints: Array[Checkpoint] = []
var finish_line: FinishLine
var start_gate: FinishLine
var coins: Array[CoinPickup] = []
var nitros: Array[NitroPickup] = []
var bonus_coins: Array[CoinPickup] = []    ## Monedas de los atajos: no se usan para las letras.
var shortcuts: Array[UpperRoute] = []
var with_visual: bool = true
const CEILING_MARGIN := 120.0
var tunnel_ranges: Array[Vector2] = []   ## Túneles de este nivel: x inicial y final.
var abysses: Array[Dictionary] = []   ## Huecos mortales: { x0, x1, y } (caer por debajo de y = caída).
var _cp_surface: Dictionary = {}   ## índice de checkpoint → UpperRoute sobre el que se cruzó.


## Construye la pista. `p_terrains` es { id: TerrainData }.
func build(p_track: TrackData, p_terrains: Dictionary, p_with_visual: bool = true) -> void:
	track = p_track
	terrains = p_terrains
	with_visual = p_with_visual
	geometry = TrackGeometry.build(track, terrains)
	TerrainChunk.underground_style = track.underground
	points = geometry.points
	_build_chunks()
	_build_walls()
	_build_checkpoints()
	_build_start_and_finish()
	_build_coins()
	_build_nitros()
	_build_shortcuts()
	_build_bridges()
	_find_abysses()
	_build_spikes()
	_build_wood_ramps()
	_build_tunnels()
	_build_props()
	_build_pools()
	if with_visual:
		var scenery := Scenery.new()
		scenery.name = "Scenery"
		add_child(scenery)
		scenery.build(geometry, track)


func _build_pools() -> void:
	if not with_visual:
		return
	for pool in geometry.pools:
		var wp := WaterPool.new()
		wp.name = "Pool%d" % int(pool.x0)
		add_child(wp)
		wp.build(pool.x0, pool.x1, pool.y, points, track.water_color)


func _build_coins() -> void:
	# Sin monedas en el camino: solo hay letras y bidones de nitro. Las posiciones se siguen calculando para las letras.
	return
	var positions := geometry.coins
	for i in positions.size():
		var coin := CoinPickup.new()
		coin.name = "Coin%d" % i
		add_child(coin)
		coin.build(i, positions[i])
		coin.collected.connect(func(idx: int) -> void: coin_collected.emit(idx))
		coins.append(coin)


func _build_nitros() -> void:
	var positions := geometry.nitros
	for i in positions.size():
		var n := NitroPickup.new()
		n.name = "Nitro%d" % i
		add_child(n)
		n.build(i, positions[i])
		n.collected.connect(func(idx: int) -> void: nitro_collected.emit(idx))
		nitros.append(n)


## Decorado animado (molinos, rueda de la fortuna, aviones, trineo, fantasmas) detrás de la moto.
func _build_props() -> void:
	if not with_visual:
		return
	var i := 0
	while i + 5 < track.props.size():
		var kind := int(track.props[i])
		var x := track.props[i + 1]
		var up := track.props[i + 2]
		var sc := track.props[i + 3]
		var patrol := track.props[i + 4]
		var min_level := int(track.props[i + 5])
		i += 6
		if min_level > TrackData.active_level:
			continue
		if kind >= 10:
			var lm := Landmark.new()
			lm.name = "Landmark%d_%d" % [kind, int(x)]
			add_child(lm)
			lm.build(kind, Vector2(x, TrackProfile.height_at(points, x) - up), sc, track.prop_tint)
			continue
		var p := WorldProp.new()
		p.name = "Prop%d_%d" % [kind, int(x)]
		p.patrol = patrol
		add_child(p)
		p.build(kind, Vector2(x, TrackProfile.height_at(points, x) - up), sc, track.prop_tint)


## Túneles de roca sobre los tramos indicados que existen en este nivel.
func _build_tunnels() -> void:
	tunnel_ranges.clear()
	var i := 0
	while i + 2 < track.tunnels.size():
		var x0 := track.tunnels[i]
		var x1 := track.tunnels[i + 1]
		var min_level := int(track.tunnels[i + 2])
		i += 3
		if min_level > TrackData.active_level:
			continue
		tunnel_ranges.append(Vector2(x0, x1))
		if not with_visual:
			continue
		var tn := TunnelPass.new()
		tn.style = track.underground
		tn.name = "Tunnel%d" % int(x0)
		add_child(tn)
		var ground_terrain := _terrain_for_x(x0)
		tn.build(points, x0, x1, ground_terrain.color_fill, ground_terrain.color_top)


## Puentes de cuerdas sobre cañones: plataforma a la altura del borde, con monedas encima.
func _build_bridges() -> void:
	var i := 0
	while i + 2 < track.bridges.size():
		var x0 := track.bridges[i]
		var length := track.bridges[i + 1]
		var min_level := int(track.bridges[i + 2])
		i += 3
		if min_level > TrackData.active_level:
			continue
		var y := TrackProfile.height_at(points, x0 - 5.0)
		var br := UpperRoute.new()
		br.name = "Bridge%d" % int(x0)
		br.rope = true
		add_child(br)
		br.build(x0, x0 + length, y, points, with_visual)
		shortcuts.append(br)
		var n := maxi(int(length / 160.0), 3)
		for k in n:
			var coin := CoinPickup.new()
			coin.name = "BridgeCoin%d_%d" % [int(x0), k]
			add_child(coin)
			coin.build(BONUS_COIN_BASE + bonus_coins.size(), Vector2(x0 + (float(k) + 0.5) * length / float(n), y - 80.0))
			coin.collected.connect(func(idx: int) -> void: coin_collected.emit(idx))
			bonus_coins.append(coin)


## Huecos mortales: cada VALLEY profundo que existe en este nivel. Por debajo de su fondo medio se cuenta como caída.
func _find_abysses() -> void:
	abysses.clear()
	var x := track.start_length
	for seg in track.segments:
		if seg.kind == TrackSegment.Kind.VALLEY and seg.amount >= 500.0 and seg.min_level <= TrackData.active_level:
			var rim := TrackProfile.height_at(points, x - 5.0)
			abysses.append({"x0": x, "x1": x + seg.length, "y": rim + seg.amount * 0.55, "rim": rim, "depth": seg.amount})
		x += seg.length


## Dentro de un túnel, pegado al techo (el techo mata).
func is_hitting_ceiling(p: Vector2) -> bool:
	for r in tunnel_ranges:
		if p.x > r.x and p.x < r.y and TunnelPass.headroom(points, p.x, r.x, r.y) > 200.0:
			return p.y < TunnelPass.ceiling_y(points, p.x, r.x, r.y) + CEILING_MARGIN
	return false


## Cuchillas en el fondo de cada hueco mortal (solo dibujo; el servidor no las necesita).
func _build_spikes() -> void:
	if not with_visual:
		return
	for a in abysses:
		var field := SpikeField.new()
		field.name = "Spikes%d" % int(a.x0)
		add_child(field)
		field.build(points, a.x0, a.x1, a.rim, a.depth)


## ¿La moto ha caído sobre las cuchillas? Zona del hueco donde el suelo ya es profundo y la moto roza el fondo.
func is_on_spikes(p: Vector2) -> bool:
	for a in abysses:
		if p.x > a.x0 and p.x < a.x1:
			var gy := TrackProfile.height_at(points, p.x)
			if gy >= a.rim + a.depth * SpikeField.MIN_DEPTH_FRACTION and p.y > gy - 52.0:
				return true
	return false


func is_in_abyss(p: Vector2) -> bool:
	for a in abysses:
		if p.x > a.x0 and p.x < a.x1 and p.y > a.y:
			return true
	return false


## Rampas de madera y montañas rusas: estructura dibujada sobre las piezas WOOD y COASTER que existen en este nivel.
func _build_wood_ramps() -> void:
	if not with_visual:
		return
	var x := track.start_length
	for seg in track.segments:
		var structure := seg.kind == TrackSegment.Kind.WOOD or seg.kind == TrackSegment.Kind.COASTER or seg.kind == TrackSegment.Kind.WALL
		if structure and seg.min_level <= TrackData.active_level:
			var ramp := WoodRamp.new()
			ramp.name = "Structure%d" % int(x)
			ramp.coaster = seg.kind == TrackSegment.Kind.COASTER
			ramp.style = WoodRamp.style_for(track.biome)
			add_child(ramp)
			ramp.build(points, x, x + seg.length)
		x += seg.length


## Atajos elevados: reja a la que se llega saltando, con monedas y un bidón de nitro encima.
func _build_shortcuts() -> void:
	var i := 0
	while i + 3 < track.shortcuts.size():
		var lip_x := track.shortcuts[i]
		var length := track.shortcuts[i + 1]
		var drop := track.shortcuts[i + 2]
		var min_level := int(track.shortcuts[i + 3])
		i += 4
		if min_level > TrackData.active_level:
			continue
		var x0 := lip_x + track.shortcut_gap
		var x1 := x0 + length
		var y := TrackProfile.height_at(points, lip_x) + drop
		var sc := UpperRoute.new()
		sc.name = "Shortcut%d" % shortcuts.size()
		add_child(sc)
		sc.build(x0, x1, y, points, with_visual)
		shortcuts.append(sc)
		var n := maxi(int(length / 70.0), 3)
		for k in n:
			var coin := CoinPickup.new()
			coin.name = "ShortcutCoin%d_%d" % [shortcuts.size(), k]
			add_child(coin)
			coin.build(BONUS_COIN_BASE + bonus_coins.size(), Vector2(x0 + (float(k) + 0.5) * length / float(n), y - 70.0))
			coin.collected.connect(func(idx: int) -> void: coin_collected.emit(idx))
			bonus_coins.append(coin)
		var nitro := NitroPickup.new()
		nitro.name = "ShortcutNitro%d" % shortcuts.size()
		add_child(nitro)
		nitro.build(BONUS_COIN_BASE + nitros.size(), Vector2((x0 + x1) * 0.5, y - 100.0))
		nitro.collected.connect(func(idx: int) -> void: nitro_collected.emit(idx))
		nitros.append(nitro)


func _terrain_for_x(x: float) -> TerrainData:
	var id: StringName = &"dirt"
	for z in track.zones:
		if x >= z.start_x:
			id = z.terrain_id
	var t: TerrainData = terrains.get(id)
	if t == null:
		Log.error("Unknown terrain '%s' in track '%s'; using the first available" % [id, track.id], "TrackManager")
		t = terrains.values()[0] if not terrains.is_empty() else TerrainData.new()
	return t


var _fill_bottom: float = 0.0


func _build_chunks() -> void:
	_fill_bottom = points[0].y
	for p in points:
		_fill_bottom = maxf(_fill_bottom, p.y)
	_fill_bottom += TerrainChunk.FILL_DEPTH
	# Cortes: cada zona de superficie y como máximo cada CHUNK_LENGTH px.
	var zone_starts: Array[float] = []
	for z in track.zones:
		if z.start_x > points[0].x:
			zone_starts.append(z.start_x)
	zone_starts.sort()
	var cuts: Array[int] = [0]
	var last_x := points[0].x
	var next_zone := 0
	for i in range(1, points.size() - 1):
		var x := points[i].x
		var zone_change := false
		while next_zone < zone_starts.size() and zone_starts[next_zone] <= x:
			zone_change = true
			next_zone += 1
		if zone_change or x - last_x >= CHUNK_LENGTH:
			cuts.append(i)
			last_x = x
	cuts.append(points.size() - 1)

	var prev_terrain: TerrainData = null
	var chunk_terrains: Array[TerrainData] = []
	for c in range(cuts.size() - 1):
		var s0 := points[cuts[c]].x
		var s1 := points[cuts[c + 1]].x
		chunk_terrains.append(_terrain_for_x((s0 + s1) * 0.5))
	for c in range(cuts.size() - 1):
		var slice := points.slice(cuts[c], cuts[c + 1] + 1)
		var mid_x := (slice[0].x + slice[slice.size() - 1].x) * 0.5
		var chunk := TerrainChunk.new()
		chunk.name = "Chunk%02d" % c
		add_child(chunk)
		var terrain_here := chunk_terrains[c]
		var next_differs := c + 1 < chunk_terrains.size() and chunk_terrains[c + 1].id != terrain_here.id
		chunk.build(slice, terrain_here, with_visual, _fill_bottom, prev_terrain if (prev_terrain != null and prev_terrain.id != terrain_here.id) else null, next_differs)
		prev_terrain = terrain_here


func _build_walls() -> void:
	var wall := StaticBody2D.new()
	wall.name = "Walls"
	wall.collision_layer = PhysLayers.TERRAIN
	wall.collision_mask = 0
	wall.set_meta(&"terrain_id", &"dirt")
	var left_x := points[0].x
	var right_x := points[points.size() - 1].x
	for x in [left_x, right_x]:
		var shape := SegmentShape2D.new()
		shape.a = Vector2(x, points[0].y - WALL_HEIGHT)
		shape.b = Vector2(x, points[0].y + WALL_HEIGHT)
		var cs := CollisionShape2D.new()
		cs.shape = shape
		wall.add_child(cs)
	add_child(wall)


func _build_checkpoints() -> void:
	for i in geometry.checkpoint_xs.size():
		var x := geometry.checkpoint_xs[i]
		var cp := Checkpoint.new()
		cp.name = "Checkpoint%d" % i
		add_child(cp)
		cp.build(i, Vector2(x, ground_y_at(x)))
		cp.activated.connect(func(idx: int, ch: Chassis) -> void:
			_remember_surface(idx, ch)
			checkpoint_reached.emit(idx, ch))
		checkpoints.append(cp)


func _build_start_and_finish() -> void:
	var fx := track.finish_x()
	finish_line = FinishLine.new()
	finish_line.name = "FinishLine"
	add_child(finish_line)
	finish_line.build(Vector2(fx, ground_y_at(fx)), false)
	finish_line.crossed.connect(func(ch: Chassis) -> void: finish_crossed.emit(ch))

	start_gate = FinishLine.new()
	start_gate.name = "StartGate"
	add_child(start_gate)
	var sx := track.start_length * 0.5 + 60.0
	start_gate.build(Vector2(sx, ground_y_at(sx)), true)
	for i in track.lap_marks.size():
		var gate := FinishLine.new()
		gate.name = "LapGate%d" % (i + 2)
		add_child(gate)
		var gx := track.lap_marks[i]
		gate.build(Vector2(gx, ground_y_at(gx)), true)
		gate.label = "LAP %d" % (i + 2)


## Suelo bajo (x, y): [y de la superficie, normal hacia arriba, id de superficie].
## `from_y` es la altura de la parte baja del cuerpo en el paso anterior: los puentes solo se pisan desde arriba.
func surface_at(x: float, from_y: float) -> Array:
	var s := TrackProfile.smooth_at(points, x)
	var y := s.x
	var slope := s.y
	for sc in shortcuts:
		var br: UpperRoute = sc
		if x >= br.x0 and x <= br.x1 + UpperRoute.EXIT_RUN:
			var top := br.top_y
			var dslope := 0.0
			if x > br.x1:
				var end_g := TrackProfile.height_at(points, br.x1 + UpperRoute.EXIT_RUN)
				var u := (x - br.x1) / UpperRoute.EXIT_RUN
				top = lerpf(br.top_y, end_g, u)
				dslope = (end_g - br.top_y) / UpperRoute.EXIT_RUN
			if from_y <= top + 24.0 and top < y:
				y = top
				slope = dslope
	var n := Vector2(slope, -1.0).normalized()
	return [y, n, _terrain_id_at(x)]


func _terrain_id_at(x: float) -> StringName:
	var id: StringName = &"dirt"
	for z in track.zones:
		if x >= z.start_x:
			id = z.terrain_id
	return id


func ground_y_at(x: float) -> float:
	return geometry.ground_y_at(x)


func start_x() -> float:
	return SPAWN_X


func finish_x() -> float:
	return geometry.finish_x


func ground_transform_at(x: float, ride_height: float) -> Transform2D:
	return geometry.ground_transform_at(x, ride_height)


func spawn_transform(ride_height: float) -> Transform2D:
	return geometry.spawn_transform(ride_height)


## Si la moto cruza el checkpoint sobre un puente (atajo elevado), se anota su altura para reaparecer ahí y no abajo.
func _remember_surface(index: int, ch: Chassis) -> void:
	_cp_surface.erase(index)
	var x := ch.global_position.x
	for sc in shortcuts:
		var near_top := ch.global_position.y < sc.top_y + 40.0 and ch.global_position.y > sc.top_y - 260.0
		if x >= sc.x0 and x <= sc.x1 and near_top:
			_cp_surface[index] = sc


## Reaparición en el checkpoint `index` (-1 = salida). Sobre el puente si el checkpoint se cruzó por arriba.
func respawn_transform(index: int, ride_height: float) -> Transform2D:
	var xf := geometry.respawn_transform(index, ride_height)
	if _cp_surface.has(index):
		var sc: UpperRoute = _cp_surface[index]
		var x := xf.origin.x
		if x >= sc.x0 + 40.0 and x <= sc.x1 - 40.0:
			var ground := ground_y_at(x)
			xf = Transform2D(0.0, Vector2(x, xf.origin.y + (sc.top_y - ground)))
	return xf


func progress_at(x: float) -> float:
	return geometry.progress_at(x)


## Restablece checkpoints, meta y monedas (reinicio de carrera).
func reset_checkpoints() -> void:
	_cp_surface.clear()
	for cp in checkpoints:
		cp.reset()
	finish_line.reset()
	for c in coins:
		c.reset()
	for n in nitros:
		n.reset()
	for c in bonus_coins:
		c.reset()
