class_name NeonPanel
extends PanelContainer
## Panel de cristal oscuro con esquinas cortadas, borde de neón fino y
## "corchetes" en las esquinas. Contenedor normal: sus hijos se colocan igual.

var fill: Color = UITheme.PANEL
var border: Color = Color(1, 1, 1)
var margin_x: int = 22
var margin_y: int = 12


func _ready() -> void:
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = margin_x
	sb.content_margin_right = margin_x
	sb.content_margin_top = margin_y
	sb.content_margin_bottom = margin_y
	add_theme_stylebox_override("panel", sb)
	resized.connect(queue_redraw)


func _draw() -> void:
	var s := size
	var poly := UITheme.chamfer(s, 18.0)
	var cols := PackedColorArray()
	for p in poly:
		cols.append(Color(fill.r * 1.35, fill.g * 1.35, fill.b * 1.35, fill.a) if p.y < s.y * 0.5 else fill)
	draw_polygon(poly, cols)
	var outline := poly.duplicate()
	outline.append(poly[0])
	draw_polyline(outline, Color(border.r, border.g, border.b, 0.03), 7.0, true)
	draw_polyline(outline, Color(border.r, border.g, border.b, 0.2), 1.4, true)
	# Corchetes de las esquinas libres.
	var b := 14.0
	draw_polyline(PackedVector2Array([Vector2(s.x - b, 0), Vector2(s.x, 0), Vector2(s.x, b)]), UITheme.ACCENT, 3.0)
	draw_polyline(PackedVector2Array([Vector2(0, s.y - b), Vector2(0, s.y), Vector2(b, s.y)]), UITheme.ACCENT, 3.0)
