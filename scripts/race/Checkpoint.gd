class_name Checkpoint
extends Area2D
## Punto de control. Detecta el chasis de una moto al cruzarlo. En multijugador
## el servidor hace su propia validación por posición; esto es solo el disparador
## local (y el aspecto visual).

signal activated(index: int, chassis: Chassis)

const HEIGHT := 3200.0
const WIDTH := 60.0

var index: int = 0
var reached: bool = false
var respawn_xform: Transform2D = Transform2D.IDENTITY

var _ground_y: float = 0.0


func build(p_index: int, ground_point: Vector2) -> void:
	index = p_index
	_ground_y = ground_point.y
	position = ground_point
	collision_layer = 0
	collision_mask = PhysLayers.VEHICLES
	monitoring = true
	monitorable = false
	var shape := RectangleShape2D.new()
	shape.size = Vector2(WIDTH, HEIGHT)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0.0, -HEIGHT * 0.5 + 400.0)
	add_child(cs)
	body_entered.connect(_on_body_entered)
	z_index = -1
	_animate_only_when_visible(Rect2(-150.0, -360.0, 300.0, 380.0))


func _on_body_entered(body: Node2D) -> void:
	if reached or not (body is Chassis):
		return
	reached = true
	queue_redraw()
	activated.emit(index, body as Chassis)


func reset() -> void:
	reached = false
	queue_redraw()


var _t: float = 0.0


## La animación (banderines, luces) solo corre mientras el pórtico está en pantalla: la pista tiene decenas.
func _animate_only_when_visible(area: Rect2) -> void:
	set_process(false)
	var vis := VisibleOnScreenNotifier2D.new()
	vis.rect = area
	vis.screen_entered.connect(func() -> void: set_process(true))
	vis.screen_exited.connect(func() -> void: set_process(false))
	add_child(vis)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


## Pórtico ancho con viga, banderines que ondean y un panel con el número grande.
## Naranja hasta cruzarlo; después se vuelve verde con una marca de visto y dice PASSED.
func _draw() -> void:
	var lit := reached
	var col := Color(0.3, 0.9, 0.5) if lit else Color(1.0, 0.52, 0.12)
	var dark := Color(0.08, 0.09, 0.12)
	var steel := Color(0.38, 0.41, 0.48)
	var font := UITheme.heading_font()
	var half := 108.0
	var beam_y := -250.0
	# Postes con base ancha, refuerzo en diagonal y luz en la punta.
	for sx in [-half, half]:
		draw_line(Vector2(sx, 0), Vector2(sx, beam_y), dark, 13.0, true)
		draw_line(Vector2(sx - 3.0, -6.0), Vector2(sx - 3.0, beam_y + 6.0), steel, 3.5, true)
		draw_rect(Rect2(sx - 20.0, -12.0, 40.0, 12.0), dark)
		var brace := Vector2(-1.0 if sx > 0.0 else 1.0, 0.0)
		draw_line(Vector2(sx, -70.0), Vector2(sx + brace.x * 38.0, beam_y + 4.0), dark, 5.0, true)
	# Viga superior con tapas redondeadas y franja de color.
	draw_rect(Rect2(-half - 14.0, beam_y - 14.0, half * 2.0 + 28.0, 24.0), dark)
	draw_circle(Vector2(-half - 14.0, beam_y - 2.0), 12.0, dark)
	draw_circle(Vector2(half + 14.0, beam_y - 2.0), 12.0, dark)
	draw_rect(Rect2(-half - 6.0, beam_y - 8.0, half * 2.0 + 12.0, 8.0), col)
	draw_line(Vector2(-half, beam_y - 6.0), Vector2(half, beam_y - 6.0), Color(1, 1, 1, 0.45), 1.6, true)
	# Banderines colgando de la viga.
	var count := 11
	for i in count:
		var u := float(i) / float(count - 1)
		var x := lerpf(-half + 8.0, half - 8.0, u)
		var sway := sin(_t * 3.2 + u * 7.0) * 3.0
		var c := col if i % 2 == 0 else Color(0.97, 0.97, 0.97)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 8.0, beam_y + 2.0), Vector2(x + 8.0, beam_y + 2.0), Vector2(x + sway, beam_y + 24.0)]), c)
	# Panel colgado con el número grande en un círculo.
	var panel := Rect2(-86.0, beam_y + 30.0, 172.0, 62.0)
	draw_line(Vector2(-60.0, beam_y + 6.0), Vector2(-60.0, panel.position.y), dark, 3.0, true)
	draw_line(Vector2(60.0, beam_y + 6.0), Vector2(60.0, panel.position.y), dark, 3.0, true)
	draw_rect(panel.grow(4.0), dark)
	draw_rect(panel, Color(0.12, 0.14, 0.2))
	draw_rect(Rect2(panel.position, Vector2(panel.size.x, 4.0)), col)
	var badge := panel.position + Vector2(34.0, 34.0)
	draw_circle(badge, 26.0, dark)
	draw_circle(badge, 23.0, col)
	if lit:
		draw_polyline(PackedVector2Array([badge + Vector2(-11.0, 1.0), badge + Vector2(-3.0, 10.0), badge + Vector2(13.0, -9.0)]), dark, 6.0, true)
	else:
		draw_string(font, badge + Vector2(-23.0, 11.0), str(index + 1), HORIZONTAL_ALIGNMENT_CENTER, 46.0, 30, dark)
	draw_string(font, panel.position + Vector2(66.0, 28.0), "PASSED" if lit else "CHECKPOINT", HORIZONTAL_ALIGNMENT_LEFT, 104.0, 15, Color(1, 1, 1, 0.95))
	draw_string(font, panel.position + Vector2(66.0, 50.0), "GOOD JOB!" if lit else "KEEP GOING", HORIZONTAL_ALIGNMENT_LEFT, 100.0, 13, Color(col.r, col.g, col.b, 0.9))
	# Luz parpadeante bajo el panel hasta cruzarlo.
	var blink := 0.5 + 0.5 * sin(_t * 5.0) if not lit else 1.0
	for sx in [-70.0, 70.0]:
		draw_circle(Vector2(sx, panel.end.y + 10.0), 5.0, Color(col.r, col.g, col.b, 0.25 + 0.65 * blink))
