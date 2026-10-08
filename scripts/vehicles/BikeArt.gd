class_name BikeArt
extends RefCounted
## Arte vectorial de las motos de motocross y su piloto (propio, por código).
##
## Proporciones reales: rueda de ~60 px = 0.68 m → asiento a ~0.95 m, manillar a
## ~1.1 m, horquilla a ~27°, batalla de 1.48 m. Cada moto tiene su silueta
## (ver _style): carrocería, depósito, guardabarros, escape, motor, protecciones.
## Función de dibujo pura: sirve para la moto en carrera, los fantasmas online y
## los menús. Las partes móviles reaccionan: la horquilla y el guardabarros
## delantero siguen a la rueda, el muelle del amortiguador se comprime y el
## piloto se inclina con el cabeceo y se agacha al aterrizar.

const OUT := Color(0.05, 0.06, 0.1)
const METAL := Color(0.84, 0.87, 0.92)
const STEEL := Color(0.4, 0.43, 0.5)
const DARK_STEEL := Color(0.24, 0.26, 0.32)
const BLACK := Color(0.09, 0.09, 0.12)
const GOLD := Color(1.0, 0.76, 0.22)
const SKIN := Color(0.96, 0.74, 0.58)
const LIMB := 0.82           ## Grosor relativo de tubos y extremidades.


## Dibuja la moto en `ci`.
##   cx: transform del chasis · rear/front: centro y ángulo de cada rueda (globales)
##   lean: -1..1 (postura) · shadow_y/shadow_angle: suelo bajo la moto (INF = sin sombra)
##   crouch: 0..1 (suspensión comprimida: el piloto se agacha)
static func draw(ci: CanvasItem, data: VehicleData, cx: Transform2D, rear_pos: Vector2, rear_rot: float,
		front_pos: Vector2, front_rot: float, radius: float, lean: float = 0.0, shadow_y: float = INF,
		shadow_angle: float = 0.0, crouch: float = 0.0) -> void:
	var st := _style(data)
	if is_finite(shadow_y):
		_shadow(ci, cx, rear_pos, front_pos, radius, shadow_y, shadow_angle)
	_rider_far(ci, cx, data, lean, crouch)
	_chain_swingarm_shock(ci, cx, data, rear_pos, rear_rot, st)
	_wheel(ci, rear_pos, rear_rot, radius, data, false)
	_exhaust(ci, cx, st)
	_frame(ci, cx, data, st)
	_engine(ci, cx, st)
	_bodywork(ci, cx, data, st)
	_wheel(ci, front_pos, front_rot, radius, data, true)
	_fork(ci, cx, data, front_pos, st)
	_front_fender(ci, cx, data, front_pos, st)
	_front_plate_and_bars(ci, cx, data, st)
	_rider_near(ci, cx, data, lean, crouch)


## Pose de reposo (menús): chasis en `origin` sin rotación.
static func draw_static(ci: CanvasItem, data: VehicleData, origin: Vector2, scale_factor: float = 1.0, wheel_rot: float = 0.3, show_shadow: bool = true) -> void:
	var stats := VehicleStats.from_data(data)
	var half := stats.wheelbase * 0.5
	var drop := stats.wheel_radius + 14.0 - stats.susp_travel * 0.4 * 0.95
	var cx := Transform2D(0.0, Vector2(scale_factor, scale_factor), 0.0, origin)
	var rear := cx * Vector2(-half, drop)
	var front := cx * Vector2(half, drop)
	var ground := origin.y + (drop + stats.wheel_radius) * scale_factor
	draw(ci, data, cx, rear, wheel_rot, front, wheel_rot - 0.2, stats.wheel_radius * scale_factor, 0.0, ground if show_shadow else INF)


## Rasgos que distinguen cada moto (silueta, no solo color).
static func _style(data: VehicleData) -> Dictionary:
	var st := {
		"tank": 1.0, "shroud": 1.0, "rear_fender": 1.0, "front_fender": 1.0, "exhaust": 1.0,
		"engine": 1.0, "fork": 1.0, "skid": 1.0, "shock": 1.0, "seat": 1.0,
		"flame": false, "guards": false, "headlight": false, "screen": false, "inverted": false,
	}
	match String(data.id):
		"storm":    # agresiva: carenados afilados, escape alto, llamas
			st.merge({"tank": 1.1, "shroud": 1.25, "rear_fender": 1.2, "exhaust": 1.3, "front_fender": 1.1, "flame": true, "guards": true}, true)
		"falcon":   # ligera: todo recortado y fino
			st.merge({"tank": 0.82, "shroud": 0.8, "rear_fender": 0.8, "front_fender": 0.85, "engine": 0.9, "seat": 0.9, "fork": 0.9}, true)
		"titan":    # robusta: motor y protecciones grandes, horquilla gruesa
			st.merge({"tank": 1.2, "shroud": 1.2, "engine": 1.25, "fork": 1.4, "skid": 1.9, "shock": 1.2, "guards": true, "inverted": true}, true)
		"ranger":   # terreno extremo: guardabarros alto, faro, pantalla, mucho recorrido
			st.merge({"front_fender": 1.35, "fork": 1.2, "shock": 1.35, "skid": 1.7, "guards": true, "headlight": true, "screen": true, "inverted": true}, true)
	return st


