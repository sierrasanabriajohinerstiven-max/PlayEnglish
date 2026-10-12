class_name TunnelPass
extends Node2D
## Túnel bajo tierra: la pista baja por un hueco del terreno y sigue por un corredor bajo la superficie,
## que continúa arriba como si nada. Del techo cuelgan estalactitas y adornos del mapa; tocarlo mata
## (lo comprueba TrackManager con `is_hitting_ceiling`).

const THICK := 230.0         ## Grosor de tierra entre la superficie y el techo del corredor.
const LAMP_GAP := 560.0
const STEP := 20.0
const BLEND := 500.0         ## Largo en que la superficie se separa del terreno al entrar y se une al salir.

var rock: Color = Color(0.36, 0.26, 0.2)
var crust: Color = Color(0.7, 0.35, 0.2)
var style: StringName = &"stones"

var _x0: float = 0.0
var _x1: float = 0.0
var _ground: PackedVector2Array = PackedVector2Array()
var _back: Node2D
var _lamps: Node2D
var _t: float = 0.0


## Superficie del terreno sobre el túnel: nivel de la entrada con ondulaciones suaves.
static func surface_y(ground: PackedVector2Array, x: float, x0: float, x1: float) -> float:
	var gy := TrackProfile.height_at(ground, x)
	var level := TrackProfile.height_at(ground, x0) - 30.0 + sin(x * 0.004) * 22.0 + sin(x * 0.011) * 10.0
	var w := smoothstep(x0, x0 + BLEND, x) * (1.0 - smoothstep(x1 - BLEND, x1, x))
	return minf(lerpf(gy, level, w), gy)


static func ceiling_y(ground: PackedVector2Array, x: float, x0: float, x1: float) -> float:
	return surface_y(ground, x, x0, x1) + THICK


## Altura libre entre el techo y el suelo (0 = al aire libre).
static func headroom(ground: PackedVector2Array, x: float, x0: float, x1: float) -> float:
	if x <= x0 or x >= x1:
		return 0.0
	return maxf(TrackProfile.height_at(ground, x) - ceiling_y(ground, x, x0, x1), 0.0)


func build(ground: PackedVector2Array, x0: float, x1: float, p_rock: Color, p_crust: Color) -> void:
	_ground = ground
	_x0 = x0
	_x1 = x1
	rock = p_rock
	crust = p_crust
	z_index = 12
	_back = Node2D.new()
	_back.z_as_relative = false
	_back.z_index = -1
	_back.draw.connect(_draw_back)
	add_child(_back)
	_back.queue_redraw()
	_lamps = Node2D.new()
	_lamps.draw.connect(_draw_lamps)
	add_child(_lamps)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_lamps.queue_redraw()


func _gy(x: float) -> float:
	return TrackProfile.height_at(_ground, x)


func _top(x: float) -> float:
	return surface_y(_ground, x, _x0, _x1)


func _roof(x: float) -> float:
	return minf(ceiling_y(_ground, x, _x0, _x1), _gy(x))


func _covered(x: float) -> bool:
	return headroom(_ground, x, _x0, _x1) > 40.0


func _xs() -> PackedFloat32Array:
	var xs := PackedFloat32Array()
	var x := _x0
	while x < _x1:
		xs.append(x)
		x += STEP
	xs.append(_x1)
	return xs


## Tramos continuos de x donde `test` se cumple (para no dibujar polígonos de grosor cero).
func _runs(test: Callable) -> Array:
	var runs: Array = []
	var cur := PackedFloat32Array()
	for x in _xs():
		if test.call(x):
			cur.append(x)
		else:
			if cur.size() > 1:
				runs.append(cur)
			cur = PackedFloat32Array()
	if cur.size() > 1:
		runs.append(cur)
	return runs


