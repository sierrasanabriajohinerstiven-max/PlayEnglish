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
		if seg.min_level > TrackData.active_level:
			# Pieza que aún no existe en este nivel: se suaviza con el mismo largo y sin cambiar la altura final,
			# para no mover nada de lo que viene después y que la pista nunca quede plana.
			x = _append_softened(pts, x, y, seg)
			continue
		var res := _append_segment(pts, x, y, seg)
		x = res.x
		y = res.y
	_append_flat(pts, x, y, track.end_length)
	_apply_roughness(pts, track, terrains)
	_apply_mountains(pts, track)
	return pts


const MOUNTAIN_FADE := 1400.0   ## Distancia en que las montañas se funden con los tramos protegidos (px).


## Suma montañas de picos agudos y valles redondos al relieve, sin tocar saltos, puentes, túneles ni estructuras.
static func _apply_mountains(pts: PackedVector2Array, track: TrackData) -> void:
	if track.mountain <= 0.0 or pts.size() < 2:
		return
	var guards := _guard_ranges(track)
	var h := float(String(track.id).hash() % 997)
	var comps := [
		[7600.0 * (1.0 + 0.3 * sin(h)), 1.0, true],
		[3900.0 * (1.0 + 0.25 * sin(h * 1.7)), 0.5, false],
		[2000.0 * (1.0 + 0.2 * sin(h * 2.3)), 0.2, false],
	]
	for i in pts.size():
		var x := pts[i].x
		if track.lap_length > 0.0 and x > track.start_length:
			x = track.start_length + fposmod(x - track.start_length, track.lap_length)
		var free := 1.0
		for g: Vector2 in guards:
			var d := 0.0 if (x >= g.x and x <= g.y) else minf(absf(x - g.x), absf(x - g.y))
			free = minf(free, smoothstep(0.0, MOUNTAIN_FADE, d))
			if free <= 0.0:
				break
		if free <= 0.0:
			continue
		var w := 0.0
		for k in comps.size():
			var lam: float = comps[k][0]
			var amp := minf(track.mountain * float(comps[k][1]), lam * 0.04)
			var th := TAU * x / lam + h * 0.37 * float(k + 1)
			var shape := (2.0 * (1.0 - absf(sin(th * 0.5))) - 1.0) if bool(comps[k][2]) else sin(th)
			w += amp * shape
		pts[i].y -= w * free


## Tramos que no deben cambiar de altura: salida, meta, saltos, huecos, charcos, estructuras, túneles, puentes y atajos.
static func _guard_ranges(track: TrackData) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var K := TrackSegment.Kind
	var x := track.start_length
	out.append(Vector2(-RUN_IN, track.start_length + 1400.0))
	var prev := -1
	for seg in track.segments:
		match seg.kind:
			K.RAMP, K.WOOD, K.WALL, K.COASTER:
				out.append(Vector2(x - 1500.0, x + seg.length + 900.0))
			K.VALLEY, K.PUDDLE:
				out.append(Vector2(x - 1800.0, x + seg.length + 1400.0))
			K.DROP:
				if prev == K.RAMP or prev == K.VALLEY or prev == K.WOOD or prev == K.WALL:
					out.append(Vector2(x - 200.0, x + seg.length + 500.0))
		prev = seg.kind
		x += seg.length
	var finish := x
	out.append(Vector2(finish - 1800.0, finish + track.end_length + 2000.0))
	for m in track.lap_marks:
		out.append(Vector2(m - 1800.0, m + 1800.0))
	var i := 0
	while i + 2 < track.tunnels.size():
		out.append(Vector2(track.tunnels[i] - 700.0, track.tunnels[i + 1] + 700.0))
		i += 3
	i = 0
	while i + 2 < track.bridges.size():
		out.append(Vector2(track.bridges[i] - 1800.0, track.bridges[i] + track.bridges[i + 1] + 1400.0))
		i += 3
	i = 0
	while i + 3 < track.shortcuts.size():
		out.append(Vector2(track.shortcuts[i] - 500.0, track.shortcuts[i] + track.shortcut_gap + track.shortcuts[i + 1] + 1200.0))
		i += 4
	return out



