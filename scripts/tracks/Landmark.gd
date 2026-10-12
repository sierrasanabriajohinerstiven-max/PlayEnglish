class_name Landmark
extends Node2D
## Construcciones grandes del mapa que se ven detrás de la pista: barco hundido, pirámide, arco en ruinas,
## templo, engranajes gigantes y cristales. El origen es el punto de la pista donde se apoyan.

enum Kind { SHIP = 10, PYRAMID = 11, ARCH = 12, TEMPLE = 13, GEARS = 14, CRYSTALS = 15, VOLCANO = 16, TORII = 17, PAGODA = 18, BAOBAB = 19, CABIN = 20 }

var kind: Kind = Kind.SHIP
var tint: Color = Color.WHITE

var _t: float = 0.0
var _seed: float = 0.0


func build(p_kind: Kind, pos: Vector2, p_scale: float, p_tint: Color) -> void:
	kind = p_kind
	position = pos
	scale = Vector2(p_scale, p_scale)
	tint = p_tint
	_seed = fmod(pos.x * 0.011, TAU)
	z_index = -3
	set_process(kind == Kind.GEARS or kind == Kind.SHIP or kind == Kind.CRYSTALS or kind == Kind.VOLCANO or kind == Kind.CABIN)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	match kind:
		Kind.SHIP: _draw_ship()
		Kind.PYRAMID: _draw_pyramid()
		Kind.ARCH: _draw_arch()
		Kind.TEMPLE: _draw_temple()
		Kind.GEARS: _draw_gears()
		Kind.CRYSTALS: _draw_crystals()
		Kind.VOLCANO: _draw_volcano()
		Kind.TORII: _draw_torii()
		Kind.PAGODA: _draw_pagoda()
		Kind.BAOBAB: _draw_baobab()
		Kind.CABIN: _draw_cabin()


func _c(c: Color) -> Color:
	return Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a)


func _poly(pts: PackedVector2Array, fill: Color, line: Color, w: float = 3.0) -> void:
	draw_colored_polygon(pts, _c(fill))
	draw_polyline(pts + PackedVector2Array([pts[0]]), _c(line), w)


func _draw_ship() -> void:
	var edge := Color(0.05, 0.07, 0.07)
	var wood := Color(0.36, 0.3, 0.22)
	var wood_dark := Color(0.2, 0.17, 0.13)
	var cloth := Color(0.78, 0.8, 0.72)
	var sway := sin(_t * 0.8 + _seed) * 4.0
	# Casco inclinado, hundido por la popa.
	var hull := PackedVector2Array([Vector2(-300, -150), Vector2(-270, -30), Vector2(-130, 30), Vector2(160, 30), Vector2(310, -50), Vector2(380, -210), Vector2(260, -170), Vector2(60, -150)])
	_poly(hull, wood, edge, 4.0)
	for k in 6:
		var y := -120.0 + float(k) * 24.0
		draw_line(Vector2(-285.0 + float(k) * 8.0, y), Vector2(350.0 - float(k) * 14.0, y - 20.0 + float(k) * 8.0), _c(wood_dark), 2.0)
	for k in 5:
		var px := -200.0 + float(k) * 105.0
		draw_circle(Vector2(px, -75.0 + float(k) * 5.0), 13.0, _c(edge))
		draw_circle(Vector2(px, -75.0 + float(k) * 5.0), 9.0, _c(Color(0.25, 0.5, 0.55)))
	# Tablones rotos del casco y algas.
	for k in 4:
		var bx := -220.0 + float(k) * 120.0
		draw_line(Vector2(bx, 30.0), Vector2(bx + 22.0, 62.0), _c(wood_dark), 8.0)
		draw_line(Vector2(bx, 30.0), Vector2(bx + 22.0, 62.0), _c(edge), 2.0)
	for k in 9:
		var ax := -250.0 + float(k) * 70.0
		var ay := -140.0 + float(k % 3) * 60.0
		draw_circle(Vector2(ax, ay), 9.0 + float(k % 3) * 3.0, _c(Color(0.2, 0.5, 0.35, 0.8)))
	# Mástiles, vergas y velas rotas.
	for m in [[-90.0, 400.0], [120.0, 340.0]]:
		var mx: float = m[0]
		var mh: float = m[1]
		draw_line(Vector2(mx, -150.0), Vector2(mx + sway * 0.3, -150.0 - mh), _c(edge), 14.0)
		draw_line(Vector2(mx, -150.0), Vector2(mx + sway * 0.3, -150.0 - mh), _c(wood), 9.0)
		var yard_y := -150.0 - mh * 0.78
		draw_line(Vector2(mx - 120.0, yard_y), Vector2(mx + 120.0, yard_y + 6.0), _c(wood_dark), 7.0)
		var sail := PackedVector2Array([Vector2(mx - 110.0, yard_y + 6.0), Vector2(mx + 110.0, yard_y + 10.0), Vector2(mx + 90.0 + sway, yard_y + 130.0), Vector2(mx + 20.0, yard_y + 105.0), Vector2(mx - 30.0, yard_y + 150.0), Vector2(mx - 100.0 + sway, yard_y + 120.0)])
		_poly(sail, cloth, wood_dark, 2.5)
		draw_circle(Vector2(mx - 30.0, yard_y + 60.0), 16.0, _c(Color(0.22, 0.35, 0.4)))
		draw_line(Vector2(mx, -150.0 - mh), Vector2(mx - 160.0, -160.0), _c(wood_dark), 2.0)
		draw_line(Vector2(mx, -150.0 - mh), Vector2(mx + 170.0, -170.0), _c(wood_dark), 2.0)
		draw_line(Vector2(mx, yard_y), Vector2(mx - 150.0, -158.0), _c(wood_dark), 2.0)
	# Barandilla, farol colgante y ancla con cadena.
	draw_line(Vector2(-280.0, -160.0), Vector2(60.0, -160.0), _c(wood_dark), 5.0)
	draw_line(Vector2(260.0, -180.0), Vector2(375.0, -215.0), _c(wood_dark), 5.0)
	draw_line(Vector2(200.0, -180.0), Vector2(200.0, -130.0), _c(edge), 2.0)
	draw_circle(Vector2(200.0, -122.0), 11.0, _c(Color(1.0, 0.85, 0.4, 0.9)))
	draw_circle(Vector2(200.0, -122.0), 32.0, Color(1.0, 0.85, 0.4, 0.14))
	for k in 7:
		draw_circle(Vector2(330.0 + float(k) * 3.0, -60.0 + float(k) * 14.0), 4.0, _c(edge))
	draw_arc(Vector2(352.0, 50.0), 20.0, PI, TAU, 14, _c(edge), 5.0)