func _stone(canvas: CanvasItem, p: Vector2, r: float, seed_i: int, col: Color, edge: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := TAU * float(k) / 10.0
		var n := 1.0 + (fposmod(sin(float(seed_i * 31 + k) * 12.9898) * 43758.5453, 1.0) - 0.5) * 0.3
		pts.append(p + Vector2(cos(a) * r * n, sin(a) * r * 0.78 * n))
	canvas.draw_colored_polygon(pts, col)
	canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), edge, 3.0)
	canvas.draw_circle(p + Vector2(-r * 0.28, -r * 0.3), r * 0.22, col.lightened(0.28))


## Pared del fondo de la cueva, entre el techo y el suelo.
func _draw_back() -> void:
	var wall_top := rock.darkened(0.9)
	var wall_bottom := rock.darkened(0.7)
	for run in _runs(func(x: float) -> bool: return _covered(x)):
		var poly := PackedVector2Array()
		var cols := PackedColorArray()
		for x in run:
			poly.append(Vector2(x, _roof(x)))
			cols.append(wall_top)
		for i in range(run.size() - 1, -1, -1):
			poly.append(Vector2(run[i], _gy(run[i])))
			cols.append(wall_bottom)
		_back.draw_polygon(poly, cols)
	var ex := _x0 + 300.0
	var en := 0
	while ex < _x1 - 200.0:
		var ej := fposmod(sin(float(en) * 53.1) * 43758.5453, 1.0)
		if headroom(_ground, ex, _x0, _x1) > 220.0:
			var ey := lerpf(_roof(ex), _gy(ex), 0.25 + 0.4 * ej)
			var ec := Color(0.5, 1.0, 0.4, 0.85) if en % 2 == 0 else Color(1.0, 0.25, 0.2, 0.85)
			for sx in [-9.0, 9.0]:
				_back.draw_circle(Vector2(ex + sx, ey), 6.0, Color(ec.r, ec.g, ec.b, 0.18))
				_back.draw_circle(Vector2(ex + sx, ey), 2.6, ec)
		ex += 380.0 + ej * 520.0
		en += 1
	var lx := _x0 + LAMP_GAP * 0.5
	while lx < _x1:
		if headroom(_ground, lx, _x0, _x1) > 200.0:
			var ly := _roof(lx)
			for i in 5:
				_back.draw_circle(Vector2(lx, ly + 60.0), 150.0 - float(i) * 26.0, Color(1.0, 0.9, 0.55, 0.05 + float(i) * 0.02))
		lx += LAMP_GAP


