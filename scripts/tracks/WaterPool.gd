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


func _draw() -> void:
	if _ground.size() < 2:
		return
	var top := PackedVector2Array()
	var x := x0
	while x < x1:
		top.append(Vector2(x, _surface_y(x)))
		x += COLUMN
	top.append(Vector2(x1, _surface_y(x1)))
	var depth := _depth()
	var light := Color(minf(color.r * 1.35 + 0.18, 1.0), minf(color.g * 1.35 + 0.2, 1.0), minf(color.b * 1.35 + 0.2, 1.0))
	var deep := Color(color.r * 0.42, color.g * 0.45, color.b * 0.5)
	# Cuerpo: transparente y luminoso arriba, turbio y oscuro en el fondo (degradado vertical real).
	var body := PackedVector2Array(top)
	var cols := PackedColorArray()
	for i in top.size():
		cols.append(Color(light.r, light.g, light.b, 0.30))
	for i in range(_ground.size() - 1, -1, -1):
		body.append(_ground[i] + Vector2(0.0, 4.0))
		cols.append(Color(deep.r, deep.g, deep.b, 0.93))
	if body.size() >= 3 and Geometry2D.triangulate_polygon(body).size() > 0:
		draw_polygon(body, cols)
	# Franja luminosa bajo la superficie (la luz atraviesa la capa de agua).
	var sheen := PackedVector2Array(top)
	var sheen_cols := PackedColorArray()
	for p in top:
		sheen_cols.append(Color(1, 1, 1, 0.2))
	for i in range(top.size() - 1, -1, -1):
		sheen.append(top[i] + Vector2(0.0, minf(depth * 0.35, 26.0)))
		sheen_cols.append(Color(1, 1, 1, 0.0))
	draw_polygon(sheen, sheen_cols)
	# Rayos de luz que bajan en diagonal y se mueven.
	for k in 7:
		var sx := x0 + (x1 - x0) * (0.08 + 0.13 * k) + sin(_time * 0.6 + k * 2.1) * 18.0
		var sy := _surface_y(sx) + 2.0
		var len := depth * (0.55 + 0.25 * fposmod(k * 0.37, 1.0))
		var shaft := PackedVector2Array([Vector2(sx, sy), Vector2(sx + 12.0, sy), Vector2(sx + 12.0 + len * 0.45 + 10.0, sy + len), Vector2(sx + len * 0.45 - 4.0, sy + len)])
		var a0 := 0.13 + 0.05 * sin(_time * 1.4 + k)
		draw_polygon(shaft, PackedColorArray([Color(1, 1, 1, a0), Color(1, 1, 1, a0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0)]))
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
	# Reflejos del cielo sobre la superficie.
	for k in 6:
		var rx := x0 + (x1 - x0) * (0.12 + 0.15 * k) + sin(_time * 1.3 + k) * 10.0
		var o := 5.0 + (k % 3) * 5.0
		draw_line(Vector2(rx, _surface_y(rx) + o), Vector2(rx + 26.0, _surface_y(rx + 26.0) + o), Color(1, 1, 1, 0.3), 2.0, true)
	# Borde de la superficie, brillo y espuma donde la ola es fuerte.
	draw_polyline(top, Color(1, 1, 1, 0.55), 2.2, true)
	var shine := PackedVector2Array()
	for p in top:
		shine.append(p + Vector2(0.0, 5.0))
	draw_polyline(shine, Color(1, 1, 1, 0.14), 4.0, true)
	for i in range(1, top.size() - 1):
		var steep := absf(top[i + 1].y - top[i - 1].y)
		var foam := clampf((steep - 3.0) / 10.0 + absf(_height_at(top[i].x)) / 22.0 - 0.15, 0.0, 1.0)
		if foam > 0.05:
			draw_circle(top[i] + Vector2(0.0, -1.0), 2.4 + foam * 2.6, Color(1, 1, 1, 0.6 * foam))
	# Destellos puntuales que titilan.
	for i in 10:
		var tw := sin(_time * 3.0 + float(i) * 1.9)
		if tw > 0.55:
			var sxp := x0 + (x1 - x0) * fposmod(float(i) * 0.31 + 0.07, 1.0)
			draw_circle(Vector2(sxp, _surface_y(sxp) - 1.0), 1.8 * tw, Color(1, 1, 1, 0.85))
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
