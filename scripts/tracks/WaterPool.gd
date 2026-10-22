class_name WaterPool
extends Node2D
## Charco de agua con superficie simulada: una columna de resortes acoplados reacciona a las
## ruedas (olas que se propagan, estela, chapoteo), con ondas circulares, espuma, cuerpo
## translúcido con profundidad y destellos. Se dibuja POR ENCIMA de la moto (z alto) con
## transparencia, así las ruedas se ven realmente sumergidas.
## La física del agua vive en VehiclePhysics; esto es solo la parte visual.

const COLUMN := 10.0          ## Separación (px) entre columnas de la simulación.
const STEP := 1.0 / 60.0
const SPRING := 0.022         ## Fuerza que devuelve la superficie a su nivel.
const DAMPING := 0.034
const SPREAD := 0.2           ## Cuánto se contagian las olas a las columnas vecinas.
const MAX_HEIGHT := 16.0

var x0: float = 0.0
var x1: float = 0.0
var level_y: float = 0.0
var color: Color = Color(0.45, 0.33, 0.22, 0.72)

var _ground: PackedVector2Array = PackedVector2Array()   ## Suelo bajo el agua (para el cuerpo).
var _time: float = 0.0
var _acc: float = 0.0
var _h: PackedFloat32Array = PackedFloat32Array()
var _v: PackedFloat32Array = PackedFloat32Array()
var _ripples: Array[Dictionary] = []
var _col_x: PackedFloat32Array = PackedFloat32Array()
var _col_gy: PackedFloat32Array = PackedFloat32Array()


func build(p_x0: float, p_x1: float, p_level_y: float, ground_points: PackedVector2Array, p_color: Color) -> void:
	x0 = p_x0
	x1 = p_x1
	level_y = p_level_y
	color = p_color
	z_index = 11
	for p in ground_points:
		if p.x >= x0 and p.x <= x1:
			_ground.append(p)
	var n := int((x1 - x0) / COLUMN) + 2
	_h.resize(n)
	_v.resize(n)
	_build_columns()
	add_to_group(&"water_pool")
	set_process(false)
	var vis := VisibleOnScreenNotifier2D.new()
	vis.rect = Rect2(x0 - 60.0, level_y - 140.0, x1 - x0 + 120.0, 340.0)
	vis.screen_entered.connect(func() -> void: set_process(true))
	vis.screen_exited.connect(func() -> void: set_process(false))
	add_child(vis)


func contains_x(x: float) -> bool:
	return x >= x0 and x <= x1


## Empuja la superficie en `x` (negativo = hunde, positivo = levanta) y propaga la ola.
func disturb(x: float, impulse: float) -> void:
	var i := clampi(roundi((x - x0) / COLUMN), 1, _h.size() - 2)
	_v[i] += impulse
	_v[i - 1] += impulse * 0.5
	_v[i + 1] += impulse * 0.5


## Onda circular que se abre desde `x` (entrada de una rueda, caída de una pieza...).
func add_ripple(x: float, strength: float = 1.0) -> void:
	_ripples.append({"x": x, "age": 0.0, "s": clampf(strength, 0.3, 2.0)})
	if _ripples.size() > 8:
		_ripples.pop_front()


func _process(delta: float) -> void:
	_time += delta
	_acc += delta
	var steps := 0
	while _acc >= STEP and steps < 4:
		_simulate()
		_acc -= STEP
		steps += 1
	for r in _ripples:
		r.age = float(r.age) + delta
	while not _ripples.is_empty() and float(_ripples[0].age) > 1.4:
		_ripples.pop_front()
	queue_redraw()


func _simulate() -> void:
	var n := _h.size()
	for i in range(1, n - 1):
		_v[i] += -SPRING * _h[i] - DAMPING * _v[i]
	var ld := PackedFloat32Array()
	var rd := PackedFloat32Array()
	ld.resize(n)
	rd.resize(n)
	for pass_i in 2:
		for i in range(1, n - 1):
			ld[i] = SPREAD * (_h[i] - _h[i - 1])
			rd[i] = SPREAD * (_h[i] - _h[i + 1])
		for i in range(1, n - 1):
			if i > 1:
				_v[i - 1] += ld[i]
				_h[i - 1] += ld[i]
			if i < n - 2:
				_v[i + 1] += rd[i]
				_h[i + 1] += rd[i]
	for i in range(1, n - 1):
		_h[i] = clampf(_h[i] + _v[i], -MAX_HEIGHT, MAX_HEIGHT)