func _draw() -> void:
	var edge := Color(0.05, 0.03, 0.04)
	# Masa de tierra entre la superficie y el techo del corredor.
	for run in _runs(func(x: float) -> bool: return _roof(x) - _top(x) > 3.0):
		var body := PackedVector2Array()
		for x in run:
			body.append(Vector2(x, _top(x)))
		for i in range(run.size() - 1, -1, -1):
			body.append(Vector2(run[i], _roof(run[i])))
		draw_colored_polygon(body, rock)
		var n := 0
		var sx: float = run[0] + 30.0
		while sx < run[run.size() - 1] - 30.0:
			var top := _top(sx)
			var floor_y := _roof(sx)
			var rows := mini(int((floor_y - top) / 90.0), 3)
			for r in rows:
				var jitter := fposmod(sin(float(n * 7 + r) * 78.233) * 43758.5453, 1.0)
				var y := floor_y - 40.0 - float(r) * 80.0 - jitter * 20.0
				if y > top + 24.0:
					_stone(self, Vector2(sx + jitter * 40.0, y), 14.0 + 16.0 * fposmod(jitter * 9.7, 1.0), n * 13 + r, rock.lightened(0.16 + (jitter - 0.5) * 0.28), Color(0.05, 0.03, 0.03, 0.85))
			sx += 62.0
			n += 1
		for layer in [[40.0, 0.12, 14.0], [110.0, 0.24, 18.0]]:
			var strata := PackedVector2Array()
			for x in run:
				strata.append(Vector2(x, minf(_top(x) + layer[0], _roof(x))))
			draw_polyline(strata, Color(rock.darkened(layer[1]), 0.75), layer[2])
		var crust_line := PackedVector2Array()
		for x in run:
			crust_line.append(Vector2(x, _top(x)))
		draw_polyline(crust_line, Color(0, 0, 0, 0.22), 14.0)
		draw_polyline(crust_line, crust, 15.0)
		draw_polyline(crust_line, crust.lightened(0.35), 4.0)

	# Borde del techo con piedras, lámparas y lo que cuelga.
	for run in _runs(func(x: float) -> bool: return _covered(x)):
		var roof_line := PackedVector2Array()
		for x in run:
			roof_line.append(Vector2(x, _roof(x)))
		draw_polyline(roof_line, edge, 9.0)
		draw_polyline(roof_line, crust.darkened(0.2), 5.0)
		var px: float = run[0] + 20.0
		var k := 0
		while px < run[run.size() - 1] - 20.0:
			_stone(self, Vector2(px, _roof(px) - 8.0), 20.0 + 6.0 * fposmod(float(k) * 0.37, 1.0), 400 + k, rock.lightened(0.16), Color(0.05, 0.03, 0.03, 0.85))
			px += 48.0
			k += 1
	var hx := _x0 + 200.0
	var hn := 0
	while hx < _x1 - 200.0:
		var hj := fposmod(sin(float(hn) * 91.7) * 43758.5453, 1.0)
		if headroom(_ground, hx, _x0, _x1) > 160.0:
			_hanging(Vector2(hx, _roof(hx) + 4.0), hn, hj)
		hx += 70.0 + hj * 90.0
		hn += 1
	# Piedras en el borde del suelo del corredor.
	var fx := _x0 + 30.0
	var fk := 0
	while fx < _x1 - 30.0:
		if _covered(fx):
			_stone(self, Vector2(fx, _gy(fx) + 12.0), 14.0 + 5.0 * fposmod(float(fk) * 0.53, 1.0), 700 + fk, rock.lightened(0.16), Color(0.05, 0.03, 0.03, 0.85))
		fx += 44.0
		fk += 1


func _hanging(p: Vector2, n: int, j: float) -> void:
	var edge := Color(0.05, 0.03, 0.04)
	match style:
		&"crystals":
			var col := Color(0.62, 0.5, 1.0) if n % 2 == 0 else Color(0.4, 0.85, 1.0)
			var h := 34.0 + j * 40.0
			draw_circle(p + Vector2(0, h * 0.6), h * 0.9, Color(col.r, col.g, col.b, 0.12))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 0), p + Vector2(9, 0), p + Vector2(0, h)]), col.lightened(0.15))
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, 0), p + Vector2(9, 0), p + Vector2(0, h)]), col.darkened(0.2))
			draw_polyline(PackedVector2Array([p + Vector2(-9, 0), p + Vector2(0, h), p + Vector2(9, 0)]), edge, 2.0)
		&"pipes":
			var len := 30.0 + j * 40.0
			draw_line(p, p + Vector2(0, len), edge, 7.0)
			draw_line(p, p + Vector2(0, len), Color(0.55, 0.42, 0.3), 4.0)
			draw_circle(p + Vector2(0, len), 6.0, edge)
			draw_circle(p + Vector2(0, len), 3.5, Color(0.8, 0.55, 0.2))
		&"bones":
			var len := 26.0 + j * 38.0
			draw_line(p, p + Vector2(0, len), Color(0.3, 0.22, 0.12), 2.0)
			draw_circle(p + Vector2(0, len + 6.0), 7.0, Color(0.9, 0.86, 0.74))
			draw_circle(p + Vector2(-2.5, len + 5.0), 1.8, edge)
			draw_circle(p + Vector2(2.5, len + 5.0), 1.8, edge)
		&"shells":
			var len := 40.0 + j * 40.0
			var pts := PackedVector2Array()
			for k in 8:
				pts.append(p + Vector2(sin(float(k) * 0.9 + float(n)) * 6.0, float(k) * len / 7.0))
			draw_polyline(pts, Color(0.12, 0.45, 0.3), 5.0)
			draw_polyline(pts, Color(0.25, 0.7, 0.4), 3.0)
		_:
			if n % 3 == 0:
				var len := 40.0 + j * 40.0
				var pts := PackedVector2Array()
				for k in 8:
					pts.append(p + Vector2(sin(float(k) * 0.8 + float(n)) * 5.0, float(k) * len / 7.0))
				draw_polyline(pts, Color(0.1, 0.35, 0.12), 4.0)
				for k in 3:
					draw_circle(pts[2 + k * 2], 4.0, Color(0.3, 0.65, 0.2))
			else:
				var h := 26.0 + j * 44.0
				draw_colored_polygon(PackedVector2Array([p + Vector2(-11, 0), p + Vector2(11, 0), p + Vector2(2.0 * (j - 0.5), h)]), rock.lightened(0.1))
				draw_polyline(PackedVector2Array([p + Vector2(-11, 0), p + Vector2(2.0 * (j - 0.5), h), p + Vector2(11, 0)]), edge, 2.5)


