class_name BikePreview
extends Control
## Vista previa estática de una moto sobre un suelo, para los menús.

var data: VehicleData
var _bob: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(420, 240)


func set_vehicle(v: VehicleData) -> void:
	data = v
	queue_redraw()


func _process(delta: float) -> void:
	if is_visible_in_tree() and data != null:
		_bob += delta
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.22))
	if data == null:
		return
	var ground_y := size.y * 0.82
	draw_rect(Rect2(0, ground_y, size.x, size.y - ground_y), Color(0.45, 0.2, 0.13, 0.9))
	draw_line(Vector2(0, ground_y), Vector2(size.x, ground_y), Color(0.8, 0.37, 0.22), 6.0)
	var s := minf(size.x / 300.0, size.y / 190.0)
	var drop := (data.wheel_radius + 14.0 - data.susp_travel * 0.4 * 0.95) * s
	var origin := Vector2(size.x * 0.5, ground_y - drop - data.wheel_radius * s + sin(_bob * 2.0) * 1.0)
	BikeArt.draw_static(self, data, origin, s, _bob * 3.2)
