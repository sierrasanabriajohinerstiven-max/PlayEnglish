class_name HomeDecor
extends Control
## Decoración del menú principal: título con neón y la moto elegida como
## protagonista, con estelas de velocidad y polvo.

const GAME_TITLE := "MOTOSTITH"

var vehicle: VehicleData
var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.full_rect(self)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	_draw_title()
	_draw_hero()


func _draw_title() -> void:
	var font := UITheme.heading_font()
	var pos := Vector2(86.0, 112.0)
	var fs := 92
	draw_string_outline(font, pos, GAME_TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color(0.03, 0.03, 0.04, 0.9))
	draw_string(font, pos, GAME_TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.97, 0.97, 0.98))
	# "STITH" en el color de acento: la marca se lee en dos golpes.
	var split := font.get_string_size("MOTO", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, pos + Vector2(split, 0.0), "STITH", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UITheme.ACCENT)
	var w := font.get_string_size(GAME_TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_colored_polygon(PackedVector2Array([Vector2(86, 126), Vector2(86 + w * 0.5, 126), Vector2(86 + w * 0.5 - 12, 133), Vector2(80, 133)]), UITheme.ACCENT)
	draw_string(font, Vector2(90.0, 162.0), "MOTOCROSS  ·  PHYSICS  ·  ONLINE", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UITheme.TEXT_DIM)


func _draw_hero() -> void:
	if vehicle == null:
		return
	var base := Vector2(size.x * 0.7, size.y * 0.56)
	var bob := sin(_t * 2.2) * 2.0
	var scale_f := minf(size.x / 1280.0, size.y / 720.0)
	# La línea del suelo toca la parte baja de las ruedas de esta moto (misma cuenta que BikeArt.draw_static).
	var stats := VehicleStats.from_data(vehicle)
	var drop := stats.wheel_radius + 14.0 - stats.susp_travel * 0.4 * 0.95
	var hero_scale := 1.7 * scale_f
	var ground_y := base.y + (drop + stats.wheel_radius) * hero_scale
	_draw_ground(ground_y)
	draw_line(Vector2(base.x - 380.0 * scale_f, ground_y), Vector2(base.x + 320.0 * scale_f, ground_y), Color(1, 1, 1, 0.5), 2.0)
	draw_line(Vector2(base.x - 380.0 * scale_f, ground_y + 5), Vector2(base.x + 320.0 * scale_f, ground_y + 5), Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.25), 6.0)
	for i in 7:
		var phase := fmod(_t * (0.9 + i * 0.13) + i * 0.37, 1.0)
		var y := base.y - 70.0 * scale_f + i * 26.0 * scale_f
		var x1 := base.x - 150.0 * scale_f - phase * 280.0 * scale_f
		draw_line(Vector2(x1, y), Vector2(x1 - (50.0 + i * 12.0) * scale_f, y), Color(1, 1, 1, 0.18 * (1.0 - phase)), 2.0, true)
	BikeArt.draw_static(self, vehicle, base + Vector2(0.0, bob), hero_scale, _t * 3.2)


## Suelo sólido de lado a lado: tapa el fondo por debajo de la línea donde apoya la moto.
func _draw_ground(ground_y: float) -> void:
	var h := size.y - ground_y
	if h <= 0.0:
		return
	var top := Color(0.36, 0.17, 0.11, 0.97)
	var bottom := Color(0.10, 0.05, 0.04, 1.0)
	draw_polygon(PackedVector2Array([Vector2(0, ground_y), Vector2(size.x, ground_y), Vector2(size.x, size.y), Vector2(0, size.y)]),
		PackedColorArray([top, top, bottom, bottom]))
	draw_rect(Rect2(0.0, ground_y, size.x, 4.0), Color(0.80, 0.42, 0.24, 0.9))
	draw_rect(Rect2(0.0, ground_y + 4.0, size.x, 6.0), Color(0.0, 0.0, 0.0, 0.25))