func _draw_pyramid() -> void:
	var sand := Color(0.86, 0.7, 0.42)
	var shade := Color(0.7, 0.54, 0.3)
	var edge := Color(0.3, 0.18, 0.06)
	var steps := 9
	var w := 900.0
	var h := 620.0
	for s in steps:
		var u := float(s) / float(steps)
		var u2 := float(s + 1) / float(steps)
		var half := w * 0.5 * (1.0 - u)
		var half2 := w * 0.5 * (1.0 - u2)
		var y := -h * u
		var y2 := -h * u2
		var blk := PackedVector2Array([Vector2(-half, y), Vector2(half, y), Vector2(half2, y2), Vector2(-half2, y2)])
		_poly(blk, sand if s % 2 == 0 else sand.darkened(0.06), edge, 2.5)
		draw_colored_polygon(PackedVector2Array([Vector2(0.0, y), Vector2(half, y), Vector2(half2, y2), Vector2(0.0, y2)]), _c(Color(shade.r, shade.g, shade.b, 0.55)))
		var bx := -half + 40.0
		while bx < half - 20.0:
			draw_line(Vector2(bx, y), Vector2(bx + (half2 - half) * 0.0, y2), _c(edge.lerp(sand, 0.5)), 1.5)
			bx += 70.0
	_poly(PackedVector2Array([Vector2(-34, -h), Vector2(34, -h), Vector2(0, -h - 60.0)]), Color(1.0, 0.82, 0.3), edge, 2.5)
	_poly(PackedVector2Array([Vector2(-44, 0), Vector2(44, 0), Vector2(44, -90), Vector2(0, -120), Vector2(-44, -90)]), Color(0.1, 0.07, 0.05), edge, 3.0)
	for k in 2:
		draw_circle(Vector2(-90.0 + float(k) * 180.0, -62.0), 10.0, Color(1.0, 0.7, 0.2, 0.9))
		draw_circle(Vector2(-90.0 + float(k) * 180.0, -62.0), 34.0, Color(1.0, 0.7, 0.2, 0.12))


