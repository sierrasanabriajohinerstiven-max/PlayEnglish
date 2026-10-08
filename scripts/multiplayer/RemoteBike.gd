class_name RemoteBike
extends Node2D
## Moto de otro jugador: un "fantasma" semitransparente sin física que dibuja el
## estado interpolado recibido del servidor. Se dibuja en coordenadas globales.

var slot: int = 0
var player_name: String = ""
var data: VehicleData
var stats: VehicleStats

var _state: Dictionary = {}


func setup(p_slot: int, p_name: String, p_data: VehicleData) -> void:
	slot = p_slot
	player_name = p_name
	data = p_data
	stats = VehicleStats.from_data(p_data)
	z_index = 8
	modulate.a = 0.6
	visible = false


func apply(state: Dictionary) -> void:
	_state = state
	visible = not state.is_empty() and (int(state.get("flags", 0)) & NetSnapshot.FLAG_DISCONNECTED) == 0
	queue_redraw()


## Posición del chasis (para marcadores y pruebas).
func chassis_position() -> Vector2:
	return _state.get("pos", Vector2.ZERO)


func _draw() -> void:
	if _state.is_empty() or data == null:
		return
	var xf := Transform2D(float(_state.rot), _state.pos)
	var rear: Vector2 = xf * Motorcycle.rear_wheel_local(stats, float(_state.rear_comp))
	var front: Vector2 = xf * Motorcycle.front_wheel_local(stats, float(_state.front_comp))
	BikeArt.draw(self, data, xf, rear, float(_state.rear_angle), front, float(_state.front_angle),
		stats.wheel_radius, float(_state.lean))
	var font := ThemeDB.fallback_font
	var p: Vector2 = _state.pos
	var tag_pos := p + Vector2(-70.0, -118.0)
	draw_string_outline(font, tag_pos, player_name, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 22, 6, Color(0, 0, 0, 0.9))
	draw_string(font, tag_pos, player_name, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 22, Color(1, 1, 1))