# --- Utilidades de forma --------------------------------------------------------------

static func _k(cx: Transform2D) -> float:
	return cx.get_scale().x


static func _scaled(pts: Array, anchor: Vector2, sx: float, sy: float) -> Array:
	var out: Array = []
	for p: Vector2 in pts:
		out.append(anchor + Vector2((p.x - anchor.x) * sx, (p.y - anchor.y) * sy))
	return out


## Spline Catmull-Rom cerrada que pasa por los puntos de control: formas curvas.
static func _spline(pts: Array, sub: int = 6) -> Array[Vector2]:
	var n := pts.size()
	var out: Array[Vector2] = []
	for i in n:
		var p0: Vector2 = pts[(i - 1 + n) % n]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[(i + 1) % n]
		var p3: Vector2 = pts[(i + 2) % n]
		for s in sub:
			var t := float(s) / sub
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	return out


## Pieza curva con degradado vertical, brillo y contorno grueso.
static func _blob(ci: CanvasItem, cx: Transform2D, pts: Array, base: Color, light: float = 0.3, dark: float = 0.32, gloss: bool = true) -> void:
	var curve := _spline(pts)
	var world := PackedVector2Array()
	var lo := INF
	var hi := -INF
	var left := INF
	var right := -INF
	for p in curve:
		world.append(cx * p)
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
		left = minf(left, p.x)
		right = maxf(right, p.x)
	var cols := PackedColorArray()
	for p in curve:
		var f := inverse_lerp(lo, hi, p.y)
		cols.append(base.lightened(light * (1.0 - f)).darkened(dark * f))
	if Geometry2D.triangulate_polygon(world).size() > 0:
		ci.draw_polygon(world, cols)
	else:
		ci.draw_colored_polygon(world, base)
	if gloss:
		var y := lo + (hi - lo) * 0.26
		var w := (right - left) * 0.26
		var mid_x := left + (right - left) * 0.4
		ci.draw_line(cx * Vector2(mid_x - w, y), cx * Vector2(mid_x + w, y - 1.0), Color(1, 1, 1, 0.26), 2.6 * _k(cx), true)
	var outline := world.duplicate()
	outline.append(world[0])
	ci.draw_polyline(outline, OUT, 2.4 * _k(cx), true)


## Contorno de cápsula (estadio) entre a y b como un único polígono convexo.
static func _stadium(a: Vector2, b: Vector2, r: float) -> PackedVector2Array:
	var ang := (b - a).angle()
	var pts := PackedVector2Array()
	var seg := 7
	for i in seg + 1:
		pts.append(b + Vector2.from_angle(ang - PI * 0.5 + PI * float(i) / seg) * r)
	for i in seg + 1:
		pts.append(a + Vector2.from_angle(ang + PI * 0.5 + PI * float(i) / seg) * r)
	return pts


## Tubo / extremidad redondeada: contorno oscuro + relleno (2 polígonos).
static func _capsule(ci: CanvasItem, cx: Transform2D, a: Vector2, b: Vector2, width: float, color: Color) -> void:
	var k := _k(cx)
	var pa := cx * a
	var pb := cx * b
	var w := width * LIMB * k
	if pa.distance_squared_to(pb) < 0.01:
		pb += Vector2(0.01, 0.0)
	ci.draw_colored_polygon(_stadium(pa, pb, w * 0.5 + 1.5 * k), OUT)
	ci.draw_colored_polygon(_stadium(pa, pb, w * 0.5), color)


static func _capsule_g(ci: CanvasItem, k: float, a: Vector2, b: Vector2, width: float, color: Color) -> void:
	if a.distance_squared_to(b) < 0.01:
		b += Vector2(0.01, 0.0)
	ci.draw_colored_polygon(_stadium(a, b, width * 0.5 * k + 1.5 * k), OUT)
	ci.draw_colored_polygon(_stadium(a, b, width * 0.5 * k), color)


static func _dot(ci: CanvasItem, cx: Transform2D, p: Vector2, r: float, color: Color, outline: bool = true) -> void:
	var k := _k(cx)
	if outline:
		ci.draw_circle(cx * p, (r + 1.5) * k, OUT)
	ci.draw_circle(cx * p, r * k, color)


static func race_number(data: VehicleData) -> int:
	return int(absi(String(data.id).hash()) % 90) + 10