## Lámparas que parpadean, niebla baja y gotas: lo que hace tétrico el corredor.
func _draw_lamps() -> void:
	var edge := Color(0.05, 0.03, 0.04)
	var lx := _x0 + LAMP_GAP * 0.5
	var n := 0
	while lx < _x1:
		if headroom(_ground, lx, _x0, _x1) > 200.0:
			var ly := _roof(lx)
			var flick := 0.55 + 0.45 * sin(_t * (6.0 + float(n % 3)) + float(n) * 2.1) * sin(_t * 2.3 + float(n))
			if fposmod(_t * 0.7 + float(n) * 0.37, 7.0) < 0.12:
				flick = 0.05
			var lamp := Color(0.75, 1.0, 0.7) if style == &"stones" else Color(1.0, 0.85, 0.5)
			_lamps.draw_line(Vector2(lx, ly), Vector2(lx, ly + 26.0), edge, 3.0)
			_lamps.draw_circle(Vector2(lx, ly + 32.0), 9.0, Color(lamp.r, lamp.g, lamp.b, 0.35 + 0.65 * flick))
			_lamps.draw_arc(Vector2(lx, ly + 32.0), 9.0, 0.0, TAU, 14, edge, 2.0)
			for k in 4:
				_lamps.draw_circle(Vector2(lx, ly + 80.0), 130.0 - float(k) * 28.0, Color(lamp.r, lamp.g, lamp.b, (0.03 + float(k) * 0.015) * flick))
		lx += LAMP_GAP
		n += 1
	for run in _runs(func(x: float) -> bool: return headroom(_ground, x, _x0, _x1) > 200.0):
		var mist := PackedVector2Array()
		var cols := PackedColorArray()
		for x in run:
			mist.append(Vector2(x, _gy(x) - 90.0))
			cols.append(Color(0.7, 0.85, 0.8, 0.0))
		for i in range(run.size() - 1, -1, -1):
			mist.append(Vector2(run[i], _gy(run[i]) + 4.0))
			cols.append(Color(0.7, 0.85, 0.8, 0.2 + 0.05 * sin(_t * 0.8 + run[i] * 0.003)))
		_lamps.draw_polygon(mist, cols)
	var dx := _x0 + 420.0
	var dn := 0
	while dx < _x1 - 300.0:
		if headroom(_ground, dx, _x0, _x1) > 200.0:
			var fall := fposmod(_t * 1.4 + float(dn) * 0.53, 1.0)
			var y0 := _roof(dx) + 20.0
			var y1 := _gy(dx) - 6.0
			_lamps.draw_circle(Vector2(dx, lerpf(y0, y1, fall * fall)), 2.6, Color(0.6, 0.85, 1.0, 0.8 * (1.0 - fall * 0.4)))
		dx += 330.0
		dn += 1
