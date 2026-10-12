class_name TrackGeometry
extends RefCounted
## Geometría de una pista SIN escenas: perfil del suelo, posición de checkpoints,
## meta y monedas. La usan por igual el cliente (TrackManager, para construir lo
## visible) y el servidor dedicado (para validar), así ambos ven la misma pista.

const SPAWN_X := 260.0
const RESPAWN_LIFT := 6.0       ## Margen sobre el suelo al reaparecer (px).
const RESPAWN_BACK := 60.0      ## Distancia detrás del checkpoint donde se reaparece.

var track: TrackData
var points: PackedVector2Array = PackedVector2Array()
var checkpoint_xs: PackedFloat32Array = PackedFloat32Array()
var finish_x: float = 0.0
var coins: PackedVector2Array = PackedVector2Array()
var nitros: PackedVector2Array = PackedVector2Array()
## Charcos: { x0, x1, y } (y = nivel de la superficie del agua).
var pools: Array[Dictionary] = []


static func build(p_track: TrackData, terrains: Dictionary) -> TrackGeometry:
	var g := TrackGeometry.new()
	g.track = p_track
	g.points = TrackProfile.build(p_track, terrains)
	g.finish_x = p_track.finish_x()
	var x := p_track.start_length + p_track.checkpoint_spacing
	while x < g.finish_x - p_track.checkpoint_spacing * 0.4:
		g.checkpoint_xs.append(g._clear_of_chasm(x))
		x += p_track.checkpoint_spacing
	g.coins = TrackProfile.coin_positions(p_track, g.points)
	g.nitros = TrackProfile.nitro_positions(p_track, g.points)
	g._find_pools()
	return g


## Un checkpoint no puede quedar sobre un cañón ni en su rampa: se pasa antes, con pista para tomar carrerilla.
func _clear_of_chasm(x: float) -> float:
	for _i in 4:
		var sx := track.start_length
		var moved := false
		for seg in track.segments:
			if seg.kind == TrackSegment.Kind.VALLEY and seg.amount >= 500.0 and x > sx - 2600.0 and x < sx + seg.length + 200.0:
				x = sx - 2600.0
				moved = true
				break
			sx += seg.length
		if not moved:
			break
	return x


func _find_pools() -> void:
	var x := track.start_length
	for seg in track.segments:
		if seg.kind == TrackSegment.Kind.PUDDLE:
			pools.append({"x0": x, "x1": x + seg.length, "y": ground_y_at(x)})
		x += seg.length


## Cuánto de una rueda (centro `pos`, radio `radius`) está bajo el agua, en px (0 = seca).
func water_submerge(pos: Vector2, radius: float) -> float:
	for pool in pools:
		if pos.x >= pool.x0 and pos.x <= pool.x1:
			return clampf(pos.y + radius - float(pool.y), 0.0, radius * 2.0)
	return 0.0


func checkpoint_count() -> int:
	return checkpoint_xs.size()


func ground_y_at(x: float) -> float:
	return TrackProfile.height_at(points, x)


## Transform del chasis apoyado sobre el suelo en x, alineado con la pendiente.
func ground_transform_at(x: float, ride_height: float) -> Transform2D:
	var angle := TrackProfile.slope_angle_at(points, x)
	var ground := Vector2(x, ground_y_at(x))
	var up := Vector2.UP.rotated(angle)
	return Transform2D(angle, ground + up * (ride_height + RESPAWN_LIFT))


func spawn_transform(ride_height: float) -> Transform2D:
	return ground_transform_at(SPAWN_X, ride_height)


## Reaparición en el checkpoint `index` (-1 = salida).
func respawn_transform(index: int, ride_height: float) -> Transform2D:
	if index < 0 or index >= checkpoint_xs.size():
		return spawn_transform(ride_height)
	return ground_transform_at(checkpoint_xs[index] - RESPAWN_BACK, ride_height)


## Progreso 0..1 de la pista según x.
func progress_at(x: float) -> float:
	return clampf((x - SPAWN_X) / (finish_x - SPAWN_X), 0.0, 1.0)


## Progreso para clasificar: checkpoints cruzados + fracción hasta el siguiente.
## No depende solo de x: un jugador que reaparece atrás no "pierde" su checkpoint.
func race_progress(last_checkpoint: int, x: float) -> float:
	var lo := SPAWN_X if last_checkpoint < 0 else checkpoint_xs[last_checkpoint]
	var hi := finish_x if last_checkpoint + 1 >= checkpoint_xs.size() else checkpoint_xs[last_checkpoint + 1]
	var frac := clampf((x - lo) / maxf(hi - lo, 1.0), 0.0, 0.999)
	return float(last_checkpoint + 1) + frac
