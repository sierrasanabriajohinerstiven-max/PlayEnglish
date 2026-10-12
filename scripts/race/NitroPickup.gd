class_name NitroPickup
extends Area2D
## Bidón de nitro recogible: se coge como una moneda y suma segundos de impulso.

signal collected(index: int)

const RADIUS := 20.0

var index: int = 0
var taken: bool = false

var _phase: float = 0.0


func build(p_index: int, world_pos: Vector2) -> void:
	index = p_index
	position = world_pos
	_phase = float(p_index) * 1.3
	collision_layer = 0
	collision_mask = PhysLayers.VEHICLES
	monitoring = true
	monitorable = false
	var shape := CircleShape2D.new()
	shape.radius = RADIUS + 14.0
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	body_entered.connect(_on_body_entered)
	z_index = 4
	var vis := VisibleOnScreenNotifier2D.new()
	vis.rect = Rect2(-50, -60, 100, 120)
	vis.screen_entered.connect(func() -> void: set_process(true))
	vis.screen_exited.connect(func() -> void: set_process(false))
	add_child(vis)
	set_process(false)


func _on_body_entered(body: Node2D) -> void:
	if taken or not (body is Chassis):
		return
	taken = true
	hide()
	set_deferred("monitoring", false)
	_spawn_effect()
	collected.emit(index)


func reset() -> void:
	taken = false
	show()
	set_deferred("monitoring", true)


func _process(delta: float) -> void:
	if taken:
		return
	_phase += delta * 4.0
	queue_redraw()


func _draw() -> void:
	var bob := sin(_phase) * 3.0
	var pulse := 0.5 + 0.5 * sin(_phase * 1.7)
	for i in 4:
		draw_circle(Vector2(0, bob), 36.0 - i * 7.0, Color(0.25, 0.7, 1.0, 0.05 + i * 0.03 + pulse * 0.03))
	var c := Vector2(0, bob)
	var body := PackedVector2Array([c + Vector2(-11, -20), c + Vector2(11, -20), c + Vector2(13, -14), c + Vector2(13, 16), c + Vector2(9, 21), c + Vector2(-9, 21), c + Vector2(-13, 16), c + Vector2(-13, -14)])
	draw_colored_polygon(body, Color(0.13, 0.5, 0.9))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-13, -2), c + Vector2(13, -2), c + Vector2(13, 8), c + Vector2(-13, 8)]), Color(0.9, 0.95, 1.0))
	draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3], body[4], body[5], body[6], body[7], body[0]]), Color(0.04, 0.12, 0.3), 2.5)
	draw_rect(Rect2(c + Vector2(-5, -27), Vector2(10, 7)), Color(0.7, 0.72, 0.78))
	draw_rect(Rect2(c + Vector2(-5, -27), Vector2(10, 7)), Color(0.04, 0.12, 0.3), false, 2.0)
	draw_colored_polygon(PackedVector2Array([c + Vector2(2, -17), c + Vector2(-6, -4), c + Vector2(-1, -4), c + Vector2(-3, 5), c + Vector2(6, -8), c + Vector2(1, -8)]), Color(1.0, 0.85, 0.2))
	draw_rect(Rect2(c + Vector2(-9, -16), Vector2(3, 28)), Color(1, 1, 1, 0.3 + 0.2 * pulse))


func _spawn_effect() -> void:
	var host := get_parent()
	if host == null or DisplayServer.get_name() == "headless":
		return
	var sparks := CPUParticles2D.new()
	sparks.position = position
	sparks.z_index = 15
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 20
	sparks.lifetime = 0.6
	sparks.spread = 180.0
	sparks.initial_velocity_min = 110.0
	sparks.initial_velocity_max = 260.0
	sparks.gravity = Vector2(0.0, 200.0)
	sparks.texture = VehicleEffects.puff_texture()
	sparks.scale_amount_min = 0.4
	sparks.scale_amount_max = 0.9
	sparks.color = Color(0.4, 0.8, 1.0)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(0.2, 0.6, 1.0, 0))
	sparks.color_ramp = ramp
	host.add_child(sparks)
	sparks.emitting = true
	sparks.finished.connect(sparks.queue_free)
	var lbl := Label.new()
	lbl.text = "NITRO!"
	lbl.position = position + Vector2(-34.0, -46.0)
	lbl.z_index = 16
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.1, 0.3))
	lbl.add_theme_constant_override("outline_size", 7)
	host.add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 52.0, 0.8).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(lbl.queue_free)
