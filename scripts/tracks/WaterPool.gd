class_name WaterPool
extends Node2D
## Charco de agua: superficie ondulada animada, espuma en los bordes y cuerpo
## translúcido. Se dibuja POR ENCIMA de la moto (z alto) con transparencia, así
## las ruedas se ven realmente sumergidas. La física del agua vive en VehiclePhysics.

var x0: float = 0.0
var x1: float = 0.0
var level_y: float = 0.0
var color: Color = Color(0.45, 0.33, 0.22, 0.72)

var _ground: PackedVector2Array = PackedVector2Array()   ## Suelo bajo el agua (para el cuerpo).
var _time: float = 0.0


func build(p_x0: float, p_x1: float, p_level_y: float, ground_points: PackedVector2Array, p_color: Color) -> void:
	x0 = p_x0
	x1 = p_x1
	level_y = p_level_y
	color = p_color
	z_index = 11
	for p in ground_points:
		if p.x >= x0 and p.x <= x1:
			_ground.append(p)
	set_process(false)
	var vis := VisibleOnScreenNotifier2D.new()
	vis.rect = Rect2(x0, level_y - 80.0, x1 - x0, 260.0)
	vis.screen_entered.connect(func() -> void: set_process(true))
	vis.screen_exited.connect(func() -> void: set_process(false))
	add_child(vis)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _surface_y(x: float) -> float:
	return level_y + sin(x * 0.045 + _time * 2.4) * 2.4 + sin(x * 0.11 - _time * 3.1) * 1.4


func _draw() -> void:
	if _ground.size() < 2:
		return
	var step := 14.0
	var top := PackedVector2Array()
	var x := x0
	while x < x1:
		top.append(Vector2(x, _surface_y(x)))
		x += step
	top.append(Vector2(x1, _surface_y(x1)))
	# Cuerpo del agua: entre la superficie y el suelo (el más profundo más oscuro).
	var body := PackedVector2Array(top)
	var cols := PackedColorArray()
	for i in top.size():
		cols.append(Color(minf(color.r * 1.5, 1.0), minf(color.g * 1.5, 1.0), minf(color.b * 1.5, 1.0), color.a * 0.75))
	for i in range(_ground.size() - 1, -1, -1):
		body.append(_ground[i] + Vector2(0.0, 3.0))
		cols.append(Color(color.r * 0.75, color.g * 0.7, color.b * 0.65, minf(color.a + 0.1, 0.9)))
	if body.size() >= 3 and Geometry2D.triangulate_polygon(body).size() > 0:
		draw_polygon(body, cols)
	# Brillo de la superficie y espuma en los bordes.
	# Reflejos del cielo: destellos que se desplazan con las olas.
	for k in 6:
		var rx := x0 + (x1 - x0) * (0.12 + 0.15 * k) + sin(_time * 1.3 + k) * 10.0
		draw_line(Vector2(rx, _surface_y(rx) + 5.0 + (k % 3) * 6.0), Vector2(rx + 26.0, _surface_y(rx + 26.0) + 5.0 + (k % 3) * 6.0), Color(1, 1, 1, 0.35), 2.0, true)
	draw_polyline(top, Color(1, 1, 1, 0.55), 2.5, true)
	var shine := PackedVector2Array()
	for p in top:
		shine.append(p + Vector2(0.0, 6.0))
	draw_polyline(shine, Color(1, 1, 1, 0.16), 4.0, true)
	for edge_x in [x0, x1]:
		draw_circle(Vector2(edge_x, _surface_y(edge_x)), 5.0, Color(1, 1, 1, 0.6))
		draw_circle(Vector2(edge_x + (8.0 if edge_x == x0 else -8.0), _surface_y(edge_x) + 1.0), 3.0, Color(1, 1, 1, 0.45))
