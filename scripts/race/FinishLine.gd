class_name FinishLine
extends Area2D
## Línea de meta (arco a cuadros) o de salida (is_start = true, solo decorativa).

signal crossed(chassis: Chassis)

const HEIGHT := 3200.0

var is_start: bool = false
var triggered: bool = false
var label: String = ""
var _t: float = 0.0
var _burst: float = -1.0      ## s desde que se cruzó la cinta (-1 = intacta)


func build(ground_point: Vector2, p_is_start: bool = false) -> void:
	is_start = p_is_start
	position = ground_point
	z_index = -1
	collision_layer = 0
	_animate_only_when_visible(Rect2(-340.0, -620.0, 680.0, 660.0))
	collision_mask = 0 if is_start else PhysLayers.VEHICLES
	monitoring = not is_start
	monitorable = false
	if not is_start:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(40.0, HEIGHT)
		var cs := CollisionShape2D.new()
		cs.shape = shape
		cs.position = Vector2(0.0, -HEIGHT * 0.5 + 400.0)
		add_child(cs)
		body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if triggered or not (body is Chassis):
		return
	triggered = true
	_burst = 0.0
	crossed.emit(body as Chassis)


func reset() -> void:
	triggered = false
	_burst = -1.0


func _animate_only_when_visible(area: Rect2) -> void:
	set_process(false)
	var vis := VisibleOnScreenNotifier2D.new()
	vis.rect = area
	vis.screen_entered.connect(func() -> void: set_process(true))
	vis.screen_exited.connect(func() -> void: set_process(false))
	add_child(vis)


func _process(delta: float) -> void:
	_t += delta
	if _burst >= 0.0:
		_burst += delta
	queue_redraw()


func _draw() -> void:
	if is_start:
		_draw_start()
	else:
		_draw_finish()


## Armazón de celosía entre dos alturas: dos cordones con cruces en zigzag.
func _draw_truss(x0: float, x1: float, y_top: float, h: float, col: Color, steel: Color) -> void:
	draw_rect(Rect2(x0, y_top, x1 - x0, h), col)
	draw_line(Vector2(x0, y_top + 2.0), Vector2(x1, y_top + 2.0), steel, 4.0, true)
	draw_line(Vector2(x0, y_top + h - 2.0), Vector2(x1, y_top + h - 2.0), steel, 4.0, true)
	var step := h
	var n := int((x1 - x0) / step)
	for i in n:
		var xa := x0 + i * step
		var up := i % 2 == 0
		draw_line(Vector2(xa, y_top + (h - 2.0 if up else 2.0)), Vector2(xa + step, y_top + (2.0 if up else h - 2.0)), steel, 2.5, true)


## Bandera de cuadros que ondea: tela dibujada en tiras con el viento recorriendo el mástil.
func _draw_flag(root: Vector2, w: float, h: float, phase: float) -> void:
	var cols := 8
	var rows := 4
	var cw := w / cols
	var ch := h / rows
	for c in cols:
		var u0 := float(c) / cols
		var u1 := float(c + 1) / cols
		var w0 := sin(_t * 4.0 + u0 * 5.0 + phase) * 7.0 * u0
		var w1 := sin(_t * 4.0 + u1 * 5.0 + phase) * 7.0 * u1
		for r in rows:
			var dark := (r + c) % 2 == 0
			var col := Color(0.07, 0.07, 0.09) if dark else Color(0.97, 0.97, 0.97)
			col = col.darkened(0.12 * (0.5 + 0.5 * sin(_t * 4.0 + u0 * 5.0 + phase)))
			var y0 := root.y + r * ch
			draw_colored_polygon(PackedVector2Array([
				Vector2(root.x + c * cw, y0 + w0), Vector2(root.x + (c + 1) * cw, y0 + w1),
				Vector2(root.x + (c + 1) * cw, y0 + ch + w1), Vector2(root.x + c * cw, y0 + ch + w0)]), col)


