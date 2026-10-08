class_name CoinIcon
extends Control
## Icono de moneda dorada (para contadores de la interfaz).


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 1.0
	draw_circle(c, r, Color(0.55, 0.36, 0.04))
	draw_circle(c, r - 1.5, Color(0.86, 0.6, 0.08))
	draw_circle(c, r - 4.0, Color(1.0, 0.82, 0.18))
	var k := r / 14.0
	draw_colored_polygon(PackedVector2Array([c + Vector2(2, -9) * k, c + Vector2(-5, 1) * k, c + Vector2(-0.5, 1) * k, c + Vector2(-2, 9) * k, c + Vector2(5, -2) * k, c + Vector2(0.5, -2) * k]), Color(0.72, 0.46, 0.04))
