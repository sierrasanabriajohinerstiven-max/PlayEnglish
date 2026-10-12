class_name WorldProp
extends Node2D
## Decorado animado del mapa, detrás de la moto: molinos que giran, rueda de la fortuna,
## aviones y trineo que cruzan el cielo, fantasmas que flotan. Todo dibujado por código.

enum Kind { WINDMILL, FERRIS, PLANE, GHOST, SLEIGH, PUMPKIN_LIGHT, JELLY }

var kind: Kind = Kind.WINDMILL
var size_scale: float = 1.0
var patrol: float = 1800.0   ## Mitad del recorrido de los que cruzan el cielo (aviones, trineo, fantasmas).
var tint: Color = Color(0.85, 0.8, 0.9)

var _t: float = 0.0
var _home := Vector2.ZERO
var _seed: float = 0.0


func build(p_kind: Kind, pos: Vector2, p_scale: float, p_tint: Color) -> void:
	kind = p_kind
	position = pos
	_home = pos
	size_scale = p_scale
	tint = p_tint
	_seed = fmod(pos.x * 0.013, TAU)
	z_index = -4
	scale = Vector2(p_scale, p_scale)


func _process(delta: float) -> void:
	_t += delta
	match kind:
		Kind.PLANE:
			position.x = _home.x + sin(_t * 0.09 + _seed) * patrol
			position.y = _home.y + sin(_t * 0.5 + _seed) * 18.0
		Kind.SLEIGH:
			position.x = _home.x + sin(_t * 0.07 + _seed) * patrol
			position.y = _home.y + sin(_t * 0.8 + _seed) * 24.0
		Kind.GHOST, Kind.JELLY:
			position.x = _home.x + sin(_t * 0.25 + _seed) * 140.0
			position.y = _home.y + sin(_t * 0.9 + _seed) * 40.0
	queue_redraw()


func _flip() -> float:
	## 1 si va hacia la derecha, -1 si hacia la izquierda.
	return 1.0 if cos((_t * 0.09 if kind == Kind.PLANE else _t * 0.07) + _seed) >= 0.0 else -1.0


func _draw() -> void:
	match kind:
		Kind.WINDMILL: _draw_windmill()
		Kind.FERRIS: _draw_ferris()
		Kind.PLANE: _draw_plane()
		Kind.GHOST: _draw_ghost()
		Kind.SLEIGH: _draw_sleigh()
		Kind.PUMPKIN_LIGHT: _draw_pumpkin()
		Kind.JELLY: _draw_jelly()


func _draw_windmill() -> void:
	var edge := Color(0.05, 0.04, 0.08)
	var wall := tint.darkened(0.2)
	var body := PackedVector2Array([Vector2(-34, 0), Vector2(34, 0), Vector2(20, -190), Vector2(-20, -190)])
	draw_colored_polygon(body, wall)
	draw_polyline(PackedVector2Array([body[0], body[3], body[2], body[1]]), edge, 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-28, -190), Vector2(28, -190), Vector2(0, -235)]), tint.darkened(0.45))
	draw_rect(Rect2(-9, -34, 18, 34), edge)
	var hub := Vector2(0, -170)
	for i in 4:
		var a := _t * 0.9 + float(i) * PI * 0.5
		var tip := hub + Vector2(cos(a), sin(a)) * 150.0
		var side := Vector2(-sin(a), cos(a)) * 17.0
		draw_colored_polygon(PackedVector2Array([hub + side * 0.25, tip + side, tip - side * 0.3, hub - side * 0.25]), tint.lightened(0.25))
		draw_line(hub, tip, edge, 4.0)
	draw_circle(hub, 12.0, edge)
	draw_circle(hub, 6.0, tint)