## Sombra suave: capas concéntricas, inclinada con la pendiente, desplazada a la
## izquierda (sol a la derecha), más pequeña y tenue con la altura.
static func _shadow(ci: CanvasItem, cx: Transform2D, rear: Vector2, front: Vector2, radius: float, ground_y: float, angle: float) -> void:
	var k := _k(cx)
	var low := maxf(rear.y, front.y) + radius
	var h := maxf(ground_y - low, 0.0)
	var fade := clampf(1.0 - h / (330.0 * k), 0.0, 1.0)
	if fade <= 0.02:
		return
	var c := (rear + front) * 0.5
	var base_w := (rear.distance_to(front) * 0.62 + 34.0 * k) * (0.55 + 0.45 * fade)
	var center := Vector2(c.x - h * 0.28, ground_y + 2.0)
	var xf := Transform2D(angle, center)
	for i in 6:
		var f := float(i) / 5.0
		var w := base_w * (1.0 - 0.55 * f)
		var hh := (9.0 + 6.0 * (1.0 - f)) * k * (0.6 + 0.4 * fade)
		var pts := PackedVector2Array()
		for j in 22:
			var a := TAU * j / 22.0
			pts.append(xf * Vector2(cos(a) * w, sin(a) * hh))
		ci.draw_colored_polygon(pts, Color(0.03, 0.01, 0.0, 0.07 * fade))
	if h < 10.0 * k:
		for wheel in [rear, front]:
			var pts2 := PackedVector2Array()
			for j in 14:
				var a2 := TAU * j / 14.0
				pts2.append(Vector2(wheel.x + cos(a2) * 15.0 * k, ground_y + 1.0 + sin(a2) * 3.4 * k))
			ci.draw_colored_polygon(pts2, Color(0, 0, 0, 0.3))


# --- Ruedas: neumático con tacos, llanta de color, radios, disco de freno --------------------

static func _wheel(ci: CanvasItem, c: Vector2, rot: float, r: float, data: VehicleData, is_front: bool) -> void:
	var k := maxf(r / 30.0, 0.1)
	ci.draw_circle(c, r + 1.5 * k, OUT)
	ci.draw_circle(c, r, Color(0.12, 0.12, 0.15))
	var knobs := PackedVector2Array()
	for i in 26:
		var d := Vector2.from_angle(rot + TAU * i / 26.0)
		knobs.append(c + d * (r - 6.0 * k))
		knobs.append(c + d * (r + 1.0 * k))
	ci.draw_multiline(knobs, Color(0.3, 0.3, 0.35), 4.6 * k)
	ci.draw_arc(c, r - 8.0 * k, 0.0, TAU, 40, Color(0.2, 0.2, 0.25), 2.0 * k, true)
	# Llanta de color, radios y disco de freno con agujeros.
	var rim := data.color_primary.lightened(0.2)
	ci.draw_arc(c, r - 13.0 * k, 0.0, TAU, 40, OUT, 6.5 * k, true)
	ci.draw_arc(c, r - 13.0 * k, 0.0, TAU, 40, rim, 3.6 * k, true)
	var spokes := PackedVector2Array()
	for i in 12:
		var d := Vector2.from_angle(rot + TAU * i / 12.0)
		spokes.append(c + d * 6.0 * k)
		spokes.append(c + d * (r - 13.0 * k))
	ci.draw_multiline(spokes, METAL, 1.4 * k)
	var disc_r := (r * 0.52) if is_front else (r * 0.4)
	ci.draw_circle(c, disc_r + 1.2 * k, OUT)
	ci.draw_circle(c, disc_r, Color(0.7, 0.73, 0.8))
	ci.draw_circle(c, disc_r * 0.62, Color(0.2, 0.22, 0.28))
	for i in 6:
		ci.draw_circle(c + Vector2.from_angle(rot + TAU * i / 6.0) * disc_r * 0.82, 1.3 * k, Color(0.2, 0.22, 0.28))
	ci.draw_circle(c, 6.0 * k, OUT)
	ci.draw_circle(c, 4.6 * k, STEEL)
	ci.draw_circle(c, 2.2 * k, METAL)
	ci.draw_circle(c + Vector2.from_angle(rot) * (r - 3.0 * k), 2.0 * k, Color(1, 1, 1, 0.7))


# --- Transmisión y suspensión trasera ------------------------------------------------------------

