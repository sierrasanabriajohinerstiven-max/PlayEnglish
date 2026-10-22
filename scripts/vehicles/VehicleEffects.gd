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
var _sparks: CPUParticles2D
var _scrape: CPUParticles2D
var _blood: CPUParticles2D
var stains: StainLayer
var _bubbles: CPUParticles2D
var _plume: CPUParticles2D
var _clods: CPUParticles2D
var _low_quality: bool = false
static var _puff: GradientTexture2D = null


static var _smoke_tex: ImageTexture = null


## Humo: nube irregular con ruido y bordes que se funden (no una bola lisa).
static func smoke_texture() -> ImageTexture:
	if _smoke_tex == null:
		var n := 96
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_octaves = 4
		noise.frequency = 0.045
		noise.seed = 7
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
				var fall := pow(clampf(1.0 - d, 0.0, 1.0), 1.4)
				var v := noise.get_noise_2d(x, y) * 0.5 + 0.5
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(fall * (0.25 + 1.1 * v * v), 0.0, 1.0)))
		_smoke_tex = ImageTexture.create_from_image(img)
	return _smoke_tex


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
	_smoke = _make_particles(8 if _low_quality else 18, 1.3)
	_smoke.texture = smoke_texture()
	_smoke.direction = Vector2(-1.0, -0.25)
	_smoke.spread = 14.0
	_smoke.initial_velocity_min = 25.0
	_smoke.initial_velocity_max = 75.0
	_smoke.gravity = Vector2(0.0, -38.0)
	_smoke.damping_min = 20.0
	_smoke.damping_max = 45.0
	_smoke.angle_min = 0.0
	_smoke.angle_max = 360.0
	_smoke.angular_velocity_min = -35.0
	_smoke.angular_velocity_max = 35.0
	_smoke.scale_amount_min = 0.35
	_smoke.scale_amount_max = 0.7
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.0))
	_smoke.scale_amount_curve = grow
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
	# Chispas de metal al golpear (puntuales) y al arrastrarse por el suelo (continuas).
	_sparks = _make_particles(14, 0.4)
	_sparks.one_shot = true
	_sparks.explosiveness = 0.95
	_sparks.direction = Vector2(0.0, -1.0)
	_sparks.spread = 80.0
	_sparks.initial_velocity_min = 140.0
	_sparks.initial_velocity_max = 420.0
	_sparks.gravity = Vector2(0.0, 900.0)
	_sparks.scale_amount_min = 0.1
	_sparks.scale_amount_max = 0.28
	_sparks.color = Color(1.0, 0.82, 0.35)
	_sparks.emitting = false
	_scrape = _make_particles(6 if _low_quality else 12, 0.3)
	_scrape.direction = Vector2(0.0, -1.0)
	_scrape.spread = 60.0
	_scrape.initial_velocity_min = 90.0
	_scrape.initial_velocity_max = 300.0
	_scrape.gravity = Vector2(0.0, 900.0)
	_scrape.scale_amount_min = 0.08
	_scrape.scale_amount_max = 0.22
	_scrape.color = Color(1.0, 0.78, 0.3)
	_scrape.emitting = false
	# Sangre: gotas que salen despedidas al golpear el piloto contra el suelo.
	_blood = _make_particles(18, 0.75)
	_blood.one_shot = true
	_blood.explosiveness = 0.95
	_blood.direction = Vector2(0.0, -1.0)
	_blood.spread = 150.0
	_blood.initial_velocity_min = 140.0
	_blood.initial_velocity_max = 380.0
	_blood.gravity = Vector2(0.0, 1100.0)
	_blood.scale_amount_min = 0.2
	_blood.scale_amount_max = 0.5
	_blood.color = Color(0.66, 0.03, 0.06, 0.95)
	_blood.emitting = false
	# Burbujas que suben de las ruedas sumergidas.
	_bubbles = _make_particles(8 if _low_quality else 16, 0.9)
	_bubbles.direction = Vector2(0.0, -1.0)
	_bubbles.spread = 25.0
	_bubbles.initial_velocity_min = 30.0
	_bubbles.initial_velocity_max = 90.0
	_bubbles.gravity = Vector2(0.0, -140.0)
	_bubbles.scale_amount_min = 0.12
	_bubbles.scale_amount_max = 0.3
	_bubbles.color = Color(1, 1, 1, 0.55)
	_bubbles.emitting = false
	# Nube de barro que las ruedas levantan del fondo del charco (queda bajo la capa de agua).
	_plume = _make_particles(8 if _low_quality else 18, 1.3)
	_plume.direction = Vector2(-1.0, -0.5)
	_plume.spread = 70.0
	_plume.initial_velocity_min = 20.0
	_plume.initial_velocity_max = 90.0
	_plume.gravity = Vector2(0.0, -12.0)
	_plume.scale_amount_min = 1.0
	_plume.scale_amount_max = 2.4
	_plume.color = Color(0.5, 0.36, 0.24, 0.5)
	_plume.emitting = false
	stains = StainLayer.new()
	stains.name = "Stains"
	add_child(stains)
	moto.impact_hit.connect(_on_moto_impact)
	moto.rider_dismounted.connect(func(r: RiderRagdoll) -> void: r.impact.connect(_on_rider_impact))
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


