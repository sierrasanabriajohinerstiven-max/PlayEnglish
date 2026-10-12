class_name WoodRamp
extends Node2D
## Estructura dibujada sobre un tramo de la pista: rampa de madera (tablones y vigas) o, con `coaster`,
## caballete de acero de montaña rusa (rieles, postes y cruces). Solo dibujo; la colisión es el terreno
## de siempre.

const THICK := 46.0          ## Grosor de la plataforma bajo la superficie (px).
const PLANK := 26.0          ## Ancho de cada tablón (px).
const BEAM_GAP := 150.0      ## Separación entre vigas de apoyo (px).
const POST_GAP := 130.0      ## Separación entre postes de la montaña rusa (px).

var coaster: bool = false
var style: StringName = &"madera"

var _top: PackedVector2Array = PackedVector2Array()
var _base_y: float = 0.0


## `ground`: perfil de la pista. La estructura va de x0 a x1.
func build(ground: PackedVector2Array, x0: float, x1: float) -> void:
	for p in ground:
		if p.x >= x0 and p.x <= x1:
			_top.append(p)
	if _top.size() < 2:
		return
	_base_y = 0.0
	for p in _top:
		_base_y = maxf(_base_y, p.y)
	_base_y += THICK + 90.0
	z_index = 3
	queue_redraw()


func _draw() -> void:
	if _top.size() < 2:
		return
	if coaster:
		_draw_coaster()
	elif style == &"barco":
		_draw_hull()
	elif style == &"piedra":
		_draw_stone()
	else:
		_draw_wood()


static func style_for(biome: StringName) -> StringName:
	match biome:
		&"oceano":
			return &"barco"
		&"selva", &"piramide":
			return &"piedra"
		_:
			return &"madera"


func _draw_wood() -> void:
	var dark := Color(0.30, 0.18, 0.09)
	var wood := Color(0.62, 0.40, 0.20)
	var light := Color(0.80, 0.58, 0.32)
	var edge := Color(0.10, 0.06, 0.03)
	var x := _top[0].x + BEAM_GAP * 0.5
	while x < _top[_top.size() - 1].x:
		var y := TrackProfile.height_at(_top, x)
		draw_rect(Rect2(x - 9.0, y + THICK, 18.0, _base_y - y - THICK), dark)
		draw_rect(Rect2(x - 9.0, y + THICK, 18.0, _base_y - y - THICK), edge, false, 2.0)
		x += BEAM_GAP
	var poly := PackedVector2Array()
	for p in _top:
		poly.append(p)
	for i in range(_top.size() - 1, -1, -1):
		poly.append(_top[i] + Vector2(0.0, THICK))
	draw_colored_polygon(poly, wood)
	var px := _top[0].x
	var end_x := _top[_top.size() - 1].x
	while px < end_x:
		var a := Vector2(px, TrackProfile.height_at(_top, px))
		draw_line(a, a + Vector2(0.0, THICK), dark, 2.0)
		px += PLANK
	draw_polyline(_top, light, 6.0)
	draw_polyline(_top, edge, 2.0)
	var bottom := PackedVector2Array()
	for p in _top:
		bottom.append(p + Vector2(0.0, THICK))
	draw_polyline(bottom, edge, 3.0)


func _draw_coaster() -> void:
	var steel := Color(0.34, 0.40, 0.52)
	var steel_dark := Color(0.14, 0.17, 0.24)
	var rail := Color(0.92, 0.38, 0.30)
	var edge := Color(0.05, 0.06, 0.10)
	var x0 := _top[0].x
	var x1 := _top[_top.size() - 1].x
	# Postes con cruces entre cada par, hasta el suelo plano de abajo.
	var x := x0 + POST_GAP * 0.5
	var prev_x := -INF
	var prev_y := 0.0
	while x < x1:
		var y := TrackProfile.height_at(_top, x) + THICK
		draw_line(Vector2(x, y), Vector2(x, _base_y), edge, 11.0)
		draw_line(Vector2(x, y), Vector2(x, _base_y), steel, 6.0)
		if prev_x > -INF:
			var low := maxf(y, prev_y) + 36.0
			draw_line(Vector2(prev_x, prev_y + 10.0), Vector2(x, low), steel_dark, 4.0)
			draw_line(Vector2(x, y + 10.0), Vector2(prev_x, low), steel_dark, 4.0)
		prev_x = x
		prev_y = y
		x += POST_GAP
	# Viga bajo la vía y vía con travesaños.
	var beam := PackedVector2Array()
	for p in _top:
		beam.append(p + Vector2(0.0, 6.0))
	for i in range(_top.size() - 1, -1, -1):
		beam.append(_top[i] + Vector2(0.0, 34.0))
	draw_colored_polygon(beam, steel)
	var tx := x0
	while tx < x1:
		var a := Vector2(tx, TrackProfile.height_at(_top, tx))
		draw_line(a + Vector2(0.0, 6.0), a + Vector2(0.0, 30.0), steel_dark, 3.0)
		tx += 20.0
	draw_polyline(_top, edge, 9.0)
	draw_polyline(_top, rail, 4.0)
	var under := PackedVector2Array()
	for p in _top:
		under.append(p + Vector2(0.0, 34.0))
	draw_polyline(under, edge, 3.0)