static func _chain_swingarm_shock(ci: CanvasItem, cx: Transform2D, data: VehicleData, rear_pos: Vector2, rear_rot: float, st: Dictionary) -> void:
	var k := _k(cx)
	var pivot := cx * Vector2(-22.0, 22.0)
	# Cadena: dos ramales entre el piñón del motor y el piñón trasero.
	var front_sprocket := cx * Vector2(-18.0, 26.0)
	var axis := (rear_pos - front_sprocket)
	var n := axis.orthogonal().normalized()
	ci.draw_line(front_sprocket + n * 4.5 * k, rear_pos + n * 8.0 * k, OUT, 3.2 * k, true)
	ci.draw_line(front_sprocket - n * 4.5 * k, rear_pos - n * 8.0 * k, OUT, 3.2 * k, true)
	ci.draw_line(front_sprocket + n * 4.5 * k, rear_pos + n * 8.0 * k, Color(0.55, 0.57, 0.62), 1.4 * k, true)
	ci.draw_line(front_sprocket - n * 4.5 * k, rear_pos - n * 8.0 * k, Color(0.55, 0.57, 0.62), 1.4 * k, true)
	ci.draw_circle(front_sprocket, 5.5 * k, OUT)
	ci.draw_circle(front_sprocket, 4.0 * k, METAL)
	# Basculante de aluminio.
	ci.draw_line(pivot, rear_pos, OUT, 11.0 * k, true)
	ci.draw_line(pivot, rear_pos, STEEL, 7.0 * k, true)
	ci.draw_line(pivot, rear_pos, METAL, 2.2 * k, true)
	# Piñón trasero (gira con la rueda).
	var teeth := PackedVector2Array()
	for i in 14:
		var d := Vector2.from_angle(rear_rot + TAU * i / 14.0)
		teeth.append(rear_pos + d * 8.0 * k)
		teeth.append(rear_pos + d * 10.0 * k)
	ci.draw_multiline(teeth, METAL, 1.8 * k)
	# Amortiguador con muelle (se comprime con la suspensión).
	var top := cx * Vector2(-30.0, -6.0)
	var bottom := pivot.lerp(rear_pos, 0.58) + Vector2(0.0, 2.0) * k
	var dir := bottom - top
	var nn := dir.orthogonal().normalized()
	var amp := 6.5 * float(st.shock) * k
	ci.draw_line(top, bottom, OUT, 8.0 * k, true)
	ci.draw_line(top, bottom, Color(0.2, 0.22, 0.28), 4.5 * k, true)
	var pts := PackedVector2Array()
	var coils := 10
	for i in coils + 1:
		var f := float(i) / coils
		pts.append(top + dir * f + nn * (amp if i % 2 == 0 else -amp))
	ci.draw_polyline(pts, OUT, 4.6 * k, true)
	ci.draw_polyline(pts, data.color_primary.lightened(0.3), 2.8 * k, true)
	ci.draw_circle(top, 3.4 * k, STEEL)


# --- Escape --------------------------------------------------------------------------------------------

static func _exhaust(ci: CanvasItem, cx: Transform2D, st: Dictionary) -> void:
	var k := _k(cx)
	var up := float(st.exhaust)
	# Colector que baja desde el cilindro, cámara de expansión y silenciador alto.
	var header := PackedVector2Array()
	for p in _open_spline([Vector2(22, -2), Vector2(32, 12), Vector2(20, 30), Vector2(-4, 34), Vector2(-30, 28)], 6):
		header.append(cx * p)
	ci.draw_polyline(header, OUT, 9.0 * k, true)
	ci.draw_polyline(header, STEEL, 5.6 * k, true)
	ci.draw_polyline(header, METAL, 1.8 * k, true)
	# Cámara de expansión (abultada).
	_blob(ci, cx, [Vector2(-6, 28), Vector2(8, 26), Vector2(20, 30), Vector2(8, 40), Vector2(-8, 38)], Color(0.62, 0.65, 0.72), 0.3, 0.3, true)
	# Silenciador cromado hacia arriba y atrás.
	var tail := Vector2(-88.0, -10.0 - 6.0 * (up - 1.0))
	var pipe := PackedVector2Array()
	for p in _open_spline([Vector2(-30, 28), Vector2(-50, 22), Vector2(-62, 6), Vector2(-70, -4)], 6):
		pipe.append(cx * p)
	ci.draw_polyline(pipe, OUT, 8.0 * k, true)
	ci.draw_polyline(pipe, STEEL, 4.8 * k, true)
	_capsule(ci, cx, Vector2(-66.0, -2.0), tail, 17.0, Color(0.74, 0.77, 0.84))
	ci.draw_line(cx * Vector2(-68.0, -7.0), cx * (tail + Vector2(2.0, -5.0)), Color(1, 1, 1, 0.6), 2.4 * k, true)
	ci.draw_circle(cx * (tail + Vector2(-1.0, 0.0)), 5.0 * k, OUT)
	ci.draw_circle(cx * (tail + Vector2(-1.0, 0.0)), 3.2 * k, BLACK)


## Spline abierta (para tubos).
static func _open_spline(pts: Array, sub: int = 6) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n := pts.size()
	for i in n - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, n - 1)]
		for s in sub:
			var t := float(s) / sub
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(pts[n - 1])
	return out