func _process(delta: float) -> void:
	_update_exhaust()
	_update_water(delta)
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
		var t: TerrainData = terrains.get(w.terrain_id)
		var weight := t.spray_weight if t != null else 0.0
		var lift := t.spray_lift if t != null else 1.0
		var size := t.spray_size if t != null else 1.0
		# Al arrancar a fondo la rueda trasera lanza más y más fuerte.
		var push := moto.intent.throttle * (1.0 - clampf(speed / 700.0, 0.0, 1.0)) if i == 0 else 0.0
		d.gravity = Vector2(0.0, -30.0 + weight)
		d.spread = 45.0 + 25.0 * push
		d.emitting = active or (i == 0 and w.grounded and push > 0.5 and moto.state == Motorcycle.State.ACTIVE)
		d.global_position = w.global_position - w.ground_normal * (w.radius - 4.0)
		d.color = _terrain_color(w)
		d.scale_amount_min = 1.2 * size * (1.0 + 0.5 * push)
		d.scale_amount_max = 2.6 * size * (1.0 + 0.5 * push)
		d.initial_velocity_max = clampf((60.0 + speed * 0.08 + slip * 0.1) * lift * (1.0 + 0.6 * push), 60.0, 320.0)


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
	var pool := _pool_at(pos.x)
	if pool != null:
		pool.disturb(pos.x, -clampf(speed * 0.03, 2.0, 22.0))
		pool.add_ripple(pos.x, clampf(speed / 500.0, 0.5, 1.8))
	_burst.gravity = Vector2(0.0, 560.0)
	_emit_burst(pos, Color(0.88, 0.96, 1.0, 0.92), clampf(speed / 420.0, 0.7, 2.3))


func _on_crashed(reason: StringName) -> void:
	_burst.gravity = Vector2(0.0, -30.0)
	_emit_burst(moto.chassis.global_position, Color(0.75, 0.7, 0.65, 0.8), 1.6)
	if reason == &"spikes":
		# Cuchillas: chispas de metal y, si la opción está activa, sangre.
		_sparks.global_position = moto.chassis.global_position + Vector2(0.0, 30.0)
		_sparks.initial_velocity_max = 520.0
		_sparks.restart()
		AudioManager.play_sfx(&"crash", -2.0, 0.75)
		if _blood_enabled():
			_blood.global_position = moto.chassis.global_position
			_blood.initial_velocity_max = 520.0
			_blood.restart()
			moto.condition.add_blood(0.5)


func _emit_burst(pos: Vector2, color: Color, strength: float) -> void:
	_burst.global_position = pos
	_burst.color = color
	_burst.initial_velocity_max = 240.0 * strength
	_burst.restart()
	_burst.emitting = true


