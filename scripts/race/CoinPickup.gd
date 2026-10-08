class_name CoinPickup
extends Area2D
## Moneda recogible. Su posición es determinista (TrackData.coin_groups) y
## se identifica por `index`, para que un servidor pueda validar la recogida.
## Aspecto: moneda dorada con borde, emblema de rayo, brillo que la recorre,
## halo de luz, y chispas + "+2" flotante al recogerla.

signal collected(index: int)

const RADIUS := 16.0
const FRAMES := 12
const CELL := 44

static var _atlas: ImageTexture = null

var index: int = 0
var taken: bool = false

var _phase: float = 0.0


func build(p_index: int, world_pos: Vector2) -> void:
	index = p_index
	position = world_pos
	_phase = float(p_index) * 0.7
	collision_layer = 0
	collision_mask = PhysLayers.VEHICLES
	monitoring = true
	monitorable = false
	var shape := CircleShape2D.new()
	shape.radius = RADIUS + 10.0
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	body_entered.connect(_on_body_entered)
	z_index = 4
	# Solo se anima (y redibuja) mientras está en pantalla: 100+ monedas por pista.
	var vis := VisibleOnScreenNotifier2D.new()
	vis.rect = Rect2(-30, -30, 60, 60)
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
	_spawn_pickup_effect()
	collected.emit(index)


## Chispas doradas y un "+2" que sube y se desvanece (viven en el padre: la moneda se oculta).
func _spawn_pickup_effect() -> void:
	var host := get_parent()
	if host == null or DisplayServer.get_name() == "headless":
		return
	var sparks := CPUParticles2D.new()
	sparks.position = position
	sparks.z_index = 15
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 14
	sparks.lifetime = 0.55
	sparks.spread = 180.0
	sparks.initial_velocity_min = 90.0
	sparks.initial_velocity_max = 220.0
	sparks.gravity = Vector2(0.0, 260.0)
	sparks.texture = VehicleEffects.puff_texture()
	sparks.scale_amount_min = 0.35
	sparks.scale_amount_max = 0.8
	sparks.color = Color(1.0, 0.85, 0.25)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 0.7, 0.1, 0))
	sparks.color_ramp = ramp
	host.add_child(sparks)
	sparks.emitting = true
	sparks.finished.connect(sparks.queue_free)

	var lbl := Label.new()
	lbl.text = "+%d" % RewardCalculator.COIN_VALUE
	lbl.position = position + Vector2(-16.0, -34.0)
	lbl.z_index = 16
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.3))
	lbl.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.0))
	lbl.add_theme_constant_override("outline_size", 6)
	host.add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 46.0, 0.7).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.chain().tween_callback(lbl.queue_free)


func reset() -> void:
	taken = false
	show()
	set_deferred("monitoring", true)


func _process(delta: float) -> void:
	if taken:
		return
	_phase += delta * 3.4
	queue_redraw()


func _draw() -> void:
	# Un solo dibujo con textura (se agrupa con las demás monedas en pocas llamadas).
	var idx := int(fposmod(_phase, TAU) / TAU * 2.0 * FRAMES)
	var frame := idx if idx < FRAMES else 2 * FRAMES - 1 - idx
	draw_texture_rect_region(atlas(), Rect2(-CELL * 0.5, -CELL * 0.5, CELL, CELL), Rect2(frame * CELL, 0, CELL, CELL))


## Atlas de la moneda girando (FRAMES fotogramas), generado una sola vez por código.
static func atlas() -> ImageTexture:
	if _atlas == null:
		_atlas = _build_atlas()
	return _atlas


static func _build_atlas() -> ImageTexture:
	var img := Image.create(CELL * FRAMES, CELL, false, Image.FORMAT_RGBA8)
	var bolt := PackedVector2Array([Vector2(2, -9), Vector2(-5, 1), Vector2(-0.5, 1), Vector2(-2, 9), Vector2(5, -2), Vector2(0.5, -2)])
	var c := Vector2(CELL * 0.5, CELL * 0.5)
	for f in FRAMES:
		var phase := PI * (float(f) + 0.5) / FRAMES
		var w := maxf(absf(cos(phase)), 0.16)
		var sweep := (float(f) / FRAMES * 2.0 - 1.0) * (RADIUS - 6.0)
		for y in CELL:
			for x in CELL:
				var gx := float(x) + 0.5 - c.x
				var dy := float(y) + 0.5 - c.y
				var dx := gx / w
				var d := sqrt(dx * dx + dy * dy)
				var col := Color(0, 0, 0, 0)
				if d <= RADIUS + 1.0:
					if d > RADIUS - 0.5:
						col = Color(0.55, 0.36, 0.04)
					elif d > RADIUS - 3.0:
						col = Color(0.86, 0.6, 0.08)
					elif absf(d - (RADIUS - 5.0)) < 0.8:
						col = Color(1.0, 0.93, 0.55)
					else:
						col = Color(1.0, 0.9, 0.42).lerp(Color(1.0, 0.7, 0.1), clampf((dy + RADIUS) / (2.0 * RADIUS), 0.0, 1.0))
						if Geometry2D.is_point_in_polygon(Vector2(dx, dy), bolt):
							col = Color(0.72, 0.46, 0.04)
						elif absf(dx + dy * 0.45 - sweep) < 2.0:
							col = col.lerp(Color(1, 1, 1), 0.55)
				else:
					var dg := sqrt(gx * gx + dy * dy)
					if dg < RADIUS + 9.0:
						col = Color(1.0, 0.85, 0.3, 0.2 * (1.0 - (dg - RADIUS - 1.0) / 8.0))
				img.set_pixel(f * CELL + x, y, col)
	return ImageTexture.create_from_image(img)