# --- Chasis y motor ---------------------------------------------------------------------------------------

static func _frame(ci: CanvasItem, cx: Transform2D, data: VehicleData, st: Dictionary) -> void:
	var frame := data.color_secondary.lightened(0.25)
	var head := Vector2(34.0, -20.0)
	_capsule(ci, cx, head, Vector2(-36.0, -12.0), 6.5, frame)          # larguero superior
	_capsule(ci, cx, head + Vector2(-2, 2), Vector2(4.0, 26.0), 6.5, frame)   # tubo inferior
	_capsule(ci, cx, Vector2(-36.0, -12.0), Vector2(-24.0, 24.0), 6.0, frame)  # trasero
	_capsule(ci, cx, Vector2(-36.0, -12.0), Vector2(-70.0, -20.0), 5.0, frame) # subchasis
	_capsule(ci, cx, Vector2(-70.0, -20.0), Vector2(-48.0, -2.0), 4.0, frame)


static func _engine(ci: CanvasItem, cx: Transform2D, st: Dictionary) -> void:
	var k := _k(cx)
	var s: float = st.engine
	var a := Vector2(-4.0, 16.0)
	# Cárter, cilindro inclinado con aletas, tapa de embrague y radiador.
	_blob(ci, cx, _scaled([Vector2(-24, 6), Vector2(-8, 0), Vector2(12, 4), Vector2(22, 16), Vector2(14, 30), Vector2(-10, 32), Vector2(-26, 24)], a, s, s), STEEL, 0.34, 0.3)
	_blob(ci, cx, _scaled([Vector2(0, -10), Vector2(12, -18), Vector2(26, -8), Vector2(22, 8), Vector2(6, 8)], a, s, s), Color(0.5, 0.53, 0.6), 0.34, 0.25)
	for i in 4:
		var f := float(i) / 3.0
		ci.draw_line(cx * (a + Vector2(4.0 + 16.0 * f - 4.0, -14.0 + 4.0 * f) * s), cx * (a + Vector2(10.0 + 16.0 * f - 4.0, -4.0 + 4.0 * f) * s), Color(0, 0, 0, 0.4), 1.8 * k, true)
	ci.draw_circle(cx * (a + Vector2(-4.0, 6.0) * s), 9.0 * s * k, OUT)
	ci.draw_circle(cx * (a + Vector2(-4.0, 6.0) * s), 7.4 * s * k, Color(0.66, 0.69, 0.76))
	ci.draw_circle(cx * (a + Vector2(-4.0, 6.0) * s), 3.0 * s * k, DARK_STEEL)
	for j in 3:
		ci.draw_arc(cx * (a + Vector2(-4.0, 6.0) * s), (11.0 + j * 3.2) * s * k, deg_to_rad(205.0), deg_to_rad(335.0), 8, Color(0, 0, 0, 0.3), 1.4 * k, true)
	# Protector inferior (bash plate).
	var sk: float = st.skid
	_blob(ci, cx, _scaled([Vector2(-22, 34), Vector2(0, 38), Vector2(20, 34), Vector2(10, 44), Vector2(-14, 43)], Vector2(0, 38), sk, 1.0 + (sk - 1.0) * 0.4), Color(0.7, 0.73, 0.8), 0.25, 0.3, false)
	# Estribo.
	_capsule(ci, cx, Vector2(-4.0, 32.0), Vector2(10.0, 32.0), 5.0, DARK_STEEL)


# --- Carrocería ---------------------------------------------------------------------------------------------