## Humo del escape (siempre algo) y terrones de la rueda trasera cuando patina sobre suelo.
func _update_exhaust() -> void:
	# Chispas continuas cuando la carrocería roza el suelo a velocidad.
	var scraping := moto.chassis.body_contact and moto.speed() > 260.0
	_scrape.emitting = scraping
	if scraping:
		_scrape.global_position = moto.chassis.global_position - moto.chassis.contact_normal * 18.0
	if moto.state != Motorcycle.State.ACTIVE:
		_smoke.emitting = false
		_clods.emitting = false
		return
	var cx := moto.chassis.global_transform
	if SpriteArt.enabled:
		_smoke.global_position = SpriteArt.exhaust_world(cx, moto.rear_wheel.global_position, moto.front_wheel.global_position, moto.stats.wheelbase)
		_smoke.direction = Vector2(-1.0, -0.3).rotated(cx.get_rotation())
	else:
		_smoke.global_position = moto.chassis.global_position + cx.basis_xform(Vector2(-92.0, -4.0))
	_smoke.emitting = true
	_smoke.color = Color(0.72, 0.76, 0.85, 0.22 + 0.4 * moto.intent.throttle)
	var rear := moto.rear_wheel
	var slip := absf(rear.angular_velocity * rear.radius - moto.physics.forward_speed)
	_clods.emitting = rear.grounded and not rear.in_water and (slip > 160.0 or (moto.intent.throttle > 0.6 and moto.speed() < 450.0))
	_clods.global_position = rear.global_position - rear.ground_normal * (rear.radius - 2.0)
	var terrain: TerrainData = terrains.get(rear.terrain_id)
	var amount := terrain.spray_amount if terrain != null else 1.0
	var clod_size := terrain.spray_size if terrain != null else 1.0
	_clods.color = _terrain_color(rear).darkened(0.25)
	_clods.scale_amount_min = 0.25 * clod_size * clampf(amount, 0.6, 1.6)
	_clods.scale_amount_max = 0.55 * clod_size * clampf(amount, 0.6, 1.6)
	_clods.initial_velocity_max = 320.0 * (0.8 + 0.4 * moto.intent.throttle) * (terrain.spray_lift if terrain != null else 1.0)


func _blood_enabled() -> bool:
	return bool(SaveManager.data.settings.get("blood", true))


func _on_moto_impact(strength: float, pos: Vector2) -> void:
	if strength < 420.0:
		return
	_sparks.global_position = pos
	_sparks.initial_velocity_max = clampf(strength * 0.6, 200.0, 520.0)
	_sparks.restart()


## El piloto golpea el suelo: polvo, y si la opción está activa, sangre en el aire, en el suelo y en el cuerpo.
func _on_rider_impact(pos: Vector2, strength: float) -> void:
	_emit_burst(pos, Color(0.75, 0.65, 0.55, 0.8), clampf(strength / 900.0, 0.3, 1.2))
	if strength < 380.0 or not _blood_enabled():
		return
	_blood.global_position = pos
	_blood.initial_velocity_max = clampf(strength * 0.7, 180.0, 520.0)
	_blood.restart()
	moto.condition.add_blood(clampf(strength / 2200.0, 0.05, 0.4))
	var q := PhysicsRayQueryParameters2D.create(pos + Vector2(0.0, -40.0), pos + Vector2(0.0, 90.0), PhysLayers.TERRAIN)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		stains.add_stain(hit.position, hit.normal, &"blood", clampf(strength * 0.12, 26.0, 74.0))


func clear_stains() -> void:
	if stains != null:
		stains.clear()


func _pool_at(x: float) -> WaterPool:
	for n in get_tree().get_nodes_in_group(&"water_pool"):
		var p := n as WaterPool
		if p != null and p.contains_x(x):
			return p
	return null


## Cada rueda mojada levanta olas, deja estela y suelta burbujas mientras avanza por el agua.
func _update_water(delta: float) -> void:
	var speed := moto.speed()
	var any := false
	var deepest: Wheel = null
	for w: Wheel in [moto.rear_wheel, moto.front_wheel]:
		if not w.in_water or speed < 40.0:
			continue
		any = true
		if deepest == null or w.submerge > deepest.submerge:
			deepest = w
		var pool := _pool_at(w.global_position.x)
		if pool != null:
			var dir := signf(moto.chassis.linear_velocity.x)
			# Hunde bajo la rueda y levanta una ola delante (proa), que luego se propaga.
			pool.disturb(w.global_position.x, -clampf(speed * 0.0042 * w.submerge, 0.0, 3.6) * delta * 60.0)
			pool.disturb(w.global_position.x + dir * (w.radius + 8.0), clampf(speed * 0.0026 * w.submerge, 0.0, 2.2) * delta * 60.0)
	_bubbles.emitting = any
	_plume.emitting = any and speed > 90.0
	if deepest != null:
		_bubbles.global_position = deepest.global_position + Vector2(0.0, deepest.radius * 0.2)
		_plume.global_position = deepest.global_position + Vector2(0.0, deepest.radius * 0.55)
