class_name HazardHUD
extends CanvasLayer
## Avisos de los peligros del mapa: barra de gasolina, viento en contra y gravedad baja.

var moto: Motorcycle
var track: TrackData

var _fuel_label: Label
var _fuel_bar: ProgressBar
var _wind_label: Label
var _grav_label: Label
var _t: float = 0.0


func _ready() -> void:
	layer = 31
	var box := VBoxContainer.new()
	box.position = Vector2(18, 548)
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	if track.fuel_drain > 0.0:
		_fuel_label = UITheme.label("FUEL", 16, UITheme.TEXT_DIM)
		box.add_child(_fuel_label)
		_fuel_bar = ProgressBar.new()
		_fuel_bar.custom_minimum_size = Vector2(300, 14)
		_fuel_bar.max_value = 1.0
		_fuel_bar.show_percentage = false
		box.add_child(_fuel_bar)
	if track.wind != 0.0:
		_wind_label = UITheme.label("HEADWIND", 20, Color(0.6, 0.85, 1.0))
		box.add_child(_wind_label)
	if track.gravity_scale < 0.95:
		_grav_label = UITheme.label("LOW GRAVITY", 20, Color(0.75, 0.8, 1.0))
		box.add_child(_grav_label)


func _process(delta: float) -> void:
	_t += delta
	if moto == null:
		return
	if _fuel_bar != null:
		var f := moto.physics.fuel
		_fuel_bar.value = f
		var low := f < 0.25
		_fuel_bar.modulate = Color(1.0, 0.35, 0.25) if low and fmod(_t, 0.5) < 0.25 else (Color(1.0, 0.7, 0.2) if low else Color.WHITE)
		_fuel_label.text = "FUEL  -  EMPTY! reach the next checkpoint" if f <= 0.0 else "FUEL  (checkpoints refill)"
	if _wind_label != null:
		_wind_label.text = "HEADWIND  " + "<".repeat(1 + int(fmod(_t * 3.0, 3.0)))
