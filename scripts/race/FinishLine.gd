class_name FinishLine
extends Area2D
## Línea de meta (arco a cuadros) o de salida (is_start = true, solo decorativa).

signal crossed(chassis: Chassis)

const HEIGHT := 3200.0

var is_start: bool = false
var triggered: bool = false
var label: String = ""


func build(ground_point: Vector2, p_is_start: bool = false) -> void:
	is_start = p_is_start
	position = ground_point
	z_index = -1
	collision_layer = 0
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
	crossed.emit(body as Chassis)


func reset() -> void:
	triggered = false


func _draw() -> void:
	var half := 190.0
	var top := -420.0
	var post := Color(0.12, 0.12, 0.15)
	draw_line(Vector2(-half, 0), Vector2(-half, top), post, 14.0, true)
	draw_line(Vector2(half, 0), Vector2(half, top), post, 14.0, true)
	# Viga con patrón de cuadros.
	var cols := 16
	var cell := (half * 2.0) / cols
	var rows := 3
	for r in rows:
		for c in cols:
			var dark := (r + c) % 2 == 0
			var col := Color(0.08, 0.08, 0.1) if dark else Color(0.97, 0.97, 0.97)
			if is_start:
				col = Color(0.95, 0.35, 0.2) if dark else Color(1.0, 0.85, 0.3)
			draw_rect(Rect2(-half + c * cell, top - rows * cell + r * cell, cell, cell), col)
	var font := ThemeDB.fallback_font
	var text := label if label != "" else ("START" if is_start else "FINISH")
	draw_string(font, Vector2(-half, top - rows * cell - 16.0), text, HORIZONTAL_ALIGNMENT_CENTER, half * 2.0, 44, Color(0.1, 0.1, 0.12))
	if not is_start:
		# Banda a cuadros pintada en el suelo.
		for i in 12:
			draw_rect(Rect2(-24 + (i % 2) * 24, -6 - (i / 2) * 0.0, 24, 10), Color.WHITE if i % 2 == 0 else Color.BLACK)
