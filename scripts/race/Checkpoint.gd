class_name Checkpoint
extends Area2D
## Punto de control. Detecta el chasis de una moto al cruzarlo. En multijugador
## el servidor hace su propia validación por posición; esto es solo el disparador
## local (y el aspecto visual).

signal activated(index: int, chassis: Chassis)

const HEIGHT := 3200.0
const WIDTH := 60.0

var index: int = 0
var reached: bool = false
var respawn_xform: Transform2D = Transform2D.IDENTITY

var _ground_y: float = 0.0


func build(p_index: int, ground_point: Vector2) -> void:
	index = p_index
	_ground_y = ground_point.y
	position = ground_point
	collision_layer = 0
	collision_mask = PhysLayers.VEHICLES
	monitoring = true
	monitorable = false
	var shape := RectangleShape2D.new()
	shape.size = Vector2(WIDTH, HEIGHT)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0.0, -HEIGHT * 0.5 + 400.0)
	add_child(cs)
	body_entered.connect(_on_body_entered)
	z_index = -1


func _on_body_entered(body: Node2D) -> void:
	if reached or not (body is Chassis):
		return
	reached = true
	queue_redraw()
	activated.emit(index, body as Chassis)


func reset() -> void:
	reached = false
	queue_redraw()


func _draw() -> void:
	var col := Color(0.35, 0.9, 0.45) if reached else Color(1.0, 0.82, 0.2)
	draw_line(Vector2(-70, 0), Vector2(-70, -230), Color(0.15, 0.15, 0.18), 8.0, true)
	draw_line(Vector2(70, 0), Vector2(70, -230), Color(0.15, 0.15, 0.18), 8.0, true)
	draw_rect(Rect2(-70, -250, 140, 46), col)
	draw_rect(Rect2(-70, -250, 140, 46), Color(0.1, 0.1, 0.12), false, 3.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(-62, -218), "CP %d" % (index + 1), HORIZONTAL_ALIGNMENT_CENTER, 124.0, 26, Color(0.1, 0.1, 0.12))