## Versión suave de una pieza que aún no existe: lomas y ondulaciones pequeñas; las estructuras y saltos quedan planos.
static func _append_softened(pts: PackedVector2Array, x: float, y: float, seg: TrackSegment) -> float:
	var K := TrackSegment.Kind
	match seg.kind:
		K.ROLLERS, K.BUMPS:
			var soft := TrackSegment.make(seg.kind, seg.length, seg.amount * 0.6, seg.count, 0)
			return _append_segment(pts, x, y, soft).x
		K.SLOPE, K.DROP, K.HILL:
			if seg.length >= 900.0 and absf(seg.amount) >= 60.0:
				var amp := clampf(absf(seg.amount) * 0.3, 60.0, 260.0)
				return _append_segment(pts, x, y, TrackSegment.make(K.HILL, seg.length, amp, 1, 0)).x
	return _append_flat(pts, x, y, seg.length)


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
		TrackSegment.Kind.RAMP, TrackSegment.Kind.WOOD:
			return _ramp_offset(t * seg_len, seg_len, amt, minf(60.0, seg_len * 0.4))
		TrackSegment.Kind.HILL:
			return amt * 0.5 * (1.0 - cos(TAU * t))
		TrackSegment.Kind.WALL:
			# Cuarto de círculo: empieza plana y termina casi vertical (pendiente limitada para que la moto pueda subirla).
			var u := minf(t, 0.93)
			return amt * (1.0 - sqrt(1.0 - u * u)) / (1.0 - sqrt(1.0 - 0.93 * 0.93))
		TrackSegment.Kind.COASTER:
			# Cima redondeada y valle más cerrado, como los rieles de una montaña rusa.
			var u := 0.5 * (1.0 - cos(TAU * seg.count * t))
			return amt * (u * 0.65 + pow(u, 2.2) * 0.35)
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


const ROUGH_SCALE := 0.45   ## Suelo más limpio: la rugosidad natural se atenúa (los baches de diseño no).


static func _apply_roughness(pts: PackedVector2Array, track: TrackData, terrains: Dictionary) -> void:
	if track.zones.is_empty() or terrains.is_empty():
		return
	for i in pts.size():
		var amp := roughness_at(track, terrains, pts[i].x)
		if amp > 0.0:
			pts[i].y += rough_noise(pts[i].x) * amp * ROUGH_SCALE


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


static func nitro_positions(track: TrackData, pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for x in track.nitro_xs:
		out.append(Vector2(x, height_at(pts, x) - track.nitro_height))
	return out


## Altura del suelo (y) en x por interpolación lineal. Fuera de rango devuelve el extremo.
## Altura y pendiente (dy/dx) con interpolación cúbica de Hermite entre los puntos de la pista:
## curvas continuas, sin esquinas entre un punto y el siguiente. Devuelve Vector2(y, dy/dx).
static func smooth_at(pts: PackedVector2Array, x: float) -> Vector2:
	var n := pts.size()
	if n < 2:
		return Vector2.ZERO
	if x <= pts[0].x:
		return Vector2(pts[0].y, 0.0)
	if x >= pts[n - 1].x:
		return Vector2(pts[n - 1].y, 0.0)
	var lo := 0
	var hi := n - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if pts[mid].x <= x:
			lo = mid
		else:
			hi = mid
	var p0 := pts[maxi(lo - 1, 0)]
	var p1 := pts[lo]
	var p2 := pts[lo + 1]
	var p3 := pts[mini(lo + 2, n - 1)]
	var h := p2.x - p1.x
	if h < 0.0001:
		return Vector2(p1.y, 0.0)
	var m1 := (p2.y - p0.y) / maxf(p2.x - p0.x, 0.0001)
	var m2 := (p3.y - p1.y) / maxf(p3.x - p1.x, 0.0001)
	var t := (x - p1.x) / h
	var t2 := t * t
	var t3 := t2 * t
	var y := (2.0 * t3 - 3.0 * t2 + 1.0) * p1.y + (t3 - 2.0 * t2 + t) * h * m1 + (-2.0 * t3 + 3.0 * t2) * p2.y + (t3 - t2) * h * m2
	var dy := ((6.0 * t2 - 6.0 * t) * p1.y + (3.0 * t2 - 4.0 * t + 1.0) * h * m1 + (-6.0 * t2 + 6.0 * t) * p2.y + (3.0 * t2 - 2.0 * t) * h * m2) / h
	return Vector2(y, dy)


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