static func _bodywork(ci: CanvasItem, cx: Transform2D, data: VehicleData, st: Dictionary) -> void:
	var main := data.color_primary
	var dark := data.color_secondary
	var k := _k(cx)
	var rf: float = st.rear_fender
	var sh: float = st.shroud
	var tk: float = st.tank
	# Guardabarros trasero levantado + aleta.
	_blob(ci, cx, _scaled([Vector2(-34, -12), Vector2(-50, -18), Vector2(-68, -25), Vector2(-84, -28), Vector2(-86, -22), Vector2(-72, -15), Vector2(-52, -8)], Vector2(-34, -12), rf, rf), main)
	# Asiento largo y plano con textura.
	var sd: float = st.seat
	_blob(ci, cx, _scaled([Vector2(-62, -19), Vector2(-32, -24), Vector2(-6, -24), Vector2(2, -18), Vector2(-8, -12), Vector2(-34, -12), Vector2(-58, -12)], Vector2(-30, -16), 1.0, sd), Color(0.14, 0.14, 0.18), 0.45, 0.2)
	for i in 6:
		ci.draw_line(cx * Vector2(-54.0 + i * 9.0, -20.0 + i * -0.5), cx * Vector2(-52.0 + i * 9.0, -13.0), Color(1, 1, 1, 0.07), 1.2 * k)
	# Depósito + aletas del radiador.
	_blob(ci, cx, _scaled([Vector2(-4, -22), Vector2(8, -32), Vector2(24, -35), Vector2(38, -28), Vector2(40, -14), Vector2(30, -2), Vector2(14, 2), Vector2(0, -6)], Vector2(18, -14), tk, tk), main, 0.36, 0.3)
	_blob(ci, cx, _scaled([Vector2(22, -14), Vector2(38, -18), Vector2(46, -8), Vector2(40, 6), Vector2(26, 6)], Vector2(34, -6), sh, sh), main.lightened(0.08), 0.3, 0.3)
	# Gráficos: franja blanca + acento de color (y llamas en la Storm).
	var stripe := PackedVector2Array()
	for p in _spline([Vector2(-2, -18), Vector2(10, -28), Vector2(26, -31), Vector2(34, -26), Vector2(18, -22), Vector2(4, -10)], 5):
		stripe.append(cx * p)
	ci.draw_colored_polygon(stripe, Color(1, 1, 1, 0.92))
	var accent := PackedVector2Array()
	for p in _spline([Vector2(12, -6), Vector2(28, -18), Vector2(38, -14), Vector2(30, -2), Vector2(16, 0)], 5):
		accent.append(cx * p)
	ci.draw_colored_polygon(accent, dark.lightened(0.2))
	if st.flame:
		for i in 3:
			var fx := -22.0 + i * 9.0
			ci.draw_colored_polygon(PackedVector2Array([cx * Vector2(fx, -14.0), cx * Vector2(fx + 7.0, -17.0), cx * Vector2(fx + 3.0, -10.0), cx * Vector2(fx + 11.0, -12.0), cx * Vector2(fx + 1.0, -4.0)]), Color(1.0, 0.85, 0.2, 0.95))
	# Placa lateral con dorsal.
	_blob(ci, cx, [Vector2(-52, -16), Vector2(-38, -19), Vector2(-26, -16), Vector2(-26, -4), Vector2(-39, -2), Vector2(-52, -5)], Color(0.97, 0.97, 0.99), 0.05, 0.1, false)
	ci.draw_set_transform_matrix(cx)
	ci.draw_string(UITheme.heading_font(), Vector2(-51.0, -4.0), str(race_number(data)), HORIZONTAL_ALIGNMENT_CENTER, 24.0, 15, BLACK)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


# --- Tren delantero ------------------------------------------------------------------------------------------------

static func _fork(ci: CanvasItem, cx: Transform2D, data: VehicleData, front_pos: Vector2, st: Dictionary) -> void:
	var k := _k(cx)
	var th: float = st.fork
	var head := cx * Vector2(34.0, -24.0)
	var dir := front_pos - head
	var dn := dir.normalized()
	var side := dn.orthogonal()
	var mid := head + dir * 0.5
	# Tubos superiores (negros; en Titan/Ranger: invertidos, más gruesos y dorados).
	var up_w := 9.0 * th * k
	ci.draw_line(head, mid, OUT, up_w + 3.0 * k, true)
	ci.draw_line(head, mid, Color(0.18, 0.2, 0.26), up_w, true)
	ci.draw_line(head + side * 1.5 * k, mid + side * 1.5 * k, Color(1, 1, 1, 0.22), 1.8 * k, true)
	# Botellas inferiores doradas y pinza de freno.
	var low := mid - dn * 6.0 * k
	var lw := 8.0 * th * k
	ci.draw_line(low, front_pos, OUT, lw + 3.0 * k, true)
	ci.draw_line(low, front_pos, GOLD, lw, true)
	ci.draw_line(low + side * 1.8 * k, front_pos + side * 1.8 * k, Color(1, 1, 1, 0.5), 2.0 * k, true)
	var caliper := front_pos - dn * 12.0 * k + side * -7.0 * k
	ci.draw_circle(caliper, 5.0 * k, OUT)
	ci.draw_circle(caliper, 3.6 * k, Color(0.9, 0.2, 0.2))
	# Tija: tapa y sellos.
	ci.draw_circle(mid, 5.0 * k, OUT)
	ci.draw_circle(mid, 3.6 * k, STEEL)
	ci.draw_circle(head, 5.5 * k, OUT)
	ci.draw_circle(head, 4.0 * k, METAL)


