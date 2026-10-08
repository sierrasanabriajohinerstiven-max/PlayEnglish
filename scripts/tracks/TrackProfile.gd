class_name TrackProfile
extends RefCounted
## Genera el perfil del terreno (lista de puntos) a partir de un TrackData.
## Es función pura y determinista: cliente y servidor obtienen el mismo suelo
## y el servidor puede comprobar alturas sin cargar ninguna escena.

const STEP := 20.0            ## Separación horizontal aproximada entre puntos (px).
const RUN_IN := 800.0         ## Terreno plano antes de x=0 (para que la moto no caiga por detrás).
const ROUGH_BLEND := 80.0     ## Distancia de mezcla de rugosidad entre zonas (px).


## Devuelve puntos (x, y) ordenados por x. Y crece hacia abajo (convención de Godot).
static func build(track: TrackData, terrains: Dictionary = {}) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var x := -RUN_IN
	var y := 0.0
	pts.append(Vector2(x, y))
	x = _append_flat(pts, x, y, RUN_IN + track.start_length)
	for seg in track.segments:
		var res := _append_segment(pts, x, y, seg)
		x = res.x
		y = res.y
	_append_flat(pts, x, y, track.end_length)
	_apply_roughness(pts, track, terrains)
	return pts


static func _append_flat(pts: PackedVector2Array, x: float, y: float, length: float) -> float:
	var n := maxi(1, roundi(length / STEP))
	var dx := length / n
	for i in range(1, n + 1):
		pts.append(Vector2(x + dx * i, y))
	return x + length


## Añade los puntos de un segmento y devuelve el punto final.
static func _append_segment(pts: PackedVector2Array, x0: float, y0: float, seg: TrackSegment) -> Vector2:
	var n := maxi(2, roundi(seg.length / STEP))
	var dx := seg.length / n
	var y_end := y0
	for i in range(1, n + 1):
		var t := float(i) / n
		var off := offset_at(seg, t)
		y_end = y0 - off
		pts.append(Vector2(x0 + dx * i, y_end))
	return Vector2(x0 + seg.length, y_end)


## Altura (px, positiva = arriba) del segmento en t∈[0,1] respecto a su inicio.
static func offset_at(seg: TrackSegment, t: float) -> float:
	var seg_len := seg.length
	var amt := seg.amount
	match seg.kind:
		TrackSegment.Kind.FLAT:
			return 0.0
		TrackSegment.Kind.SLOPE:
			return _slope_offset(t * seg_len, seg_len, amt, minf(80.0, seg_len * 0.25))
		TrackSegment.Kind.RAMP:
			return _ramp_offset(t * seg_len, seg_len, amt, minf(60.0, seg_len * 0.4))
		TrackSegment.Kind.HILL:
			return amt * 0.5 * (1.0 - cos(TAU * t))
		TrackSegment.Kind.VALLEY, TrackSegment.Kind.PUDDLE:
			return -amt * 0.5 * (1.0 - cos(TAU * t))
		TrackSegment.Kind.DROP:
			return amt * _smootherstep(t)
		TrackSegment.Kind.BUMPS:
			if t >= 1.0:
				return 0.0
			var u := fposmod(t * seg.count, 1.0)
			return amt * 0.5 * (1.0 - cos(TAU * u))
		TrackSegment.Kind.ROLLERS:
			var env := _smootherstep(clampf(t / 0.12, 0.0, 1.0)) * _smootherstep(clampf((1.0 - t) / 0.12, 0.0, 1.0))
			return amt * sin(TAU * seg.count * t) * env
	return 0.0


## Pendiente constante `m` con transiciones parabólicas de longitud `e` en ambos extremos.
static func _slope_offset(s: float, length: float, rise: float, e: float) -> float:
	var m := rise / (length - e)
	if s <= e:
		return m * s * s / (2.0 * e)
	if s >= length - e:
		var r := length - s
		return m * (length - e) - m * r * r / (2.0 * e)
	return m * e * 0.5 + m * (s - e)


## Como SLOPE pero sin suavizar el final: deja un labio para saltar.
static func _ramp_offset(s: float, length: float, rise: float, e: float) -> float:
	var m := rise / (length - e * 0.5)
	if s <= e:
		return m * s * s / (2.0 * e)
	return m * e * 0.5 + m * (s - e)


static func _smootherstep(t: float) -> float:
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


## Ruido determinista barato (suma de senos) en [-1, 1].
static func rough_noise(x: float) -> float:
	return sin(x * 0.085) * 0.5 + sin(x * 0.21 + 1.3) * 0.3 + sin(x * 0.043 + 0.5) * 0.2


static func _apply_roughness(pts: PackedVector2Array, track: TrackData, terrains: Dictionary) -> void:
	if track.zones.is_empty() or terrains.is_empty():
		return
	for i in pts.size():
		var amp := roughness_at(track, terrains, pts[i].x)
		if amp > 0.0:
			pts[i].y += rough_noise(pts[i].x) * amp


## Rugosidad (px) en x, mezclada suavemente en los límites entre zonas.
static func roughness_at(track: TrackData, terrains: Dictionary, x: float) -> float:
	var zones := track.zones
	if zones.is_empty():
		return 0.0
	var idx := 0
	for i in zones.size():
		if x >= zones[i].start_x:
			idx = i
	var here := _zone_roughness(zones[idx], terrains)
	if idx > 0:
		var d := x - zones[idx].start_x
		if d < ROUGH_BLEND:
			var prev := _zone_roughness(zones[idx - 1], terrains)
			return lerpf(prev, here, _smootherstep(d / ROUGH_BLEND))
	if idx < zones.size() - 1:
		var d2 := zones[idx + 1].start_x - x
		if d2 < ROUGH_BLEND:
			var nxt := _zone_roughness(zones[idx + 1], terrains)
			return lerpf(nxt, here, _smootherstep(d2 / ROUGH_BLEND))
	return here


static func _zone_roughness(zone: SurfaceZone, terrains: Dictionary) -> float:
	var t: TerrainData = terrains.get(zone.terrain_id)
	return t.roughness if t != null else 0.0


## Posiciones mundiales de todas las monedas de la pista, en orden estable
## (el índice identifica cada moneda). Determinista: el servidor la recalcula.
static func coin_positions(track: TrackData, pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for gx in track.coin_groups:
		for i in track.coins_per_group:
			var x := gx + (i - (track.coins_per_group - 1) * 0.5) * track.coin_spacing
			out.append(Vector2(x, height_at(pts, x) - track.coin_height))
	return out


## Altura del suelo (y) en x por interpolación lineal. Fuera de rango devuelve el extremo.
static func height_at(pts: PackedVector2Array, x: float) -> float:
	if pts.is_empty():
		return 0.0
	if x <= pts[0].x:
		return pts[0].y
	if x >= pts[pts.size() - 1].x:
		return pts[pts.size() - 1].y
	var lo := 0
	var hi := pts.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if pts[mid].x <= x:
			lo = mid
		else:
			hi = mid
	var a := pts[lo]
	var b := pts[hi]
	return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))


## Ángulo (rad) de la pendiente del suelo en x, tomado en una ventana de ±`span` px.
static func slope_angle_at(pts: PackedVector2Array, x: float, span: float = 40.0) -> float:
	var y1 := height_at(pts, x - span)
	var y2 := height_at(pts, x + span)
	return atan2(y2 - y1, span * 2.0)