func _draw_arch() -> void:
	var stone := Color(0.55, 0.58, 0.55)
	var edge := Color(0.08, 0.1, 0.1)
	for sx in [-120.0, 120.0]:
		var col := PackedVector2Array([Vector2(sx - 32.0, 0.0), Vector2(sx + 32.0, 0.0), Vector2(sx + 26.0, -330.0), Vector2(sx - 26.0, -330.0)])
		_poly(col, stone, edge, 3.0)
		for k in 5:
			draw_line(Vector2(sx - 30.0, -k * 66.0 - 10.0), Vector2(sx + 30.0, -k * 66.0 - 10.0), _c(edge), 2.0)
		_poly(PackedVector2Array([Vector2(sx - 44.0, -330.0), Vector2(sx + 44.0, -330.0), Vector2(sx + 38.0, -362.0), Vector2(sx - 38.0, -362.0)]), stone.lightened(0.08), edge, 3.0)
	var arc := PackedVector2Array()
	for k in 15:
		var a := PI + PI * float(k) / 14.0
		arc.append(Vector2(cos(a) * 120.0, -362.0 + sin(a) * 120.0 + 50.0))
	draw_polyline(arc, _c(edge), 40.0)
	draw_polyline(arc, _c(stone), 32.0)
	draw_line(Vector2(-6.0, -432.0), Vector2(30.0, -400.0), _c(Color(0.55, 0.58, 0.55)), 1.0)
	for k in 7:
		draw_line(Vector2(-110.0 + float(k) * 34.0, -362.0), Vector2(-110.0 + float(k) * 34.0 + sin(float(k) + _seed) * 8.0, -250.0), _c(Color(0.2, 0.45, 0.3)), 5.0)


func _draw_temple() -> void:
	var stone := Color(0.5, 0.55, 0.45)
	var edge := Color(0.07, 0.1, 0.06)
	for s in 5:
		var half := 380.0 - float(s) * 60.0
		var y := -float(s) * 70.0
		var blk := PackedVector2Array([Vector2(-half, y), Vector2(half, y), Vector2(half, y - 70.0), Vector2(-half, y - 70.0)])
		_poly(blk, stone.darkened(0.04 * float(s % 2)), edge, 3.0)
		var bx := -half + 40.0
		while bx < half:
			draw_line(Vector2(bx, y), Vector2(bx, y - 70.0), _c(edge), 1.5)
			bx += 76.0
		draw_rect(Rect2(-half, y - 70.0, half * 2.0, 10.0), _c(Color(0.25, 0.5, 0.2, 0.85)))
	_poly(PackedVector2Array([Vector2(-60, -350), Vector2(60, -350), Vector2(60, -450), Vector2(-60, -450)]), stone.lightened(0.05), edge, 3.0)
	draw_circle(Vector2(-24.0, -410.0), 11.0, _c(edge))
	draw_circle(Vector2(24.0, -410.0), 11.0, _c(edge))
	draw_line(Vector2(-26.0, -375.0), Vector2(26.0, -375.0), _c(edge), 5.0)
	var flick := 0.8 + 0.2 * sin(_t * 9.0)
	for tx in [-300.0, 300.0]:
		draw_line(Vector2(tx, -70.0), Vector2(tx, -150.0), _c(edge), 6.0)
		draw_circle(Vector2(tx, -160.0), 14.0 * flick, Color(1.0, 0.6, 0.15, 0.95))
		draw_circle(Vector2(tx, -160.0), 40.0, Color(1.0, 0.6, 0.15, 0.12))


func _draw_gears() -> void:
	var brass := Color(0.72, 0.5, 0.22)
	var edge := Color(0.12, 0.07, 0.03)
	var spin := _t * 0.5
	for g in [[0.0, -260.0, 190.0, 12, 1.0], [250.0, -170.0, 120.0, 9, -1.55], [-230.0, -150.0, 100.0, 8, -1.2]]:
		var c := Vector2(g[0], g[1])
		var r: float = g[2]
		var n: int = g[3]
		var dir: float = g[4]
		var ang := spin * dir
		for k in n:
			var a := ang + TAU * float(k) / float(n)
			var dp := Vector2(cos(a), sin(a))
			var side := Vector2(-dp.y, dp.x)
			var t0 := c + dp * r * 0.92
			var t1 := c + dp * r * 1.16
			_poly(PackedVector2Array([t0 + side * r * 0.12, t1 + side * r * 0.08, t1 - side * r * 0.08, t0 - side * r * 0.12]), brass, edge, 2.5)
		draw_circle(c, r, _c(edge))
		draw_circle(c, r - 4.0, _c(brass))
		draw_circle(c, r * 0.62, _c(brass.darkened(0.25)))
		for k in 4:
			var a2 := ang + TAU * float(k) / 4.0
			draw_line(c, c + Vector2(cos(a2), sin(a2)) * r * 0.9, _c(edge), 6.0)
		draw_circle(c, r * 0.16, _c(edge))
	for px in [-120.0, 90.0, 180.0]:
		var ph := 70.0 + 50.0 * sin(_t * 2.2 + px * 0.02)
		draw_rect(Rect2(px - 14.0, -ph - 40.0, 28.0, ph + 40.0), _c(Color(0.35, 0.37, 0.4)))
		draw_rect(Rect2(px - 14.0, -ph - 40.0, 28.0, ph + 40.0), _c(edge), false, 2.5)
		draw_rect(Rect2(px - 22.0, -ph - 52.0, 44.0, 14.0), _c(Color(0.55, 0.57, 0.6)))
	for k in 5:
		var sy := -430.0 - fposmod(_t * 40.0 + float(k) * 50.0, 250.0)
		draw_circle(Vector2(-200.0 + float(k) * 100.0 + sin(_t + float(k)) * 12.0, sy), 18.0 + float(k % 3) * 5.0, Color(0.85, 0.85, 0.85, 0.16))


