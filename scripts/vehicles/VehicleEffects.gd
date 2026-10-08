class_name VehicleEffects
extends Node2D
## Efectos visuales de la moto local: polvo bajo las ruedas (con el color del
## terreno), ráfagas al aterrizar y al caer. Solo LEE la moto: la lógica visual
## está separada de la física. Usa CPUParticles2D (ligeros en móviles).

var moto: Motorcycle
var terrains: Dictionary = {}

var _dust: Array[CPUParticles2D] = []
var _burst: CPUParticles2D
var _smoke: CPUParticles2D
var _clods: CPUParticles2D
var _low_quality: bool = false
static var _puff: GradientTexture2D = null


## Textura circular suave compartida por todas las partículas.
static func puff_texture() -> GradientTexture2D:
	if _puff == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_puff = GradientTexture2D.new()
		_puff.gradient = g
		_puff.fill = GradientTexture2D.FILL_RADIAL
		_puff.fill_from = Vector2(0.5, 0.5)
		_puff.fill_to = Vector2(0.5, 0.0)
		_puff.width = 32
		_puff.height = 32
	return _puff


func setup(p_moto: Motorcycle, p_terrains: Dictionary) -> void:
	moto = p_moto
	terrains = p_terrains
	z_index = 9
	_low_quality = bool(SaveManager.data.settings.get("performance_mode", false))
	for i in 2:
		var d := _make_particles(6 if _low_quality else 12, 0.55)
		d.emitting = false
		_dust.append(d)
	_burst = _make_particles(10 if _low_quality else 22, 0.7)
	_burst.one_shot = true
	_burst.explosiveness = 0.95
	_burst.initial_velocity_min = 90.0
	_burst.initial_velocity_max = 240.0
	_burst.spread = 70.0
	_burst.emitting = false
	# Humo azulado del escape: sale hacia atrás y sube; más denso al acelerar.
	_smoke = _make_particles(5 if _low_quality else 10, 0.8)
	_smoke.direction = Vector2(-1.0, -0.25)
	_smoke.spread = 18.0
	_smoke.initial_velocity_min = 30.0
	_smoke.initial_velocity_max = 70.0
	_smoke.gravity = Vector2(0.0, -45.0)
	_smoke.scale_amount_min = 0.5
	_smoke.scale_amount_max = 1.3
	_smoke.color = Color(0.72, 0.76, 0.85, 0.5)
	_smoke.emitting = false
	# Terrones que salen despedidos de la rueda trasera al patinar o acelerar fuerte.
	_clods = _make_particles(4 if _low_quality else 9, 0.7)
	_clods.direction = Vector2(-1.0, -1.0)
	_clods.spread = 35.0
	_clods.initial_velocity_min = 140.0
	_clods.initial_velocity_max = 320.0
	_clods.gravity = Vector2(0.0, 900.0)
	_clods.scale_amount_min = 0.25
	_clods.scale_amount_max = 0.55
	_clods.emitting = false
	moto.touched_down.connect(_on_touched_down)
	moto.crashed.connect(_on_crashed)
	moto.physics.entered_water.connect(_on_entered_water)


func _make_particles(amount: int, lifetime: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.local_coords = false
	p.amount = amount
	p.lifetime = lifetime
	p.direction = Vector2(0.0, -1.0)
	p.spread = 45.0
	p.gravity = Vector2(0.0, -30.0)
	p.initial_velocity_min = 25.0
	p.initial_velocity_max = 90.0
	p.texture = puff_texture()
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.6
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.9))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	add_child(p)
	return p


func _terrain_color(wheel: Wheel) -> Color:
	var t: TerrainData = terrains.get(wheel.terrain_id)
	return t.dust_color if t != null else Color(0.8, 0.6, 0.45, 0.6)


func _process(_delta: float) -> void:
	_update_exhaust()
	if moto == null or moto.chassis == null:
		return
	var wheels: Array[Wheel] = [moto.rear_wheel, moto.front_wheel]
	var speed := moto.speed()
	for i in 2:
		var w := wheels[i]
		var d := _dust[i]
		# Polvo si la rueda toca el suelo y hay movimiento o patinaje.
		var slip := absf(w.angular_velocity * w.radius - moto.physics.forward_speed)
		var active := w.grounded and moto.state == Motorcycle.State.ACTIVE and (speed > 160.0 or slip > 120.0)
		if w.in_water and speed > 60.0:
			# Salpicaduras: agua clara que salta más alto que el polvo.
			d.emitting = true
			d.color = Color(0.85, 0.95, 1.0, 0.85)
			d.gravity = Vector2(0.0, 420.0)
			d.initial_velocity_max = clampf(120.0 + speed * 0.35, 120.0, 520.0)
			d.spread = 60.0
			d.global_position = w.global_position + Vector2(0.0, w.radius * 0.2)
			continue
		d.gravity = Vector2(0.0, -30.0)
		d.spread = 45.0
		d.emitting = active
		d.global_position = w.global_position - w.ground_normal * (w.radius - 4.0)
		d.color = _terrain_color(w)
		d.initial_velocity_max = clampf(60.0 + speed * 0.08 + slip * 0.1, 60.0, 200.0)


func _on_touched_down(impact: float) -> void:
	if impact < 150.0:
		return
	_burst.gravity = Vector2(0.0, -30.0)
	for w: Wheel in [moto.rear_wheel, moto.front_wheel]:
		if w.grounded:
			_emit_burst(w.global_position - w.ground_normal * w.radius, _terrain_color(w), clampf(impact / 700.0, 0.4, 1.4))
			return


func _on_entered_water(speed: float) -> void:
	var pos := moto.rear_wheel.global_position if moto.rear_wheel.in_water else moto.front_wheel.global_position
	_burst.gravity = Vector2(0.0, 500.0)
	_emit_burst(pos, Color(0.85, 0.95, 1.0, 0.9), clampf(speed / 600.0, 0.5, 1.8))


func _on_crashed(_reason: StringName) -> void:
	_burst.gravity = Vector2(0.0, -30.0)
	_emit_burst(moto.chassis.global_position, Color(0.75, 0.7, 0.65, 0.8), 1.6)


func _emit_burst(pos: Vector2, color: Color, strength: float) -> void:
	_burst.global_position = pos
	_burst.color = color
	_burst.initial_velocity_max = 240.0 * strength
	_burst.restart()
	_burst.emitting = true


## Humo del escape (siempre algo) y terrones de la rueda trasera cuando patina sobre suelo.
func _update_exhaust() -> void:
	if moto.state != Motorcycle.State.ACTIVE:
		_smoke.emitting = false
		_clods.emitting = false
		return
	var cx := moto.chassis.global_transform
	_smoke.global_position = moto.chassis.global_position + cx.basis_xform(Vector2(-92.0, -4.0))
	_smoke.emitting = true
	_smoke.color = Color(0.72, 0.76, 0.85, 0.22 + 0.4 * moto.intent.throttle)
	var rear := moto.rear_wheel
	var slip := absf(rear.angular_velocity * rear.radius - moto.physics.forward_speed)
	_clods.emitting = rear.grounded and not rear.in_water and (slip > 160.0 or (moto.intent.throttle > 0.6 and moto.speed() < 450.0))
	_clods.global_position = rear.global_position - rear.ground_normal * (rear.radius - 2.0)
	_clods.color = _terrain_color(rear).darkened(0.25)
