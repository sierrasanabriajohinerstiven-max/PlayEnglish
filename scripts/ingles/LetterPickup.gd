class_name LetterPickup
extends Area2D
## Letra de la palabra de la carrera, recogible como una moneda.

signal picked(index: int)

const RADIUS := 26.0

var index: int = 0
var letter: String = ""
var taken: bool = false

var _t: float = 0.0


func build(p_index: int, p_letter: String, world_pos: Vector2) -> void:
	index = p_index
	letter = p_letter
	position = world_pos
	_t = float(p_index)
	collision_layer = 0
	collision_mask = PhysLayers.VEHICLES
	monitoring = true
	monitorable = false
	var shape := CircleShape2D.new()
	shape.radius = RADIUS + 12.0
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	body_entered.connect(_on_body_entered)
	z_index = 5


func _on_body_entered(body: Node2D) -> void:
	if taken or not (body is Chassis):
		return
	taken = true
	hide()
	set_deferred("monitoring", false)
	picked.emit(index)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0.0, sin(_t * 3.0) * 4.0))
	draw_circle(Vector2.ZERO, RADIUS + 12.0, Color(1.0, 0.82, 0.25, 0.16))
	draw_circle(Vector2.ZERO, RADIUS, Color(0.48, 0.35, 0.06))
	draw_circle(Vector2.ZERO, RADIUS - 3.0, UITheme.GOLD)
	draw_arc(Vector2.ZERO, RADIUS - 8.0, 0.0, TAU, 32, Color(1.0, 0.94, 0.67), 2.0, true)
	var font := UITheme.heading_font()
	var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_CENTER, -1, 32).x
	draw_string(font, Vector2(-w * 0.5, 11.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.23, 0.16, 0.02))