func _draw_crystals() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 1.6 + _seed)
	for c in [[-150.0, 330.0, 46.0, 0], [-40.0, 470.0, 58.0, 1], [90.0, 380.0, 50.0, 0], [200.0, 260.0, 38.0, 1], [-250.0, 220.0, 34.0, 1]]:
		var x: float = c[0]
		var h: float = c[1]
		var w: float = c[2]
		var col := Color(0.65, 0.45, 1.0) if int(c[3]) == 0 else Color(0.35, 0.85, 1.0)
		draw_circle(Vector2(x, -h * 0.5), h * 0.5 + 20.0 * pulse, Color(col.r, col.g, col.b, 0.07 + 0.05 * pulse))
		var l := PackedVector2Array([Vector2(x - w, 0.0), Vector2(x - w * 0.85, -h * 0.7), Vector2(x, -h), Vector2(x, 0.0)])
		var r := PackedVector2Array([Vector2(x, 0.0), Vector2(x, -h), Vector2(x + w * 0.85, -h * 0.7), Vector2(x + w, 0.0)])
		draw_colored_polygon(l, _c(col.lightened(0.25)))
		draw_colored_polygon(r, _c(col.darkened(0.15)))
		draw_polyline(l + r, _c(Color(0.06, 0.04, 0.16)), 3.0)
		draw_line(Vector2(x - w * 0.4, -h * 0.2), Vector2(x - w * 0.3, -h * 0.65), Color(1, 1, 1, 0.5), 3.0)

func _draw_volcano() -> void:
	var rock := Color(0.2, 0.15, 0.15)
	var edge := Color(0.05, 0.03, 0.03)
	var cone := PackedVector2Array([Vector2(-520, 0), Vector2(-300, -330), Vector2(-120, -520), Vector2(-60, -560), Vector2(60, -560), Vector2(120, -520), Vector2(300, -330), Vector2(520, 0)])
	_poly(cone, rock, edge, 4.0)
	var glow := 0.65 + 0.35 * sin(_t * 1.8 + _seed)
	draw_colored_polygon(PackedVector2Array([Vector2(-70, -556), Vector2(70, -556), Vector2(48, -520), Vector2(-48, -520)]), Color(1.0, 0.5, 0.1, glow))
	for k in 5:
		var x := -160.0 + float(k) * 80.0
		draw_polyline(PackedVector2Array([Vector2(x * 0.3, -520), Vector2(x * 0.6 + sin(float(k)) * 20.0, -380), Vector2(x, -220)]), Color(1.0, 0.45, 0.1, 0.55 * glow), 5.0)
	for k in 6:
		var u := fposmod(_t * 0.12 + float(k) * 0.17, 1.0)
		draw_circle(Vector2(sin(_t * 0.4 + float(k)) * 40.0 + float(k - 3) * 22.0, -560.0 - u * 420.0), 40.0 + u * 90.0, Color(0.22, 0.2, 0.2, 0.5 * (1.0 - u)))


