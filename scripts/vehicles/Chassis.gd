class_name Chassis
extends CharacterBody2D
## Cuerpo principal de la moto. Su estado lo calcula VerletRig; aquí se refleja para que lo lean los
## efectos, la cámara y los detectores. Tiene formas de carrocería y piloto solo para que lo detecten las monedas.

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
var mass: float = 10.0
var inertia: float = 20000.0
var angular_damp: float = 0.4
var gravity_scale: float = 1.0
var linear_velocity: Vector2 = Vector2.ZERO
var angular_velocity: float = 0.0
var _rider_shapes: Array[CollisionShape2D] = []
var body_contact: bool = false
## Normal del último contacto de la carrocería (para efectos y detector).
var contact_normal: Vector2 = Vector2.UP
var last_impact: float = 0.0

var _prev_velocity: Vector2 = Vector2.ZERO


func setup(stats: VehicleStats) -> void:
	mass = stats.chassis_mass
	inertia = stats.chassis_inertia
	angular_damp = stats.chassis_angular_damp
	collision_layer = PhysLayers.VEHICLES
	collision_mask = 0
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


## Estado calculado por VerletRig: posición, giro y velocidades; avisa de los golpes fuertes.
func set_state_from_rig(xf: Transform2D, v: Vector2, w: float) -> void:
	if body_contact or rider_hit:
		var dv := (_prev_velocity - v).length()
		last_impact = maxf(last_impact, dv)
		if dv > 240.0:
			impacted.emit(dv, xf.origin)
	_prev_velocity = v
	global_transform = xf
	linear_velocity = v
	angular_velocity = w