## Casco de un barco hundido: tablas oscuras, ojos de buey, algas y percebes.
func _draw_hull() -> void:
	var wood := Color(0.34, 0.27, 0.19)
	var dark := Color(0.17, 0.13, 0.09)
	var edge := Color(0.05, 0.06, 0.05)
	var x0 := _top[0].x
	var x1 := _top[_top.size() - 1].x
	var poly := PackedVector2Array()
	for p in _top:
		poly.append(p)
	for i in range(_top.size() - 1, -1, -1):
		poly.append(_top[i] + Vector2(0.0, THICK + 30.0))
	draw_colored_polygon(poly, wood)
	var px := x0
	while px < x1:
		var a := Vector2(px, TrackProfile.height_at(_top, px))
		draw_line(a, a + Vector2(0.0, THICK + 30.0), dark, 2.0)
		px += 38.0
	for k in 3:
		var off := 10.0 + float(k) * 14.0
		var pl := PackedVector2Array()
		for p in _top:
			pl.append(p + Vector2(0.0, off))
		draw_polyline(pl, Color(dark, 0.7), 2.0)
	var hx := x0 + 140.0
	while hx < x1 - 60.0:
		var c := Vector2(hx, TrackProfile.height_at(_top, hx) + 34.0)
		draw_circle(c, 12.0, edge)
		draw_circle(c, 8.0, Color(0.25, 0.5, 0.55))
		hx += 170.0
	var bx := x0 + 60.0
	var n := 0
	while bx < x1:
		var c2 := Vector2(bx, TrackProfile.height_at(_top, bx) + 10.0 + float(n % 3) * 12.0)
		draw_circle(c2, 5.0, Color(0.72, 0.75, 0.7))
		draw_circle(c2, 2.0, edge)
		if n % 4 == 0:
			draw_line(c2, c2 + Vector2(4.0, 56.0), Color(0.2, 0.5, 0.35), 5.0)
		bx += 53.0
		n += 1
	var bottom := PackedVector2Array()
	for p in _top:
		bottom.append(p + Vector2(0.0, THICK + 30.0))
	draw_polyline(bottom, edge, 3.0)
	draw_polyline(_top, Color(0.52, 0.42, 0.28), 6.0)
	draw_polyline(_top, edge, 2.0)
	for k in 3:
		var rx := x0 + 120.0 + float(k) * (x1 - x0 - 240.0) * 0.5
		var ry := TrackProfile.height_at(_top, rx)
		draw_line(Vector2(rx, ry), Vector2(rx + 3.0, ry - 46.0 - float(k) * 8.0), edge, 7.0)
		draw_line(Vector2(rx, ry), Vector2(rx + 3.0, ry - 46.0 - float(k) * 8.0), wood.lightened(0.1), 4.0)


## Rampa de bloques de piedra con musgo, como las ruinas y las pirámides.
func _draw_stone() -> void:
	var stone := Color(0.55, 0.52, 0.45)
	var dark := Color(0.3, 0.28, 0.24)
	var edge := Color(0.08, 0.07, 0.05)
	var depth := THICK + 40.0
	var poly := PackedVector2Array()
	for p in _top:
		poly.append(p)
	for i in range(_top.size() - 1, -1, -1):
		poly.append(_top[i] + Vector2(0.0, depth))
	draw_colored_polygon(poly, stone)
	for row in 3:
		var off := 12.0 + float(row) * 24.0
		var line := PackedVector2Array()
		for p in _top:
			line.append(p + Vector2(0.0, off))
		draw_polyline(line, Color(dark, 0.8), 2.0)
		var bx := _top[0].x + float(row % 2) * 40.0
		while bx < _top[_top.size() - 1].x:
			var a := Vector2(bx, TrackProfile.height_at(_top, bx) + off)
			draw_line(a, a + Vector2(0.0, 24.0), Color(dark, 0.8), 2.0)
			bx += 80.0
	var mx := _top[0].x
	var n := 0
	while mx < _top[_top.size() - 1].x:
		var m := Vector2(mx, TrackProfile.height_at(_top, mx))
		draw_circle(m + Vector2(0.0, 5.0), 9.0 + float(n % 3) * 2.0, Color(0.25, 0.5, 0.2, 0.9))
		mx += 54.0
		n += 1
	draw_polyline(_top, Color(0.72, 0.68, 0.58), 6.0)
	draw_polyline(_top, edge, 2.0)
	var bottom := PackedVector2Array()
	for p in _top:
		bottom.append(p + Vector2(0.0, depth))
	draw_polyline(bottom, edge, 3.0)