## Salida: pórtico de celosía con cartel naranja, cinco luces de semáforo, banderas y casillas de parrilla.
func _draw_start() -> void:
	var half := 200.0
	var top := -340.0
	var dark := Color(0.09, 0.1, 0.13)
	var steel := Color(0.46, 0.5, 0.58)
	var orange := Color(1.0, 0.5, 0.12)
	for sx in [-half, half]:
		draw_rect(Rect2(sx - 12.0, top, 24.0, -top), dark)
		draw_line(Vector2(sx - 7.0, -6.0), Vector2(sx - 7.0, top + 4.0), steel, 3.0, true)
		draw_rect(Rect2(sx - 26.0, -14.0, 52.0, 14.0), dark)
		draw_rect(Rect2(sx - 26.0, -14.0, 52.0, 4.0), orange)
	_draw_truss(-half - 12.0, half + 12.0, top - 36.0, 36.0, dark, steel)
	# Cartel principal con degradado naranja y franjas de velocidad.
	var sign_rect := Rect2(-half + 20.0, top - 108.0, half * 2.0 - 40.0, 70.0)
	draw_rect(sign_rect.grow(5.0), dark)
	for i in 14:
		var k := float(i) / 13.0
		draw_rect(Rect2(sign_rect.position.x, sign_rect.position.y + k * sign_rect.size.y, sign_rect.size.x, sign_rect.size.y / 13.0 + 1.0), orange.lerp(Color(1.0, 0.78, 0.2), k))
	for i in 6:
		var x := sign_rect.position.x + 14.0 + i * 18.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, sign_rect.end.y), Vector2(x + 10.0, sign_rect.end.y), Vector2(x + 22.0, sign_rect.end.y - 14.0), Vector2(x + 12.0, sign_rect.end.y - 14.0)]), Color(1, 1, 1, 0.35))
	var text := label if label != "" else "START"
	draw_string(UITheme.heading_font(), Vector2(sign_rect.position.x + 6.0, sign_rect.position.y + 52.0), text, HORIZONTAL_ALIGNMENT_CENTER, sign_rect.size.x - 12.0, 48, dark)
	# Cinco luces de semáforo que se encienden de una en una, en bucle.
	var lit := int(fposmod(_t * 1.4, 7.0))
	for i in 5:
		var lx := (i - 2) * 34.0
		var on := i < lit and lit <= 5
		var go := lit >= 6
		var col := Color(0.2, 1.0, 0.4) if go else Color(1.0, 0.2, 0.15)
		draw_circle(Vector2(lx, top - 15.0), 12.0, Color(0.03, 0.03, 0.05))
		draw_circle(Vector2(lx, top - 15.0), 9.0, col if (on or go) else col.darkened(0.8))
		if on or go:
			draw_circle(Vector2(lx, top - 15.0), 18.0, Color(col.r, col.g, col.b, 0.18))
	# Banderas de cuadros en los postes.
	for side in [-1.0, 1.0]:
		var px: float = side * (half + 30.0)
		draw_line(Vector2(px, -4.0), Vector2(px, top - 30.0), steel, 5.0, true)
		_draw_flag(Vector2(px if side > 0.0 else px - 56.0, top - 30.0), 56.0, 40.0, 0.0 if side > 0.0 else 1.7)
	# Casillas de parrilla pintadas en el suelo.
	for i in 3:
		var gx := -150.0 + i * 70.0
		draw_rect(Rect2(gx, -3.0, 5.0, 7.0), Color(1, 1, 1, 0.9))
		draw_rect(Rect2(gx, -3.0, 52.0, 3.0), Color(1, 1, 1, 0.55))
	draw_rect(Rect2(-half, -3.0, half * 2.0, 5.0), Color(1, 1, 1, 0.85))


