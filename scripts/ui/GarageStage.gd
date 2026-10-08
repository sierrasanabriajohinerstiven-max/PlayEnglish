class_name GarageStage
extends Control
## Escenario del garage: plataforma giratoria con foco, la moto en grande con
## las ruedas girando y un deslizamiento al cambiar de modelo.

var vehicle: VehicleData
var locked: bool = false
var _t: float = 0.0
var _slide: float = 0.0       ## desplazamiento horizontal de entrada (px, decae a 0)
var _alpha: float = 1.0
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


## `dir`: -1/+1 según el sentido del cambio (la moto entra desde ese lado).
func show_vehicle(v: VehicleData, is_locked: bool, dir: int = 0) -> void:
	vehicle = v
	locked = is_locked
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if dir != 0:
		_slide = 260.0 * dir
		_alpha = 0.0
		_tween = create_tween().set_parallel(true)
		_tween.tween_property(self, "_slide", 0.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "_alpha", 1.0, 0.25)
	queue_redraw()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		# Moto bloqueada: oscurecida; al cambiar de modelo entra con fundido.
		self_modulate = Color(0.55, 0.55, 0.62, _alpha) if locked else Color(1, 1, 1, _alpha)
		queue_redraw()


func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.58)
	var k := minf(size.x / 760.0, size.y / 480.0)
	# Foco: halo cálido y suelo oscuro.
	for i in 6:
		draw_circle(Vector2(c.x, c.y + 40.0 * k), (300.0 - i * 38.0) * k, Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.025 + i * 0.01))
	# Plataforma: elipse con anillo de marcas que gira (efecto "mesa giratoria").
	var plat := Vector2(c.x, c.y + 118.0 * k)
	_ellipse(plat, Vector2(330.0, 36.0) * k, Color(0.1, 0.1, 0.12, 0.95), true)
	_ellipse(plat, Vector2(330.0, 36.0) * k, Color(1, 1, 1, 0.35), false)
	for i in 28:
		var a := _t * 0.6 + float(i) / 28.0 * TAU
		var p := plat + Vector2(cos(a) * 300.0 * k, sin(a) * 32.0 * k)
		if sin(a) > -0.2:
			draw_circle(p, (2.0 + 1.4 * sin(a)) * k, Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.35 + 0.5 * maxf(sin(a), 0.0)))
	if vehicle == null:
		return
	var bob := sin(_t * 1.8) * 1.5 * k
	var origin := Vector2(c.x + _slide, c.y + bob - 8.0 * k)
	BikeArt.draw_static(self, vehicle, origin, 2.35 * k, 0.3 if locked else _t * 3.2, true)


func _ellipse(center: Vector2, radii: Vector2, color: Color, filled: bool) -> void:
	var pts := PackedVector2Array()
	for i in 49:
		var a := float(i) / 48.0 * TAU
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	if filled:
		draw_colored_polygon(pts, color)
	else:
		draw_polyline(pts, color, 2.0, true)
