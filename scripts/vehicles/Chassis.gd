class_name Chassis
extends RigidBody2D
## Cuerpo principal de la moto. Tiene colisión de carrocería y de piloto
## (torso + cabeza): si el piloto toca el suelo, es una caída.

## Círculos del piloto en coordenadas locales: [centro, radio].
const RIDER_CIRCLES: Array = [
	[Vector2(-16.0, -46.0), 13.0],  # torso
	[Vector2(-8.0, -70.0), 10.0],   # cabeza
]
static var body_polygon := PackedVector2Array([
	Vector2(-66, -4), Vector2(-50, -24), Vector2(22, -26),
	Vector2(54, -8), Vector2(42, 22), Vector2(-42, 22),
])

signal impacted(strength: float, world_pos: Vector2)   ## Golpe fuerte de la carrocería o el piloto.

var rider_hit: bool = false
var _rider_shapes: Array[CollisionShape2D] = []
var body_contact: bool = false
## Normal del último contacto de la carrocería (para efectos y detector).
var contact_normal: Vector2 = Vector2.UP
var last_impact: float = 0.0

var _prev_velocity: Vector2 = Vector2.ZERO


func setup(stats: VehicleStats) -> void:
	mass = stats.chassis_mass
	inertia = stats.chassis_inertia
	center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = stats.chassis_com
	angular_damp = stats.chassis_angular_damp
	collision_layer = PhysLayers.VEHICLES
	collision_mask = PhysLayers.TERRAIN
	continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 6
	var mat := PhysicsMaterial.new()
	mat.friction = 0.6
	mat.bounce = 0.0
	physics_material_override = mat
	var body_shape := ConvexPolygonShape2D.new()
	body_shape.points = body_polygon
	_add_shape(body_shape, Vector2.ZERO)
	for c: Array in RIDER_CIRCLES:
		var circle := CircleShape2D.new()
		circle.radius = c[1]
		_rider_shapes.append(_add_shape(circle, c[0]))


func _add_shape(shape: Shape2D, offset: Vector2) -> CollisionShape2D:
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = offset
	add_child(cs)
	return cs


## El piloto se baja (false) o vuelve a subir (true): quita o activa su colisión en la moto.
func set_rider_enabled(on: bool) -> void:
	for cs in _rider_shapes:
		cs.set_deferred("disabled", not on)
	if not on:
		rider_hit = false


func reset_state() -> void:
	rider_hit = false
	body_contact = false
	last_impact = 0.0
	_prev_velocity = Vector2.ZERO


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var hit_rider := false
	var hit_body := false
	var xf := state.transform
	var normal_sum := Vector2.ZERO
	var hit_pos := xf.origin
	for i in state.get_contact_count():
		var cp := state.get_contact_local_position(i)
		hit_pos = cp
		var is_rider := false
		for c: Array in RIDER_CIRCLES:
			if cp.distance_to(xf * (c[0] as Vector2)) <= (c[1] as float) + 3.0:
				is_rider = true
				break
		if is_rider:
			hit_rider = true
		else:
			hit_body = true
			normal_sum += (xf.origin - cp).normalized()
	rider_hit = hit_rider
	body_contact = hit_body
	if hit_body and normal_sum.length_squared() > 0.0001:
		contact_normal = normal_sum.normalized()
	if hit_body or hit_rider:
		var dv := (_prev_velocity - state.linear_velocity).length()
		last_impact = maxf(last_impact, dv)
		if dv > 240.0:
			impacted.emit(dv, hit_pos)
	_prev_velocity = state.linear_velocity