func _height_at(x: float) -> float:
	var f := (x - x0) / COLUMN
	var i := clampi(int(floor(f)), 0, _h.size() - 2)
	return lerpf(_h[i], _h[i + 1], clampf(f - i, 0.0, 1.0))


func _surface_y(x: float) -> float:
	return level_y + _height_at(x) + sin(x * 0.045 + _time * 2.4) * 1.6 + sin(x * 0.11 - _time * 3.1) * 0.9


## Profundidad máxima del charco (px bajo la superficie).
func _depth() -> float:
	var deepest := level_y
	for p in _ground:
		deepest = maxf(deepest, p.y)
	return maxf(deepest - level_y, 20.0)


## Columnas de dibujo: x fija y altura del suelo bajo cada una (el suelo no cambia, se calcula una vez).
func _build_columns() -> void:
	_col_x.clear()
	_col_gy.clear()
	var x := x0
	while x < x1:
		_col_x.append(x)
		_col_gy.append(_ground_at(x))
		x += COLUMN
	_col_x.append(x1)
	_col_gy.append(_ground_at(x1))


func _ground_at(x: float) -> float:
	var n := _ground.size()
	if n == 0:
		return level_y
	if x <= _ground[0].x:
		return _ground[0].y
	if x >= _ground[n - 1].x:
		return _ground[n - 1].y
	var lo := 0
	var hi := n - 1
	while hi - lo > 1:
		var mid := (lo + hi) >> 1
		if _ground[mid].x <= x:
			lo = mid
		else:
			hi = mid
	var a := _ground[lo]
	var b := _ground[hi]
	return lerpf(a.y, b.y, (x - a.x) / maxf(b.x - a.x, 0.001))