func _draw_ferris() -> void:
	var edge := Color(0.05, 0.04, 0.08)
	var c := Vector2(0, -230)
	var r := 200.0
	draw_line(Vector2(-70, 0), c, edge, 8.0)
	draw_line(Vector2(70, 0), c, edge, 8.0)
	draw_line(Vector2(-70, 0), c, tint.darkened(0.2), 4.0)
	draw_line(Vector2(70, 0), c, tint.darkened(0.2), 4.0)
	draw_arc(c, r, 0.0, TAU, 64, edge, 8.0)
	draw_arc(c, r, 0.0, TAU, 64, tint, 4.0)
	draw_arc(c, r * 0.55, 0.0, TAU, 48, tint.darkened(0.3), 3.0)
	for i in 8:
		var a := _t * 0.25 + float(i) * TAU / 8.0
		var p := c + Vector2(cos(a), sin(a)) * r
		draw_line(c, p, tint.darkened(0.2), 3.0)
		draw_line(p, p + Vector2(0, 26), edge, 2.0)
		var col := Color.from_hsv(fmod(float(i) * 0.13 + 0.02, 1.0), 0.6, 1.0)
		draw_rect(Rect2(p + Vector2(-14, 26), Vector2(28, 22)), col)
		draw_rect(Rect2(p + Vector2(-14, 26), Vector2(28, 22)), edge, false, 2.0)
		draw_circle(p, 4.0, Color(1.0, 0.9, 0.5, 0.6 + 0.4 * sin(_t * 3.0 + float(i))))
	draw_circle(c, 12.0, edge)


