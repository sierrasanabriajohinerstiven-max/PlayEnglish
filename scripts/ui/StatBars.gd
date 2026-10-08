class_name StatBars
extends VBoxContainer
## Barras de las 8 estadísticas de una moto (valores 0..1 de VehicleStats.ratings()).

const LABELS := [
	[&"speed", "VELOCIDAD"], [&"acceleration", "ACELERACIÓN"], [&"weight", "PESO"],
	[&"torque", "TORQUE"], [&"grip", "AGARRE"], [&"suspension", "SUSPENSIÓN"],
	[&"stability", "ESTABILIDAD"], [&"air_control", "CONTROL AÉREO"],
]

var gap: int = 13            ## separación entre filas (las pantallas compactas usan menos)
var _bars: Dictionary = {}


func _ready() -> void:
	add_theme_constant_override("separation", gap)
	for entry: Array in LABELS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var l := UITheme.label(entry[1], 19, UITheme.TEXT_DIM)
		l.custom_minimum_size.x = 170
		row.add_child(l)
		var bar := Bar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(0, 26)
		row.add_child(bar)
		_bars[entry[0]] = bar
		add_child(row)


## `ratings` de VehicleStats; `base` (opcional) marca el valor sin mejoras.
func set_ratings(ratings: Dictionary, base: Dictionary = {}) -> void:
	for key: StringName in _bars:
		var bar: Bar = _bars[key]
		bar.value = float(ratings.get(key, 0.0))
		bar.base_value = float(base.get(key, bar.value))
		bar.queue_redraw()


class Bar extends Control:
	var value: float = 0.0
	var base_value: float = 0.0

	static var _sb: StyleBoxFlat = null

	static func _round(color: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		sb.set_corner_radius_all(6)
		return sb

	func _draw() -> void:
		var r := Rect2(0, size.y * 0.5 - 7.0, size.x, 14.0)
		draw_style_box(_round(Color(1, 1, 1, 0.1)), r)
		var w := r.size.x * clampf(value, 0.0, 1.0)
		var wb := r.size.x * clampf(minf(base_value, value), 0.0, 1.0)
		if w > 4.0:
			draw_style_box(_round(UITheme.GOOD if w > wb + 1.0 else UITheme.ACCENT), Rect2(r.position, Vector2(w, r.size.y)))
		if wb > 4.0 and w > wb + 1.0:
			draw_style_box(_round(UITheme.ACCENT), Rect2(r.position, Vector2(wb, r.size.y)))