static func _front_fender(ci: CanvasItem, cx: Transform2D, data: VehicleData, front_pos: Vector2, st: Dictionary) -> void:
	# Pegado a la rueda: sube y baja con la horquilla.
	var ff: float = st.front_fender
	var k := _k(cx)
	var local: Array = _scaled([Vector2(-24, -33), Vector2(-4, -43), Vector2(18, -41), Vector2(34, -26), Vector2(28, -21), Vector2(10, -32), Vector2(-14, -27)], Vector2(0, -30), 1.0, ff)
	var pts: Array = []
	for p: Vector2 in local:
		pts.append(front_pos + cx.basis_xform(p))
	var fcx := Transform2D.IDENTITY
	_blob(ci, fcx, pts, data.color_primary, 0.35, 0.3)
	if st.screen:
		_blob(ci, cx, [Vector2(38, -46), Vector2(50, -60), Vector2(58, -58), Vector2(54, -42)], Color(0.55, 0.8, 0.95, 0.65), 0.2, 0.1, false)


static func _front_plate_and_bars(ci: CanvasItem, cx: Transform2D, data: VehicleData, st: Dictionary) -> void:
	var k := _k(cx)
	var main := data.color_primary
	# Placa frontal con dorsal.
	_blob(ci, cx, [Vector2(36, -50), Vector2(48, -53), Vector2(58, -47), Vector2(58, -32), Vector2(48, -28), Vector2(38, -32)], Color(0.97, 0.97, 0.99), 0.05, 0.1, false)
	ci.draw_set_transform_matrix(cx)
	ci.draw_string(UITheme.heading_font(), Vector2(38.0, -33.0), str(race_number(data)), HORIZONTAL_ALIGNMENT_CENTER, 20.0, 14, BLACK)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	if st.headlight:
		_dot(ci, cx, Vector2(52.0, -22.0), 7.0, Color(1.0, 0.95, 0.7))
		_dot(ci, cx, Vector2(52.0, -22.0), 3.5, Color(1, 1, 1), false)
	# Manillar: potencia, barra, puño y palanca.
	_capsule(ci, cx, Vector2(34.0, -24.0), Vector2(30.0, -40.0), 6.0, BLACK)
	_capsule(ci, cx, Vector2(30.0, -40.0), Vector2(16.0, -45.0), 5.0, BLACK)
	_capsule(ci, cx, Vector2(18.0, -45.0), Vector2(9.0, -47.0), 8.0, Color(0.3, 0.3, 0.36))
	ci.draw_line(cx * Vector2(17.0, -48.0), cx * Vector2(33.0, -52.0), OUT, 3.6 * k, true)
	ci.draw_line(cx * Vector2(17.0, -48.0), cx * Vector2(33.0, -52.0), METAL, 1.8 * k, true)
	if st.guards:
		_blob(ci, cx, [Vector2(10, -58), Vector2(24, -56), Vector2(30, -48), Vector2(20, -44), Vector2(12, -50)], main.lightened(0.1), 0.25, 0.25, false)


# --- Piloto -------------------------------------------------------------------------------------------------------------------

## Piernas y brazo del lado lejano (más oscuros).
static func _rider_far(ci: CanvasItem, cx: Transform2D, data: VehicleData, lean: float, crouch: float) -> void:
	var pose := _pose(cx, lean, crouch)
	var pants := data.color_secondary.darkened(0.35)
	_capsule(ci, cx, pose.hip + Vector2(-2, 1), pose.knee + Vector2(2, 2), 12.0, pants)
	_capsule(ci, cx, pose.knee + Vector2(2, 2), pose.ankle + Vector2(3, 0), 10.5, pants)
	_blob(ci, cx, [pose.ankle + Vector2(-9, -8), pose.ankle + Vector2(2, -9), pose.ankle + Vector2(16, -1), pose.ankle + Vector2(14, 6), pose.ankle + Vector2(-9, 6)], Color(0.1, 0.1, 0.14), 0.3, 0.2, false)
	_capsule(ci, cx, pose.shoulder + Vector2(2, 1), pose.elbow + Vector2(2, 1), 9.0, data.color_rider.darkened(0.3))
	_capsule(ci, cx, pose.elbow + Vector2(2, 1), pose.hand + Vector2(2, 0), 8.0, data.color_rider.darkened(0.3))


static func _pose(cx: Transform2D, lean: float, crouch: float) -> Dictionary:
	# El piloto carga el peso adelante con el morro arriba y atrás con el morro abajo.
	var tilt := clampf(-cx.get_rotation() * 12.0, -9.0, 9.0)
	var l := lean * 6.0 + tilt
	var c := crouch * 7.0
	return {
		"hip": Vector2(-22.0, -22.0 + c * 0.4),
		"knee": Vector2(8.0 + c * 0.6, -18.0 + c * 0.5),
		"ankle": Vector2(-3.0, 26.0),
		"shoulder": Vector2(0.0 + l, -61.0 + c),
		"elbow": Vector2(13.0 + l * 0.5, -55.0 + c * 0.8),
		"hand": Vector2(14.0, -46.0),
		"head": Vector2(10.0 + l * 1.3, -79.0 + c * 1.1),
	}