func _draw_plane() -> void:
	var f := _flip()
	var edge := Color(0.05, 0.05, 0.1)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(f, 1.0))
	draw_colored_polygon(PackedVector2Array([Vector2(-90, -8), Vector2(70, -14), Vector2(110, 0), Vector2(70, 12), Vector2(-90, 10)]), tint.lightened(0.3))
	draw_polyline(PackedVector2Array([Vector2(-90, -8), Vector2(70, -14), Vector2(110, 0), Vector2(70, 12), Vector2(-90, 10), Vector2(-90, -8)]), edge, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-90, -8), Vector2(-120, -44), Vector2(-96, -44), Vector2(-62, -10)]), tint.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([Vector2(-10, 4), Vector2(-50, 52), Vector2(-20, 52), Vector2(30, 4)]), tint.darkened(0.15))
	draw_colored_polygon(PackedVector2Array([Vector2(-10, -4), Vector2(-50, -50), Vector2(-24, -50), Vector2(24, -8)]), tint)
	for i in 5:
		draw_circle(Vector2(-50.0 + float(i) * 22.0, -2), 4.5, Color(0.7, 0.9, 1.0, 0.95))
	var blur := 0.5 + 0.5 * sin(_t * 40.0)
	draw_line(Vector2(112, -16), Vector2(112, 16), Color(1, 1, 1, 0.25 + 0.3 * blur), 5.0)
	draw_circle(Vector2(-122, -4), 5.0, Color(1.0, 0.3, 0.2, 0.5 + 0.5 * sin(_t * 5.0)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sleigh() -> void:
	var f := _flip()
	var edge := Color(0.08, 0.03, 0.03)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(f, 1.0))
	draw_colored_polygon(PackedVector2Array([Vector2(-60, -10), Vector2(30, -10), Vector2(52, -36), Vector2(40, 10), Vector2(-50, 16)]), Color(0.78, 0.12, 0.14))
	draw_polyline(PackedVector2Array([Vector2(-60, -10), Vector2(30, -10), Vector2(52, -36), Vector2(40, 10), Vector2(-50, 16), Vector2(-60, -10)]), edge, 3.0)
	draw_line(Vector2(-70, 26), Vector2(60, 26), Color(0.9, 0.8, 0.4), 4.0)
	draw_circle(Vector2(-20, -24), 14.0, Color(0.95, 0.72, 0.6))
	draw_colored_polygon(PackedVector2Array([Vector2(-34, -30), Vector2(-6, -30), Vector2(-14, -56)]), Color(0.85, 0.1, 0.12))
	for i in 3:
		var rx := 90.0 + float(i) * 70.0
		var bob := sin(_t * 6.0 + float(i)) * 5.0
		draw_line(Vector2(rx - 70.0, 10), Vector2(rx, bob), edge, 2.0)
		draw_circle(Vector2(rx, bob), 14.0, Color(0.5, 0.32, 0.18))
		draw_circle(Vector2(rx + 14.0, bob - 8.0), 8.0, Color(0.5, 0.32, 0.18))
		draw_circle(Vector2(rx + 22.0, bob - 8.0), 3.5, Color(1.0, 0.2, 0.2) if i == 0 else Color(0.1, 0.05, 0.05))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_ghost() -> void:
	var wob := sin(_t * 3.0 + _seed)
	var a := 0.55 + 0.2 * sin(_t * 1.7 + _seed)
	var body := PackedVector2Array([Vector2(-36, 30), Vector2(-40, -10), Vector2(-26, -44), Vector2(0, -56), Vector2(26, -44), Vector2(40, -10), Vector2(36, 30)])
	for i in 5:
		body.append(Vector2(30.0 - float(i) * 15.0, 30.0 + (14.0 if i % 2 == 0 else 2.0) + wob * 4.0))
	draw_colored_polygon(body, Color(tint.r, tint.g, tint.b, a))
	draw_circle(Vector2(-14, -14), 6.0, Color(0.05, 0.03, 0.1, 0.9))
	draw_circle(Vector2(14, -14), 6.0, Color(0.05, 0.03, 0.1, 0.9))
	draw_circle(Vector2(0, 4 + wob * 2.0), 6.0 + wob * 1.5, Color(0.05, 0.03, 0.1, 0.8))


func _draw_pumpkin() -> void:
	var glow := 0.75 + 0.25 * sin(_t * 4.0 + _seed)
	for i in 3:
		draw_circle(Vector2(0, -22), 54.0 - float(i) * 14.0, Color(1.0, 0.55, 0.1, 0.05 + float(i) * 0.05 * glow))
	draw_circle(Vector2(0, -22), 30.0, Color(0.9, 0.4, 0.08))
	draw_circle(Vector2(-14, -22), 22.0, Color(0.95, 0.46, 0.1))
	draw_circle(Vector2(14, -22), 22.0, Color(0.95, 0.46, 0.1))
	draw_rect(Rect2(-4, -58, 8, 14), Color(0.2, 0.35, 0.1))
	var eye := Color(1.0, 0.85, 0.3, glow)
	draw_colored_polygon(PackedVector2Array([Vector2(-18, -32), Vector2(-6, -32), Vector2(-12, -20)]), eye)
	draw_colored_polygon(PackedVector2Array([Vector2(6, -32), Vector2(18, -32), Vector2(12, -20)]), eye)
	draw_colored_polygon(PackedVector2Array([Vector2(-16, -10), Vector2(-8, -16), Vector2(0, -10), Vector2(8, -16), Vector2(16, -10), Vector2(0, -2)]), eye)


func _draw_jelly() -> void:
	var pulse := sin(_t * 2.2 + _seed)
	var bell := Color(0.85, 0.6, 1.0, 0.55)
	var r := 46.0 + pulse * 5.0
	draw_circle(Vector2.ZERO, r * 1.8, Color(bell.r, bell.g, bell.b, 0.08))
	var pts := PackedVector2Array()
	for k in 13:
		var a := PI + PI * float(k) / 12.0
		pts.append(Vector2(cos(a) * r, sin(a) * r * (0.8 - pulse * 0.1)))
	draw_colored_polygon(pts, bell)
	draw_polyline(pts, Color(1.0, 0.85, 1.0, 0.8), 2.0)
	for k in 6:
		var x := -r * 0.8 + float(k) * r * 0.32
		var line := PackedVector2Array()
		for j in 8:
			line.append(Vector2(x + sin(_t * 2.0 + float(j) * 0.8 + float(k)) * 5.0, float(j) * 11.0 - pulse * 3.0))
		draw_polyline(line, Color(0.9, 0.7, 1.0, 0.5), 2.5)