func _draw() -> void:
	if _ground.size() < 2 or _col_x.size() < 2:
		return
	var n := _col_x.size()
	# Superficie siempre por encima del suelo (una ola nunca lo atraviesa): así no hay polígonos rotos.
	var top := PackedVector2Array()
	for i in n:
		top.append(Vector2(_col_x[i], minf(_surface_y(_col_x[i]), _col_gy[i] - 1.0)))
	var depth := _depth()
	var light := Color(minf(color.r * 1.35 + 0.18, 1.0), minf(color.g * 1.35 + 0.2, 1.0), minf(color.b * 1.35 + 0.2, 1.0))
	var deep := Color(color.r * 0.42, color.g * 0.45, color.b * 0.5)
	var c_top := Color(light.r, light.g, light.b, 0.30)
	var c_bot := Color(deep.r, deep.g, deep.b, 0.93)
	var no_uv := PackedVector2Array()
	var sheen_h := minf(depth * 0.35, 26.0)
	var s_top := Color(1, 1, 1, 0.2)
	var s_bot := Color(1, 1, 1, 0.0)
	# Cuerpo y franja luminosa: tiras de cuadriláteros (sin triangulación, nunca fallan ni parpadean).
	for i in n - 1:
		var a := top[i]
		var b := top[i + 1]
		var ga := Vector2(_col_x[i], _col_gy[i] + 4.0)
		var gb := Vector2(_col_x[i + 1], _col_gy[i + 1] + 4.0)
		draw_primitive(PackedVector2Array([a, b, gb, ga]), PackedColorArray([c_top, c_top, c_bot, c_bot]), no_uv)
		var sa := Vector2(a.x, minf(a.y + sheen_h, ga.y))
		var sb := Vector2(b.x, minf(b.y + sheen_h, gb.y))
		draw_primitive(PackedVector2Array([a, b, sb, sa]), PackedColorArray([s_top, s_top, s_bot, s_bot]), no_uv)
	# Rayos de luz que bajan en diagonal y se mueven despacio.
	for k in 7:
		var sx := x0 + (x1 - x0) * (0.08 + 0.13 * k) + sin(_time * 0.6 + k * 2.1) * 18.0
		var sy := _surface_y(sx) + 2.0
		var len := depth * (0.55 + 0.25 * fposmod(k * 0.37, 1.0))
		var a0 := 0.12 + 0.03 * sin(_time * 0.9 + k)
		var c0 := Color(1, 1, 1, a0)
		var c1 := Color(1, 1, 1, 0.0)
		draw_primitive(PackedVector2Array([Vector2(sx, sy), Vector2(sx + 12.0, sy), Vector2(sx + 12.0 + len * 0.45 + 10.0, sy + len), Vector2(sx + len * 0.45 - 4.0, sy + len)]), PackedColorArray([c0, c0, c1, c1]), no_uv)
	# Sedimento en suspensión: motas que flotan despacio.
	for i in 18:
		var f := fposmod(float(i) * 0.3819 + _time * 0.012 * (1.0 + float(i % 3)), 1.0)
		var px := x0 + (x1 - x0) * f
		var py := level_y + 12.0 + fposmod(float(i) * 37.0, maxf(depth - 22.0, 8.0)) + sin(_time * 0.9 + i) * 4.0
		draw_circle(Vector2(px, py), 1.2 + float(i % 3) * 0.5, Color(0.95, 0.9, 0.8, 0.22))
	# Orilla mojada: el barro bajo el agua es más oscuro.
	var wet := PackedVector2Array()
	for p in _ground:
		wet.append(p + Vector2(0.0, -1.0))
	draw_polyline(wet, Color(0.08, 0.05, 0.03, 0.5), 9.0, true)
	draw_polyline(wet, Color(0.2, 0.13, 0.08, 0.35), 4.0, true)
	# Reflejos del cielo sobre la superficie (fijos respecto a la ola: se desplazan con suavidad).
	for k in 6:
		var rx := x0 + (x1 - x0) * (0.12 + 0.15 * k) + sin(_time * 0.7 + k) * 8.0
		var o := 5.0 + (k % 3) * 5.0
		draw_line(Vector2(rx, _surface_y(rx) + o), Vector2(rx + 26.0, _surface_y(rx + 26.0) + o), Color(1, 1, 1, 0.26), 2.0, true)
	# Borde de la superficie, brillo y espuma donde la ola es fuerte.
	draw_polyline(top, Color(1, 1, 1, 0.55), 2.2, true)
	var shine := PackedVector2Array()
	for p in top:
		shine.append(p + Vector2(0.0, 5.0))
	draw_polyline(shine, Color(1, 1, 1, 0.14), 4.0, true)
	for i in range(1, top.size() - 1):
		var steep := absf(top[i + 1].y - top[i - 1].y)
		var foam := clampf((steep - 3.0) / 10.0 + absf(_height_at(top[i].x)) / 22.0 - 0.15, 0.0, 1.0)
		if foam > 0.02:
			draw_circle(top[i] + Vector2(0.0, -1.0), 2.4 + foam * 2.6, Color(1, 1, 1, 0.6 * foam))
	# Destellos que se encienden y se apagan con suavidad (sin saltos de aparecer y desaparecer).
	for i in 10:
		var tw := smoothstep(0.35, 1.0, sin(_time * 1.6 + float(i) * 1.9))
		if tw > 0.01:
			var sxp := x0 + (x1 - x0) * fposmod(float(i) * 0.31 + 0.07, 1.0)
			draw_circle(Vector2(sxp, _surface_y(sxp) - 1.0), 1.8 * tw, Color(1, 1, 1, 0.8 * tw))
	# Ondas circulares (vistas de canto = elipses planas).
	for r in _ripples:
		var age: float = r.age
		var rad := 6.0 + age * 90.0 * float(r.s)
		var a1 := clampf(1.0 - age / 1.4, 0.0, 1.0) * 0.55
		draw_set_transform(Vector2(float(r.x), _surface_y(float(r.x)) + 1.0), 0.0, Vector2(1.0, 0.16))
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 32, Color(1, 1, 1, a1), 3.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Orillas: espuma redondeada.
	for edge_x in [x0, x1]:
		draw_circle(Vector2(edge_x, _surface_y(edge_x)), 5.0, Color(1, 1, 1, 0.55))
		draw_circle(Vector2(edge_x + (8.0 if edge_x == x0 else -8.0), _surface_y(edge_x) + 1.0), 3.0, Color(1, 1, 1, 0.4))