static func _rider_near(ci: CanvasItem, cx: Transform2D, data: VehicleData, lean: float, crouch: float) -> void:
	var k := _k(cx)
	var pose := _pose(cx, lean, crouch)
	var jersey := data.color_rider
	var pants := data.color_secondary
	var hip: Vector2 = pose.hip
	var knee: Vector2 = pose.knee
	var ankle: Vector2 = pose.ankle
	var shoulder: Vector2 = pose.shoulder
	var elbow: Vector2 = pose.elbow
	var hand: Vector2 = pose.hand
	var head: Vector2 = pose.head
	# Pierna: pantalón con franja, rodillera y bota alta con hebillas.
	_capsule(ci, cx, hip, knee, 13.0, pants)
	_capsule(ci, cx, knee, ankle, 11.0, pants)
	_capsule(ci, cx, hip + Vector2(0, -4), knee + Vector2(0, -4), 3.0, pants.lightened(0.5))
	_blob(ci, cx, [knee + Vector2(-6, -7), knee + Vector2(6, -8), knee + Vector2(9, 3), knee + Vector2(-2, 8), knee + Vector2(-8, 2)], Color(0.92, 0.92, 0.95), 0.1, 0.2, false)
	_blob(ci, cx, [ankle + Vector2(-9, -16), ankle + Vector2(3, -17), ankle + Vector2(6, -4), ankle + Vector2(18, 0), ankle + Vector2(16, 7), ankle + Vector2(-9, 7)], Color(0.13, 0.13, 0.17), 0.45, 0.25, false)
	for i in 2:
		ci.draw_line(cx * (ankle + Vector2(-8.0, -12.0 + i * 6.0)), cx * (ankle + Vector2(3.0, -12.0 + i * 6.0)), data.color_primary, 2.4 * k, true)
	# Torso: camiseta con mangas, protector de pecho y franja.
	_capsule(ci, cx, hip, shoulder, 18.0, jersey.darkened(0.08))                       # cintura más estrecha
	_capsule(ci, cx, hip.lerp(shoulder, 0.45), shoulder + Vector2(1, 3), 26.0, jersey)  # pecho y hombros más anchos
	_capsule(ci, cx, hip + Vector2(8, -2), shoulder + Vector2(9, 4), 4.0, jersey.lightened(0.5))
	_blob(ci, cx, [shoulder + Vector2(-8, 4), shoulder + Vector2(9, 0), shoulder + Vector2(13, 14), shoulder + Vector2(2, 24), shoulder + Vector2(-10, 15)], jersey.lightened(0.14), 0.3, 0.25, false)  # protector de pecho
	# Brazo y guante con puño.
	_capsule(ci, cx, shoulder, elbow, 10.0, jersey.lightened(0.12))
	_capsule(ci, cx, elbow, hand, 9.0, jersey.lightened(0.12))
	_capsule(ci, cx, hand + Vector2(-4, -3), hand + Vector2(1, 1), 8.0, Color(0.14, 0.14, 0.18))
	_dot(ci, cx, hand, 6.0, Color(0.18, 0.18, 0.23))
	# Cuello y casco: carcasa, mentonera, visera larga, gafas con correa.
	_dot(ci, cx, head + Vector2(-3, 12), 5.0, SKIN, false)
	var hc := cx * head
	ci.draw_circle(hc, 14.0 * k, OUT)
	ci.draw_circle(hc, 12.4 * k, data.color_primary)
	ci.draw_arc(hc, 9.0 * k, deg_to_rad(205.0), deg_to_rad(310.0), 10, Color(1, 1, 1, 0.92), 3.2 * k, true)
	ci.draw_circle(hc + Vector2(-4.0, -5.0) * k, 2.6 * k, Color(1, 1, 1, 0.3))
	_blob(ci, cx, [head + Vector2(5, -14), head + Vector2(20, -12), head + Vector2(27, -6), head + Vector2(10, -5)], data.color_primary.darkened(0.12), 0.25, 0.25, false)
	_blob(ci, cx, [head + Vector2(5, 3), head + Vector2(14, 6), head + Vector2(15, 14), head + Vector2(6, 15), head + Vector2(1, 9)], data.color_primary.darkened(0.2), 0.2, 0.25, false)
	_blob(ci, cx, [head + Vector2(4, -6), head + Vector2(16, -6), head + Vector2(18, 5), head + Vector2(6, 6)], Color(0.1, 0.13, 0.22), 0.5, 0.1, false)
	ci.draw_line(cx * (head + Vector2(7, -2)), cx * (head + Vector2(16, -2)), Color(0.4, 0.88, 1.0, 0.9), 2.2 * k, true)
	ci.draw_arc(hc, 13.5 * k, deg_to_rad(10.0), deg_to_rad(95.0), 8, Color(0.1, 0.1, 0.15), 3.4 * k, true)