## Meta: arco de celosía con cartel, banderas de cuadros ondeando y una cinta de campeón que se rompe al cruzarla.
func _draw_finish() -> void:
	var half := 210.0
	var top := -430.0
	var dark := Color(0.09, 0.1, 0.13)
	var steel := Color(0.5, 0.54, 0.62)
	var orange := Color(1.0, 0.5, 0.12)
	var gold := Color(1.0, 0.82, 0.25)
	for sx in [-half, half]:
		draw_rect(Rect2(sx - 13.0, top, 26.0, -top), dark)
		draw_line(Vector2(sx - 8.0, -6.0), Vector2(sx - 8.0, top + 4.0), steel, 3.0, true)
		draw_rect(Rect2(sx - 30.0, -16.0, 60.0, 16.0), dark)
		draw_rect(Rect2(sx - 30.0, -16.0, 60.0, 5.0), gold)
		draw_circle(Vector2(sx, top), 15.0, gold)
		draw_circle(Vector2(sx, top), 9.0, dark)
	_draw_truss(-half - 13.0, half + 13.0, top - 40.0, 40.0, dark, steel)
	# Cartel con marco dorado y banda a cuadros arriba y abajo (no un tablero entero).
	var board := Rect2(-half + 24.0, top - 124.0, half * 2.0 - 48.0, 76.0)
	draw_rect(board.grow(7.0), gold)
	draw_rect(board.grow(3.0), dark)
	draw_rect(board, Color(0.12, 0.13, 0.18))
	var cells := 22
	var cell := board.size.x / cells
	for c in cells:
		var cc := Color(0.97, 0.97, 0.97) if c % 2 == 0 else Color(0.08, 0.08, 0.1)
		draw_rect(Rect2(board.position.x + c * cell, board.position.y, cell, 9.0), cc)
		draw_rect(Rect2(board.position.x + c * cell, board.end.y - 9.0, cell, 9.0), Color(0.08, 0.08, 0.1) if c % 2 == 0 else Color(0.97, 0.97, 0.97))
	var text := label if label != "" else "FINISH"
	draw_string(UITheme.heading_font(), Vector2(board.position.x, board.position.y + 54.0), text, HORIZONTAL_ALIGNMENT_CENTER, board.size.x, 50, gold)
	var glow := 0.5 + 0.5 * sin(_t * 3.0)
	draw_string(UITheme.heading_font(), Vector2(board.position.x, board.position.y + 54.0), text, HORIZONTAL_ALIGNMENT_CENTER, board.size.x, 50, Color(1, 1, 0.8, 0.25 * glow))
	# Banderas de cuadros cruzadas en cada poste.
	for side in [-1.0, 1.0]:
		var px: float = side * (half + 34.0)
		draw_line(Vector2(px, -4.0), Vector2(px, top - 60.0), steel, 5.0, true)
		draw_circle(Vector2(px, top - 62.0), 6.0, gold)
		_draw_flag(Vector2(px if side > 0.0 else px - 64.0, top - 58.0), 64.0, 44.0, 0.0 if side > 0.0 else 2.1)
	# Cinta de campeón a la altura del pecho del piloto: dorada, ondea y se parte al cruzar.
	var y_ribbon := -120.0
	var gold_d := Color(0.85, 0.55, 0.1)
	if _burst < 0.0:
		var pts := PackedVector2Array()
		for i in 21:
			var u := float(i) / 20.0
			pts.append(Vector2(-half + u * half * 2.0, y_ribbon + sin(_t * 2.2 + u * 6.0) * 5.0 + sin(u * PI) * 8.0))
		draw_polyline(pts, gold_d, 17.0, true)
		draw_polyline(pts, gold, 12.0, true)
		draw_polyline(pts, Color(1, 1, 1, 0.5), 3.0, true)
		draw_string(UITheme.heading_font(), Vector2(-60.0, y_ribbon + 5.0), "CHAMPION", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 14, gold_d.darkened(0.5))
		for sx in [-half, half]:   # moños en los postes
			draw_circle(Vector2(sx, y_ribbon), 12.0, gold_d)
			draw_circle(Vector2(sx, y_ribbon), 8.0, gold)
	else:
		# Dos mitades que caen y confeti.
		var b := _burst
		for side in [-1.0, 1.0]:
			var pts := PackedVector2Array()
			for i in 11:
				var u := float(i) / 10.0
				var x: float = side * (half - u * half * 0.55)
				pts.append(Vector2(x, y_ribbon + u * (30.0 + 260.0 * b * b) + sin(_t * 6.0 + u * 4.0) * 3.0))
			draw_polyline(pts, gold_d, 17.0, true)
			draw_polyline(pts, gold, 12.0, true)
		if b < 3.0:
			for i in 36:
				var seed_a := float(i) * 2.399
				var px := sin(seed_a) * 150.0 * (0.4 + b * 0.8) + cos(seed_a * 1.7) * 40.0
				var py := y_ribbon - 120.0 + b * 140.0 * (0.4 + fposmod(seed_a, 1.0)) + 120.0 * b * b - sin(seed_a * 3.1) * 60.0 * (1.0 - b / 3.0)
				var c := Color.from_hsv(fposmod(float(i) * 0.13, 1.0), 0.75, 1.0, clampf(1.0 - b / 3.0, 0.0, 1.0))
				draw_rect(Rect2(px - 3.0, py - 2.0, 6.0, 4.0), c)
	# Banda a cuadros pintada en el suelo.
	for i in 12:
		draw_rect(Rect2(-24 + (i % 2) * 24, -6, 24, 10), Color.WHITE if i % 2 == 0 else Color.BLACK)
