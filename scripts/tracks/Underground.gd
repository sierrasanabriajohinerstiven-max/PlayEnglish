class_name Underground
extends Node2D
## Lo que hay bajo la tierra en un trozo de pista: piedras con contorno, fósiles, cristales, venas de lava,
## tuberías, conchas o cráteres, y de vez en cuando una cueva. Es determinista (misma pista = mismo subsuelo).

const MIN_DEPTH := 46.0
const MAX_DEPTH := 300.0     ## Más abajo no se ve en pantalla.

var _points: PackedVector2Array
var _style: StringName = &"stones"
var _fill: Color = Color(0.5, 0.3, 0.2)
var _x0: float = 0.0


func generate(points: PackedVector2Array, style: StringName, fill: Color) -> void:
	_points = points
	_style = style
	_fill = fill
	_x0 = points[0].x
	queue_redraw()


func _r(i: int, salt: float) -> float:
	return fposmod(sin(float(i) * 12.9898 + salt * 78.233 + _x0 * 0.37) * 43758.5453, 1.0)


func _surface(x: float) -> float:
	return TrackProfile.height_at(_points, x)


func _blob(center: Vector2, rx: float, ry: float, seed_i: int, wobble: float = 0.16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 12:
		var a := TAU * float(k) / 12.0
		var n := 1.0 + (_r(seed_i * 13 + k, 3.0) - 0.5) * wobble * 2.0
		pts.append(center + Vector2(cos(a) * rx * n, sin(a) * ry * n))
	return pts


func _draw() -> void:
	if _points.size() < 2:
		return
	var xs := _points[0].x
	var xe := _points[_points.size() - 1].x
	var span := xe - xs
	var edge := Color(0.05, 0.03, 0.03, 0.85)
	var count := int(span / 170.0)
	# Cuevas: bolsas oscuras con borde de roca (una cada dos o tres trozos).
	if _r(0, 9.0) > 0.7:
		var cx := xs + span * (0.2 + 0.6 * _r(1, 9.0))
		var cd := 120.0 + 80.0 * _r(2, 9.0)
		var c := Vector2(cx, _surface(cx) + cd)
		if _style == &"ice":
			_ice_cave(c, 66.0 + 36.0 * _r(3, 9.0), 32.0 + 12.0 * _r(4, 9.0), 7)
			cd = -1.0
		var cave := _blob(c, 70.0 + 40.0 * _r(3, 9.0), 34.0 + 14.0 * _r(4, 9.0), 7, 0.22)
		if cd > 0.0:
			draw_colored_polygon(cave, _fill.darkened(0.72))
			draw_polyline(cave + PackedVector2Array([cave[0]]), edge, 4.0)
			if _style == &"lava" or _style == &"crystals":
				draw_circle(c + Vector2(0, 8), 22.0, _glow(0.25))
	for i in count:
		var x := xs + span * (float(i) + _r(i, 1.0) * 0.8 + 0.1) / float(count)
		var depth := MIN_DEPTH + (MAX_DEPTH - MIN_DEPTH) * _r(i, 2.0)
		var p := Vector2(x, _surface(x) + depth)
		var size := 12.0 + 26.0 * _r(i, 4.0)
		match _style:
			&"bones": _bone(p, size, i, edge)
			&"ice": _ice_crystal(p, size, i)
			&"crystals": _crystal(p, size, i, Color(0.78, 0.5, 1.0), edge)
			&"lava": _lava(p, size, i, edge)
			&"craters": _crater(p, size, i, edge)
			&"pipes": _pipe(p, size, i, edge)
			&"shells": _shell(p, size, i, edge)
			_: _stone(p, size, i, edge)
	if _style == &"pipes":
		return
	# Piedritas pequeñas más cerca de la superficie.
	for i in count:
		var x := xs + span * _r(i, 7.0)
		var p := Vector2(x, _surface(x) + 24.0 + 30.0 * _r(i, 8.0))
		_stone(p, 5.0 + 5.0 * _r(i, 6.0), 100 + i, edge)


func _glow(a: float) -> Color:
	match _style:
		&"lava": return Color(1.0, 0.5, 0.1, a)
		&"crystals": return Color(0.7, 0.4, 1.0, a)
		_: return Color(1, 1, 1, a)


func _stone(p: Vector2, size: float, i: int, edge: Color) -> void:
	var tone := (_r(i, 5.0) - 0.5) * 0.28
	var col := _fill.lightened(0.16 + tone)
	col.a = 1.0
	var pts := _blob(p, size, size * (0.72 + 0.2 * _r(i, 6.0)), i)
	draw_colored_polygon(pts, col)
	draw_polyline(pts + PackedVector2Array([pts[0]]), edge, 3.0)
	draw_circle(p + Vector2(-size * 0.28, -size * 0.3), size * 0.22, col.lightened(0.28))


func _bone(p: Vector2, size: float, i: int, edge: Color) -> void:
	var col := Color(0.93, 0.88, 0.75)
	if _r(i, 11.0) > 0.7:
		var skull := _blob(p, size * 0.8, size * 0.7, i, 0.1)
		draw_colored_polygon(skull, col)
		draw_polyline(skull + PackedVector2Array([skull[0]]), edge, 3.0)
		draw_circle(p + Vector2(-size * 0.28, -size * 0.05), size * 0.17, edge)
		draw_circle(p + Vector2(size * 0.28, -size * 0.05), size * 0.17, edge)
		return
	var a := _r(i, 12.0) * PI
	var d := Vector2(cos(a), sin(a)) * size
	draw_line(p - d, p + d, edge, size * 0.34 + 4.0)
	draw_line(p - d, p + d, col, size * 0.34)
	for end in [-1.0, 1.0]:
		var e: Vector2 = p + d * float(end)
		for k in [-1.0, 1.0]:
			var b: Vector2 = e + d.orthogonal().normalized() * size * 0.22 * float(k)
			draw_circle(b, size * 0.2 + 2.0, edge)
			draw_circle(b, size * 0.2, col)


func _crystal(p: Vector2, size: float, i: int, col: Color, edge: Color) -> void:
	# Racimo de prismas altos con punta afilada. Cada uno tiene una cara clara, una oscura y un brillo.
	var count := 3 if i % 2 == 0 else 2
	draw_circle(p + Vector2(0, -size * 0.6), size * 1.7, Color(col.r, col.g, col.b, 0.1))
	for k in count:
		var off := (float(k) - float(count - 1) * 0.5) * size * 0.62
		var h := size * (1.9 + 0.7 * _r(i * 5 + k, 21.0)) * (1.0 if k == count / 2 else 0.7)
		var w := size * 0.3
		var tilt := (_r(i * 5 + k, 22.0) - 0.5) * size * 0.5
		var base := p + Vector2(off, size * 0.5)
		var tip := base + Vector2(tilt, -h)
		var shoulder := h * 0.22
		var l := base + Vector2(-w, 0)
		var r := base + Vector2(w, 0)
		var ls := base + Vector2(-w + tilt * 0.12, -h + shoulder)
		var rs := base + Vector2(w + tilt * 0.12, -h + shoulder)
		var mid := base + Vector2(tilt * 0.12, -h + shoulder)
		draw_colored_polygon(PackedVector2Array([l, ls, tip, mid, base]), col.lightened(0.28))
		draw_colored_polygon(PackedVector2Array([base, mid, tip, rs, r]), col.darkened(0.22))
		draw_polyline(PackedVector2Array([l, ls, tip, rs, r, l]), edge, 3.0)
		draw_line(base, mid, edge, 2.0)
		draw_line(mid, tip, edge, 2.0)
		draw_line(base + Vector2(-w * 0.45, -h * 0.12), base + Vector2(-w * 0.35 + tilt * 0.1, -h * 0.62), Color(1, 1, 1, 0.8), 2.5)


func _lava(p: Vector2, size: float, i: int, edge: Color) -> void:
	if i % 2 == 0:
		# Charco de lava con brillo.
		var pool := _blob(p, size * 1.2, size * 0.55, i, 0.2)
		draw_circle(p, size * 1.9, Color(1.0, 0.45, 0.05, 0.12))
		draw_colored_polygon(pool, Color(0.95, 0.28, 0.05))
		draw_colored_polygon(_blob(p + Vector2(0, -2), size * 0.8, size * 0.3, i + 3, 0.2), Color(1.0, 0.75, 0.2))
		draw_polyline(pool + PackedVector2Array([pool[0]]), edge, 3.0)
	else:
		# Vena de lava que serpentea.
		var vein := PackedVector2Array()
		for k in 7:
			vein.append(p + Vector2((float(k) - 3.0) * size * 0.5, sin(float(k) * 1.3 + float(i)) * size * 0.3))
		draw_polyline(vein, Color(1.0, 0.4, 0.05, 0.3), size * 0.5)
		draw_polyline(vein, Color(1.0, 0.65, 0.15), size * 0.2)
	_stone(p + Vector2(size * 1.4, size * 0.4), size * 0.5, i + 50, edge)


func _crater(p: Vector2, size: float, i: int, edge: Color) -> void:
	var rim := _blob(p, size * 1.3, size * 0.5, i, 0.1)
	draw_colored_polygon(rim, _fill.darkened(0.3))
	draw_colored_polygon(_blob(p + Vector2(0, 3), size * 0.95, size * 0.32, i + 4, 0.1), _fill.darkened(0.5))
	draw_polyline(rim + PackedVector2Array([rim[0]]), edge, 3.0)
	_stone(p + Vector2(size * 1.5, -size * 0.2), size * 0.35, i + 30, edge)


func _pipe(p: Vector2, size: float, i: int, edge: Color) -> void:
	# Bloques de ladrillo y cemento enterrados, con varillas oxidadas.
	var w := size * 2.2
	var h := size * 1.1
	if i % 3 == 0:
		var slab := PackedVector2Array([p + Vector2(-w * 0.5, -h * 0.4), p + Vector2(w * 0.5, -h * 0.55), p + Vector2(w * 0.55, h * 0.4), p + Vector2(-w * 0.45, h * 0.5)])
		draw_colored_polygon(slab, Color(0.52, 0.52, 0.58))
		draw_polyline(slab + PackedVector2Array([slab[0]]), edge, 3.0)
		draw_line(p + Vector2(-w * 0.3, -h * 0.5), p + Vector2(-w * 0.1, -h * 1.1), Color(0.55, 0.3, 0.18), 3.0)
		draw_line(p + Vector2(w * 0.2, -h * 0.5), p + Vector2(w * 0.3, -h * 1.0), Color(0.55, 0.3, 0.18), 3.0)
		return
	var rows := 3
	for r in rows:
		var shift := (float(r % 2) - 0.5) * w * 0.25
		var bw := w * 0.5
		var bh := h / float(rows)
		for c in 2:
			var rect := Rect2(p + Vector2(-w * 0.5 + shift + float(c) * bw, -h * 0.5 + float(r) * bh), Vector2(bw - 2.0, bh - 2.0))
			draw_rect(rect, Color(0.62, 0.3, 0.24).lightened((_r(i * 7 + r * 2 + c, 31.0) - 0.5) * 0.25))
			draw_rect(rect, edge, false, 2.0)


func _shell(p: Vector2, size: float, i: int, edge: Color) -> void:
	if i % 3 == 0:
		var pts := PackedVector2Array()
		for k in 10:
			var a := TAU * float(k) / 10.0 - PI * 0.5
			var r := size * (1.0 if k % 2 == 0 else 0.45)
			pts.append(p + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, Color(1.0, 0.55, 0.4))
		draw_polyline(pts + PackedVector2Array([pts[0]]), edge, 3.0)
		return
	draw_circle(p, size * 0.9, edge)
	draw_circle(p, size * 0.8, Color(1.0, 0.9, 0.78))
	for k in 3:
		draw_arc(p, size * (0.25 + 0.18 * float(k)), 0.4, 5.2, 14, Color(0.85, 0.55, 0.5), 2.0)

## Cueva de hielo: cavidad azul con borde de escarcha, carámbanos arriba y cristales pequeños abajo.
func _ice_cave(c: Vector2, rx: float, ry: float, i: int) -> void:
	var pts := PackedVector2Array()
	for k in 18:
		var a := TAU * float(k) / 18.0
		var n := 1.0 + (_r(i * 17 + k, 3.0) - 0.5) * 0.3
		pts.append(c + Vector2(cos(a) * rx * n, sin(a) * ry * n))
	var inner := Color(0.1, 0.22, 0.38)
	draw_colored_polygon(pts, inner)
	var glow := PackedVector2Array()
	for p in pts:
		glow.append(c + (p - c) * 0.72)
	draw_colored_polygon(glow, Color(0.2, 0.4, 0.62, 0.8))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.75, 0.92, 1.0, 0.9), 3.0)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.1, 0.25, 0.45, 0.8), 1.2)
	for k in 5:
		var x := c.x + (float(k) - 2.0) * rx * 0.32
		var top := c.y - ry * sqrt(maxf(1.0 - pow((x - c.x) / rx, 2.0), 0.0)) * 0.85
		var h := 10.0 + 14.0 * _r(i * 5 + k, 33.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 4.0, top), Vector2(x + 4.0, top), Vector2(x, top + h)]), Color(0.85, 0.96, 1.0))
	for k in 3:
		var x2 := c.x + (float(k) - 1.0) * rx * 0.4
		var bot := c.y + ry * 0.62
		var h2 := 12.0 + 12.0 * _r(i * 7 + k, 34.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x2 - 5.0, bot), Vector2(x2 + 5.0, bot), Vector2(x2, bot - h2)]), Color(0.6, 0.85, 1.0))