func _draw_torii() -> void:
	var red := Color(0.85, 0.15, 0.1)
	var dark := Color(0.12, 0.05, 0.05)
	for sx in [-110.0, 110.0]:
		draw_rect(Rect2(sx - 18.0, -360.0, 36.0, 360.0), _c(red))
		draw_rect(Rect2(sx - 18.0, -360.0, 36.0, 360.0), _c(dark), false, 3.0)
		draw_rect(Rect2(sx - 26.0, -16.0, 52.0, 16.0), _c(dark))
	_poly(PackedVector2Array([Vector2(-190, -400), Vector2(190, -400), Vector2(160, -360), Vector2(-160, -360)]), red, dark, 3.0)
	_poly(PackedVector2Array([Vector2(-210, -430), Vector2(210, -430), Vector2(190, -400), Vector2(-190, -400)]), Color(0.12, 0.1, 0.1), dark, 3.0)
	draw_rect(Rect2(-150.0, -320.0, 300.0, 22.0), _c(red))
	draw_rect(Rect2(-150.0, -320.0, 300.0, 22.0), _c(dark), false, 2.5)


func _draw_pagoda() -> void:
	var wall := Color(0.9, 0.85, 0.75)
	var roof := Color(0.25, 0.3, 0.4)
	var dark := Color(0.1, 0.08, 0.08)
	for f in 4:
		var w := 190.0 - float(f) * 30.0
		var y := -float(f) * 120.0
		draw_rect(Rect2(-w * 0.6, y - 90.0, w * 1.2, 90.0), _c(wall))
		draw_rect(Rect2(-w * 0.6, y - 90.0, w * 1.2, 90.0), _c(dark), false, 2.5)
		for k in 3:
			draw_rect(Rect2(-w * 0.45 + float(k) * w * 0.32, y - 70.0, w * 0.18, 44.0), _c(Color(0.5, 0.15, 0.1)))
		_poly(PackedVector2Array([Vector2(-w * 0.95, y - 90.0), Vector2(w * 0.95, y - 90.0), Vector2(w * 0.6, y - 122.0), Vector2(-w * 0.6, y - 122.0)]), roof, dark, 3.0)
	draw_line(Vector2(0, -490.0), Vector2(0, -560.0), _c(dark), 5.0)
	draw_circle(Vector2(0, -566.0), 8.0, _c(Color(1.0, 0.8, 0.2)))


func _draw_baobab() -> void:
	var bark := Color(0.5, 0.38, 0.3)
	var dark := Color(0.15, 0.1, 0.07)
	_poly(PackedVector2Array([Vector2(-70, 0), Vector2(-52, -200), Vector2(-66, -300), Vector2(-40, -340), Vector2(40, -340), Vector2(66, -300), Vector2(52, -200), Vector2(70, 0)]), bark, dark, 4.0)
	for k in 5:
		var a := -2.4 + float(k) * 0.55
		draw_line(Vector2(sin(a) * 30.0, -330.0), Vector2(sin(a) * 150.0, -430.0 - cos(a) * 40.0), _c(dark), 12.0)
		draw_line(Vector2(sin(a) * 30.0, -330.0), Vector2(sin(a) * 150.0, -430.0 - cos(a) * 40.0), _c(bark), 7.0)
		draw_circle(Vector2(sin(a) * 150.0, -430.0 - cos(a) * 40.0), 42.0, _c(Color(0.35, 0.5, 0.2)))
	draw_circle(Vector2(0, -430.0), 50.0, _c(Color(0.4, 0.55, 0.22)))


func _draw_cabin() -> void:
	var wood := Color(0.45, 0.28, 0.15)
	var dark := Color(0.12, 0.07, 0.04)
	_poly(PackedVector2Array([Vector2(-150, 0), Vector2(150, 0), Vector2(150, -150), Vector2(-150, -150)]), wood, dark, 3.0)
	for k in 6:
		draw_line(Vector2(-150, -float(k) * 25.0), Vector2(150, -float(k) * 25.0), _c(dark), 2.0)
	_poly(PackedVector2Array([Vector2(-185, -150), Vector2(185, -150), Vector2(0, -250)]), Color(0.55, 0.2, 0.12), dark, 3.0)
	draw_rect(Rect2(-24.0, -90.0, 48.0, 90.0), _c(Color(0.25, 0.14, 0.08)))
	draw_rect(Rect2(50.0, -110.0, 50.0, 46.0), _c(Color(1.0, 0.82, 0.4, 0.9)))
	draw_rect(Rect2(50.0, -110.0, 50.0, 46.0), _c(dark), false, 2.5)
	draw_rect(Rect2(-110.0, -230.0, 26.0, 70.0), _c(Color(0.35, 0.3, 0.3)))
	for k in 3:
		var u := fposmod(_t * 0.2 + float(k) * 0.33, 1.0)
		draw_circle(Vector2(-97.0 + sin(_t + float(k)) * 8.0, -240.0 - u * 90.0), 10.0 + u * 14.0, Color(0.8, 0.8, 0.8, 0.45 * (1.0 - u)))
