class_name StainLayer
extends Node2D
## Manchas persistentes sobre el suelo (sangre, barro). Se dibujan con texturas orgánicas
## aplastadas siguiendo la pendiente. Máximo MAX_STAINS: las más viejas se descartan.

const MAX_STAINS := 36

var _stains: Array[Dictionary] = []


func _ready() -> void:
	z_index = 3


## `normal` es la normal del suelo en ese punto; la mancha se alinea con la superficie.
func add_stain(pos: Vector2, normal: Vector2, kind: StringName, size: float) -> void:
	_stains.append({
		"pos": pos, "angle": normal.angle() + PI * 0.5, "kind": kind, "size": size,
		"variant": randi() % 4,
	})
	if _stains.size() > MAX_STAINS:
		_stains.pop_front()
	queue_redraw()


func clear() -> void:
	_stains.clear()
	queue_redraw()


func _draw() -> void:
	for s: Dictionary in _stains:
		var size: float = s.size
		draw_set_transform(s.pos, s.angle, Vector2(1.0, 0.32))
		draw_texture_rect(FXTextures.splat(s.kind, s.variant), Rect2(Vector2(-size, -size) * 0.5, Vector2(size, size)), false, Color(1, 1, 1, 0.9))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