## Cristales de hielo pequeños y translúcidos, con brillo, en vez de frascos blancos con borde grueso.
func _ice_crystal(p: Vector2, size: float, i: int) -> void:
	var n := 2 + i % 3
	draw_circle(p, size * 1.4, Color(0.6, 0.85, 1.0, 0.08))
	for k in n:
		var off := (float(k) - float(n - 1) * 0.5) * size * 0.45
		var h := size * (0.9 + 0.8 * _r(i * 5 + k, 41.0))
		var w := size * 0.16
		var tilt := (_r(i * 5 + k, 42.0) - 0.5) * size * 0.8
		var base := p + Vector2(off, size * 0.4)
		var tip := base + Vector2(tilt, -h)
		var tri := PackedVector2Array([base + Vector2(-w, 0.0), base + Vector2(w, 0.0), tip])
		draw_polygon(tri, PackedColorArray([Color(0.45, 0.72, 0.95, 0.85), Color(0.35, 0.6, 0.9, 0.85), Color(0.9, 0.98, 1.0, 0.95)]))
		draw_polyline(PackedVector2Array([base + Vector2(-w, 0.0), tip, base + Vector2(w, 0.0)]), Color(0.15, 0.35, 0.6, 0.7), 1.4)
		draw_line(base + Vector2(-w * 0.3, -h * 0.15), tip + Vector2(0.0, h * 0.25), Color(1, 1, 1, 0.7), 1.6)
