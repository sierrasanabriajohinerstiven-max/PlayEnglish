class_name TrackManager
extends Node2D
## Construye una pista a partir de TrackData: terreno (colisión + dibujo),
## checkpoints, salida y meta. También responde consultas de geometría
## (altura del suelo, puntos de reaparición, progreso) usadas por la carrera.

signal checkpoint_reached(index: int, chassis: Chassis)
signal finish_crossed(chassis: Chassis)
signal coin_collected(index: int)

const CHUNK_LENGTH := 1600.0
const SPAWN_X := TrackGeometry.SPAWN_X
const WALL_HEIGHT := 4000.0

var track: TrackData
var terrains: Dictionary = {}
var geometry: TrackGeometry
var points: PackedVector2Array = PackedVector2Array()
var checkpoints: Array[Checkpoint] = []
var finish_line: FinishLine
var start_gate: FinishLine
var coins: Array[CoinPickup] = []
var with_visual: bool = true


## Construye la pista. `p_terrains` es { id: TerrainData }.
func build(p_track: TrackData, p_terrains: Dictionary, p_with_visual: bool = true) -> void:
	track = p_track
	terrains = p_terrains
	with_visual = p_with_visual
	geometry = TrackGeometry.build(track, terrains)
	points = geometry.points
	_build_chunks()
	_build_walls()
	_build_checkpoints()
	_build_start_and_finish()
	_build_coins()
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
	var positions := geometry.coins
	for i in positions.size():
		var coin := CoinPickup.new()
		coin.name = "Coin%d" % i
		add_child(coin)
		coin.build(i, positions[i])
		coin.collected.connect(func(idx: int) -> void: coin_collected.emit(idx))
		coins.append(coin)


func _terrain_for_x(x: float) -> TerrainData:
	var id: StringName = &"dirt"
	for z in track.zones:
		if x >= z.start_x:
			id = z.terrain_id
	var t: TerrainData = terrains.get(id)
	if t == null:
		Log.error("Terreno desconocido '%s' en pista '%s'; se usa el primero disponible" % [id, track.id], "TrackManager")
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
		cp.activated.connect(func(idx: int, ch: Chassis) -> void: checkpoint_reached.emit(idx, ch))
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


## Reaparición en el checkpoint `index` (-1 = salida).
func respawn_transform(index: int, ride_height: float) -> Transform2D:
	return geometry.respawn_transform(index, ride_height)


func progress_at(x: float) -> float:
	return geometry.progress_at(x)


## Restablece checkpoints, meta y monedas (reinicio de carrera).
func reset_checkpoints() -> void:
	for cp in checkpoints:
		cp.reset()
	finish_line.reset()
	for c in coins:
		c.reset()
